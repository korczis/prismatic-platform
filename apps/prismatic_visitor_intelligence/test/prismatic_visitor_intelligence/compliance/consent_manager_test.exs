defmodule PrismaticVisitorIntelligence.Compliance.ConsentManagerTest do
  @moduledoc """
  Tests for ConsentManager with revocation tracking and history.

  Covers:
  - Consent record storage and retrieval
  - Revocation tracking with reasons
  - Full consent history for GDPR Article 15
  - Audit trail generation
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.Cache

  @test_fingerprint "consent_test_#{:rand.uniform(100_000)}"

  setup do
    # Ensure clean state before each test
    cleanup_test_data(@test_fingerprint)

    on_exit(fn ->
      cleanup_test_data(@test_fingerprint)
    end)

    {:ok, fingerprint: @test_fingerprint}
  end

  describe "record_consent/1" do
    test "records consent and adds to history", %{fingerprint: fingerprint} do
      attrs = %{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        created_at: DateTime.utc_now(),
        version: "1.0"
      }

      {:ok, consent} = ConsentManager.record_consent(attrs)

      assert consent.fingerprint == fingerprint
      assert ConsentManager.has_consent?(fingerprint)
    end

    test "updates history on repeated consent grants", %{fingerprint: fingerprint} do
      # Grant initial consent
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })

      # Update consent
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        version: "2.0"
      })

      {:ok, history} = ConsentManager.get_consent_history(fingerprint)

      assert length(history) == 2
      assert Enum.at(history, 0).action == :granted
      assert Enum.at(history, 1).action == :updated
    end

    test "clears previous revocation when new consent is granted", %{fingerprint: fingerprint} do
      # Grant and revoke
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })
      ConsentManager.revoke_consent(fingerprint)
      assert ConsentManager.consent_revoked?(fingerprint)

      # Grant new consent
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        version: "2.0"
      })

      refute ConsentManager.consent_revoked?(fingerprint)
    end
  end

  describe "revoke_consent/1" do
    test "revokes consent and tracks revocation", %{fingerprint: fingerprint} do
      # Grant consent first
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential", "analytics"],
        version: "1.0"
      })

      # Revoke
      :ok = ConsentManager.revoke_consent(fingerprint)

      refute ConsentManager.has_consent?(fingerprint)
      assert ConsentManager.consent_revoked?(fingerprint)
    end

    test "records revocation with default reason", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })

      ConsentManager.revoke_consent(fingerprint)

      {:ok, revocation} = ConsentManager.get_revocation(fingerprint)
      assert revocation.reason == :user_request
      assert %DateTime{} = revocation.revoked_at
    end
  end

  describe "revoke_consent/3" do
    test "records revocation with custom reason", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })

      ConsentManager.revoke_consent(fingerprint, :gdpr_erasure, %{request_id: "req_123"})

      {:ok, revocation} = ConsentManager.get_revocation(fingerprint)
      assert revocation.reason == :gdpr_erasure
      assert revocation.metadata.request_id == "req_123"
    end

    test "records previous categories in revocation", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        essential: true,
        analytics: true,
        version: "1.0"
      })

      ConsentManager.revoke_consent(fingerprint, :user_request, %{})

      {:ok, revocation} = ConsentManager.get_revocation(fingerprint)
      assert is_list(revocation.previous_categories)
    end

    test "adds revocation to history", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })

      ConsentManager.revoke_consent(fingerprint, :expired, %{})

      {:ok, history} = ConsentManager.get_consent_history(fingerprint)

      revoked_entry = Enum.find(history, fn e -> e.action == :revoked end)
      assert revoked_entry != nil
    end
  end

  describe "consent_revoked?/1" do
    test "returns false for never-revoked fingerprint", %{fingerprint: fingerprint} do
      refute ConsentManager.consent_revoked?(fingerprint)
    end

    test "returns true after revocation", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{
        fingerprint: fingerprint,
        categories: ["essential"],
        version: "1.0"
      })
      ConsentManager.revoke_consent(fingerprint)

      assert ConsentManager.consent_revoked?(fingerprint)
    end

    test "returns false after new consent clears revocation", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential"], version: "1.0"})
      ConsentManager.revoke_consent(fingerprint)
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential"], version: "2.0"})

      refute ConsentManager.consent_revoked?(fingerprint)
    end
  end

  describe "get_consent_history/1" do
    test "returns empty list for unknown fingerprint", %{fingerprint: fingerprint} do
      {:ok, history} = ConsentManager.get_consent_history(fingerprint)
      assert history == []
    end

    test "returns chronological history", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential"], version: "1.0"})
      Process.sleep(1)
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential", "analytics"], version: "2.0"})
      Process.sleep(1)
      ConsentManager.revoke_consent(fingerprint)

      {:ok, history} = ConsentManager.get_consent_history(fingerprint)

      assert length(history) == 3
      assert Enum.at(history, 0).action == :granted
      assert Enum.at(history, 1).action == :updated
      assert Enum.at(history, 2).action == :revoked

      # Verify chronological order
      timestamps = Enum.map(history, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, DateTime)
    end

    test "limits history to 100 entries", %{fingerprint: fingerprint} do
      # Create 110 consent actions
      Enum.each(1..110, fn i ->
        ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential"],
          version: "#{i}.0"
        })
      end)

      {:ok, history} = ConsentManager.get_consent_history(fingerprint)

      assert length(history) <= 100
    end
  end

  describe "get_revocation/1" do
    test "returns error for non-revoked fingerprint", %{fingerprint: fingerprint} do
      {:error, :not_found} = ConsentManager.get_revocation(fingerprint)
    end

    test "returns revocation record after revocation", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential"], version: "1.0"})
      ConsentManager.revoke_consent(fingerprint, :admin_action, %{admin_id: "admin_1"})

      {:ok, revocation} = ConsentManager.get_revocation(fingerprint)

      assert revocation.fingerprint == fingerprint
      assert revocation.reason == :admin_action
      assert revocation.metadata.admin_id == "admin_1"
    end
  end

  describe "clear_revocation/1" do
    test "clears revocation record", %{fingerprint: fingerprint} do
      ConsentManager.record_consent(%{fingerprint: fingerprint, categories: ["essential"], version: "1.0"})
      ConsentManager.revoke_consent(fingerprint)

      assert ConsentManager.consent_revoked?(fingerprint)

      ConsentManager.clear_revocation(fingerprint)

      refute ConsentManager.consent_revoked?(fingerprint)
    end
  end

  # Helper functions

  defp cleanup_test_data(fingerprint) do
    try do
      Cache.delete(:visitor_consent, fingerprint)
      Cache.delete(:visitor_consent_revocations, fingerprint)
      Cache.delete(:visitor_consent_history, fingerprint)
    rescue
      _ -> :ok
    end
  end
end
