defmodule PrismaticOsintEuInstitutions.Level2.IntegrationTest do
  @moduledoc """
  Level 2 Integration Tests for EU Institutions OSINT Module.

  Tests multi-adapter coordination across 13 EU institutional sources,
  cross-module data flow, and end-to-end workflow validation.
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
  @moduletag :integration

  setup_all do
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_eu_institutions)
    :ok
  end

  # =============================================================================
  # MULTI-SOURCE COORDINATION
  # =============================================================================

  describe "multi-source coordination" do
    test "health_check reports status for all 13 EU sources" do
      health = Domain.health_check()

      assert is_map(health)

      expected_sources = [
        :european_commission,
        :eur_lex,
        :eu_parliament,
        :ted_procurement,
        :eurostat,
        :ecj,
        :court_of_auditors,
        :eu_ombudsman,
        :edps,
        :transparency_register,
        :eu_agencies,
        :ecb,
        :eeas
      ]

      for source <- expected_sources do
        assert Map.has_key?(health, source),
               "Health check missing source: #{source}"
      end
    end

    test "rate_limit_status covers all sources" do
      status = Domain.rate_limit_status()

      assert is_map(status)

      assert map_size(status) == 13,
             "Expected 13 rate limit entries, got #{map_size(status)}"
    end

    test "search_all queries multiple sources concurrently" do
      assert {:ok, results} = Domain.search_all("test query", language: "en")
      assert is_list(results)
    end

    test "get_organization_profile aggregates from multiple sources" do
      assert {:ok, profile} = Domain.get_organization_profile(vat_number: "EU123456789")

      assert profile.vat_number == "EU123456789"
      assert is_map(profile.eu_activity)
      assert Map.has_key?(profile.eu_activity, :procurement)
      assert Map.has_key?(profile.eu_activity, :lobbying)
      assert Map.has_key?(profile.eu_activity, :legal_proceedings)
      assert Map.has_key?(profile.eu_activity, :audit_findings)
      assert %DateTime{} = profile.last_updated
    end

    test "get_organization_profile by name uses search_all" do
      assert {:ok, profile} = Domain.get_organization_profile(name: "European Organization")

      assert profile.name == "European Organization"
      assert is_nil(profile.vat_number)
      assert is_map(profile.eu_activity)
    end
  end

  # =============================================================================
  # CROSS-MODULE DATA FLOW
  # =============================================================================

  describe "cross-module data flow" do
    test "risk assessment uses multiple institutional sources" do
      assert {:ok, risk} = Domain.calculate_risk("EU123456789")

      # Risk should aggregate from ECJ, Court of Auditors, EDPS
      assert is_float(risk.score)
      assert risk.score >= 0.0 and risk.score <= 1.0
      assert risk.level in [:clean, :minor, :moderate, :significant, :critical]
      assert is_list(risk.factors)
      assert is_list(risk.recommendations)
    end

    test "comprehensive risk assessment includes procurement and lobbying" do
      assert {:ok, risk} = RiskAssessor.assess_comprehensive_risk("EU123456789")

      assert is_float(risk.score)
      assert risk.level in [:clean, :minor, :moderate, :significant, :critical]
      assert is_list(risk.factors)
      assert is_list(risk.recommendations)
      assert is_float(risk.confidence)
      assert %DateTime{} = risk.last_updated
    end

    test "policy search combines Commission and EUR-Lex results" do
      assert {:ok, proposals} =
               Domain.search_policies(%{
                 topic: "artificial intelligence",
                 language: "en"
               })

      assert is_list(proposals)
    end

    test "MEP profile combines basic data with voting record" do
      assert {:ok, mep} = Domain.get_mep_profile(mep_id: 12_345)

      assert is_map(mep)
      assert mep.mep_id == "12345"
      assert is_binary(mep.name)
      assert Map.has_key?(mep, :voting_record)
    end
  end

  # =============================================================================
  # DOMAIN LAYER MODULE INTEGRATION
  # =============================================================================

  describe "PolicyTracker integration" do
    test "track_proposal returns complete timeline" do
      assert {:ok, timeline} = PolicyTracker.track_proposal("COM(2025)123")

      assert timeline.identifier == "COM(2025)123"
      assert is_list(timeline.timeline)
      assert is_list(timeline.next_steps)

      for step <- timeline.timeline do
        assert Map.has_key?(step, :stage)
        assert Map.has_key?(step, :actor)
      end
    end

    test "get_active_proposals returns list" do
      assert {:ok, proposals} = PolicyTracker.get_active_proposals("digital policy")
      assert is_list(proposals)
    end
  end

  describe "VotingAnalyzer integration" do
    test "analyze_voting_patterns returns complete analysis" do
      assert {:ok, analysis} = VotingAnalyzer.analyze_voting_patterns(mep_id: 12_345)

      assert is_integer(analysis.total_votes)
      assert is_integer(analysis.for_votes)
      assert is_integer(analysis.against_votes)
      assert is_integer(analysis.abstentions)
      assert is_list(analysis.topic_alignment)
      assert is_float(analysis.consistency_score)

      # Vote counts should be non-negative
      assert analysis.total_votes >= 0
      assert analysis.for_votes >= 0
      assert analysis.against_votes >= 0
      assert analysis.abstentions >= 0
    end

    test "analyze_voting_patterns with topic filter" do
      assert {:ok, analysis} =
               VotingAnalyzer.analyze_voting_patterns(
                 mep_id: 12_345,
                 topics: ["environment", "digital policy"]
               )

      assert length(analysis.topic_alignment) == 2

      for alignment <- analysis.topic_alignment do
        assert Map.has_key?(alignment, :topic)
        assert Map.has_key?(alignment, :votes)
        assert Map.has_key?(alignment, :alignment)
      end
    end

    test "find_similar_voters returns list" do
      assert {:ok, similar} = VotingAnalyzer.find_similar_voters(12_345)
      assert is_list(similar)
    end
  end

  describe "ProcurementMatcher integration" do
    test "match_tenders with CPV codes" do
      assert {:ok, tenders} =
               ProcurementMatcher.match_tenders(
                 "EU123456789",
                 cpv_codes: ["72000000", "48000000"]
               )

      assert is_list(tenders)
    end

    test "analyze_success_rate returns procurement statistics" do
      assert {:ok, stats} = ProcurementMatcher.analyze_success_rate("EU123456789")

      assert is_integer(stats.total_contracts)
      assert is_number(stats.total_value)
      assert is_number(stats.average_value)
      assert is_float(stats.success_rate)
      assert is_list(stats.top_cpv_codes)
    end
  end

  describe "ComplianceMonitor integration" do
    test "check_compliance returns sector-specific results" do
      assert {:ok, compliance} =
               ComplianceMonitor.check_compliance(
                 "EU123456789",
                 sectors: [:gdpr, :finance, :environment]
               )

      assert compliance.vat_number == "EU123456789"
      assert is_map(compliance.compliance_checks)
      assert compliance.overall_status in [:compliant, :non_compliant]
      assert is_list(compliance.alerts)
    end

    test "get_upcoming_deadlines returns sorted deadlines" do
      assert {:ok, deadlines} = ComplianceMonitor.get_upcoming_deadlines(sectors: [:gdpr])

      assert is_list(deadlines)

      for deadline <- deadlines do
        assert Map.has_key?(deadline, :regulation)
        assert Map.has_key?(deadline, :deadline)
        assert Map.has_key?(deadline, :sector)
        assert %Date{} = deadline.deadline
      end
    end
  end

  describe "MultilingualSearch integration" do
    test "detect_language returns language code" do
      assert {:ok, lang} = MultilingualSearch.detect_language("This is English text")
      assert is_binary(lang)
    end

    test "translate_query handles all 24 EU languages" do
      eu_languages = ~w(bg cs da de el en es et fi fr ga hr hu it lt lv mt nl pl pt ro sk sl sv)

      for lang <- eu_languages do
        result = MultilingualSearch.translate_query("test query", lang)
        assert is_binary(result), "translate_query should return binary for #{lang}"
      end
    end
  end

  # =============================================================================
  # END-TO-END WORKFLOWS
  # =============================================================================

  describe "end-to-end organization investigation workflow" do
    test "complete due diligence flow" do
      vat = "EU123456789"

      # Step 1: Get organization profile
      assert {:ok, profile} = Domain.get_organization_profile(vat_number: vat)
      assert profile.vat_number == vat

      # Step 2: Calculate risk
      assert {:ok, risk} = Domain.calculate_risk(vat)
      assert is_float(risk.score)

      # Step 3: Check compliance
      assert {:ok, compliance} = ComplianceMonitor.check_compliance(vat, sectors: [:gdpr])
      assert is_map(compliance.compliance_checks)

      # Step 4: Get procurement activity
      assert {:ok, contracts} = Domain.get_procurement_activity(vat, years: 5)
      assert is_list(contracts)

      # Step 5: Comprehensive risk assessment
      assert {:ok, comprehensive} = RiskAssessor.assess_comprehensive_risk(vat)
      assert is_float(comprehensive.score)
    end

    test "policy tracking workflow" do
      # Step 1: Search for policies
      assert {:ok, proposals} = Domain.search_policies(%{topic: "AI regulation"})
      assert is_list(proposals)

      # Step 2: Track a specific proposal
      assert {:ok, timeline} = PolicyTracker.track_proposal("COM(2025)123")
      assert is_list(timeline.timeline)

      # Step 3: Analyze related voting
      assert {:ok, analysis} =
               VotingAnalyzer.analyze_voting_patterns(
                 mep_id: 12_345,
                 topics: ["AI regulation"]
               )

      assert is_float(analysis.consistency_score)
    end
  end

  # =============================================================================
  # FACADE DELEGATION VERIFICATION
  # =============================================================================

  describe "facade delegation" do
    test "EUOSINT delegates correctly to Domain" do
      # Profile
      {:ok, p1} = EUOSINT.get_organization_profile(vat_number: "EU111")
      {:ok, p2} = Domain.get_organization_profile(vat_number: "EU111")
      assert p1.vat_number == p2.vat_number

      # Health
      h1 = EUOSINT.health_check()
      h2 = Domain.health_check()
      assert Map.keys(h1) == Map.keys(h2)
    end
  end
end
