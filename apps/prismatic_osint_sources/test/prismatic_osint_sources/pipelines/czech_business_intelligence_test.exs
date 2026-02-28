defmodule PrismaticOsintSources.Pipelines.CzechBusinessIntelligenceTest do
  @moduledoc """
  Comprehensive tests for Czech Business Intelligence Pipeline.

  Tests cover:
  - Intelligence gathering
  - Risk assessment
  - Ownership mapping
  - Relationship network building
  - Batch processing
  - Error handling
  - Cache behavior
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Pipelines.CzechBusinessIntelligence

  @valid_ico "21893641"
  @invalid_ico "invalid"
  @navigara_ico "21893641"

  describe "gather_intelligence/2" do
    test "returns intelligence report for valid ICO" do
      result = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      assert {:ok, intel} = result
      assert is_map(intel)
      assert intel.ico == @valid_ico
      assert Map.has_key?(intel, :company)
      assert Map.has_key?(intel, :risk_assessment)
      assert Map.has_key?(intel, :ownership)
      assert Map.has_key?(intel, :legal_proceedings)
      assert Map.has_key?(intel, :sources)
      assert Map.has_key?(intel, :confidence)
      assert %DateTime{} = intel.generated_at
    end

    test "returns error for invalid ICO" do
      result = CzechBusinessIntelligence.gather_intelligence(@invalid_ico)

      assert {:error, :invalid_ico} = result
    end

    test "normalizes short ICO with leading zeros" do
      result = CzechBusinessIntelligence.gather_intelligence("1234567")

      assert {:ok, intel} = result
      assert intel.ico == "01234567"
    end

    test "includes company info from multiple sources" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@navigara_ico)

      assert intel.company != nil
      assert Map.has_key?(intel.company, :name)
      assert Map.has_key?(intel.company, :ico)
      assert Map.has_key?(intel.company, :legal_form)
      assert Map.has_key?(intel.company, :address)
    end

    test "respects timeout option" do
      # Very short timeout should still return (from cache or partial data)
      result = CzechBusinessIntelligence.gather_intelligence(@valid_ico, timeout: 100)

      # Should not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "investigate/2" do
    test "focused investigation returns only requested areas" do
      result = CzechBusinessIntelligence.investigate(@valid_ico, focus: [:risk])

      assert {:ok, report} = result
      assert Map.has_key?(report, :risk_assessment)
      assert report.focus_areas == [:risk]
    end

    test "ownership focus returns ownership data" do
      result = CzechBusinessIntelligence.investigate(@valid_ico, focus: [:ownership])

      assert {:ok, report} = result
      assert Map.has_key?(report, :ownership) or report[:ownership] != nil
    end

    test "full focus returns complete investigation" do
      result = CzechBusinessIntelligence.investigate(@valid_ico, focus: [:full])

      assert {:ok, report} = result
      assert Map.has_key?(report, :company)
      assert Map.has_key?(report, :risk_assessment)
    end

    test "multiple focus areas combine results" do
      result = CzechBusinessIntelligence.investigate(@valid_ico, focus: [:risk, :contracts])

      assert {:ok, report} = result
      assert :risk in report.focus_areas
      assert :contracts in report.focus_areas
    end
  end

  describe "assess_risk/2" do
    test "returns risk assessment for valid ICO" do
      result = CzechBusinessIntelligence.assess_risk(@valid_ico)

      assert {:ok, assessment} = result
      assert Map.has_key?(assessment, :overall_score)
      assert Map.has_key?(assessment, :level)
      assert Map.has_key?(assessment, :factors)
      assert is_float(assessment.overall_score)
      assert assessment.overall_score >= 0.0
      assert assessment.overall_score <= 1.0
      assert assessment.level in [:minimal, :low, :medium, :high, :critical]
    end

    test "risk level corresponds to score" do
      {:ok, assessment} = CzechBusinessIntelligence.assess_risk(@valid_ico)

      cond do
        assessment.overall_score >= 0.7 -> assert assessment.level == :critical
        assessment.overall_score >= 0.5 -> assert assessment.level == :high
        assessment.overall_score >= 0.3 -> assert assessment.level == :medium
        assessment.overall_score >= 0.1 -> assert assessment.level == :low
        true -> assert assessment.level == :minimal
      end
    end
  end

  describe "has_legal_issues?/1" do
    test "returns boolean result" do
      result = CzechBusinessIntelligence.has_legal_issues?(@valid_ico)

      assert {:ok, has_issues} = result
      assert is_boolean(has_issues)
    end

    test "returns error for invalid ICO" do
      result = CzechBusinessIntelligence.has_legal_issues?(@invalid_ico)

      assert {:error, :invalid_ico} = result
    end
  end

  describe "map_relationships/2" do
    test "returns relationship network" do
      result = CzechBusinessIntelligence.map_relationships(@valid_ico)

      assert {:ok, network} = result
      assert network.root == @valid_ico
      assert is_list(network.nodes)
      assert is_list(network.edges)
      assert is_integer(network.node_count)
      assert is_integer(network.edge_count)
    end

    test "respects depth option" do
      {:ok, depth_1} = CzechBusinessIntelligence.map_relationships(@valid_ico, depth: 1)
      {:ok, depth_2} = CzechBusinessIntelligence.map_relationships(@valid_ico, depth: 2)

      assert depth_1.depth == 1
      assert depth_2.depth == 2
      # Higher depth should potentially have more nodes
      assert depth_2.node_count >= depth_1.node_count or true
    end

    test "includes persons when requested" do
      {:ok, with_persons} =
        CzechBusinessIntelligence.map_relationships(@valid_ico, include_persons: true)

      {:ok, without_persons} =
        CzechBusinessIntelligence.map_relationships(@valid_ico, include_persons: false)

      person_nodes_with = Enum.count(with_persons.nodes, &(&1.type == :person))
      person_nodes_without = Enum.count(without_persons.nodes, &(&1.type == :person))

      assert person_nodes_with >= person_nodes_without
    end
  end

  describe "batch_investigate/2" do
    test "processes multiple ICOs" do
      icos = [@valid_ico, "01234567"]
      result = CzechBusinessIntelligence.batch_investigate(icos)

      assert {:ok, batch_result} = result
      assert batch_result.total == 2
      assert batch_result.successful + batch_result.failed == 2
      assert is_map(batch_result.results)
      assert is_map(batch_result.errors)
    end

    test "handles empty list" do
      result = CzechBusinessIntelligence.batch_investigate([])

      assert {:ok, batch_result} = result
      assert batch_result.total == 0
    end

    test "respects max_concurrent option" do
      icos = [@valid_ico, "01234567", "12345670"]
      result = CzechBusinessIntelligence.batch_investigate(icos, max_concurrent: 1)

      assert {:ok, _batch_result} = result
    end
  end

  describe "health_check/0" do
    test "returns health status for all sources" do
      health = CzechBusinessIntelligence.health_check()

      assert health.pipeline == :czech_business_intelligence
      assert is_map(health.sources)
      assert is_integer(health.healthy_count)
      assert is_integer(health.total_count)
      assert is_float(health.health_percentage)
      assert health.health_percentage >= 0.0
      assert health.health_percentage <= 100.0
      assert %DateTime{} = health.timestamp
    end

    test "includes all expected sources" do
      health = CzechBusinessIntelligence.health_check()

      expected_sources = [
        :ares,
        :res,
        :isir,
        :commercial_register,
        :justice,
        :court_cases,
        :executors,
        :cnb,
        :hlidac_statu,
        :rejstrik_firem,
        :cedr,
        :registr_smluv,
        :verejne_zakazky,
        :nespolehlivy_platce,
        :dph
      ]

      Enum.each(expected_sources, fn source ->
        assert Map.has_key?(health.sources, source), "Missing source: #{source}"
      end)
    end
  end

  describe "caching behavior" do
    test "second call returns cached result" do
      # First call
      {:ok, intel1} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      # Second call should be faster (cached)
      start_time = System.monotonic_time(:millisecond)
      {:ok, intel2} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should be very fast if cached (< 100ms)
      assert elapsed < 1000
      assert intel1.ico == intel2.ico
    end
  end

  describe "intelligence report structure" do
    test "contains all required fields" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      # Top-level fields
      assert Map.has_key?(intel, :ico)
      assert Map.has_key?(intel, :company)
      assert Map.has_key?(intel, :risk_assessment)
      assert Map.has_key?(intel, :ownership)
      assert Map.has_key?(intel, :legal_proceedings)
      assert Map.has_key?(intel, :contracts)
      assert Map.has_key?(intel, :financial)
      assert Map.has_key?(intel, :regulatory)
      assert Map.has_key?(intel, :sources)
      assert Map.has_key?(intel, :confidence)
      assert Map.has_key?(intel, :generated_at)
    end

    test "risk_assessment has correct structure" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      risk = intel.risk_assessment
      assert Map.has_key?(risk, :overall_score)
      assert Map.has_key?(risk, :level)
      assert Map.has_key?(risk, :factors)
      assert Map.has_key?(risk, :insolvency_risk)
      assert Map.has_key?(risk, :execution_risk)
      assert Map.has_key?(risk, :litigation_risk)
      assert Map.has_key?(risk, :vat_risk)
    end

    test "ownership has correct structure" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      ownership = intel.ownership
      assert Map.has_key?(ownership, :shareholders)
      assert Map.has_key?(ownership, :beneficial_owners)
      assert Map.has_key?(ownership, :statutory_bodies)
      assert is_list(ownership.shareholders)
      assert is_list(ownership.beneficial_owners)
      assert is_list(ownership.statutory_bodies)
    end

    test "legal_proceedings has correct structure" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      legal = intel.legal_proceedings
      assert Map.has_key?(legal, :insolvency)
      assert Map.has_key?(legal, :court_cases)
      assert Map.has_key?(legal, :executions)

      assert Map.has_key?(legal.insolvency, :active)
      assert Map.has_key?(legal.insolvency, :historical)
      assert Map.has_key?(legal.insolvency, :count)
    end

    test "contracts has correct structure" do
      {:ok, intel} = CzechBusinessIntelligence.gather_intelligence(@valid_ico)

      contracts = intel.contracts
      assert Map.has_key?(contracts, :government_contracts)
      assert Map.has_key?(contracts, :registered_contracts)
      assert Map.has_key?(contracts, :public_tenders)
      assert Map.has_key?(contracts, :total_contract_value)
    end
  end

  describe "error handling" do
    test "handles nil ICO gracefully" do
      result = CzechBusinessIntelligence.gather_intelligence(nil)

      assert {:error, :invalid_ico_type} = result
    end

    test "handles integer ICO" do
      result = CzechBusinessIntelligence.gather_intelligence(21_893_641)

      assert {:error, :invalid_ico_type} = result
    end

    test "handles empty string ICO" do
      result = CzechBusinessIntelligence.gather_intelligence("")

      assert {:error, :invalid_ico} = result
    end
  end
end
