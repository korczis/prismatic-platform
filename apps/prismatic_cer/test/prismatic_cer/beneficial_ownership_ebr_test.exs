defmodule PrismaticCer.BeneficialOwnershipEBRTest do
  @moduledoc """
  Test suite for European Business Register (EBR) integration in BeneficialOwnership module.

  Tests cross-border ownership verification for Czech companies with foreign ownership structures.
  """

  use ExUnit.Case, async: true

  alias PrismaticCer.BeneficialOwnership
  alias PrismaticCer.Cache
  alias PrismaticOsintSources.Adapters.EU.EBR

  import ExUnit.CaptureLog
  import Mox

  setup :verify_on_exit!

  setup do
    # Clear cache before each test
    Cache.clear(:cer_ownership)
    :ok
  end

  describe "cross-border ownership verification" do
    test "successfully queries EBR for Czech company with German parent" do
      ico = "12345678"

      # Mock EBR response with German parent company
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Czech Subsidiary s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "German Holdings GmbH",
              type: :company,
              country: "DE",
              ownership_percentage: 100.0,
              voting_rights: 100.0,
              ownership_type: :direct,
              via_company: nil
            }
          ],
          share_capital: %{
            amount: Decimal.new("200000"),
            currency: "CZK",
            paid_up: Decimal.new("200000")
          },
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      # Test with EBR source only
      {:ok, result} = BeneficialOwnership.verify(ico, sources: [:ebr], cache: false)

      assert result.verified == true
      assert :ebr in result.verification_sources
      assert length(result.beneficial_owners) == 1

      owner = List.first(result.beneficial_owners)
      assert owner.name == "German Holdings GmbH"
      assert owner.country == "DE"
      assert owner.ownership_percentage == 100.0
      assert owner.ownership_type == :direct
      assert owner.source == :ebr
      assert owner.verified == true
    end

    test "handles multi-tier ownership structure (CZ -> DE -> NL)" do
      ico = "23456789"

      # Mock EBR response with multi-tier structure
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Czech Operations s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "German Intermediate Holdings GmbH",
              type: :company,
              country: "DE",
              ownership_percentage: 100.0,
              ownership_type: :direct,
              via_company: nil
            },
            %{
              name: "Netherlands Ultimate Parent B.V.",
              type: :company,
              country: "NL",
              ownership_percentage: 100.0,
              ownership_type: :indirect,
              via_company: "German Intermediate Holdings GmbH"
            }
          ],
          share_capital: %{
            amount: Decimal.new("500000"),
            currency: "CZK"
          },
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico, sources: [:ebr], cache: false)

      assert result.verified == true
      assert length(result.beneficial_owners) == 2

      # Check direct owner (German company)
      direct_owner = Enum.find(result.beneficial_owners, & &1.ownership_type == :direct)
      assert direct_owner.name == "German Intermediate Holdings GmbH"
      assert direct_owner.country == "DE"

      # Check indirect owner (Netherlands company)
      indirect_owner = Enum.find(result.beneficial_owners, & &1.ownership_type == :indirect)
      assert indirect_owner.name == "Netherlands Ultimate Parent B.V."
      assert indirect_owner.country == "NL"
      assert indirect_owner.via_company == "German Intermediate Holdings GmbH"
    end

    test "merges EBR data with Czech sources for comprehensive view" do
      ico = "34567890"

      # Mock Czech sources
      expect(JusticeMock, :get_ownership_structure, fn ^ico ->
        {:ok, [
          %{
            name: "Jan Novák",
            share: 25.0,
            role: "jednatel",
            address: "Praha 1"
          }
        ]}
      end)

      # Mock EBR with foreign owner
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Mixed Ownership s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "Austrian Investor AG",
              type: :company,
              country: "AT",
              ownership_percentage: 75.0,
              ownership_type: :direct
            }
          ],
          share_capital: %{
            amount: Decimal.new("1000000"),
            currency: "CZK"
          },
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      # Mock ARES (no ownership data, just statutory)
      expect(AresMock, :get_by_ico, fn ^ico ->
        {:ok, %{
          ico: ico,
          name: "Mixed Ownership s.r.o.",
          statutory_body: [
            %{name: "Jan Novák", function: "jednatel", since: "2020-01-01"}
          ]
        }}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:justice, :ebr, :ares],
        cache: false
      )

      assert result.verified == true
      assert :justice in result.verification_sources
      assert :ebr in result.verification_sources
      assert :ares in result.verification_sources

      # Should have both Czech and foreign owners
      assert length(result.beneficial_owners) >= 2

      # Check for foreign owner
      foreign_owner = Enum.find(result.beneficial_owners, & &1.country == "AT")
      assert foreign_owner
      assert foreign_owner.name == "Austrian Investor AG"
      assert foreign_owner.ownership_percentage == 75.0

      # Check for Czech owner
      czech_owner = Enum.find(result.beneficial_owners, & String.contains?(&1.name, "Novák"))
      assert czech_owner
      assert czech_owner.ownership_percentage == 25.0
    end

    test "handles EBR timeout gracefully" do
      ico = "45678901"

      # Mock EBR timeout
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        Process.sleep(11_000)  # Exceed default timeout
        {:error, :timeout}
      end)

      # Mock other sources working
      expect(JusticeMock, :get_ownership_structure, fn ^ico ->
        {:ok, [
          %{name: "Czech Owner", share: 100.0, role: "jednatel"}
        ]}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:justice, :ebr],
        timeout: 1_000,  # Short timeout for test
        cache: false
      )

      # Should still get results from Justice
      assert result.verified == true
      assert :justice in result.verification_sources
      assert :ebr not in result.verification_sources

      # Check metadata shows EBR failed
      assert result.metadata.source_results.ebr == :error
    end

    test "prioritizes EBR data for cross-border ownership details" do
      ico = "56789012"

      # Both sources have same owner but different details
      expect(JusticeMock, :get_ownership_structure, fn ^ico ->
        {:ok, [
          %{
            name: "FOREIGN HOLDINGS LIMITED",
            share: 100.0,
            role: "společník"
          }
        ]}
      end)

      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Czech Sub s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "Foreign Holdings Limited",
              type: :company,
              country: "GB",
              ownership_percentage: 100.0,
              ownership_type: :direct,
              via_company: nil
            }
          ],
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:justice, :ebr],
        cache: false
      )

      assert length(result.beneficial_owners) == 1

      owner = List.first(result.beneficial_owners)
      # EBR provides country information that Justice doesn't have
      assert owner.country == "GB"
      assert owner.ownership_percentage == 100.0
      assert :justice in owner.sources
      assert :ebr in owner.sources
    end

    test "caches EBR results with appropriate TTL" do
      ico = "67890123"

      # First call - should hit EBR
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Cached Company s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "Swiss Parent AG",
              type: :company,
              country: "CH",
              ownership_percentage: 100.0,
              ownership_type: :direct
            }
          ],
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      {:ok, result1} = BeneficialOwnership.verify(ico, sources: [:ebr])

      # Second call - should use cache (no mock expectation)
      {:ok, result2} = BeneficialOwnership.verify(ico, sources: [:ebr])

      # Results should be identical
      assert result1.beneficial_owners == result2.beneficial_owners
      assert result1.verification_sources == result2.verification_sources
    end

    test "detects complex ownership with investment funds" do
      ico = "78901234"

      # Mock EBR with investment fund structure
      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{
          company_id: ico,
          company_name: "Fund-owned Czech Company s.r.o.",
          country: "CZ",
          owners: [
            %{
              name: "Luxembourg Investment Fund SCA",
              type: :company,
              country: "LU",
              ownership_percentage: 60.0,
              ownership_type: :direct,
              via_company: nil
            },
            %{
              name: "German Co-Investor GmbH",
              type: :company,
              country: "DE",
              ownership_percentage: 40.0,
              ownership_type: :direct,
              via_company: nil
            }
          ],
          share_capital: %{
            amount: Decimal.new("5000000"),
            currency: "EUR"
          },
          last_updated: DateTime.utc_now(),
          source: "European Business Register"
        }}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico, sources: [:ebr], cache: false)

      assert result.verified == true
      assert length(result.beneficial_owners) == 2

      # Check fund ownership
      fund_owner = Enum.find(result.beneficial_owners, & String.contains?(&1.name, "Luxembourg"))
      assert fund_owner
      assert fund_owner.country == "LU"
      assert fund_owner.ownership_percentage == 60.0

      # Check co-investor
      coinvestor = Enum.find(result.beneficial_owners, & String.contains?(&1.name, "German"))
      assert coinvestor
      assert coinvestor.country == "DE"
      assert coinvestor.ownership_percentage == 40.0

      # Check EUR share capital handling
      assert result.share_capital
    end
  end

  describe "error handling" do
    test "handles EBR API unavailable" do
      ico = "89012345"

      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:error, :api_unavailable}
      end)

      expect(JusticeMock, :get_ownership_structure, fn ^ico ->
        {:ok, [
          %{name: "Local Owner", share: 100.0}
        ]}
      end)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:ebr, :justice],
        cache: false
      )

      # Should fall back to Justice data
      assert result.verified == true
      assert :justice in result.verification_sources
      assert :ebr not in result.verification_sources
      assert result.metadata.source_results.ebr == :error
    end

    test "handles rate limiting from EBR" do
      ico = "90123456"

      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:error, :rate_limited}
      end)

      log = capture_log(fn ->
        {:ok, _result} = BeneficialOwnership.verify(ico,
          sources: [:ebr],
          cache: false
        )
      end)

      assert log =~ "EBR query failed"
      assert log =~ "rate_limited"
    end

    test "handles malformed EBR response" do
      ico = "01234567"

      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        {:ok, %{invalid: "structure"}}  # Missing expected fields
      end)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:ebr],
        cache: false
      )

      # Should handle gracefully
      assert result.beneficial_owners == [] or Enum.empty?(result.beneficial_owners)
    end
  end

  describe "performance" do
    test "parallel execution with EBR doesn't exceed timeout" do
      ico = "11223344"

      # All sources with delays
      expect(JusticeMock, :get_ownership_structure, fn ^ico ->
        Process.sleep(500)
        {:ok, [%{name: "Owner 1", share: 50.0}]}
      end)

      expect(EBRMock, :get_ownership_structure, fn ^ico, "CZ", _opts ->
        Process.sleep(500)
        {:ok, %{
          company_id: ico,
          owners: [%{name: "Owner 2", country: "DE", ownership_percentage: 50.0}],
          source: "EBR"
        }}
      end)

      expect(AresMock, :get_by_ico, fn ^ico ->
        Process.sleep(500)
        {:ok, %{ico: ico, name: "Company", statutory_body: []}}
      end)

      # Should complete within timeout despite individual delays
      start_time = System.monotonic_time(:millisecond)

      {:ok, result} = BeneficialOwnership.verify(ico,
        sources: [:justice, :ebr, :ares],
        timeout: 5_000,
        cache: false
      )

      duration = System.monotonic_time(:millisecond) - start_time

      # Parallel execution means total time < sum of individual delays
      assert duration < 1500  # Should be around 500ms, not 1500ms
      assert result.verified == true
      assert length(result.verification_sources) >= 2
    end
  end
end
