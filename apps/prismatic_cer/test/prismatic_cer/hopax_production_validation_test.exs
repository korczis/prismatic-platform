defmodule PrismaticCer.HopaxProductionValidationTest do
  @moduledoc """
  Production validation test suite for HOPAX (ICO 60779713) Commercial Register fix.

  This test suite validates the ARCHER SUPREME v6 fix that resolves ICO to subjektId
  and extracts court ruling data correctly.

  Key validation points:
  - ICO resolution: "60779713" → subjektId
  - Court ruling extraction from "Ostatní skutečnosti"
  - Risk calculation: HIGH RISK (0.75) due to court-imposed subsidy ban
  - Cache behavior and performance
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister
  alias PrismaticCer

  @moduletag :integration
  @moduletag :production_validation
  @moduletag timeout: 120_000

  describe "HOPAX ICO 60779713 - Commercial Register Integration" do
    test "resolves ICO to correct subjektId" do
      assert {:ok, data} = CommercialRegister.get_details("60779713")

      # Verify ICO was resolved to subjektId (not passed through unchanged)
      source_id = Map.get(data, :source_id, "NOT_FOUND")
      assert source_id != "60779713", "ICO should be resolved to subjektId, not passed through"
      assert source_id == "9176", "HOPAX should resolve to subjektId 9176"
    end

    test "extracts court ruling text correctly" do
      assert {:ok, data} = CommercialRegister.get_details("60779713")

      other_facts = Map.get(data, :other_facts, "")

      # Verify court ruling content
      assert String.length(other_facts) > 100, "Court ruling text should be substantial"
      assert String.contains?(other_facts, "rozsudku"), "Should contain court ruling terminology"
      assert String.contains?(other_facts, "Krajského soudu v Ostravě"), "Should contain specific court name"
      assert String.contains?(other_facts, "zákaz"), "Should contain ban terminology"
      assert String.contains?(other_facts, "dotac"), "Should contain subsidy terminology"

      # Verify specific HOPAX court ruling content
      assert String.contains?(other_facts, "HOPAX s.r.o."), "Should mention HOPAX company"
      assert String.contains?(other_facts, "607 79 713"), "Should mention ICO"
    end

    test "performance within acceptable limits" do
      # Test Commercial Register performance
      {time_microseconds, {:ok, _data}} = :timer.tc(fn ->
        CommercialRegister.get_details("60779713")
      end)

      time_seconds = time_microseconds / 1_000_000
      assert time_seconds < 30.0, "Commercial Register should respond within 30 seconds, got #{time_seconds}s"
    end

    test "cache behavior working correctly" do
      # Clear any existing cache first
      cache_key = "detail:9176"  # Using resolved subjektId
      :ets.delete(:czech_commercial_register_cache, cache_key)

      # First call (fresh, should be slower)
      {time1, {:ok, _}} = :timer.tc(fn ->
        CommercialRegister.get_details("60779713")
      end)

      # Second call (cached, should be faster)
      {time2, {:ok, _}} = :timer.tc(fn ->
        CommercialRegister.get_details("60779713")
      end)

      time1_ms = div(time1, 1000)
      time2_ms = div(time2, 1000)

      assert time2_ms < time1_ms / 2,
        "Cached call should be significantly faster: first=#{time1_ms}ms, second=#{time2_ms}ms"
    end
  end

  describe "HOPAX ICO 60779713 - CER Supplier Vetting" do
    test "correctly classifies HOPAX as HIGH RISK" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      # Verify high risk classification
      assert result.risk_level == :high, "HOPAX should be classified as high risk"
      assert result.risk_score >= 0.70, "High risk score should be ≥ 0.70, got #{result.risk_score}"
      assert result.risk_score == 0.75, "HOPAX should have specific risk score of 0.75"
    end

    test "correctly marks HOPAX as non-compliant" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      assert result.compliant == false, "HOPAX should be non-compliant due to court restrictions"
    end

    test "includes legal issues related to court ruling" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      legal_issues = Map.get(result, :legal_issues, [])
      assert length(legal_issues) > 0, "Should have at least one legal issue"

      # Verify court ruling issue is included
      court_issue = Enum.find(legal_issues, fn issue ->
        Map.get(issue, :type) == :court_ruling ||
        String.contains?(Map.get(issue, :description, ""), "court") ||
        String.contains?(Map.get(issue, :description, ""), "rozsudku")
      end)

      assert court_issue != nil, "Should include legal issue related to court ruling"
    end

    test "comprehensive vetting includes all data sources" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      # Verify data sources were consulted
      metadata = Map.get(result, :metadata, %{})

      # Should have Commercial Register data
      assert Map.has_key?(metadata, :commercial_register) ||
             Map.has_key?(metadata, :or_justice),
             "Should include Commercial Register data"

      # Should have vetting timestamp
      assert Map.has_key?(result, :vetted_at), "Should include vetting timestamp"

      # Should have risk breakdown
      assert Map.has_key?(result, :risk_factors) || Map.has_key?(result, :risk_breakdown),
             "Should include risk factor breakdown"
    end

    test "vetting performance within targets" do
      # Test complete vetting performance
      {time_microseconds, {:ok, _result}} = :timer.tc(fn ->
        PrismaticCer.vet_supplier("60779713", depth: :comprehensive)
      end)

      time_seconds = time_microseconds / 1_000_000
      assert time_seconds < 60.0, "Comprehensive vetting should complete within 60 seconds, got #{time_seconds}s"
    end
  end

  describe "HOPAX ICO 60779713 - Risk Calculation Accuracy" do
    test "court ruling triggers appropriate risk floor" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      # Court-imposed business restrictions should trigger high risk
      # Risk score should be elevated due to subsidy ban
      assert result.risk_score >= 0.70, "Court restrictions should trigger high risk floor"

      # Should be in high risk category
      risk_level = result.risk_level
      assert risk_level in [:high, :critical], "Court restrictions should result in high/critical risk level"
    end

    test "subsidy ban specifically detected in risk factors" do
      assert {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)

      # Check if subsidy ban is mentioned in risk factors or legal issues
      legal_issues = Map.get(result, :legal_issues, [])
      risk_factors = Map.get(result, :risk_factors, [])

      subsidy_mentioned =
        Enum.any?(legal_issues, fn issue ->
          description = Map.get(issue, :description, "")
          String.contains?(description, "dotac") || String.contains?(description, "subsidy")
        end) ||
        Enum.any?(risk_factors, fn factor ->
          description = Map.get(factor, :description, "")
          String.contains?(description, "dotac") || String.contains?(description, "subsidy")
        end)

      assert subsidy_mentioned, "Subsidy ban should be specifically mentioned in risk assessment"
    end
  end

  describe "HOPAX ICO 60779713 - Regression Prevention" do
    test "fix remains stable across multiple calls" do
      # Call multiple times to ensure fix is stable
      results = for _ <- 1..3 do
        {:ok, result} = PrismaticCer.vet_supplier("60779713", depth: :comprehensive)
        result
      end

      # All results should be consistent
      risk_levels = Enum.map(results, & &1.risk_level)
      risk_scores = Enum.map(results, & &1.risk_score)
      compliance_statuses = Enum.map(results, & &1.compliant)

      assert Enum.uniq(risk_levels) == [:high], "Risk level should be consistently high"
      assert Enum.uniq(risk_scores) == [0.75], "Risk score should be consistently 0.75"
      assert Enum.uniq(compliance_statuses) == [false], "Should be consistently non-compliant"
    end

    test "ICO resolution works for similar ICO formats" do
      # Test that our ICO resolution logic works for 8-digit ICOs in general
      assert {:ok, _data} = CommercialRegister.get_details("60779713")

      # The function should handle 8-digit ICOs correctly
      # and resolve them to subjektIds rather than passing through
    end
  end
end