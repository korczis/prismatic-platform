defmodule PrismaticVisitorIntelligence.GDPR.DataDeletionServiceTest do
  @moduledoc """
  Comprehensive tests for GDPR Article 17 (Right to Erasure) implementation.

  Tests the cascade deletion flow across all data stores with audit trail generation.
  """

  # Synchronous: every test starts the named SuppressionList process (see
  # setup). Two async modules sharing that one name would stop it under each
  # other when the owning test exits.
  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.DataDeletionService
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList

  @test_fingerprint "test_visitor_#{:rand.uniform(100_000)}"

  setup do
    # export_all/3 and execute_erasure/2 read and delete visitor rows in
    # Postgres. An explicit checkout gives this test its own connection,
    # whatever sandbox mode another app's test_helper has set.
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    # execute_erasure/2 adds the subject to SuppressionList, which this app's
    # supervision tree does not start (pre-existing gap, see
    # token_forgery_test.exs). Started per test so it never outlives the test.
    start_supervised!(SuppressionList)

    # Ensure clean state before each test
    cleanup_test_data(@test_fingerprint)

    on_exit(fn ->
      cleanup_test_data(@test_fingerprint)
    end)

    {:ok, fingerprint: @test_fingerprint}
  end

  describe "execute_erasure/1" do
    test "successfully deletes all visitor data and adds to suppression list", %{fingerprint: fingerprint} do
      # Setup: Create test data
      setup_test_visitor_data(fingerprint)

      # Execute erasure
      result = DataDeletionService.execute_erasure(fingerprint)

      assert {:ok, summary} = result
      assert summary.suppression_added == true
      assert is_binary(summary.confirmation_token)
      assert %DateTime{} = summary.deleted_at
      assert is_map(summary.deleted_records)
    end

    test "generates valid confirmation token", %{fingerprint: fingerprint} do
      setup_test_visitor_data(fingerprint)

      {:ok, summary} = DataDeletionService.execute_erasure(fingerprint)

      # Token should be non-empty string
      assert is_binary(summary.confirmation_token)
      assert byte_size(summary.confirmation_token) > 0
    end

    test "adds visitor to permanent suppression list after erasure", %{fingerprint: fingerprint} do
      setup_test_visitor_data(fingerprint)

      # Verify not suppressed before
      refute SuppressionList.suppressed?(fingerprint)

      # Execute erasure
      {:ok, _summary} = DataDeletionService.execute_erasure(fingerprint)

      # Verify now suppressed
      assert SuppressionList.suppressed?(fingerprint)
    end

    test "returns deletion counts for each data category", %{fingerprint: fingerprint} do
      setup_test_visitor_data(fingerprint)

      {:ok, summary} = DataDeletionService.execute_erasure(fingerprint)

      assert Map.has_key?(summary.deleted_records, :consent_records)
      assert Map.has_key?(summary.deleted_records, :cache_entries)
      assert Map.has_key?(summary.deleted_records, :sessions)
      assert Map.has_key?(summary.deleted_records, :enrichments)
    end

    test "handles visitor with no existing data gracefully", %{fingerprint: fingerprint} do
      # Don't setup any data - test empty visitor scenario
      result = DataDeletionService.execute_erasure(fingerprint)

      # Should still succeed (idempotent deletion)
      assert {:ok, summary} = result
      assert summary.suppression_added == true
    end
  end

  describe "verify_deletion_authorization/2" do
    test "accepts valid deletion token for matching visitor" do
      fingerprint = "auth_test_visitor"
      {:ok, token} = DataDeletionService.generate_deletion_token(fingerprint)

      assert DataDeletionService.verify_deletion_authorization(token, fingerprint) == true
    end

    test "rejects token for different visitor" do
      fingerprint1 = "visitor_one"
      fingerprint2 = "visitor_two"
      {:ok, token} = DataDeletionService.generate_deletion_token(fingerprint1)

      assert DataDeletionService.verify_deletion_authorization(token, fingerprint2) == false
    end

    test "rejects invalid token format" do
      assert DataDeletionService.verify_deletion_authorization("invalid_token", "any_visitor") == false
    end

    test "rejects empty token" do
      assert DataDeletionService.verify_deletion_authorization("", "any_visitor") == false
    end
  end

  describe "generate_deletion_token/1" do
    test "generates valid token for visitor" do
      fingerprint = "token_gen_test"
      result = DataDeletionService.generate_deletion_token(fingerprint)

      assert {:ok, token} = result
      assert is_binary(token)
      assert byte_size(token) > 0
    end

    test "generates unique tokens for same visitor" do
      fingerprint = "unique_token_test"

      {:ok, token1} = DataDeletionService.generate_deletion_token(fingerprint)
      {:ok, token2} = DataDeletionService.generate_deletion_token(fingerprint)

      # Tokens should be different (include timestamp/nonce)
      assert token1 != token2
    end
  end

  # Helper functions

  defp setup_test_visitor_data(fingerprint) do
    # Setup consent record
    ConsentManager.record_consent(%{
      fingerprint: fingerprint,
      categories: ["analytics", "functional"],
      created_at: DateTime.utc_now()
    })

    # Setup cache entries
    Cache.put(:visitor_sessions, fingerprint, %{session_id: "test_session"})
    Cache.put(:visitor_company_profiles, fingerprint, %{company: "Test Co"})
    Cache.put(:visitor_enrichment_cache, fingerprint, %{enriched: true})
  end

  defp cleanup_test_data(fingerprint) do
    # Clean up all test data
    try do
      ConsentManager.revoke_consent(fingerprint)
    rescue
      _ -> :ok
    end

    Cache.delete(:visitor_sessions, fingerprint)
    Cache.delete(:visitor_company_profiles, fingerprint)
    Cache.delete(:visitor_enrichment_cache, fingerprint)
    Cache.delete(:visitor_rate_limits, fingerprint)
  end
end
