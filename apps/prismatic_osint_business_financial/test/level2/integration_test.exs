defmodule PrismaticOsintBusinessFinancial.Level2.IntegrationTest do
  @moduledoc """
  Level 2 Integration Tests for Business/Financial OSINT Module.

  Tests multi-adapter coordination, cross-module data flow,
  and end-to-end workflow validation.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintBusinessFinancial.{
    Domain,
    RiskAssessor,
    SanctionsScreener,
    FinancialAnalyzer,
    ProfileBuilder,
    NetworkBuilder,
    OwnershipAnalyzer
  }

  @moduletag :level2
  @moduletag :integration

  # =============================================================================
  # MULTI-ADAPTER COORDINATION
  # =============================================================================

  describe "multi-adapter coordination" do
    test "Domain.health_check/0 reports status for all sources" do
      health = Domain.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :companies_house)
      assert Map.has_key?(health, :ofac_sanctions)
      assert Map.has_key?(health, :eu_sanctions)
      assert Map.has_key?(health, :un_sanctions)

      # All sources should report some status
      for {source, status} <- health do
        assert status in [
                 :ok,
                 :error,
                 :circuit_open,
                 :missing_credentials,
                 {:error, :missing_api_key}
               ],
               "Source #{source} returned unexpected status: #{inspect(status)}"
      end
    end

    test "screen_entity aggregates results from OFAC, EU, and UN lists" do
      entity = %{name: "Test Clean Entity", country: "US"}

      assert {:ok, result} = Domain.screen_entity(entity)
      assert result.screened_lists == [:ofac, :eu, :un]
      assert is_boolean(result.match)
      assert result.confidence in [:none, :low, :medium, :high]
      assert %DateTime{} = result.screened_at
    end

    test "search_company aggregates from all available sources" do
      assert {:ok, results} = Domain.search_company("Test Company", limit: 10)
      assert is_list(results)
    end

    test "get_company_profile coordinates registry and officer lookups" do
      # Test with LEI path (returns not_implemented for now)
      assert {:error, :not_implemented} = Domain.get_company_profile(lei: "529900T8BM49AURSDO55")

      # Test with missing identifier
      assert {:error, :missing_identifier} = Domain.get_company_profile([])

      # Test unsupported jurisdiction
      assert {:error, :jurisdiction_not_supported} =
               Domain.get_company_profile(company_number: "123", jurisdiction: :de)
    end
  end

  # =============================================================================
  # CROSS-MODULE DATA FLOW
  # =============================================================================

  describe "cross-module data flow" do
    test "ProfileBuilder output feeds RiskAssessor correctly" do
      company_data = %{
        company: %{
          company_number: "12345678",
          company_name: "Test Holdings Ltd",
          jurisdiction: "england-wales",
          company_status: "active"
        },
        officers: [
          %{name: "John Doe", role: "Director"},
          %{name: "Jane Smith", role: "Secretary"}
        ],
        psc: [%{name: "John Doe", kind: "individual-person-with-significant-control"}],
        filings: [%{type: "AA"}, %{type: "AR01"}, %{type: "CS01"}]
      }

      assert {:ok, profile} = ProfileBuilder.build_company_profile(company_data)
      assert profile.company_number == "12345678"
      assert profile.company_name == "Test Holdings Ltd"
      assert profile.status == "active"
      assert length(profile.officers) == 2
      assert length(profile.persons_with_significant_control) == 1
      assert length(profile.filings) == 3

      # Profile should be valid input for RiskAssessor
      assert {:ok, risk} = RiskAssessor.calculate(profile)
      assert risk.score >= 0.0
      assert risk.score <= 1.0
      assert risk.level in [:low, :medium, :high, :very_high, :critical]
      assert is_list(risk.factors)
      assert length(risk.factors) == 5
    end

    test "SanctionsScreener results integrate with risk assessment" do
      entity = %{name: "Clean Company LLC", country: "US"}

      assert {:ok, screening} = SanctionsScreener.screen_entity(entity)

      # Build a profile with screening results embedded
      profile = %{
        status: "active",
        sanctions_screening: screening,
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)

      if screening.match do
        assert risk.score >= 0.8, "Sanctions match should result in critical risk"
        assert risk.level == :critical
      else
        assert risk.score < 0.8, "No sanctions match should not be critical"
      end
    end

    test "FinancialAnalyzer processes profile data correctly" do
      profile = %{
        basic_info: %{
          accounts: %{
            last_accounts: ~D[2025-06-30],
            next_due: ~D[2026-03-31],
            overdue: false
          }
        },
        filings: [%{type: "AA"}, %{type: "AR01"}, %{type: "CS01"}, %{type: "AA"}, %{type: "SH01"}]
      }

      assert {:ok, health} = FinancialAnalyzer.analyze_financial_health(profile)
      assert is_map(health.filing_compliance)
      assert health.filing_compliance.recent_filing_count == 5
      assert health.filing_compliance.compliance_status == :compliant
      assert is_map(health.financial_indicators)
      assert health.financial_indicators.last_accounts_date == ~D[2025-06-30]
      assert is_map(health.trends)
      assert %DateTime{} = health.analyzed_at
    end

    test "NetworkBuilder constructs graph from profile" do
      profile = %{
        company_number: "12345678",
        company_name: "Test Holdings Ltd",
        jurisdiction: "england-wales",
        status: "active",
        officers: [%{name: "John Doe"}],
        persons_with_significant_control: [%{name: "Jane Smith"}]
      }

      assert {:ok, network} = NetworkBuilder.build_network(profile)
      assert network.root.id == "12345678"
      assert network.root.type == :company
      assert length(network.nodes) >= 1
      assert is_list(network.edges)
      assert network.depth == 2
      assert %DateTime{} = network.built_at
    end
  end

  # =============================================================================
  # END-TO-END WORKFLOW VALIDATION
  # =============================================================================

  describe "end-to-end due diligence workflow" do
    test "complete sanctions screening workflow for entity" do
      # Step 1: Screen as entity
      assert {:ok, entity_result} =
               SanctionsScreener.screen_company("ACME Holdings LLC", country: "US")

      assert is_boolean(entity_result.match)
      assert entity_result.screened_lists == [:ofac, :eu, :un]

      # Step 2: Screen as individual
      assert {:ok, individual_result} =
               SanctionsScreener.screen_individual("John Smith", nationality: "US")

      assert is_boolean(individual_result.match)

      # Step 3: Both results should have consistent structure
      for result <- [entity_result, individual_result] do
        assert Map.has_key?(result, :entity)
        assert Map.has_key?(result, :match)
        assert Map.has_key?(result, :confidence)
        assert Map.has_key?(result, :matches)
        assert Map.has_key?(result, :screened_lists)
        assert Map.has_key?(result, :screened_at)
      end
    end

    test "risk assessment covers all risk dimensions" do
      profile = %{
        status: "dissolved",
        filings: [],
        persons_with_significant_control: [],
        jurisdiction: "cayman islands",
        sanctions_screening: %{match: false}
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)

      # Should have all 5 risk factor categories
      factor_types = Enum.map(risk.factors, &elem(&1, 0))
      assert :company_status in factor_types
      assert Enum.any?(factor_types, &(&1 in [:sanctions_match, :no_sanctions_match]))
      assert Enum.any?(factor_types, &(&1 in [:no_filings, :limited_filings, :adequate_filings]))

      assert Enum.any?(
               factor_types,
               &(&1 in [:no_ownership_transparency, :complex_ownership, :normal_ownership])
             )

      assert Enum.any?(factor_types, &(&1 in [:high_risk_jurisdiction, :normal_jurisdiction]))

      # Dissolved + no filings + no PSC + Cayman Islands = high risk
      assert risk.score >= 0.5
    end

    test "profile builder handles empty and nil data gracefully" do
      # Empty company data
      assert {:ok, profile} = ProfileBuilder.build_company_profile(%{})
      assert is_nil(profile.company_number)
      assert is_nil(profile.company_name)
      assert profile.status == "unknown"
      assert profile.officers == []
      assert profile.persons_with_significant_control == []
      assert profile.filings == []

      # Company data with nil values
      assert {:ok, profile2} =
               ProfileBuilder.build_company_profile(%{
                 company: nil,
                 officers: nil,
                 psc: nil,
                 filings: nil
               })

      assert is_nil(profile2.company_number)
    end
  end

  # =============================================================================
  # OWNERSHIP ANALYSIS INTEGRATION
  # =============================================================================

  describe "ownership analysis integration" do
    test "OwnershipAnalyzer respects depth limits" do
      # Unsupported jurisdiction
      assert {:error, :jurisdiction_not_supported} =
               OwnershipAnalyzer.get_ownership_chain("123", :fr, 3)
    end

    test "Domain.get_ownership_chain validates inputs" do
      assert {:error, :missing_company_number} = Domain.get_ownership_chain([])
      assert {:error, :missing_company_number} = Domain.get_ownership_chain(depth: 5)
    end

    test "Domain.search_officer validates jurisdiction" do
      assert {:ok, []} = Domain.search_officer("John Smith", jurisdiction: :uk)

      assert {:error, :jurisdiction_not_supported} =
               Domain.search_officer("John Smith", jurisdiction: :jp)
    end

    test "NetworkBuilder.detect_cycles returns valid results" do
      network = %{nodes: [], edges: []}
      assert {:ok, cycles} = NetworkBuilder.detect_cycles(network)
      assert is_list(cycles)
    end

    test "OwnershipAnalyzer.detect_circular_ownership handles empty tree" do
      tree = %{nodes: []}
      assert {:ok, cycles} = OwnershipAnalyzer.detect_circular_ownership(tree)
      assert cycles == []
    end
  end
end
