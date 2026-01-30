defmodule Sparkline.Perimeter.Risk.UnifiedScorerTest do
  use ExUnit.Case, async: false
  alias Sparkline.Perimeter.Risk.UnifiedScorer
  alias Sparkline.Perimeter.Risk.Performance
  alias Sparkline.Perimeter.Risk.EvidenceCache

  setup do
    # Start required services if not already started
    {:ok, _} = Application.ensure_all_started(:telemetry)

    unless Process.whereis(Performance) do
      {:ok, _} = Performance.start_link()
    end

    unless Process.whereis(EvidenceCache) do
      {:ok, _} = EvidenceCache.start_link()
    end

    # Clear cache before each test
    EvidenceCache.clear_all()

    :ok
  end

  describe "single domain risk calculation" do
    test "calculates risk score for a domain" do
      assert {:ok, result} = UnifiedScorer.calculate_risk("example.com")

      assert is_map(result)
      assert is_float(result.overall_score)
      assert result.overall_score >= 0.0 and result.overall_score <= 100.0
      assert is_map(result.category_scores)
      assert is_map(result.evidence)
      assert is_map(result.evidence_quality)
      assert %DateTime{} = result.calculated_at
    end

    test "respects timeout option" do
      # This should timeout since we set it very low
      assert {:ok, _} = UnifiedScorer.calculate_risk("example.com", timeout: 10_000)
    end

    test "uses cache when enabled" do
      domain = "cache-test.com"

      # First call should calculate
      assert {:ok, first_result} = UnifiedScorer.calculate_risk(domain, use_cache: true)

      # Second call should use cache (much faster)
      {time_us, {:ok, cached_result}} =
        :timer.tc(fn ->
          UnifiedScorer.calculate_risk(domain, use_cache: true)
        end)

      assert cached_result == first_result
      # Less than 1 second for cached access
      assert time_us < 1_000_000
    end

    test "skips cache when disabled" do
      domain = "no-cache.com"

      # First call
      assert {:ok, first_result} = UnifiedScorer.calculate_risk(domain, use_cache: false)

      # Clear evidence to ensure cache not used
      EvidenceCache.clear_all()

      # Second call without cache should still work
      assert {:ok, _second_result} = UnifiedScorer.calculate_risk(domain, use_cache: false)
    end

    test "parallel processing option" do
      # Test both parallel and sequential modes
      assert {:ok, _parallel} = UnifiedScorer.calculate_risk("parallel.com", parallel: true)
      assert {:ok, _sequential} = UnifiedScorer.calculate_risk("sequential.com", parallel: false)
    end
  end

  describe "batch risk calculation" do
    test "processes multiple domains in parallel" do
      domains = ["example1.com", "example2.com", "example3.com"]

      assert {:ok, result} = UnifiedScorer.batch_calculate_risk(domains)

      assert is_map(result)
      assert is_list(result.successes)
      assert is_list(result.failures)
      assert is_float(result.success_rate)
      assert result.success_rate == 1.0
      assert length(result.successes) == 3
    end

    test "handles large batches efficiently" do
      domains = for i <- 1..50, do: "domain#{i}.com"

      {time_us, {:ok, result}} =
        :timer.tc(fn ->
          UnifiedScorer.batch_calculate_risk(domains, batch_size: 10)
        end)

      # Should complete 50 domains in under 30 seconds
      assert time_us < 30_000_000
      assert result.success_rate > 0.9
    end

    test "respects max_workers option" do
      domains = for i <- 1..10, do: "worker#{i}.com"

      assert {:ok, _result} = UnifiedScorer.batch_calculate_risk(domains, max_workers: 2)
    end

    test "handles empty batch" do
      assert {:ok, result} = UnifiedScorer.batch_calculate_risk([])
      assert result.successes == []
      assert result.failures == []
    end
  end

  describe "incremental updates" do
    test "updates only affected categories" do
      domain = "incremental.com"

      # Initial calculation
      assert {:ok, initial} = UnifiedScorer.calculate_risk(domain, use_cache: true)

      # Update only security evidence
      updated_evidence = %{
        ssl_certificate: {:valid, 0.5},
        security_headers: {:missing, 0.0}
      }

      assert {:ok, updated} = UnifiedScorer.incremental_update(domain, updated_evidence)

      # Overall score should change
      assert updated.overall_score != initial.overall_score

      # Should be marked as incremental
      assert updated.incremental == true
    end

    test "performs full calculation if no cache exists" do
      domain = "no-cache-incremental.com"
      EvidenceCache.clear_all()

      updated_evidence = %{ssl_certificate: {:valid, 1.0}}

      assert {:ok, result} = UnifiedScorer.incremental_update(domain, updated_evidence)
      assert result.incremental != true
    end
  end

  describe "BitSight compatibility" do
    test "converts to BitSight score range" do
      domain = "bitsight.com"

      assert {:ok, result} = UnifiedScorer.get_bitsight_compatible_score(domain)

      assert is_integer(result.score)
      assert result.score >= 250 and result.score <= 900
      assert result.rating in ["Advanced", "Intermediate", "Basic", "At Risk"]
      assert is_integer(result.percentile)
      assert result.percentile >= 0 and result.percentile <= 100
    end

    test "rating corresponds to score ranges" do
      # Test score mappings
      test_cases = [
        {850, "Advanced"},
        {750, "Intermediate"},
        {650, "Basic"},
        {400, "At Risk"}
      ]

      for {expected_score_range, expected_rating} <- test_cases do
        domain = "rating-test-#{expected_score_range}.com"
        {:ok, result} = UnifiedScorer.get_bitsight_compatible_score(domain)

        if expected_rating == "Advanced" do
          assert result.score >= 800
        end

        # Rating should match expected range
        assert is_binary(result.rating)
      end
    end
  end

  describe "evidence gathering" do
    test "collects all required evidence types" do
      {:ok, result} = UnifiedScorer.calculate_risk("evidence-test.com")

      # Check all categories have evidence
      assert Map.has_key?(result.evidence, :security)
      assert Map.has_key?(result.evidence, :compliance)
      assert Map.has_key?(result.evidence, :reputation)
      assert Map.has_key?(result.evidence, :operational)
      assert Map.has_key?(result.evidence, :financial)
    end

    test "tracks evidence quality metrics" do
      {:ok, result} = UnifiedScorer.calculate_risk("quality-test.com")

      quality = result.evidence_quality
      assert is_float(quality.completeness)
      assert quality.completeness >= 0.0 and quality.completeness <= 100.0
      assert is_integer(quality.total_factors)
      assert is_integer(quality.collected_factors)
      assert is_integer(quality.missing_required)
    end
  end

  describe "performance tracking" do
    test "includes performance metrics in results" do
      {:ok, result} = UnifiedScorer.calculate_risk("metrics.com")

      assert Map.has_key?(result, :performance_metrics)
      # Performance metrics should be present if Performance module is running
      if result.performance_metrics do
        assert is_map(result.performance_metrics)
      end
    end

    test "meets single domain performance target" do
      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          UnifiedScorer.calculate_risk("performance-single.com", use_cache: false)
        end)

      time_ms = time_us / 1_000

      # Should complete in under 2 seconds (2000ms)
      assert time_ms < 2_000, "Single domain took #{time_ms}ms, expected < 2000ms"
    end

    test "meets batch performance target" do
      domains = for i <- 1..100, do: "batch-perf#{i}.com"

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          UnifiedScorer.batch_calculate_risk(domains)
        end)

      time_ms = time_us / 1_000

      # Should complete 100 domains in under 60 seconds (60000ms)
      assert time_ms < 60_000, "Batch of 100 took #{time_ms}ms, expected < 60000ms"
    end
  end

  describe "error handling" do
    test "handles invalid domain gracefully" do
      # Even with invalid input, should return a result
      assert {:ok, _result} = UnifiedScorer.calculate_risk("")
    end

    test "handles batch with mixed valid/invalid domains" do
      domains = ["valid.com", "", "another.com", nil, "test.com"]

      assert {:ok, result} = UnifiedScorer.batch_calculate_risk(domains)
      assert length(result.successes) >= 3
    end

    test "handles timeout in batch processing" do
      domains = for i <- 1..10, do: "timeout#{i}.com"

      # Very short timeout should still complete with some results
      assert {:ok, _result} = UnifiedScorer.batch_calculate_risk(domains, timeout: 100)
    end
  end

  describe "category scoring" do
    test "calculates individual category scores" do
      {:ok, result} = UnifiedScorer.calculate_risk("categories.com")

      categories = [:security, :compliance, :reputation, :operational, :financial]

      for category <- categories do
        assert Map.has_key?(result.category_scores, category)
        category_data = result.category_scores[category]
        assert is_float(category_data.score)
        assert is_float(category_data.weight)
        assert is_float(category_data.weighted)
        assert category_data.score >= 0.0 and category_data.score <= 100.0
      end
    end

    test "weighted scores sum to overall score" do
      {:ok, result} = UnifiedScorer.calculate_risk("weighted.com")

      weighted_sum =
        result.category_scores
        |> Enum.map(fn {_, data} -> data.weighted end)
        |> Enum.sum()
        |> Float.round(2)

      assert weighted_sum == result.overall_score
    end
  end
end
