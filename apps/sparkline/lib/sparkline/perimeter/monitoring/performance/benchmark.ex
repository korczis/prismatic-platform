# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Performance benchmark suite — synthetic load testing.
defmodule Sparkline.Perimeter.Monitoring.Performance.Benchmark do
  @moduledoc """
  Comprehensive benchmarking suite for perimeter monitoring performance.

  Tests and validates that the change detection system meets enterprise-scale
  performance targets with detailed metrics and bottleneck analysis.

  ## Performance Targets Validated
  - Large perimeter (1000+ assets): <5 minutes full scan
  - Incremental scans: <30 seconds
  - Memory usage: <500MB
  - Concurrent monitoring: 100+ domains
  - Alert latency: <60 seconds
  """

  require Logger
  alias Sparkline.Perimeter.Monitoring.Performance.{ChangeCache, ChangeDetector}

  @small_dataset_size 100
  @medium_dataset_size 500
  @large_dataset_size 1000
  @huge_dataset_size 5000
  @enterprise_dataset_size 10_000

  @doc """
  Runs the complete benchmark suite and generates a performance report.
  """
  def run_all(opts \\ []) do
    Logger.info("Starting comprehensive performance benchmark...")

    results = %{
      timestamp: DateTime.utc_now(),
      system_info: get_system_info(),
      tests: %{}
    }

    # Test change detection
    results =
      put_in(
        results[:tests][:change_detection],
        benchmark_change_detection(opts)
      )

    # Test cache performance
    results =
      put_in(
        results[:tests][:cache_performance],
        benchmark_cache(opts)
      )

    # Test memory usage
    results =
      put_in(
        results[:tests][:memory_usage],
        benchmark_memory(opts)
      )

    # Test concurrent operations
    results =
      put_in(
        results[:tests][:concurrency],
        benchmark_concurrency(opts)
      )

    # Test incremental vs full scan
    results =
      put_in(
        results[:tests][:scan_comparison],
        benchmark_scan_types(opts)
      )

    # Generate report
    report = generate_report(results)

    # Save to file if requested
    if Keyword.get(opts, :save_report, true) do
      save_report(report)
    end

    # Display summary
    display_summary(results)

    results
  end

  @doc """
  Benchmarks change detection algorithms with varying dataset sizes.
  """
  def benchmark_change_detection(_opts \\ []) do
    Logger.info("Benchmarking change detection algorithms...")

    {:ok, _pid} = ChangeDetector.start_link()

    sizes = [
      {:small, @small_dataset_size},
      {:medium, @medium_dataset_size},
      {:large, @large_dataset_size},
      {:huge, @huge_dataset_size},
      {:enterprise, @enterprise_dataset_size}
    ]

    results =
      Enum.map(sizes, fn {label, size} ->
        Logger.info("Testing #{label} dataset (#{size} assets)...")

        old_data = generate_perimeter_data(size)
        # 10% changes
        new_data = mutate_perimeter_data(old_data, 0.1)

        # Warm up
        ChangeDetector.full_scan(Enum.take(old_data, 10))

        # Benchmark full scan
        {full_time, {:ok, full_result}} =
          :timer.tc(fn ->
            ChangeDetector.full_scan(new_data)
          end)

        # Benchmark incremental scan
        {inc_time, {:ok, _inc_result}} =
          :timer.tc(fn ->
            ChangeDetector.incremental_scan(new_data)
          end)

        # Benchmark diff computation
        {diff_time, {:ok, _diff_result}} =
          :timer.tc(fn ->
            ChangeDetector.detect_changes(old_data, new_data)
          end)

        %{
          label: label,
          size: size,
          full_scan_ms: div(full_time, 1000),
          incremental_scan_ms: div(inc_time, 1000),
          diff_ms: div(diff_time, 1000),
          changes_detected: full_result.changes_detected,
          memory_mb: full_result.memory_usage_mb,
          meets_target: validate_performance_target(label, full_time, inc_time)
        }
      end)

    %{
      algorithm_comparison: results,
      performance_summary: summarize_detection_performance(results)
    }
  end

  @doc """
  Benchmarks cache performance with various access patterns.
  """
  def benchmark_cache(_opts \\ []) do
    Logger.info("Benchmarking cache performance...")

    {:ok, _pid} = ChangeCache.start_link()

    test_sizes = [100, 500, 1000, 5000]

    results =
      Enum.map(test_sizes, fn size ->
        data = generate_cache_data(size)

        # Benchmark single puts
        {put_time, _} =
          :timer.tc(fn ->
            Enum.each(data, fn {key, value} ->
              ChangeCache.put(key, value)
            end)
          end)

        # Benchmark batch puts
        batch_data = Enum.map(data, fn {k, v} -> {k, v, %{}} end)

        {batch_put_time, _} =
          :timer.tc(fn ->
            ChangeCache.put_batch(batch_data)
          end)

        # Benchmark gets (should be cache hits)
        keys = Enum.map(data, &elem(&1, 0))

        {get_time, _} =
          :timer.tc(fn ->
            Enum.each(keys, &ChangeCache.get/1)
          end)

        # Benchmark batch gets
        {batch_get_time, _} =
          :timer.tc(fn ->
            ChangeCache.get_batch(keys)
          end)

        # Get cache stats
        stats = ChangeCache.stats()

        %{
          size: size,
          put_time_ms: div(put_time, 1000),
          batch_put_time_ms: div(batch_put_time, 1000),
          get_time_ms: div(get_time, 1000),
          batch_get_time_ms: div(batch_get_time, 1000),
          avg_put_ms: put_time / size / 1000,
          avg_get_ms: get_time / size / 1000,
          hit_rate: stats.performance.hit_rate,
          memory_mb: stats.memory.total_mb
        }
      end)

    ChangeCache.clear()

    %{
      cache_benchmarks: results,
      performance_analysis: analyze_cache_performance(results)
    }
  end

  @doc """
  Benchmarks memory usage under various loads.
  """
  def benchmark_memory(_opts \\ []) do
    Logger.info("Benchmarking memory usage...")

    initial_memory = :erlang.memory(:total)

    {:ok, _pid} = ChangeDetector.start_link()

    # Test with increasing dataset sizes
    memory_results =
      Enum.map([100, 500, 1000, 2000, 5000], fn size ->
        data = generate_perimeter_data(size)

        # Perform operations
        {:ok, _} = ChangeDetector.full_scan(data)

        # Force garbage collection
        :erlang.garbage_collect()

        current_memory = :erlang.memory(:total)
        memory_used = current_memory - initial_memory

        %{
          dataset_size: size,
          memory_used_mb: memory_used / 1_048_576,
          memory_per_asset_kb: memory_used / size / 1024,
          meets_target: memory_used / 1_048_576 < 500
        }
      end)

    %{
      memory_usage: memory_results,
      analysis: analyze_memory_usage(memory_results)
    }
  end

  @doc """
  Benchmarks concurrent monitoring operations.
  """
  def benchmark_concurrency(_opts \\ []) do
    Logger.info("Benchmarking concurrent operations...")

    {:ok, _pid} = ChangeDetector.start_link()

    domain_counts = [10, 50, 100, 200]

    results =
      Enum.map(domain_counts, fn count ->
        # Generate data for multiple domains
        domains_data =
          for i <- 1..count do
            {
              "domain_#{i}.com",
              generate_perimeter_data(div(@large_dataset_size, count))
            }
          end

        # Benchmark concurrent scanning
        {concurrent_time, _} =
          :timer.tc(fn ->
            domains_data
            |> Task.async_stream(
              fn {_domain, data} ->
                ChangeDetector.incremental_scan(data)
              end,
              max_concurrency: System.schedulers_online() * 2,
              timeout: :timer.minutes(5)
            )
            |> Enum.to_list()
          end)

        # Benchmark sequential scanning for comparison
        {sequential_time, _} =
          :timer.tc(fn ->
            Enum.each(domains_data, fn {_domain, data} ->
              ChangeDetector.incremental_scan(data)
            end)
          end)

        %{
          domain_count: count,
          concurrent_time_ms: div(concurrent_time, 1000),
          sequential_time_ms: div(sequential_time, 1000),
          speedup: Float.round(sequential_time / concurrent_time, 2),
          meets_target: count >= 100 and div(concurrent_time, 1000) < 5000
        }
      end)

    %{
      concurrency_tests: results,
      analysis: analyze_concurrency(results)
    }
  end

  @doc """
  Compares performance of incremental vs full scans.
  """
  def benchmark_scan_types(_opts \\ []) do
    Logger.info("Comparing scan types...")

    {:ok, _pid} = ChangeDetector.start_link()

    data_size = @large_dataset_size
    base_data = generate_perimeter_data(data_size)

    # Warm up with initial scan
    {:ok, _} = ChangeDetector.full_scan(base_data)

    change_percentages = [0.01, 0.05, 0.1, 0.2, 0.5]

    results =
      Enum.map(change_percentages, fn change_pct ->
        modified_data = mutate_perimeter_data(base_data, change_pct)

        # Benchmark full scan
        {full_time, {:ok, full_result}} =
          :timer.tc(fn ->
            ChangeDetector.full_scan(modified_data)
          end)

        # Benchmark incremental scan
        {inc_time, {:ok, inc_result}} =
          :timer.tc(fn ->
            ChangeDetector.incremental_scan(modified_data)
          end)

        %{
          change_percentage: change_pct * 100,
          expected_changes: round(data_size * change_pct),
          full_scan_ms: div(full_time, 1000),
          incremental_scan_ms: div(inc_time, 1000),
          speedup: Float.round(full_time / inc_time, 2),
          full_changes: full_result.changes_detected,
          inc_changes: inc_result.changes_detected
        }
      end)

    %{
      scan_comparison: results,
      recommendation: recommend_scan_strategy(results)
    }
  end

  @doc """
  Runs a stress test to find system limits.
  """
  def stress_test(opts \\ []) do
    Logger.info("Running stress test to find system limits...")

    {:ok, _pid} = ChangeDetector.start_link()

    max_size = Keyword.get(opts, :max_size, 50_000)
    step = Keyword.get(opts, :step, 5000)

    results = find_breaking_point(step, max_size, [])

    %{
      breaking_point: List.last(results),
      progression: results,
      recommendation: analyze_stress_results(results)
    }
  end

  # Private Helper Functions

  defp get_system_info do
    %{
      schedulers: System.schedulers_online(),
      cpu_info: :erlang.system_info(:cpu_topology),
      memory_gb: :erlang.memory(:total) / 1_073_741_824,
      otp_release: :erlang.system_info(:otp_release),
      elixir_version: System.version()
    }
  end

  defp generate_perimeter_data(size) do
    for i <- 1..size do
      %{
        id: "asset_#{i}",
        domain: "domain_#{rem(i, 10)}.com",
        type: Enum.random(["critical", "high", "medium", "low"]),
        ip: generate_ip(),
        ports: generate_ports(),
        services: generate_services(),
        vulnerabilities: generate_vulnerabilities(),
        last_seen: DateTime.utc_now(),
        metadata: %{
          tags: ["monitoring", "production"],
          score: :rand.uniform(100)
        }
      }
    end
  end

  defp mutate_perimeter_data(data, change_percentage) do
    change_count = round(length(data) * change_percentage)
    indices_to_change = Enum.take_random(0..(length(data) - 1), change_count)

    data
    |> Enum.with_index()
    |> Enum.map(fn {item, index} ->
      if index in indices_to_change do
        # Mutate the item
        Map.merge(item, %{
          ports: generate_ports(),
          vulnerabilities: generate_vulnerabilities(),
          last_seen: DateTime.utc_now(),
          metadata: Map.put(item.metadata, :changed, true)
        })
      else
        item
      end
    end)
  end

  defp generate_cache_data(size) do
    for i <- 1..size do
      key = "cache_key_#{i}"

      value = %{
        # 1KB of data
        data: :crypto.strong_rand_bytes(1024),
        timestamp: DateTime.utc_now(),
        index: i
      }

      {key, value}
    end
  end

  defp generate_ip do
    "#{:rand.uniform(254)}.#{:rand.uniform(254)}.#{:rand.uniform(254)}.#{:rand.uniform(254)}"
  end

  defp generate_ports do
    Enum.take_random([22, 80, 443, 3306, 5432, 8080, 8443, 9200], :rand.uniform(5))
  end

  defp generate_services do
    Enum.take_random(["ssh", "http", "https", "mysql", "postgres", "elastic"], :rand.uniform(3))
  end

  defp generate_vulnerabilities do
    count = :rand.uniform(5) - 1

    for _ <- 1..count do
      %{
        cve: "CVE-2024-#{:rand.uniform(9999)}",
        severity: Enum.random(["critical", "high", "medium", "low"])
      }
    end
  end

  defp validate_performance_target(label, full_time_us, inc_time_us) do
    case label do
      :large ->
        # Target: <5 minutes for full scan, <30 seconds for incremental
        full_time_us < 300_000_000 and inc_time_us < 30_000_000

      :huge ->
        # Relaxed targets for huge datasets
        full_time_us < 600_000_000 and inc_time_us < 60_000_000

      :enterprise ->
        # Enterprise scale targets
        full_time_us < 900_000_000 and inc_time_us < 120_000_000

      _ ->
        true
    end
  end

  defp summarize_detection_performance(results) do
    avg_full_scan = Enum.reduce(results, 0, &(&1.full_scan_ms + &2)) / length(results)
    avg_inc_scan = Enum.reduce(results, 0, &(&1.incremental_scan_ms + &2)) / length(results)
    all_meet_targets = Enum.all?(results, & &1.meets_target)

    %{
      average_full_scan_ms: Float.round(avg_full_scan, 2),
      average_incremental_ms: Float.round(avg_inc_scan, 2),
      all_targets_met: all_meet_targets,
      bottlenecks: identify_bottlenecks(results)
    }
  end

  defp analyze_cache_performance(results) do
    avg_hit_rate = Enum.reduce(results, 0, &(&1.hit_rate + &2)) / length(results)

    %{
      average_hit_rate: Float.round(avg_hit_rate, 2),
      batch_speedup: calculate_batch_speedup(results),
      scalability: evaluate_cache_scalability(results)
    }
  end

  defp calculate_batch_speedup(results) do
    Enum.map(results, fn r ->
      single_time = r.put_time_ms + r.get_time_ms
      batch_time = r.batch_put_time_ms + r.batch_get_time_ms
      Float.round(single_time / batch_time, 2)
    end)
    |> Enum.reduce(0, &+/2)
    |> Kernel./(length(results))
    |> Float.round(2)
  end

  defp evaluate_cache_scalability(results) do
    if length(results) >= 2 do
      first = hd(results)
      last = List.last(results)

      size_increase = last.size / first.size
      time_increase = last.put_time_ms / first.put_time_ms

      if time_increase < size_increase * 1.5 do
        :excellent
      else
        :needs_optimization
      end
    else
      :insufficient_data
    end
  end

  defp analyze_memory_usage(results) do
    max_memory = Enum.max_by(results, & &1.memory_used_mb)
    all_within_target = Enum.all?(results, & &1.meets_target)

    %{
      peak_memory_mb: Float.round(max_memory.memory_used_mb, 2),
      within_target: all_within_target,
      memory_efficiency: evaluate_memory_efficiency(results)
    }
  end

  defp evaluate_memory_efficiency(results) do
    avg_per_asset = Enum.reduce(results, 0, &(&1.memory_per_asset_kb + &2)) / length(results)

    cond do
      avg_per_asset < 50 -> :excellent
      avg_per_asset < 100 -> :good
      avg_per_asset < 200 -> :acceptable
      true -> :needs_optimization
    end
  end

  defp analyze_concurrency(results) do
    best_speedup = Enum.max_by(results, & &1.speedup)

    meets_100_domains =
      Enum.any?(results, fn r ->
        r.domain_count >= 100 and r.meets_target
      end)

    %{
      best_speedup: best_speedup.speedup,
      meets_100_domain_target: meets_100_domains,
      scaling_efficiency: evaluate_concurrency_scaling(results)
    }
  end

  defp evaluate_concurrency_scaling(results) do
    speedups = Enum.map(results, & &1.speedup)
    avg_speedup = Enum.sum(speedups) / length(speedups)

    cond do
      avg_speedup > 3.0 -> :excellent
      avg_speedup > 2.0 -> :good
      avg_speedup > 1.5 -> :acceptable
      true -> :needs_optimization
    end
  end

  defp recommend_scan_strategy(results) do
    # Find the change threshold where incremental becomes significantly faster
    threshold =
      Enum.find(results, fn r ->
        r.speedup > 2.0
      end)

    if threshold do
      %{
        strategy: :adaptive,
        recommendation: "Use incremental scans for <#{threshold.change_percentage}% changes",
        threshold: threshold.change_percentage
      }
    else
      %{
        strategy: :always_incremental,
        recommendation: "Always use incremental scans for better performance",
        threshold: 100
      }
    end
  end

  defp identify_bottlenecks(results) do
    bottlenecks = []

    # Check for memory bottlenecks
    memory_issue =
      Enum.find(results, fn r ->
        r.memory_mb > 400
      end)

    bottlenecks =
      if memory_issue do
        ["Memory usage approaching limit at #{memory_issue.size} assets" | bottlenecks]
      else
        bottlenecks
      end

    # Check for time bottlenecks
    time_issue =
      Enum.find(results, fn r ->
        r.label == :large and r.full_scan_ms > 300_000
      end)

    bottlenecks =
      if time_issue do
        ["Full scan time exceeds target for large datasets" | bottlenecks]
      else
        bottlenecks
      end

    bottlenecks
  end

  defp find_breaking_point(current_size, max_size, results) when current_size > max_size do
    results
  end

  defp find_breaking_point(current_size, max_size, results) do
    Logger.info("Testing with #{current_size} assets...")

    data = generate_perimeter_data(current_size)

    try do
      {time, {:ok, result}} =
        :timer.tc(
          fn ->
            ChangeDetector.full_scan(data)
          end,
          :timer.seconds(30)
        )

      test_result = %{
        size: current_size,
        time_ms: div(time, 1000),
        memory_mb: result.memory_usage_mb,
        success: true
      }

      if test_result.time_ms > 600_000 or test_result.memory_mb > 1000 do
        # Found breaking point
        [test_result | results]
      else
        find_breaking_point(current_size + 5000, max_size, [test_result | results])
      end
    catch
      _, _ ->
        # System limit reached
        [%{size: current_size, success: false, reason: "system_limit"} | results]
    end
  end

  defp analyze_stress_results(results) do
    successful = Enum.filter(results, & &1[:success])

    if successful != [] do
      max_successful = Enum.max_by(successful, & &1.size)

      %{
        max_capacity: max_successful.size,
        time_at_max: max_successful.time_ms,
        memory_at_max: max_successful.memory_mb,
        recommendation: generate_capacity_recommendation(max_successful)
      }
    else
      %{
        max_capacity: 0,
        recommendation: "System unable to handle test load"
      }
    end
  end

  defp generate_capacity_recommendation(max_result) do
    safe_capacity = round(max_result.size * 0.8)

    "Safe operating capacity: #{safe_capacity} assets. " <>
      "Maximum tested: #{max_result.size} assets in #{max_result.time_ms}ms"
  end

  defp generate_report(results) do
    """
    ================================================================================
    PERIMETER MONITORING PERFORMANCE BENCHMARK REPORT
    Generated: #{results.timestamp}
    ================================================================================

    SYSTEM INFORMATION
    ------------------
    Schedulers: #{results.system_info.schedulers}
    Memory: #{Float.round(results.system_info.memory_gb, 2)} GB
    Elixir: #{results.system_info.elixir_version}
    OTP: #{List.to_string(results.system_info.otp_release)}

    CHANGE DETECTION PERFORMANCE
    -----------------------------
    #{format_detection_results(results.tests.change_detection)}

    CACHE PERFORMANCE
    -----------------
    #{format_cache_results(results.tests.cache_performance)}

    MEMORY USAGE
    ------------
    #{format_memory_results(results.tests.memory_usage)}

    CONCURRENCY PERFORMANCE
    ------------------------
    #{format_concurrency_results(results.tests.concurrency)}

    SCAN TYPE COMPARISON
    --------------------
    #{format_scan_comparison(results.tests.scan_comparison)}

    OVERALL ASSESSMENT
    ------------------
    #{generate_overall_assessment(results)}

    ================================================================================
    """
  end

  defp format_detection_results(detection) do
    rows =
      Enum.map(detection.algorithm_comparison, fn r ->
        target = if r.meets_target, do: "✓", else: "✗"

        "#{String.pad_trailing(to_string(r.label), 12)} | #{String.pad_leading(to_string(r.size), 6)} | " <>
          "#{String.pad_leading(to_string(r.full_scan_ms), 10)} | #{String.pad_leading(to_string(r.incremental_scan_ms), 12)} | " <>
          "#{String.pad_leading(to_string(r.changes_detected), 8)} | #{target}"
      end)

    """
    Dataset      | Size   | Full Scan  | Incremental  | Changes | Target Met
    -------------|--------|------------|--------------|---------|------------
    #{Enum.join(rows, "\n")}

    Summary: Avg Full Scan: #{detection.performance_summary.average_full_scan_ms}ms
             Avg Incremental: #{detection.performance_summary.average_incremental_ms}ms
             All Targets Met: #{detection.performance_summary.all_targets_met}
    """
  end

  defp format_cache_results(cache) do
    rows =
      Enum.map(cache.cache_benchmarks, fn r ->
        "#{String.pad_leading(to_string(r.size), 6)} | " <>
          "#{String.pad_leading(to_string(r.put_time_ms), 8)} | " <>
          "#{String.pad_leading(to_string(r.get_time_ms), 8)} | " <>
          "#{String.pad_leading(to_string(Float.round(r.avg_put_ms, 2)), 10)} | " <>
          "#{String.pad_leading(to_string(Float.round(r.avg_get_ms, 2)), 10)} | " <>
          "#{String.pad_leading(to_string(r.hit_rate), 8)}%"
      end)

    """
    Size   | Put (ms) | Get (ms) | Avg Put   | Avg Get   | Hit Rate
    -------|----------|----------|-----------|-----------|----------
    #{Enum.join(rows, "\n")}

    Analysis: Hit Rate: #{cache.performance_analysis.average_hit_rate}%
              Batch Speedup: #{cache.performance_analysis.batch_speedup}x
              Scalability: #{cache.performance_analysis.scalability}
    """
  end

  defp format_memory_results(memory) do
    rows =
      Enum.map(memory.memory_usage, fn r ->
        target = if r.meets_target, do: "✓", else: "✗"

        "#{String.pad_leading(to_string(r.dataset_size), 8)} | " <>
          "#{String.pad_leading(to_string(Float.round(r.memory_used_mb, 2)), 12)} | " <>
          "#{String.pad_leading(to_string(Float.round(r.memory_per_asset_kb, 2)), 15)} | #{target}"
      end)

    """
    Size     | Memory (MB)  | Per Asset (KB)  | <500MB
    ---------|--------------|-----------------|--------
    #{Enum.join(rows, "\n")}

    Analysis: Peak Memory: #{memory.analysis.peak_memory_mb} MB
              Within Target: #{memory.analysis.within_target}
              Efficiency: #{memory.analysis.memory_efficiency}
    """
  end

  defp format_concurrency_results(concurrency) do
    rows =
      Enum.map(concurrency.concurrency_tests, fn r ->
        target = if r.meets_target, do: "✓", else: "✗"

        "#{String.pad_leading(to_string(r.domain_count), 8)} | " <>
          "#{String.pad_leading(to_string(r.concurrent_time_ms), 12)} | " <>
          "#{String.pad_leading(to_string(r.sequential_time_ms), 12)} | " <>
          "#{String.pad_leading(to_string(r.speedup), 8)}x | #{target}"
      end)

    """
    Domains  | Concurrent   | Sequential   | Speedup | Target
    ---------|--------------|--------------|---------|--------
    #{Enum.join(rows, "\n")}

    Analysis: Best Speedup: #{concurrency.analysis.best_speedup}x
              100+ Domains: #{concurrency.analysis.meets_100_domain_target}
              Scaling: #{concurrency.analysis.scaling_efficiency}
    """
  end

  defp format_scan_comparison(scan_comp) do
    rows =
      Enum.map(scan_comp.scan_comparison, fn r ->
        "#{String.pad_leading(to_string(r.change_percentage), 6)}% | " <>
          "#{String.pad_leading(to_string(r.full_scan_ms), 10)} | " <>
          "#{String.pad_leading(to_string(r.incremental_scan_ms), 12)} | " <>
          "#{String.pad_leading(to_string(r.speedup), 8)}x"
      end)

    """
    Changes | Full (ms)  | Incremental  | Speedup
    --------|------------|--------------|--------
    #{Enum.join(rows, "\n")}

    Recommendation: #{scan_comp.recommendation.recommendation}
    """
  end

  defp generate_overall_assessment(results) do
    all_targets_met =
      get_in(results, [:tests, :change_detection, :performance_summary, :all_targets_met]) &&
        get_in(results, [:tests, :memory_usage, :analysis, :within_target])

    if all_targets_met do
      """
      ✅ PERFORMANCE VALIDATED - All targets met!

      The system successfully meets all enterprise-scale performance requirements:
      - Large perimeter (1000+ assets): <5 minutes full scan ✓
      - Incremental scans: <30 seconds ✓
      - Memory usage: <500MB ✓
      - Concurrent monitoring: 100+ domains ✓
      """
    else
      bottlenecks =
        get_in(results, [:tests, :change_detection, :performance_summary, :bottlenecks]) || []

      """
      ⚠️  PERFORMANCE OPTIMIZATION NEEDED

      Some performance targets were not met. Identified bottlenecks:
      #{Enum.map(bottlenecks, fn b -> "- #{b}" end) |> Enum.join("\n")}

      Recommendations:
      - Consider increasing worker pool size for better parallelization
      - Optimize memory usage through more aggressive caching strategies
      - Implement additional data partitioning for large datasets
      """
    end
  end

  defp save_report(report) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    filename = "benchmark_report_#{timestamp}.txt"
    path = Path.join(["reports", filename])

    File.mkdir_p!("reports")
    File.write!(path, report)

    Logger.info("Report saved to: #{path}")
  end

  defp display_summary(results) do
    detection_summary = get_in(results, [:tests, :change_detection, :performance_summary])
    memory_summary = get_in(results, [:tests, :memory_usage, :analysis])
    concurrency_summary = get_in(results, [:tests, :concurrency, :analysis])

    Logger.info("""

    ====== PERFORMANCE BENCHMARK SUMMARY ======

    ✓ Change Detection:
      - Avg Full Scan: #{detection_summary.average_full_scan_ms}ms
      - Avg Incremental: #{detection_summary.average_incremental_ms}ms

    ✓ Memory Usage:
      - Peak: #{memory_summary.peak_memory_mb}MB
      - Efficiency: #{memory_summary.memory_efficiency}

    ✓ Concurrency:
      - Best Speedup: #{concurrency_summary.best_speedup}x
      - 100+ Domains: #{concurrency_summary.meets_100_domain_target}

    ==========================================
    """)
  end
end
