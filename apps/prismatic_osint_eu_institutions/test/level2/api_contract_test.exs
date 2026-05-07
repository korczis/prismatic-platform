defmodule PrismaticOsintEuInstitutions.Level2.ApiContractTest do
  @moduledoc """
  Level 2 API Contract Tests for EU Institutions OSINT Module.

  Validates interface compliance, return type correctness,
  and structural invariants across all public APIs.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintEuInstitutions, as: EUOSINT
  alias PrismaticOsintEuInstitutions.Domain

  alias PrismaticOsintEuInstitutions.Domain.{
    RiskAssessor,
    PolicyTracker,
    VotingAnalyzer,
    ProcurementMatcher,
    ComplianceMonitor,
    MultilingualSearch
  }

  @moduletag :level2
  @moduletag :api_contract

  setup_all do
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_eu_institutions)
    :ok
  end

  # =============================================================================
  # DOMAIN PUBLIC API CONTRACT
  # =============================================================================

  describe "Domain.get_organization_profile contract" do
    test "returns organization_profile type on success" do
      assert {:ok, profile} = Domain.get_organization_profile(vat_number: "EU123456789")

      # Type: organization_profile
      assert is_binary(profile.vat_number) or is_nil(profile.vat_number)
      assert is_binary(profile.name) or is_nil(profile.name)
      assert is_map(profile.eu_activity)
      assert is_nil(profile.risk_assessment) or is_map(profile.risk_assessment)
      assert is_list(profile.policy_involvement)
      assert is_list(profile.procurement)
      assert is_list(profile.legal_proceedings)
      assert is_list(profile.lobbying)
      assert %DateTime{} = profile.last_updated
    end

    test "returns {:error, term()} on failure" do
      result = Domain.get_organization_profile([])
      assert match?({:error, atom} when is_atom(atom), result)
    end
  end

  describe "Domain.calculate_risk contract" do
    test "returns risk_assessment type on success" do
      assert {:ok, risk} = Domain.calculate_risk("EU123456789")

      # Type: risk_assessment
      assert is_float(risk.score)
      assert risk.score >= 0.0 and risk.score <= 1.0
      assert risk.level in [:clean, :minor, :moderate, :significant, :critical]
      assert is_list(risk.factors)
      assert is_list(risk.recommendations)

      # Factors structure
      for factor <- risk.factors do
        assert is_map(factor)
        assert Map.has_key?(factor, :type)
        assert Map.has_key?(factor, :weight)
        assert is_atom(factor.type)
        assert is_float(factor.weight) or is_integer(factor.weight)
      end

      # Recommendations are strings
      for rec <- risk.recommendations do
        assert is_binary(rec)
      end
    end
  end

  describe "Domain.search_policies contract" do
    test "returns list of policy results" do
      assert {:ok, proposals} = Domain.search_policies(%{topic: "test"})
      assert is_list(proposals)
    end
  end

  describe "Domain.get_mep_profile contract" do
    test "returns MEP profile with voting record" do
      assert {:ok, mep} = Domain.get_mep_profile(mep_id: 12_345)

      assert Map.has_key?(mep, :mep_id)
      assert Map.has_key?(mep, :name)
      assert Map.has_key?(mep, :voting_record)
      assert is_binary(mep.name)
      assert is_list(mep.voting_record)
    end
  end

  describe "Domain.get_procurement_activity contract" do
    test "returns list of procurement records" do
      assert {:ok, contracts} = Domain.get_procurement_activity("EU123456789", years: 5)
      assert is_list(contracts)
    end
  end

  describe "Domain.health_check contract" do
    test "returns map with source statuses" do
      health = Domain.health_check()

      assert is_map(health)

      for {source, status} <- health do
        assert is_atom(source)

        assert status in [:ok, {:error, term}] or match?({:error, _}, status),
               "Unexpected status for #{source}: #{inspect(status)}"
      end
    end
  end

  describe "Domain.rate_limit_status contract" do
    test "returns map with rate limit info per source" do
      status = Domain.rate_limit_status()

      assert is_map(status)
      assert map_size(status) > 0
    end
  end

  # =============================================================================
  # RISK ASSESSOR CONTRACT
  # =============================================================================

  describe "RiskAssessor.assess_comprehensive_risk contract" do
    test "returns enhanced risk assessment" do
      assert {:ok, risk} = RiskAssessor.assess_comprehensive_risk("EU123456789")

      assert is_float(risk.score)
      assert risk.score >= 0.0 and risk.score <= 1.0
      assert risk.level in [:clean, :minor, :moderate, :significant, :critical]
      assert is_list(risk.factors)
      assert is_list(risk.recommendations)
      assert is_float(risk.confidence)
      assert risk.confidence >= 0.0 and risk.confidence <= 1.0
      assert %DateTime{} = risk.last_updated
    end
  end

  describe "RiskAssessor.calculate_risk_trend contract" do
    test "returns list of monthly risk data points" do
      assert {:ok, trend} = RiskAssessor.calculate_risk_trend("EU123456789", months: 6)

      assert is_list(trend)
      assert length(trend) == 6

      for data_point <- trend do
        assert Map.has_key?(data_point, :month)
        assert Map.has_key?(data_point, :risk_score)
        assert Map.has_key?(data_point, :major_events)
        assert %Date{} = data_point.month
        assert is_float(data_point.risk_score)
        assert is_list(data_point.major_events)
      end
    end
  end

  # =============================================================================
  # POLICY TRACKER CONTRACT
  # =============================================================================

  describe "PolicyTracker contract" do
    test "track_proposal returns timeline structure" do
      assert {:ok, result} = PolicyTracker.track_proposal("COM(2025)123")

      assert Map.has_key?(result, :identifier)
      assert Map.has_key?(result, :current_stage)
      assert Map.has_key?(result, :timeline)
      assert Map.has_key?(result, :next_steps)
      assert Map.has_key?(result, :estimated_adoption)

      assert is_binary(result.identifier)
      assert is_atom(result.current_stage)
      assert is_list(result.timeline)
      assert is_list(result.next_steps)

      for step <- result.timeline do
        assert Map.has_key?(step, :stage)
        assert Map.has_key?(step, :actor)
      end
    end
  end

  # =============================================================================
  # VOTING ANALYZER CONTRACT
  # =============================================================================

  describe "VotingAnalyzer contract" do
    test "analyze_voting_patterns returns complete analysis" do
      assert {:ok, analysis} = VotingAnalyzer.analyze_voting_patterns(mep_id: 12_345)

      # Required numeric fields
      assert is_integer(analysis.total_votes)
      assert is_integer(analysis.for_votes)
      assert is_integer(analysis.against_votes)
      assert is_integer(analysis.abstentions)
      assert is_float(analysis.consistency_score)
      assert is_list(analysis.topic_alignment)

      # Consistency score is bounded
      assert analysis.consistency_score >= 0.0 and analysis.consistency_score <= 1.0

      # Vote counts are non-negative
      assert analysis.total_votes >= 0
      assert analysis.for_votes >= 0
      assert analysis.against_votes >= 0
      assert analysis.abstentions >= 0
    end
  end

  # =============================================================================
  # PROCUREMENT MATCHER CONTRACT
  # =============================================================================

  describe "ProcurementMatcher contract" do
    test "match_tenders returns scored list" do
      assert {:ok, tenders} =
               ProcurementMatcher.match_tenders(
                 "EU123",
                 cpv_codes: ["72000000"]
               )

      assert is_list(tenders)
    end

    test "analyze_success_rate returns statistics" do
      assert {:ok, stats} = ProcurementMatcher.analyze_success_rate("EU123")

      assert Map.has_key?(stats, :total_contracts)
      assert Map.has_key?(stats, :total_value)
      assert Map.has_key?(stats, :average_value)
      assert Map.has_key?(stats, :success_rate)
      assert Map.has_key?(stats, :top_cpv_codes)

      assert is_integer(stats.total_contracts)
      assert is_number(stats.total_value)
      assert is_number(stats.average_value)
      assert is_float(stats.success_rate)
      assert is_list(stats.top_cpv_codes)
    end
  end

  # =============================================================================
  # COMPLIANCE MONITOR CONTRACT
  # =============================================================================

  describe "ComplianceMonitor contract" do
    test "check_compliance returns compliance report" do
      assert {:ok, compliance} =
               ComplianceMonitor.check_compliance(
                 "EU123",
                 sectors: [:gdpr]
               )

      assert Map.has_key?(compliance, :vat_number)
      assert Map.has_key?(compliance, :compliance_checks)
      assert Map.has_key?(compliance, :overall_status)
      assert Map.has_key?(compliance, :alerts)

      assert is_binary(compliance.vat_number)
      assert is_map(compliance.compliance_checks)
      assert compliance.overall_status in [:compliant, :non_compliant]
      assert is_list(compliance.alerts)
    end

    test "get_upcoming_deadlines returns deadline entries" do
      assert {:ok, deadlines} = ComplianceMonitor.get_upcoming_deadlines()

      assert is_list(deadlines)

      for deadline <- deadlines do
        assert Map.has_key?(deadline, :regulation)
        assert Map.has_key?(deadline, :deadline)
        assert Map.has_key?(deadline, :sector)
        assert is_binary(deadline.regulation)
        assert %Date{} = deadline.deadline
        assert is_atom(deadline.sector)
      end
    end
  end

  # =============================================================================
  # MULTILINGUAL SEARCH CONTRACT
  # =============================================================================

  describe "MultilingualSearch contract" do
    test "detect_language returns {:ok, language_code}" do
      assert {:ok, lang} = MultilingualSearch.detect_language("Hello world")
      assert is_binary(lang)
      assert String.length(lang) == 2
    end

    test "translate_query returns translated string" do
      result = MultilingualSearch.translate_query("test", "en")
      assert is_binary(result)
    end
  end

  # =============================================================================
  # FACADE DELEGATION CONTRACT
  # =============================================================================

  describe "EUOSINT facade contract" do
    test "all facade functions are available" do
      # Verify function exports
      assert function_exported?(EUOSINT, :get_organization_profile, 1)
      assert function_exported?(EUOSINT, :search_all, 1)
      assert function_exported?(EUOSINT, :search_all, 2)
      assert function_exported?(EUOSINT, :search_policies, 1)
      assert function_exported?(EUOSINT, :get_mep_profile, 1)
      assert function_exported?(EUOSINT, :calculate_risk, 1)
      assert function_exported?(EUOSINT, :get_procurement_activity, 1)
      assert function_exported?(EUOSINT, :get_procurement_activity, 2)
      assert function_exported?(EUOSINT, :health_check, 0)
      assert function_exported?(EUOSINT, :rate_limit_status, 0)
      assert function_exported?(EUOSINT, :track_proposal, 1)
      assert function_exported?(EUOSINT, :analyze_voting_patterns, 1)
      assert function_exported?(EUOSINT, :match_tenders, 1)
      assert function_exported?(EUOSINT, :match_tenders, 2)
      assert function_exported?(EUOSINT, :check_compliance, 1)
      assert function_exported?(EUOSINT, :check_compliance, 2)
      assert function_exported?(EUOSINT, :assess_comprehensive_risk, 1)
    end
  end
end
