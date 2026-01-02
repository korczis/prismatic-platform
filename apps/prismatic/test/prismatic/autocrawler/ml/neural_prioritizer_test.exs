defmodule Prismatic.AutoCrawler.ML.NeuralPrioritizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.ML.NeuralPrioritizer

  @moduletag :autocrawler
  @moduletag :ml
  @moduletag :neural

  describe "start_link/1" do
    test "starts the neural prioritizer successfully" do
      assert {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_1)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      config = %{
        cache_size: 1000,
        batch_size: 32
      }

      assert {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_2, config: config)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "score_url/3" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_score)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "scores a simple URL", %{pid: pid} do
      url = "https://example.com/article/123"

      assert {:ok, result} = NeuralPrioritizer.score_url(pid, url)
      assert is_float(result.priority_score)
      assert result.priority_score >= 0.0
      assert result.priority_score <= 1.0
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert result.category in [:critical, :high, :normal, :low]
      assert is_map(result.features)
      assert is_binary(result.model_version)
    end

    test "scores URL with context", %{pid: pid} do
      url = "https://business.cz/company/12345678"

      context = %{
        domain_authority: 0.8,
        discovery_depth: 2,
        same_domain: true
      }

      assert {:ok, result} = NeuralPrioritizer.score_url(pid, url, context)
      assert is_float(result.priority_score)
      assert result.features.contextual.domain_authority == 0.8
    end

    test "caches URL scores", %{pid: pid} do
      url = "https://example.com/cached-page"

      # First call
      {:ok, result1} = NeuralPrioritizer.score_url(pid, url)

      # Second call should be cached
      {:ok, result2} = NeuralPrioritizer.score_url(pid, url)

      assert result1.priority_score == result2.priority_score

      # Check stats for cache hit
      stats = NeuralPrioritizer.get_stats(pid)
      assert stats.cache_hits >= 1
    end

    test "handles invalid URLs gracefully", %{pid: pid} do
      url = "not-a-valid-url"

      assert {:ok, result} = NeuralPrioritizer.score_url(pid, url)
      # Should still return a result, even if features are minimal
      assert is_float(result.priority_score)
    end

    test "scores Czech domain URLs appropriately", %{pid: pid} do
      czech_url = "https://or.justice.cz/ias/ui/rejstrik-$firma?ico=12345678"

      assert {:ok, result} = NeuralPrioritizer.score_url(pid, czech_url)
      assert is_float(result.priority_score)
      # Czech justice URLs should have certain features detected
      assert result.features.contextual.is_czech_domain == 1.0
    end
  end

  describe "score_batch/3" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_batch)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "scores multiple URLs in batch", %{pid: pid} do
      urls = [
        "https://example.com/page1",
        "https://example.com/page2",
        "https://example.com/page3"
      ]

      assert {:ok, results} = NeuralPrioritizer.score_batch(pid, urls)
      assert length(results) == 3

      Enum.each(results, fn result ->
        assert is_float(result.priority_score)
        assert result.priority_score >= 0.0
        assert result.priority_score <= 1.0
      end)
    end

    test "handles empty batch", %{pid: pid} do
      assert {:ok, results} = NeuralPrioritizer.score_batch(pid, [])
      assert results == []
    end

    test "handles large batch efficiently", %{pid: pid} do
      urls = Enum.map(1..100, fn i -> "https://example.com/page#{i}" end)

      {time_us, {:ok, results}} =
        :timer.tc(fn ->
          NeuralPrioritizer.score_batch(pid, urls)
        end)

      assert length(results) == 100
      # Should complete in reasonable time (less than 5 seconds)
      assert time_us < 5_000_000
    end
  end

  describe "report_outcome/3" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_outcome)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "records crawl outcome for learning", %{pid: pid} do
      url = "https://example.com/learned-page"

      outcome = %{
        success: true,
        value: 0.85,
        response_code: 200,
        content_value: 0.9,
        discovery_count: 15
      }

      assert :ok = NeuralPrioritizer.report_outcome(pid, url, outcome)

      stats = NeuralPrioritizer.get_stats(pid)
      assert stats.outcomes_collected >= 1
    end

    test "records failed outcomes", %{pid: pid} do
      url = "https://example.com/failed-page"

      outcome = %{
        success: false,
        value: 0.0,
        response_code: 404,
        error: "Not Found"
      }

      assert :ok = NeuralPrioritizer.report_outcome(pid, url, outcome)
    end
  end

  describe "get_stats/1" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_stats)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns comprehensive statistics", %{pid: pid} do
      # Score some URLs first
      NeuralPrioritizer.score_url(pid, "https://example.com/page1")
      NeuralPrioritizer.score_url(pid, "https://example.com/page2")

      stats = NeuralPrioritizer.get_stats(pid)

      assert is_map(stats)
      assert stats.scores_computed >= 2
      assert stats.cache_size >= 0
      assert is_binary(stats.model_version)
      assert stats.total_features > 0
    end
  end

  describe "trigger_learning/1" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_learn)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns error when insufficient outcomes", %{pid: pid} do
      assert {:error, :no_outcomes} = NeuralPrioritizer.trigger_learning(pid)
    end

    test "triggers learning with sufficient outcomes", %{pid: pid} do
      # Record many outcomes
      Enum.each(1..20, fn i ->
        url = "https://example.com/page#{i}"
        NeuralPrioritizer.score_url(pid, url)

        NeuralPrioritizer.report_outcome(pid, url, %{
          success: rem(i, 3) != 0,
          value: :rand.uniform(),
          discovery_count: Enum.random(0..20)
        })
      end)

      result = NeuralPrioritizer.trigger_learning(pid)

      case result do
        {:ok, metrics} ->
          assert is_map(metrics)
          assert metrics.samples_used > 0

        {:error, :insufficient_data} ->
          # Expected if not enough valid samples
          :ok
      end
    end
  end

  describe "clear_cache/1" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_cache)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "clears the URL score cache", %{pid: pid} do
      # Score URLs to populate cache
      NeuralPrioritizer.score_url(pid, "https://example.com/page1")
      NeuralPrioritizer.score_url(pid, "https://example.com/page2")

      stats_before = NeuralPrioritizer.get_stats(pid)
      assert stats_before.cache_size > 0

      # Clear cache
      assert :ok = NeuralPrioritizer.clear_cache(pid)

      stats_after = NeuralPrioritizer.get_stats(pid)
      assert stats_after.cache_size == 0
    end
  end

  describe "feature extraction" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_features)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "extracts structural features correctly", %{pid: pid} do
      url = "https://example.com/path/to/page.html?id=123&sort=asc#section"

      {:ok, result} = NeuralPrioritizer.score_url(pid, url)

      structural = result.features.structural
      assert structural.path_depth == 3
      assert structural.query_param_count == 2
      assert structural.fragment_present == 1.0
      assert structural.has_extension == 1.0
    end

    test "extracts lexical features correctly", %{pid: pid} do
      url = "https://example.com/article-2024-01-15-important-news"

      {:ok, result} = NeuralPrioritizer.score_url(pid, url)

      lexical = result.features.lexical
      assert lexical.has_date_pattern == 1.0
      assert lexical.hyphen_count > 0
      assert lexical.high_value_pattern > 0
    end

    test "extracts contextual features for Czech domains", %{pid: pid} do
      url = "https://www.or.justice.cz/ias/ui/rejstrik"

      {:ok, result} = NeuralPrioritizer.score_url(pid, url)

      contextual = result.features.contextual
      assert contextual.is_czech_domain == 1.0
      assert contextual.is_www == 1.0
      assert contextual.is_https == 1.0
    end
  end

  describe "priority categorization" do
    setup do
      {:ok, pid} = NeuralPrioritizer.start_link(name: :test_prioritizer_category)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "categorizes URLs into priority levels", %{pid: pid} do
      urls = [
        "https://example.com/",
        "https://example.com/article/important",
        "https://example.com/login",
        "https://example.com/admin/settings"
      ]

      results =
        Enum.map(urls, fn url ->
          {:ok, result} = NeuralPrioritizer.score_url(pid, url)
          result.category
        end)

      # All results should be valid categories
      Enum.each(results, fn category ->
        assert category in [:critical, :high, :normal, :low]
      end)
    end
  end
end
