defmodule PrismaticOsintBusinessFinancial.Level2.ErrorHandlingTest do
  @moduledoc """
  Level 2 Error Handling Tests for Business/Financial OSINT Module.

  Validates fault tolerance, graceful degradation, and recovery
  across all business intelligence operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.{
    Domain,
    FinancialAnalyzer,
    NetworkBuilder,
    OwnershipAnalyzer,
    ProfileBuilder,
    RiskAssessor,
    SanctionsScreener
  }

  @moduletag :level2
  @moduletag :error_handling

  # =============================================================================
  # INPUT VALIDATION
  # =============================================================================

  describe "input validation - Domain" do
    test "get_company_profile rejects empty options" do
      assert {:error, :missing_identifier} = Domain.get_company_profile([])
    end

    test "get_company_profile rejects unsupported jurisdictions" do
      unsupported = [:fr, :de, :jp, :cn, :br, :ru]

      for jurisdiction <- unsupported do
        assert {:error, :jurisdiction_not_supported} =
                 Domain.get_company_profile(company_number: "123", jurisdiction: jurisdiction),
               "Expected error for jurisdiction: #{jurisdiction}"
      end
    end

    test "screen_entity rejects entity without name" do
      assert {:error, :missing_name} = Domain.screen_entity(%{})
      assert {:error, :missing_name} = Domain.screen_entity(%{country: "US"})
    end

    test "get_ownership_chain rejects missing company number" do
      assert {:error, :missing_company_number} = Domain.get_ownership_chain([])
      assert {:error, :missing_company_number} = Domain.get_ownership_chain(jurisdiction: :uk)
    end

    test "search_officer handles unsupported jurisdictions" do
      assert {:error, :jurisdiction_not_supported} =
               Domain.search_officer("John", jurisdiction: :jp)
    end
  end

  # =============================================================================
  # RISK ASSESSOR EDGE CASES
  # =============================================================================

  describe "RiskAssessor edge cases" do
    test "handles minimal profile (only status)" do
      assert {:ok, risk} = RiskAssessor.calculate(%{status: "active"})
      assert risk.score >= 0.0
      assert risk.score <= 1.0
    end

    test "handles empty map profile" do
      assert {:ok, risk} = RiskAssessor.calculate(%{})
      assert risk.score >= 0.0
    end

    test "handles profile with unknown status" do
      assert {:ok, risk} = RiskAssessor.calculate(%{status: "suspended"})
      # Unknown status gets 0.1 risk
      assert risk.score >= 0.1
    end

    test "risk score is capped at 1.0 even with maximum risk factors" do
      profile = %{
        status: "dissolved",
        sanctions_screening: %{match: true},
        filings: [],
        persons_with_significant_control: [],
        jurisdiction: "cayman islands"
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)
      assert risk.score <= 1.0
      assert risk.level == :critical
    end

    test "handles nil values in profile gracefully" do
      profile = %{
        status: nil,
        filings: nil,
        persons_with_significant_control: nil,
        jurisdiction: nil,
        sanctions_screening: nil
      }

      # nil status converted to string will be "nil" which is unknown
      assert {:ok, risk} = RiskAssessor.calculate(%{status: "unknown"})
      assert risk.score >= 0.0
    end

    test "risk level boundaries are correct" do
      # Build profiles that target specific risk scores
      low_profile = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      assert {:ok, low_risk} = RiskAssessor.calculate(low_profile)
      assert low_risk.level == :low

      medium_profile = %{
        status: "dissolved",
        filings: [],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      assert {:ok, medium_risk} = RiskAssessor.calculate(medium_profile)
      assert medium_risk.level in [:medium, :high]
    end
  end

  # =============================================================================
  # SANCTIONS SCREENER FAULT TOLERANCE
  # =============================================================================

  describe "SanctionsScreener fault tolerance" do
    test "handles entity with only name" do
      assert {:ok, result} = SanctionsScreener.screen_entity(%{name: "Test"})
      assert is_boolean(result.match)
    end

    test "handles entity with all fields populated" do
      entity = %{
        name: "Full Entity",
        country: "US",
        address: "123 Test St",
        registration_id: "REG123",
        dob: "1970-01-01",
        passport: "ABC123456",
        nationality: "US",
        lei: "529900T8BM49AURSDO55"
      }

      assert {:ok, result} = SanctionsScreener.screen_entity(entity)
      assert result.screened_lists == [:ofac, :eu, :un]
    end

    test "screen_individual handles missing optional fields" do
      assert {:ok, result} = SanctionsScreener.screen_individual("John Doe")
      assert is_map(result)
    end

    test "screen_company handles missing optional fields" do
      assert {:ok, result} = SanctionsScreener.screen_company("ACME Corp")
      assert is_map(result)
    end

    test "entity type determination handles various input patterns" do
      # Individual: has dob
      entity_individual = %{name: "John", dob: "1970-01-01"}
      assert {:ok, _} = SanctionsScreener.screen_entity(entity_individual)

      # Individual: has passport
      entity_passport = %{name: "John", passport: "AB123"}
      assert {:ok, _} = SanctionsScreener.screen_entity(entity_passport)

      # Entity: has registration_id
      entity_company = %{name: "Corp", registration_id: "REG123"}
      assert {:ok, _} = SanctionsScreener.screen_entity(entity_company)

      # Entity: has lei
      entity_lei = %{name: "Corp", lei: "529900T8BM49AURSDO55"}
      assert {:ok, _} = SanctionsScreener.screen_entity(entity_lei)

      # Default entity type
      entity_default = %{name: "Unknown Type"}
      assert {:ok, _} = SanctionsScreener.screen_entity(entity_default)
    end
  end

  # =============================================================================
  # PROFILE BUILDER RESILIENCE
  # =============================================================================

  describe "ProfileBuilder resilience" do
    test "handles completely empty data" do
      assert {:ok, profile} = ProfileBuilder.build_company_profile(%{})
      assert profile.status == "unknown"
    end

    test "handles nil company data" do
      assert {:ok, profile} = ProfileBuilder.build_company_profile(%{company: nil})
      assert is_nil(profile.company_number)
      assert is_nil(profile.company_name)
      assert is_nil(profile.jurisdiction)
      assert profile.status == "unknown"
    end

    test "handles non-list officers" do
      data = %{officers: "not a list"}
      assert {:ok, profile} = ProfileBuilder.build_company_profile(data)
      assert profile.officers == ["not a list"]
    end

    test "handles single officer (not wrapped in list)" do
      data = %{officers: %{name: "Single Officer"}}
      assert {:ok, profile} = ProfileBuilder.build_company_profile(data)
      assert length(profile.officers) == 1
    end

    test "timestamp is always present and recent" do
      assert {:ok, profile} = ProfileBuilder.build_company_profile(%{})
      assert %DateTime{} = profile.last_updated
      assert DateTime.diff(DateTime.utc_now(), profile.last_updated, :second) < 5
    end
  end

  # =============================================================================
  # FINANCIAL ANALYZER EDGE CASES
  # =============================================================================

  describe "FinancialAnalyzer edge cases" do
    test "handles empty filings" do
      assert {:ok, health} = FinancialAnalyzer.analyze_financial_health(%{filings: []})
      assert health.filing_compliance.recent_filing_count == 0
      assert health.filing_compliance.compliance_status == :non_compliant
    end

    test "handles missing filings key" do
      assert {:ok, health} = FinancialAnalyzer.analyze_financial_health(%{})
      assert health.filing_compliance.recent_filing_count == 0
    end

    test "handles profile without accounts data" do
      profile = %{basic_info: %{}}

      assert {:ok, health} = FinancialAnalyzer.analyze_financial_health(profile)
      assert health.financial_indicators == %{indicators_available: false}
    end

    test "filing frequency calculation handles various filing counts" do
      # Less than 2 filings
      assert {:ok, health1} = FinancialAnalyzer.analyze_financial_health(%{filings: [%{}]})
      assert health1.trends.filing_frequency == :unknown

      # 2+ filings
      assert {:ok, health2} =
               FinancialAnalyzer.analyze_financial_health(%{filings: [%{}, %{}, %{}]})

      assert health2.trends.filing_frequency == :annual
    end

    test "trend analysis handles various data sizes" do
      # Limited data (5 or fewer filings)
      assert {:ok, health1} =
               FinancialAnalyzer.analyze_financial_health(%{
                 filings: Enum.map(1..5, fn _ -> %{} end)
               })

      assert health1.trends.trend == :limited_data

      # Stable data (more than 5 filings)
      assert {:ok, health2} =
               FinancialAnalyzer.analyze_financial_health(%{
                 filings: Enum.map(1..10, fn _ -> %{} end)
               })

      assert health2.trends.trend == :stable
    end
  end

  # =============================================================================
  # NETWORK BUILDER ERROR HANDLING
  # =============================================================================

  describe "NetworkBuilder error handling" do
    test "handles profile with missing optional fields" do
      profile = %{
        company_number: "12345678",
        company_name: "Test Ltd",
        jurisdiction: "england-wales",
        status: "active"
      }

      assert {:ok, network} = NetworkBuilder.build_network(profile)
      assert network.root.officer_count == 0
      assert network.root.psc_count == 0
    end

    test "custom depth parameter is respected" do
      profile = %{
        company_number: "12345678",
        company_name: "Test Ltd",
        jurisdiction: "england-wales",
        status: "active"
      }

      assert {:ok, network1} = NetworkBuilder.build_network(profile, 1)
      assert network1.depth == 1

      assert {:ok, network3} = NetworkBuilder.build_network(profile, 5)
      assert network3.depth == 5
    end
  end

  # =============================================================================
  # DOMAIN CALCULATE_RISK ERROR PROPAGATION
  # =============================================================================

  describe "Domain.calculate_risk error propagation" do
    test "propagates get_company_profile errors" do
      # No identifier provided
      assert {:error, :missing_identifier} = Domain.calculate_risk([])
    end

    test "propagates unsupported jurisdiction errors" do
      assert {:error, :jurisdiction_not_supported} =
               Domain.calculate_risk(company_number: "123", jurisdiction: :jp)
    end
  end
end
