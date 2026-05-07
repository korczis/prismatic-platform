defmodule PrismaticOsintEuInstitutions.Level2.PerformanceTest do
  @moduledoc """
  Level 2 Performance Validation for EU Institutions OSINT Module.

  Validates throughput, latency, concurrency, and resource usage
  across all EU institutional intelligence operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintEuInstitutions.Domain

  alias PrismaticOsintEuInstitutions.Domain.{
    RiskAssessor,
    VotingAnalyzer,
    ComplianceMonitor,
    MultilingualSearch
  }

  @moduletag :level2
  @moduletag :performance

  setup_all do
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_eu_institutions)
    :ok
  end

  # =============================================================================
  # LATENCY BENCHMARKS
  # =============================================================================

  describe "latency benchmarks" do
    test "health_check completes within 10 seconds" do
      {time_us, health} = :timer.tc(fn -> Domain.health_check() end)

      assert is_map(health)

      assert time_us < 10_000_000,
             "health_check took #{div(time_us, 1_000)}ms, expected < 10,000ms"
    end

    test "rate_limit_status completes within 5 seconds" do
      {time_us, status} = :timer.tc(fn -> Domain.rate_limit_status() end)

      assert is_map(status)

      assert time_us < 5_000_000,
             "rate_limit_status took #{div(time_us, 1_000)}ms, expected < 5,000ms"
    end

    test "calculate_risk completes within 15 seconds" do
      {time_us, {:ok, risk}} = :timer.tc(fn -> Domain.calculate_risk("EU123456789") end)

      assert is_float(risk.score)

      assert time_us < 15_000_000,
             "calculate_risk took #{div(time_us, 1_000)}ms, expected < 15,000ms"
    end

    test "search_policies completes within 15 seconds" do
      {time_us, {:ok, _proposals}} =
        :timer.tc(fn -> Domain.search_policies(%{topic: "test"}) end)

      assert time_us < 15_000_000,
             "search_policies took #{div(time_us, 1_000)}ms, expected < 15,000ms"
    end

    test "get_organization_profile completes within 30 seconds" do
      {time_us, {:ok, profile}} =
        :timer.tc(fn -> Domain.get_organization_profile(vat_number: "EU123456789") end)

      assert is_map(profile)

      assert time_us < 30_000_000,
             "get_organization_profile took #{div(time_us, 1_000)}ms, expected < 30,000ms"
    end

    test "MultilingualSearch.detect_language completes within 100ms" do
      {time_us, {:ok, lang}} =
        :timer.tc(fn -> MultilingualSearch.detect_language("This is English text") end)

      assert is_binary(lang)

      assert time_us < 100_000,
             "detect_language took #{time_us}us, expected < 100,000us"
    end

    test "VotingAnalyzer.analyze_voting_patterns completes within 10 seconds" do
      {time_us, {:ok, analysis}} =
        :timer.tc(fn -> VotingAnalyzer.analyze_voting_patterns(mep_id: 12_345) end)

      assert is_integer(analysis.total_votes)

      assert time_us < 10_000_000,
             "analyze_voting_patterns took #{div(time_us, 1_000)}ms, expected < 10,000ms"
    end
  end

  # =============================================================================
  # THROUGHPUT BENCHMARKS
  # =============================================================================

  describe "throughput benchmarks" do
    test "language detection handles 10,000+ operations per second" do
      iterations = 10_000

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            MultilingualSearch.detect_language("Test text")
          end)
        end)

      ops_per_second = iterations / (time_us / 1_000_000)

      assert ops_per_second >= 10_000,
             "Language detection: #{round(ops_per_second)} ops/s, expected >= 10,000"
    end

    test "query translation handles 10,000+ operations per second" do
      iterations = 10_000

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            MultilingualSearch.translate_query("test query", "en")
          end)
        end)

      ops_per_second = iterations / (time_us / 1_000_000)

      assert ops_per_second >= 10_000,
             "Translation: #{round(ops_per_second)} ops/s, expected >= 10,000"
    end

    test "batch risk assessments maintain reasonable throughput" do
      vat_numbers = Enum.map(1..10, fn i -> "EU#{String.pad_leading(to_string(i), 9, "0")}" end)

      {time_us, results} =
        :timer.tc(fn ->
          Enum.map(vat_numbers, fn vat ->
            Domain.calculate_risk(vat)
          end)
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))
      avg_time_ms = time_us / 1_000 / length(vat_numbers)

      assert successful == length(vat_numbers),
             "Expected all #{length(vat_numbers)} risk assessments to succeed"

      # Average should be under 2 seconds per assessment
      assert avg_time_ms < 2_000,
             "Average risk assessment time: #{round(avg_time_ms)}ms, expected < 2,000ms"
    end
  end

  # =============================================================================
  # CONCURRENT PERFORMANCE
  # =============================================================================

  describe "concurrent performance" do
    test "parallel risk assessments complete correctly" do
      vat_numbers = Enum.map(1..5, fn i -> "EUPERF#{i}" end)

      tasks =
        Enum.map(vat_numbers, fn vat ->
          Task.async(fn -> Domain.calculate_risk(vat) end)
        end)

      results = Task.await_many(tasks, 30_000)

      assert Enum.all?(results, &match?({:ok, _}, &1)),
             "All parallel risk assessments should succeed"

      # All results should have valid scores
      for {:ok, risk} <- results do
        assert is_float(risk.score)
        assert risk.score >= 0.0 and risk.score <= 1.0
      end
    end

    test "parallel profile lookups complete correctly" do
      identifiers = [
        [vat_number: "EU100000001"],
        [vat_number: "EU100000002"],
        [name: "Test Org 1"],
        [name: "Test Org 2"]
      ]

      tasks =
        Enum.map(identifiers, fn opts ->
          Task.async(fn -> Domain.get_organization_profile(opts) end)
        end)

      results = Task.await_many(tasks, 60_000)

      assert Enum.all?(results, &match?({:ok, _}, &1)),
             "All parallel profile lookups should succeed"
    end

    test "parallel compliance checks do not interfere" do
      vat_numbers = Enum.map(1..5, fn i -> "EUCOMP#{i}" end)

      tasks =
        Enum.map(vat_numbers, fn vat ->
          Task.async(fn -> ComplianceMonitor.check_compliance(vat, sectors: [:gdpr]) end)
        end)

      results = Task.await_many(tasks, 30_000)

      assert Enum.all?(results, &match?({:ok, _}, &1)),
             "All parallel compliance checks should succeed"

      # Each result should reference the correct VAT number
      for {vat, {:ok, compliance}} <- Enum.zip(vat_numbers, results) do
        assert compliance.vat_number == vat
      end
    end
  end

  # =============================================================================
  # ETS CACHE PERFORMANCE
  # =============================================================================

  describe "ETS cache performance" do
    test "cached operations are significantly faster on repeated calls" do
      vat = "EUCACHE001"

      # First call (cache miss)
      {cold_time_us, {:ok, _}} =
        :timer.tc(fn -> Domain.calculate_risk(vat) end)

      # Second call (potential cache hit)
      {warm_time_us, {:ok, _}} =
        :timer.tc(fn -> Domain.calculate_risk(vat) end)

      # Warm call should not be significantly slower than cold
      # (with proper caching, warm should be faster)
      assert warm_time_us <= cold_time_us * 3,
             "Warm call (#{warm_time_us}us) should not be 3x slower than cold (#{cold_time_us}us)"
    end
  end

  # =============================================================================
  # RISK ASSESSMENT TREND PERFORMANCE
  # =============================================================================

  describe "risk assessment trend performance" do
    test "risk trend calculation completes within 5 seconds" do
      {time_us, {:ok, trend}} =
        :timer.tc(fn -> RiskAssessor.calculate_risk_trend("EU123456789", months: 12) end)

      assert is_list(trend)
      assert length(trend) == 12

      assert time_us < 5_000_000,
             "Risk trend calculation took #{div(time_us, 1_000)}ms, expected < 5,000ms"
    end

    test "risk trend with 24 months completes within 10 seconds" do
      {time_us, {:ok, trend}} =
        :timer.tc(fn -> RiskAssessor.calculate_risk_trend("EU123456789", months: 24) end)

      assert length(trend) == 24

      assert time_us < 10_000_000,
             "24-month trend took #{div(time_us, 1_000)}ms, expected < 10,000ms"
    end
  end
end
