defmodule PrismaticOsintEuInstitutionsTest do
  use ExUnit.Case
  doctest PrismaticOsintEuInstitutions

  alias PrismaticOsintEuInstitutions, as: EUOSINT

  setup_all do
    # Ensure application is started
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_eu_institutions)
    :ok
  end

  describe "organization intelligence" do
    test "get_organization_profile/1 with VAT number" do
      {:ok, profile} = EUOSINT.get_organization_profile(vat_number: "EU123456789")

      assert profile.vat_number == "EU123456789"
      assert is_map(profile.eu_activity)
      assert DateTime.diff(DateTime.utc_now(), profile.last_updated, :second) < 10
    end

    test "get_organization_profile/1 with name" do
      {:ok, profile} = EUOSINT.get_organization_profile(name: "Test Organization")

      assert profile.name == "Test Organization"
      assert is_map(profile.eu_activity)
    end

    test "calculate_risk/1 returns risk assessment" do
      {:ok, risk} = EUOSINT.calculate_risk("EU123456789")

      assert is_float(risk.score)
      assert risk.score >= 0.0 and risk.score <= 1.0
      assert risk.level in [:clean, :minor, :moderate, :significant, :critical]
      assert is_list(risk.factors)
      assert is_list(risk.recommendations)
    end
  end

  describe "policy intelligence" do
    test "search_policies/1 returns policy proposals" do
      {:ok, proposals} = EUOSINT.search_policies(%{topic: "artificial intelligence"})

      assert is_list(proposals)
    end

    test "get_mep_profile/1 returns MEP details" do
      {:ok, mep} = EUOSINT.get_mep_profile(mep_id: 12_345)

      assert mep.mep_id == "12345"
      assert is_binary(mep.name)
    end

    test "track_proposal/1 returns policy timeline" do
      {:ok, timeline} = EUOSINT.track_proposal("COM(2025)123")

      assert is_binary(timeline.identifier)
      assert is_list(timeline.timeline)
    end
  end

  describe "procurement intelligence" do
    test "get_procurement_activity/2 returns contracts" do
      {:ok, contracts} = EUOSINT.get_procurement_activity("EU123456789", years: 5)

      assert is_list(contracts)
    end

    test "match_tenders/2 returns relevant opportunities" do
      {:ok, tenders} = EUOSINT.match_tenders("EU123456789", cpv_codes: ["72000000"])

      assert is_list(tenders)
    end
  end

  describe "search and health" do
    test "search_all/2 queries multiple sources" do
      {:ok, results} = EUOSINT.search_all("test query")

      assert is_list(results)
    end

    test "health_check/0 returns status for all sources" do
      health = EUOSINT.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :european_commission)
      assert Map.has_key?(health, :eur_lex)
    end

    test "rate_limit_status/0 returns limits for all sources" do
      status = EUOSINT.rate_limit_status()

      assert is_map(status)
      assert map_size(status) > 0
    end
  end

  describe "domain layer functions" do
    test "analyze_voting_patterns/1 analyzes MEP votes" do
      {:ok, analysis} = EUOSINT.analyze_voting_patterns(mep_id: 12_345)

      assert is_integer(analysis.total_votes)
      assert is_float(analysis.consistency_score)
    end

    test "check_compliance/2 returns compliance status" do
      {:ok, compliance} = EUOSINT.check_compliance("EU123456789", sectors: [:gdpr])

      assert is_binary(compliance.vat_number)
      assert is_map(compliance.compliance_checks)
    end

    test "assess_comprehensive_risk/1 provides detailed assessment" do
      {:ok, risk} = EUOSINT.assess_comprehensive_risk("EU123456789")

      assert is_float(risk.score)
      assert is_atom(risk.level)
      assert is_list(risk.recommendations)
    end
  end
end
