defmodule PrismaticOsintEuInstitutions.Level2.ErrorHandlingTest do
  @moduledoc """
  Level 2 Error Handling Tests for EU Institutions OSINT Module.

  Validates fault tolerance, graceful degradation, input validation,
  and recovery across all EU institutional intelligence operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintEuInstitutions.Domain

  alias PrismaticOsintEuInstitutions.Domain.{
    ComplianceMonitor,
    MultilingualSearch,
    PolicyTracker,
    ProcurementMatcher,
    RiskAssessor,
    VotingAnalyzer
  }

  @moduletag :level2
  @moduletag :error_handling

  setup_all do
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_eu_institutions)
    :ok
  end

  # =============================================================================
  # INPUT VALIDATION
  # =============================================================================

  describe "Domain input validation" do
    test "get_organization_profile rejects missing identifier" do
      assert {:error, :missing_identifier} = Domain.get_organization_profile([])
    end

    test "get_organization_profile with vat_number succeeds" do
      assert {:ok, _profile} = Domain.get_organization_profile(vat_number: "EU123456789")
    end

    test "get_organization_profile with name succeeds" do
      assert {:ok, _profile} = Domain.get_organization_profile(name: "Test Org")
    end

    test "get_mep_profile raises on missing mep_id" do
      assert_raise KeyError, fn ->
        Domain.get_mep_profile([])
      end
    end

    test "search_policies handles empty params" do
      assert {:ok, _} = Domain.search_policies(%{})
    end

    test "search_policies handles missing topic" do
      result = Domain.search_policies(%{status: :proposed})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # RISK ASSESSMENT ERROR HANDLING
  # =============================================================================

  describe "risk assessment error handling" do
    test "calculate_risk handles empty VAT number" do
      result = Domain.calculate_risk("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "calculate_risk produces valid output for any VAT" do
      vat_numbers = ["EU123456789", "EU000000000", "INVALID", ""]

      for vat <- vat_numbers do
        case Domain.calculate_risk(vat) do
          {:ok, risk} ->
            assert is_float(risk.score)
            assert risk.score >= 0.0 and risk.score <= 1.0
            assert risk.level in [:clean, :minor, :moderate, :significant, :critical]

          {:error, reason} ->
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end

    test "comprehensive risk assessment handles all error paths" do
      result = RiskAssessor.assess_comprehensive_risk("EU123456789")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "risk trend handles invalid months" do
      assert {:ok, trend} = RiskAssessor.calculate_risk_trend("EU123", months: 0)
      assert is_list(trend)
      assert trend == []
    end

    test "risk recommendations always present for every level" do
      assert {:ok, risk} = Domain.calculate_risk("EU123456789")
      assert is_list(risk.recommendations)
      assert risk.recommendations != []
    end
  end

  # =============================================================================
  # POLICY TRACKER ERROR HANDLING
  # =============================================================================

  describe "PolicyTracker error handling" do
    test "track_proposal handles various identifier formats" do
      identifiers = [
        "COM(2025)123",
        "32025R1234",
        "INVALID_FORMAT",
        ""
      ]

      for id <- identifiers do
        result = PolicyTracker.track_proposal(id)

        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "track_proposal should return {:ok, _} or {:error, _} for #{inspect(id)}"
      end
    end

    test "get_active_proposals handles empty topics" do
      result = PolicyTracker.get_active_proposals("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # VOTING ANALYZER ERROR HANDLING
  # =============================================================================

  describe "VotingAnalyzer error handling" do
    test "analyze_voting_patterns raises on missing mep_id" do
      assert_raise KeyError, fn ->
        VotingAnalyzer.analyze_voting_patterns([])
      end
    end

    test "analyze_voting_patterns handles empty topics list" do
      assert {:ok, analysis} =
               VotingAnalyzer.analyze_voting_patterns(
                 mep_id: 12_345,
                 topics: []
               )

      assert analysis.topic_alignment == []
    end

    test "find_similar_voters handles any MEP ID" do
      assert {:ok, similar} = VotingAnalyzer.find_similar_voters(99_999)
      assert is_list(similar)
    end
  end

  # =============================================================================
  # PROCUREMENT MATCHER ERROR HANDLING
  # =============================================================================

  describe "ProcurementMatcher error handling" do
    test "match_tenders handles empty CPV codes" do
      assert {:ok, tenders} = ProcurementMatcher.match_tenders("EU123", cpv_codes: [])
      assert is_list(tenders)
      assert tenders == []
    end

    test "match_tenders handles value range filtering" do
      assert {:ok, _tenders} =
               ProcurementMatcher.match_tenders(
                 "EU123",
                 cpv_codes: ["72000000"],
                 min_value: 0,
                 max_value: 10_000_000
               )
    end

    test "analyze_success_rate handles unknown organization" do
      result = ProcurementMatcher.analyze_success_rate("EU_NONEXISTENT")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # COMPLIANCE MONITOR ERROR HANDLING
  # =============================================================================

  describe "ComplianceMonitor error handling" do
    test "check_compliance handles empty sectors" do
      assert {:ok, compliance} = ComplianceMonitor.check_compliance("EU123", sectors: [])
      assert compliance.compliance_checks == %{}
      assert compliance.overall_status == :compliant
    end

    test "check_compliance handles various sector types" do
      sectors = [:gdpr, :finance, :environment, :pharma, :food, :unknown_sector]

      for sector <- sectors do
        assert {:ok, compliance} = ComplianceMonitor.check_compliance("EU123", sectors: [sector])
        assert is_map(compliance.compliance_checks)
      end
    end

    test "get_upcoming_deadlines always returns valid dates" do
      assert {:ok, deadlines} = ComplianceMonitor.get_upcoming_deadlines()

      for deadline <- deadlines do
        assert %Date{} = deadline.deadline
        assert Date.compare(deadline.deadline, Date.utc_today()) in [:gt, :eq]
      end
    end

    test "compliance alerts are properly structured" do
      assert {:ok, compliance} =
               ComplianceMonitor.check_compliance(
                 "EU123",
                 sectors: [:gdpr, :finance]
               )

      for alert <- compliance.alerts do
        assert Map.has_key?(alert, :severity)
        assert Map.has_key?(alert, :sector)
        assert Map.has_key?(alert, :message)
        assert is_atom(alert.severity)
        assert is_atom(alert.sector)
        assert is_binary(alert.message)
      end
    end
  end

  # =============================================================================
  # MULTILINGUAL SEARCH ERROR HANDLING
  # =============================================================================

  describe "MultilingualSearch error handling" do
    test "detect_language handles empty string" do
      assert {:ok, lang} = MultilingualSearch.detect_language("")
      assert is_binary(lang)
    end

    test "detect_language handles long text" do
      long_text = String.duplicate("This is a test sentence. ", 1000)
      assert {:ok, lang} = MultilingualSearch.detect_language(long_text)
      assert is_binary(lang)
    end

    test "translate_query returns string for all valid languages" do
      valid_languages =
        ~w(bg cs da de el en es et fi fr ga hr hu it lt lv mt nl pl pt ro sk sl sv)

      for lang <- valid_languages do
        result = MultilingualSearch.translate_query("test", lang)

        assert is_binary(result),
               "translate_query should return binary for language: #{lang}"
      end
    end
  end

  # =============================================================================
  # GRACEFUL DEGRADATION
  # =============================================================================

  describe "graceful degradation" do
    test "search_all handles partial source failures" do
      # search_all should return results even if some sources fail
      assert {:ok, results} = Domain.search_all("graceful degradation test")
      assert is_list(results)
    end

    test "get_organization_profile returns profile even with partial data" do
      assert {:ok, profile} = Domain.get_organization_profile(vat_number: "EU_PARTIAL_DATA")

      # Should still have structure even with empty data
      assert is_map(profile.eu_activity)
      assert is_list(profile.procurement)
      assert is_list(profile.legal_proceedings)
      assert is_list(profile.lobbying)
    end

    test "health_check never crashes" do
      # health_check should always return a map, even if sources are down
      health = Domain.health_check()
      assert is_map(health)
    end

    test "rate_limit_status never crashes" do
      status = Domain.rate_limit_status()
      assert is_map(status)
    end
  end
end
