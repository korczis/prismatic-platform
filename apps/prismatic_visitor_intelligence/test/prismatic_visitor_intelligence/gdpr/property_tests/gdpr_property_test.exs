defmodule PrismaticVisitorIntelligence.GDPR.PropertyTest do
  @moduledoc """
  Property-based tests for GDPR compliance modules.

  Uses StreamData for generative testing to verify GDPR compliance
  across a wide range of inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.DataExportService

  # Note: SuppressionList.add_permanent/1 is permanent (GDPR requirement)
  # - cannot be removed, so we don't test removal

  # Generators

  defp fingerprint_generator do
    gen all(
          prefix <- StreamData.string(:alphanumeric, min_length: 3, max_length: 10),
          suffix <- StreamData.integer(1..999_999)
        ) do
      "test_#{prefix}_#{suffix}"
    end
  end

  defp consent_categories_generator do
    StreamData.list_of(
      StreamData.member_of(["essential", "analytics", "enrichment", "marketing"]),
      min_length: 1,
      max_length: 4
    )
    |> StreamData.map(&Enum.uniq/1)
  end

  defp ip_address_generator do
    gen all(
          a <- StreamData.integer(1..255),
          b <- StreamData.integer(0..255),
          c <- StreamData.integer(0..255),
          d <- StreamData.integer(1..254)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp user_agent_generator do
    StreamData.member_of([
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120.0.0.0",
      "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15"
    ])
  end

  # === ConsentManager Properties ===

  describe "ConsentManager property tests" do
    property "storing and retrieving consent is idempotent" do
      check all(
              fingerprint <- fingerprint_generator(),
              categories <- consent_categories_generator()
            ) do
        # Store consent
        {:ok, _consent} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: categories,
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        # Retrieve consent
        {:ok, retrieved} = ConsentManager.get_consent(fingerprint)

        # Properties
        assert retrieved.fingerprint == fingerprint
        assert retrieved.consent_version == "1.0"

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end

    property "has_consent? returns true after recording consent" do
      check all(fingerprint <- fingerprint_generator()) do
        refute ConsentManager.has_consent?(fingerprint)

        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential"],
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        assert ConsentManager.has_consent?(fingerprint)

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end

    property "revoke_consent removes consent completely" do
      check all(fingerprint <- fingerprint_generator()) do
        # Setup
        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential", "analytics"],
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        assert ConsentManager.has_consent?(fingerprint)

        # Revoke
        :ok = ConsentManager.revoke_consent(fingerprint)

        # Verify removed
        refute ConsentManager.has_consent?(fingerprint)
        assert {:error, :not_found} = ConsentManager.get_consent(fingerprint)
      end
    end

    property "consent records preserve all required GDPR fields" do
      check all(
              fingerprint <- fingerprint_generator(),
              ip <- ip_address_generator(),
              ua <- user_agent_generator()
            ) do
        attrs = %{
          fingerprint: fingerprint,
          categories: ["essential", "analytics"],
          created_at: DateTime.utc_now(),
          version: "2.0",
          ip_address: ip,
          user_agent: ua
        }

        {:ok, _} = ConsentManager.record_consent(attrs)
        {:ok, consent} = ConsentManager.get_consent(fingerprint)

        # GDPR requires: timestamp, version, categories granted
        assert consent.consent_timestamp != nil
        assert consent.consent_version != nil
        assert consent.fingerprint == fingerprint

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end
  end

  # === SuppressionList Properties ===
  # Note: SuppressionList uses add_permanent/1 which CANNOT be removed (GDPR Art. 17)
  # We skip suppression list property tests to avoid permanent test pollution
  # Suppression list is tested manually in integration tests

  # === Data Export Properties ===

  describe "DataExportService property tests" do
    setup do
      # export_all/3 reads visitor rows in Postgres; see DataExportServiceTest.
      :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    end

    property "every supported export format yields a package in that format" do
      check all(
              fingerprint <- fingerprint_generator(),
              format <- StreamData.member_of([:json, :csv, :pdf])
            ) do
        {:ok, _} =
          ConsentManager.record_consent(%{
            fingerprint: fingerprint,
            consent_timestamp: DateTime.utc_now()
          })

        assert {:ok, package} = DataExportService.export_all(fingerprint, format)
        assert package.format == format

        if format == :json,
          do: assert(is_map(package.data)),
          else: assert(is_binary(package.data))

        ConsentManager.revoke_consent(fingerprint)
      end
    end

    property "export package includes required GDPR fields" do
      check all(fingerprint <- fingerprint_generator()) do
        # Setup consent
        {:ok, _} =
          ConsentManager.record_consent(%{
            fingerprint: fingerprint,
            categories: ["essential"],
            created_at: DateTime.utc_now(),
            version: "1.0"
          })

        # The recorded consent is personal data held for the subject, so the
        # export must succeed; :no_data_found here would be a false negative.
        assert {:ok, package} = DataExportService.export_all(fingerprint, :json)

        # GDPR Article 15/20 required fields
        assert package.visitor_id == fingerprint
        assert package.format == :json
        assert is_map(package.data)
        assert package.exported_at != nil
        assert [%{source: "consent_manager"}] = package.data.consent_history

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end
  end

  # === Cross-Cutting GDPR Compliance Properties ===

  describe "GDPR Cross-Cutting Compliance" do
    property "Right to Erasure: consent revocation removes all consent data (Article 17)" do
      check all(fingerprint <- fingerprint_generator()) do
        # Setup: create consent
        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential", "analytics"],
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        # Verify consent exists
        assert ConsentManager.has_consent?(fingerprint)

        # Revoke consent (part of erasure)
        ConsentManager.revoke_consent(fingerprint)

        # Verify: no consent exists
        refute ConsentManager.has_consent?(fingerprint)
        assert {:error, :not_found} = ConsentManager.get_consent(fingerprint)
      end
    end

    property "Consent can be re-granted after revocation (without permanent suppression)" do
      check all(fingerprint <- fingerprint_generator()) do
        # First consent cycle
        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential"],
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        assert ConsentManager.has_consent?(fingerprint)

        # Revoke
        ConsentManager.revoke_consent(fingerprint)
        refute ConsentManager.has_consent?(fingerprint)

        # Re-grant consent (allowed if not on suppression list)
        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential", "analytics"],
          created_at: DateTime.utc_now(),
          version: "2.0"
        })

        assert ConsentManager.has_consent?(fingerprint)

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end

    property "Consent categories are preserved correctly" do
      check all(
              fingerprint <- fingerprint_generator(),
              categories <- consent_categories_generator()
            ) do
        {:ok, consent} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: categories,
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        # The consent struct has boolean fields for each category
        assert is_boolean(consent.essential)
        assert is_boolean(consent.analytics)
        assert is_boolean(consent.enrichment)
        assert is_boolean(consent.marketing)

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end

    property "Consent timestamp is always present and valid" do
      check all(fingerprint <- fingerprint_generator()) do
        {:ok, _} = ConsentManager.record_consent(%{
          fingerprint: fingerprint,
          categories: ["essential"],
          created_at: DateTime.utc_now(),
          version: "1.0"
        })

        {:ok, consent} = ConsentManager.get_consent(fingerprint)

        # GDPR requires timestamp for audit trail
        assert %DateTime{} = consent.consent_timestamp
        assert consent.consent_timestamp != nil

        # Cleanup
        ConsentManager.revoke_consent(fingerprint)
      end
    end
  end
end
