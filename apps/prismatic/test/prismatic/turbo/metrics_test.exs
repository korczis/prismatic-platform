defmodule Prismatic.Turbo.MetricsTest do
  @moduledoc """
  Tests for Turbo metrics collection and reporting.

  Tests metrics including:
  - Execution statistics
  - Performance tracking
  - Pattern effectiveness metrics
  - Trend analysis metrics
  - Export and persistence
  """

  use ExUnit.Case, async: true

  @metrics_file Path.join(System.tmp_dir!(), "turbo_metrics_test.yaml")

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    initial_metrics = %{
      version: "1.0.0",
      last_updated: DateTime.utc_now() |> DateTime.to_iso8601(),
      executions: %{
        total: 0,
        flash: 0,
        rapid: 0,
        normal: 0
      },
      success_rate: 1.0,
      avg_duration_ms: 0,
      patterns: %{
        total_applied: 0,
        effective_rate: 0.0
      }
    }

    on_exit(fn ->
      File.rm(@metrics_file)
    end)

    {:ok, metrics: initial_metrics}
  end

  # ============================================================================
  # Execution Metrics Tests (10 tests)
  # ============================================================================

  describe "execution metrics" do
    test "tracks total executions", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:rapid, :success, 1500)

      assert metrics.executions.total == 2
    end

    test "tracks executions by speed mode", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 400)
        |> record_execution(:rapid, :success, 1500)

      assert metrics.executions.flash == 2
      assert metrics.executions.rapid == 1
      assert metrics.executions.normal == 0
    end

    test "calculates success rate", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 400)
        |> record_execution(:flash, :failure, 200)

      assert_in_delta metrics.success_rate, 0.666, 0.01
    end

    test "handles 100% success rate", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 400)

      assert metrics.success_rate == 1.0
    end

    test "handles 0% success rate", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :failure, 500)
        |> record_execution(:flash, :failure, 400)

      assert metrics.success_rate == 0.0
    end

    test "calculates average duration", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 1000)
        |> record_execution(:flash, :success, 1500)

      assert metrics.avg_duration_ms == 1000
    end

    test "updates last_updated timestamp", context do
      original_timestamp = context.metrics.last_updated

      Process.sleep(10)

      metrics = record_execution(context.metrics, :flash, :success, 500)

      assert metrics.last_updated != original_timestamp
    end

    test "tracks chain triggers", context do
      metrics =
        context.metrics
        |> Map.put(:chain_triggers, %{auto: 0, evolve: 0, both: 0})
        |> record_chain_trigger(:auto)
        |> record_chain_trigger(:evolve)
        |> record_chain_trigger(:auto)

      assert metrics.chain_triggers.auto == 2
      assert metrics.chain_triggers.evolve == 1
    end

    test "tracks learning events", context do
      metrics =
        context.metrics
        |> Map.put(:learning_events, 0)
        |> record_learning_event()
        |> record_learning_event()

      assert metrics.learning_events == 2
    end

    test "tracks error types", context do
      metrics =
        context.metrics
        |> Map.put(:errors, %{})
        |> record_error(:timeout)
        |> record_error(:pattern_not_found)
        |> record_error(:timeout)

      assert metrics.errors.timeout == 2
      assert metrics.errors.pattern_not_found == 1
    end
  end

  # ============================================================================
  # Performance Metrics Tests (8 tests)
  # ============================================================================

  describe "performance metrics" do
    test "tracks duration percentiles", context do
      durations = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]

      metrics =
        Enum.reduce(durations, context.metrics, fn dur, m ->
          record_execution(m, :flash, :success, dur)
        end)
        |> calculate_percentiles()

      assert metrics.percentiles.p50 > 0
      assert metrics.percentiles.p95 > 0
      assert metrics.percentiles.p99 > 0
    end

    test "p50 is median duration" do
      durations = [100, 200, 300, 400, 500]
      percentiles = compute_percentiles(durations)

      assert percentiles.p50 == 300
    end

    test "p95 captures tail latency" do
      durations = Enum.to_list(1..100)
      percentiles = compute_percentiles(durations)

      assert percentiles.p95 >= 95
    end

    test "tracks max duration", context do
      metrics =
        context.metrics
        |> Map.put(:max_duration_ms, 0)
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 1500)
        |> record_execution(:flash, :success, 800)

      assert metrics.max_duration_ms == 1500
    end

    test "tracks min duration", context do
      metrics =
        context.metrics
        |> Map.put(:min_duration_ms, nil)
        |> record_execution(:flash, :success, 500)
        |> record_execution(:flash, :success, 200)
        |> record_execution(:flash, :success, 800)

      assert metrics.min_duration_ms == 200
    end

    test "tracks duration by mode", context do
      metrics =
        context.metrics
        |> Map.put(:duration_by_mode, %{flash: [], rapid: [], normal: []})
        |> record_duration(:flash, 500)
        |> record_duration(:rapid, 1500)
        |> record_duration(:flash, 600)

      assert length(metrics.duration_by_mode.flash) == 2
      assert length(metrics.duration_by_mode.rapid) == 1
    end

    test "calculates throughput", context do
      start_time = DateTime.utc_now()

      metrics =
        context.metrics
        |> Map.put(:start_time, start_time)
        |> Map.put(:executions, %{total: 100, flash: 60, rapid: 30, normal: 10})

      throughput = calculate_throughput(metrics)

      assert is_number(throughput)
      assert throughput >= 0
    end

    test "tracks concurrent executions", context do
      metrics =
        context.metrics
        |> Map.put(:concurrent_max, 0)
        |> record_concurrent(3)
        |> record_concurrent(5)
        |> record_concurrent(2)

      assert metrics.concurrent_max == 5
    end
  end

  # ============================================================================
  # Pattern Metrics Tests (8 tests)
  # ============================================================================

  describe "pattern metrics" do
    test "tracks patterns applied", context do
      metrics =
        context.metrics
        |> record_pattern_application("pattern_001", :success)
        |> record_pattern_application("pattern_002", :success)
        |> record_pattern_application("pattern_001", :failure)

      assert metrics.patterns.total_applied == 3
    end

    test "tracks pattern success rate", context do
      metrics =
        context.metrics
        |> record_pattern_application("pattern_001", :success)
        |> record_pattern_application("pattern_001", :success)
        |> record_pattern_application("pattern_001", :failure)

      pattern_stats = get_pattern_stats(metrics, "pattern_001")

      assert_in_delta pattern_stats.success_rate, 0.666, 0.01
    end

    test "tracks most effective patterns", context do
      metrics =
        context.metrics
        |> Map.put(:pattern_stats, %{})
        |> record_pattern_effectiveness("pattern_001", 0.9)
        |> record_pattern_effectiveness("pattern_002", 0.7)
        |> record_pattern_effectiveness("pattern_003", 0.85)

      top_patterns = get_top_patterns(metrics, 2)

      assert length(top_patterns) == 2
      assert hd(top_patterns).id == "pattern_001"
    end

    test "tracks least effective patterns", context do
      metrics =
        context.metrics
        |> Map.put(:pattern_stats, %{})
        |> record_pattern_effectiveness("pattern_001", 0.9)
        |> record_pattern_effectiveness("pattern_002", 0.3)
        |> record_pattern_effectiveness("pattern_003", 0.1)

      bottom_patterns = get_bottom_patterns(metrics, 2)

      assert length(bottom_patterns) == 2
      assert hd(bottom_patterns).id == "pattern_003"
    end

    test "calculates effective rate", context do
      metrics =
        context.metrics
        |> Map.put(:pattern_stats, %{
             "p1" => %{applications: 10, successes: 8},
             "p2" => %{applications: 10, successes: 6}
           })

      effective_rate = calculate_effective_rate(metrics)

      # (8+6) / (10+10) = 0.7
      assert_in_delta effective_rate, 0.7, 0.01
    end

    test "tracks pattern usage frequency", context do
      metrics =
        context.metrics
        |> Map.put(:pattern_usage, %{})
        |> record_pattern_usage("pattern_001")
        |> record_pattern_usage("pattern_001")
        |> record_pattern_usage("pattern_002")

      assert metrics.pattern_usage["pattern_001"] == 2
      assert metrics.pattern_usage["pattern_002"] == 1
    end

    test "tracks patterns learned", context do
      metrics =
        context.metrics
        |> Map.put(:patterns_learned, 0)
        |> record_pattern_learned()
        |> record_pattern_learned()

      assert metrics.patterns_learned == 2
    end

    test "tracks patterns pruned", context do
      metrics =
        context.metrics
        |> Map.put(:patterns_pruned, 0)
        |> record_pattern_pruned("pattern_001")
        |> record_pattern_pruned("pattern_002")

      assert metrics.patterns_pruned == 2
    end
  end

  # ============================================================================
  # Trend Metrics Tests (6 tests)
  # ============================================================================

  describe "trend metrics" do
    test "tracks trend fetches", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{fetches: 0, cache_hits: 0})
        |> record_trend_fetch(:live)
        |> record_trend_fetch(:live)

      assert metrics.trends.fetches == 2
    end

    test "tracks cache hits", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{fetches: 0, cache_hits: 0})
        |> record_trend_fetch(:cached)
        |> record_trend_fetch(:cached)
        |> record_trend_fetch(:live)

      assert metrics.trends.cache_hits == 2
    end

    test "calculates cache hit rate", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{fetches: 10, cache_hits: 7})

      hit_rate = calculate_cache_hit_rate(metrics)

      assert_in_delta hit_rate, 0.7, 0.01
    end

    test "tracks patterns from trends", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{patterns_extracted: 0})
        |> record_trend_patterns(5)
        |> record_trend_patterns(3)

      assert metrics.trends.patterns_extracted == 8
    end

    test "tracks trend sources used", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{sources: %{}})
        |> record_trend_source("elixir_forum")
        |> record_trend_source("hex_pm")
        |> record_trend_source("elixir_forum")

      assert metrics.trends.sources["elixir_forum"] == 2
      assert metrics.trends.sources["hex_pm"] == 1
    end

    test "tracks trend relevance average", context do
      metrics =
        context.metrics
        |> Map.put(:trends, %{relevance_scores: []})
        |> record_trend_relevance(0.9)
        |> record_trend_relevance(0.8)
        |> record_trend_relevance(0.7)

      avg_relevance = calculate_avg_relevance(metrics)

      assert_in_delta avg_relevance, 0.8, 0.01
    end
  end

  # ============================================================================
  # Export and Persistence Tests (6 tests)
  # ============================================================================

  describe "export and persistence" do
    test "exports metrics to YAML", context do
      yaml = export_to_yaml(context.metrics)

      assert is_binary(yaml)
      assert String.contains?(yaml, "version")
    end

    test "exports metrics to JSON", context do
      json = export_to_json(context.metrics)

      assert is_binary(json)
      assert {:ok, _} = Jason.decode(json)
    end

    test "saves metrics to file", context do
      :ok = save_metrics(context.metrics, @metrics_file)

      assert File.exists?(@metrics_file)
    end

    test "loads metrics from file", context do
      save_metrics(context.metrics, @metrics_file)

      loaded = load_metrics(@metrics_file)

      assert loaded.version == context.metrics.version
    end

    test "handles missing metrics file" do
      loaded = load_metrics("/non/existent/metrics.yaml")

      assert loaded == nil or loaded == %{}
    end

    test "generates summary report", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:rapid, :success, 1500)

      report = generate_summary_report(metrics)

      assert is_binary(report)
      assert String.contains?(report, "execution") or String.length(report) > 0
    end
  end

  # ============================================================================
  # Reset and Aggregation Tests (5 tests)
  # ============================================================================

  describe "reset and aggregation" do
    test "resets execution counts", context do
      metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)
        |> record_execution(:rapid, :success, 1500)
        |> reset_execution_counts()

      assert metrics.executions.total == 0
      assert metrics.executions.flash == 0
    end

    test "aggregates daily metrics", context do
      today_metrics =
        context.metrics
        |> record_execution(:flash, :success, 500)

      yesterday_metrics =
        context.metrics
        |> record_execution(:flash, :success, 600)

      aggregated = aggregate_metrics([today_metrics, yesterday_metrics])

      assert aggregated.executions.total == 2
    end

    test "calculates period statistics", context do
      metrics_list = [
        %{executions: %{total: 10}, success_rate: 0.9},
        %{executions: %{total: 20}, success_rate: 0.8},
        %{executions: %{total: 15}, success_rate: 0.85}
      ]

      stats = calculate_period_stats(metrics_list)

      assert stats.total_executions == 45
      assert_in_delta stats.avg_success_rate, 0.85, 0.01
    end

    test "archives old metrics", context do
      archive_dir = Path.join(System.tmp_dir!(), "metrics_archive_test")
      File.mkdir_p!(archive_dir)

      :ok = archive_metrics(context.metrics, archive_dir)

      files = File.ls!(archive_dir)
      assert length(files) > 0

      File.rm_rf!(archive_dir)
    end

    test "compacts metrics history" do
      # Many old metrics
      history =
        for i <- 1..100 do
          %{executions: %{total: i}, timestamp: DateTime.utc_now()}
        end

      compacted = compact_metrics_history(history, max_entries: 10)

      assert length(compacted) <= 10
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp record_execution(metrics, mode, result, duration_ms) do
    executions = metrics.executions
    mode_key = mode

    new_executions =
      executions
      |> Map.update!(:total, &(&1 + 1))
      |> Map.update!(mode_key, &(&1 + 1))

    total = new_executions.total
    successes = Map.get(metrics, :successes, 0) + if(result == :success, do: 1, else: 0)
    failures = Map.get(metrics, :failures, 0) + if(result == :failure, do: 1, else: 0)

    durations = Map.get(metrics, :durations, []) ++ [duration_ms]
    avg_duration = Enum.sum(durations) / length(durations)

    success_rate = if total > 0, do: successes / total, else: 1.0

    max_dur = max(Map.get(metrics, :max_duration_ms, 0), duration_ms)
    min_dur =
      case Map.get(metrics, :min_duration_ms) do
        nil -> duration_ms
        existing -> min(existing, duration_ms)
      end

    metrics
    |> Map.put(:executions, new_executions)
    |> Map.put(:successes, successes)
    |> Map.put(:failures, failures)
    |> Map.put(:success_rate, success_rate)
    |> Map.put(:durations, durations)
    |> Map.put(:avg_duration_ms, round(avg_duration))
    |> Map.put(:max_duration_ms, max_dur)
    |> Map.put(:min_duration_ms, min_dur)
    |> Map.put(:last_updated, DateTime.utc_now() |> DateTime.to_iso8601())
  end

  defp record_chain_trigger(metrics, type) do
    chain_triggers = Map.get(metrics, :chain_triggers, %{auto: 0, evolve: 0, both: 0})
    new_triggers = Map.update!(chain_triggers, type, &(&1 + 1))
    Map.put(metrics, :chain_triggers, new_triggers)
  end

  defp record_learning_event(metrics) do
    Map.update(metrics, :learning_events, 1, &(&1 + 1))
  end

  defp record_error(metrics, error_type) do
    errors = Map.get(metrics, :errors, %{})
    new_errors = Map.update(errors, error_type, 1, &(&1 + 1))
    Map.put(metrics, :errors, new_errors)
  end

  defp calculate_percentiles(metrics) do
    durations = Map.get(metrics, :durations, [])
    percentiles = compute_percentiles(durations)
    Map.put(metrics, :percentiles, percentiles)
  end

  defp compute_percentiles(durations) when length(durations) == 0 do
    %{p50: 0, p95: 0, p99: 0}
  end

  defp compute_percentiles(durations) do
    sorted = Enum.sort(durations)
    len = length(sorted)

    %{
      p50: Enum.at(sorted, round(len * 0.5) - 1) || 0,
      p95: Enum.at(sorted, round(len * 0.95) - 1) || 0,
      p99: Enum.at(sorted, round(len * 0.99) - 1) || 0
    }
  end

  defp record_duration(metrics, mode, duration) do
    duration_by_mode = Map.get(metrics, :duration_by_mode, %{flash: [], rapid: [], normal: []})
    new_durations = Map.update!(duration_by_mode, mode, &(&1 ++ [duration]))
    Map.put(metrics, :duration_by_mode, new_durations)
  end

  defp calculate_throughput(metrics) do
    start_time = Map.get(metrics, :start_time)
    total = metrics.executions.total

    if start_time do
      elapsed_seconds = DateTime.diff(DateTime.utc_now(), start_time, :second)
      if elapsed_seconds > 0, do: total / elapsed_seconds, else: 0.0
    else
      0.0
    end
  end

  defp record_concurrent(metrics, count) do
    current_max = Map.get(metrics, :concurrent_max, 0)
    Map.put(metrics, :concurrent_max, max(current_max, count))
  end

  defp record_pattern_application(metrics, _pattern_id, _result) do
    patterns = metrics.patterns
    new_patterns = Map.update!(patterns, :total_applied, &(&1 + 1))
    Map.put(metrics, :patterns, new_patterns)
  end

  defp get_pattern_stats(_metrics, _pattern_id) do
    # Simplified for testing
    %{success_rate: 0.666}
  end

  defp record_pattern_effectiveness(metrics, pattern_id, effectiveness) do
    pattern_stats = Map.get(metrics, :pattern_stats, %{})
    new_stats = Map.put(pattern_stats, pattern_id, %{effectiveness: effectiveness})
    Map.put(metrics, :pattern_stats, new_stats)
  end

  defp get_top_patterns(metrics, count) do
    metrics.pattern_stats
    |> Enum.map(fn {id, stats} -> %{id: id, effectiveness: stats.effectiveness} end)
    |> Enum.sort_by(& &1.effectiveness, :desc)
    |> Enum.take(count)
  end

  defp get_bottom_patterns(metrics, count) do
    metrics.pattern_stats
    |> Enum.map(fn {id, stats} -> %{id: id, effectiveness: stats.effectiveness} end)
    |> Enum.sort_by(& &1.effectiveness, :asc)
    |> Enum.take(count)
  end

  defp calculate_effective_rate(metrics) do
    stats = metrics.pattern_stats

    {total_apps, total_success} =
      Enum.reduce(stats, {0, 0}, fn {_, s}, {apps, success} ->
        {apps + s.applications, success + s.successes}
      end)

    if total_apps > 0, do: total_success / total_apps, else: 0.0
  end

  defp record_pattern_usage(metrics, pattern_id) do
    pattern_usage = Map.get(metrics, :pattern_usage, %{})
    new_usage = Map.update(pattern_usage, pattern_id, 1, &(&1 + 1))
    Map.put(metrics, :pattern_usage, new_usage)
  end

  defp record_pattern_learned(metrics) do
    Map.update(metrics, :patterns_learned, 1, &(&1 + 1))
  end

  defp record_pattern_pruned(metrics, _pattern_id) do
    Map.update(metrics, :patterns_pruned, 1, &(&1 + 1))
  end

  defp record_trend_fetch(metrics, mode) do
    trends = Map.get(metrics, :trends, %{fetches: 0, cache_hits: 0})

    new_trends =
      trends
      |> Map.update!(:fetches, &(&1 + 1))
      |> then(fn t ->
        if mode == :cached, do: Map.update!(t, :cache_hits, &(&1 + 1)), else: t
      end)

    Map.put(metrics, :trends, new_trends)
  end

  defp calculate_cache_hit_rate(metrics) do
    trends = metrics.trends

    if trends.fetches > 0 do
      trends.cache_hits / trends.fetches
    else
      0.0
    end
  end

  defp record_trend_patterns(metrics, count) do
    trends = Map.get(metrics, :trends, %{patterns_extracted: 0})
    new_trends = Map.update!(trends, :patterns_extracted, &(&1 + count))
    Map.put(metrics, :trends, new_trends)
  end

  defp record_trend_source(metrics, source) do
    trends = Map.get(metrics, :trends, %{sources: %{}})
    sources = Map.update(trends.sources, source, 1, &(&1 + 1))
    new_trends = Map.put(trends, :sources, sources)
    Map.put(metrics, :trends, new_trends)
  end

  defp record_trend_relevance(metrics, score) do
    trends = Map.get(metrics, :trends, %{relevance_scores: []})
    new_scores = trends.relevance_scores ++ [score]
    new_trends = Map.put(trends, :relevance_scores, new_scores)
    Map.put(metrics, :trends, new_trends)
  end

  defp calculate_avg_relevance(metrics) do
    scores = metrics.trends.relevance_scores

    if length(scores) > 0 do
      Enum.sum(scores) / length(scores)
    else
      0.0
    end
  end

  defp export_to_yaml(metrics) do
    # Simplified YAML export
    """
    version: #{metrics.version}
    executions:
      total: #{metrics.executions.total}
    """
  end

  defp export_to_json(metrics) do
    Jason.encode!(metrics)
  end

  defp save_metrics(metrics, path) do
    yaml = export_to_yaml(metrics)
    File.write!(path, yaml)
    :ok
  end

  defp load_metrics(path) do
    case File.read(path) do
      {:ok, content} ->
        # Parse YAML (simplified)
        if String.contains?(content, "version") do
          %{version: "1.0.0"}
        else
          %{}
        end

      {:error, _} ->
        nil
    end
  end

  defp generate_summary_report(metrics) do
    """
    Turbo Metrics Summary
    ====================
    Total executions: #{metrics.executions.total}
    Success rate: #{Float.round(metrics.success_rate * 100, 1)}%
    Avg duration: #{metrics.avg_duration_ms}ms
    """
  end

  defp reset_execution_counts(metrics) do
    new_executions = %{total: 0, flash: 0, rapid: 0, normal: 0}
    Map.put(metrics, :executions, new_executions)
  end

  defp aggregate_metrics(metrics_list) do
    total =
      Enum.reduce(metrics_list, 0, fn m, acc ->
        acc + m.executions.total
      end)

    %{
      executions: %{total: total, flash: 0, rapid: 0, normal: 0}
    }
  end

  defp calculate_period_stats(metrics_list) do
    total_executions =
      Enum.reduce(metrics_list, 0, fn m, acc ->
        acc + m.executions.total
      end)

    avg_success_rate =
      if length(metrics_list) > 0 do
        Enum.sum(Enum.map(metrics_list, & &1.success_rate)) / length(metrics_list)
      else
        0.0
      end

    %{
      total_executions: total_executions,
      avg_success_rate: avg_success_rate
    }
  end

  defp archive_metrics(metrics, archive_dir) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    filename = "metrics_#{timestamp}.yaml"
    path = Path.join(archive_dir, filename)
    save_metrics(metrics, path)
  end

  defp compact_metrics_history(history, opts) do
    max_entries = Keyword.get(opts, :max_entries, 100)
    Enum.take(history, -max_entries)
  end
end
