defmodule Sparkline.Perimeter.Risk.Benchmark do
  @moduledoc """
  Performance benchmarking suite for risk calculation system.

  Validates that the system meets the specified performance targets:
  - Single domain: <2 seconds
  - Batch (100 domains): <60 seconds
  - Concurrent users: 50+ simultaneous
  - Memory usage: <100MB per assessment
  """

  require Logger

  alias Sparkline.Perimeter.Risk.UnifiedScorer
  # Performance tracking module for metrics
  # alias Sparkline.Perimeter.Risk.Performance
  alias Sparkline.Perimeter.Risk.EvidenceCache
  alias Sparkline.Perimeter.Risk.WorkerPool

  @single_domain_target_ms 2_000
  @batch_100_target_ms 60_000
  @concurrent_users_target 50
  @memory_per_assessment_mb 100

  @doc """
  Run complete benchmark suite and generate report.
  """
  def run_all do
    Logger.info("Starting comprehensive risk assessment benchmark suite...")

    results = %{
      timestamp: DateTime.utc_now(),
      single_domain: benchmark_single_domain(),
      batch_processing: benchmark_batch_processing(),
      concurrent_users: benchmark_concurrent_users(),
      memory_usage: benchmark_memory_usage(),
      cache_performance: benchmark_cache_performance(),
      worker_pool: benchmark_worker_pool(),
      incremental_updates: benchmark_incremental_updates()
    }

    generate_report(results)
    validate_targets(results)
  end

  @doc """
  Benchmark single domain risk calculation.
  """
  def benchmark_single_domain do
    Logger.info("Benchmarking single domain risk calculation...")

    iterations = 100
    domains = for i <- 1..iterations, do: "benchmark-single-#{i}.com"

    results =
      Enum.map(domains, fn domain ->
        {time_us, {:ok, _}} =
          :timer.tc(fn ->
            UnifiedScorer.calculate_risk(domain, use_cache: false)
          end)

        # Convert to milliseconds
        time_us / 1_000
      end)

    %{
      iterations: iterations,
      avg_ms: Enum.sum(results) / iterations,
      min_ms: Enum.min(results),
      max_ms: Enum.max(results),
      p50_ms: percentile(results, 50),
      p95_ms: percentile(results, 95),
      p99_ms: percentile(results, 99),
      target_ms: @single_domain_target_ms,
      passed: percentile(results, 95) < @single_domain_target_ms
    }
  end

  @doc """
  Benchmark batch processing of 100 domains.
  """
  def benchmark_batch_processing do
    Logger.info("Benchmarking batch processing (100 domains)...")

    test_runs = 5

    results =
      for run <- 1..test_runs do
        domains = for i <- 1..100, do: "batch-#{run}-#{i}.com"

        {time_us, {:ok, result}} =
          :timer.tc(fn ->
            UnifiedScorer.batch_calculate_risk(domains)
          end)

        %{
          time_ms: time_us / 1_000,
          success_rate: result.success_rate,
          successes: length(result.successes),
          failures: length(result.failures)
        }
      end

    times = Enum.map(results, & &1.time_ms)

    %{
      test_runs: test_runs,
      avg_ms: Enum.sum(times) / test_runs,
      min_ms: Enum.min(times),
      max_ms: Enum.max(times),
      avg_success_rate: Enum.sum(Enum.map(results, & &1.success_rate)) / test_runs,
      target_ms: @batch_100_target_ms,
      passed: Enum.max(times) < @batch_100_target_ms
    }
  end

  @doc """
  Benchmark concurrent user handling.
  """
  def benchmark_concurrent_users do
    Logger.info("Benchmarking concurrent users (#{@concurrent_users_target} simultaneous)...")

    concurrent_users = @concurrent_users_target
    requests_per_user = 5

    start_time = System.monotonic_time(:millisecond)

    results =
      1..concurrent_users
      |> Task.async_stream(
        fn user_id ->
          user_results =
            for request_id <- 1..requests_per_user do
              domain = "concurrent-#{user_id}-#{request_id}.com"

              case UnifiedScorer.calculate_risk(domain) do
                {:ok, _} -> :success
                error -> error
              end
            end

          %{
            user_id: user_id,
            successes: Enum.count(user_results, &(&1 == :success)),
            failures: requests_per_user - Enum.count(user_results, &(&1 == :success))
          }
        end,
        max_concurrency: concurrent_users,
        timeout: :timer.minutes(2)
      )
      |> Enum.map(fn {:ok, result} -> result end)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    total_requests = concurrent_users * requests_per_user
    total_successes = Enum.sum(Enum.map(results, & &1.successes))
    success_rate = total_successes / total_requests * 100

    %{
      concurrent_users: concurrent_users,
      requests_per_user: requests_per_user,
      total_requests: total_requests,
      total_successes: total_successes,
      success_rate: success_rate,
      total_time_ms: total_time,
      avg_latency_ms: total_time / total_requests,
      requests_per_second: total_requests / total_time * 1000,
      target_concurrent_users: @concurrent_users_target,
      passed: success_rate > 95.0 && concurrent_users >= @concurrent_users_target
    }
  end

  @doc """
  Benchmark memory usage per assessment.
  """
  def benchmark_memory_usage do
    Logger.info("Benchmarking memory usage...")

    # Force garbage collection to get baseline
    :erlang.garbage_collect()
    _baseline_memory = :erlang.memory(:total)

    # Run 10 assessments
    domains = for i <- 1..10, do: "memory-test-#{i}.com"

    results =
      Enum.map(domains, fn domain ->
        :erlang.garbage_collect()
        before_memory = :erlang.memory(:total)

        {:ok, _} = UnifiedScorer.calculate_risk(domain, use_cache: false)

        :erlang.garbage_collect()
        after_memory = :erlang.memory(:total)

        # Convert to MB
        (after_memory - before_memory) / 1_048_576
      end)

    %{
      samples: length(results),
      avg_mb: Enum.sum(results) / length(results),
      min_mb: Enum.min(results),
      max_mb: Enum.max(results),
      p95_mb: percentile(results, 95),
      target_mb: @memory_per_assessment_mb,
      passed: percentile(results, 95) < @memory_per_assessment_mb
    }
  end

  @doc """
  Benchmark cache performance.
  """
  def benchmark_cache_performance do
    Logger.info("Benchmarking cache performance...")

    domain = "cache-benchmark.com"

    # Warm up cache
    {:ok, _original} = UnifiedScorer.calculate_risk(domain, use_cache: true)

    # Benchmark cache hits
    iterations = 1000

    {cache_time_us, _} =
      :timer.tc(fn ->
        for _ <- 1..iterations do
          UnifiedScorer.calculate_risk(domain, use_cache: true)
        end
      end)

    # Benchmark without cache
    EvidenceCache.clear_all()

    {no_cache_time_us, _} =
      :timer.tc(fn ->
        # Fewer iterations for non-cached
        for _ <- 1..10 do
          UnifiedScorer.calculate_risk(domain, use_cache: false)
        end
      end)

    cache_ms = cache_time_us / 1_000 / iterations
    no_cache_ms = no_cache_time_us / 1_000 / 10
    speedup = no_cache_ms / cache_ms

    # Get cache stats
    cache_stats = EvidenceCache.stats()

    %{
      cache_hit_ms: cache_ms,
      no_cache_ms: no_cache_ms,
      speedup: speedup,
      hit_rate: cache_stats.hit_rate,
      cache_size_mb: cache_stats.size_mb,
      # Cache should be at least 10x faster
      passed: speedup > 10.0
    }
  end

  @doc """
  Benchmark worker pool performance.
  """
  def benchmark_worker_pool do
    Logger.info("Benchmarking worker pool...")

    tasks =
      for i <- 1..200 do
        fn -> UnifiedScorer.calculate_risk("worker-pool-#{i}.com") end
      end

    {pool_time_us, _pool_results} =
      :timer.tc(fn ->
        WorkerPool.parallel_execute(tasks)
      end)

    # Compare with sequential execution
    {seq_time_us, _seq_results} =
      :timer.tc(fn ->
        # Sample for sequential
        Enum.map(Enum.take(tasks, 20), & &1.())
      end)

    pool_time_ms = pool_time_us / 1_000
    # Project for 200 tasks
    seq_time_ms_projected = seq_time_us / 1_000 * 10

    pool_metrics = WorkerPool.get_pool_metrics()

    %{
      tasks_count: length(tasks),
      pool_time_ms: pool_time_ms,
      sequential_time_projected_ms: seq_time_ms_projected,
      speedup: seq_time_ms_projected / pool_time_ms,
      pool_size: pool_metrics.pool_size,
      active_workers: pool_metrics.active_workers,
      passed: pool_time_ms < seq_time_ms_projected
    }
  end

  @doc """
  Benchmark incremental update performance.
  """
  def benchmark_incremental_updates do
    Logger.info("Benchmarking incremental updates...")

    domain = "incremental-benchmark.com"

    # Initial calculation
    {:ok, _initial} = UnifiedScorer.calculate_risk(domain, use_cache: true)

    # Benchmark incremental updates
    iterations = 100

    {incremental_time_us, _} =
      :timer.tc(fn ->
        for _i <- 1..iterations do
          updated_evidence = %{
            ssl_certificate: {:valid, :rand.uniform()},
            uptime: {:percentage, 95 + :rand.uniform() * 4}
          }

          UnifiedScorer.incremental_update(domain, updated_evidence)
        end
      end)

    # Compare with full recalculation
    {full_time_us, _} =
      :timer.tc(fn ->
        for _ <- 1..iterations do
          UnifiedScorer.calculate_risk(domain, use_cache: false)
        end
      end)

    incremental_ms = incremental_time_us / 1_000 / iterations
    full_ms = full_time_us / 1_000 / iterations
    speedup = full_ms / incremental_ms

    %{
      iterations: iterations,
      incremental_ms: incremental_ms,
      full_recalc_ms: full_ms,
      speedup: speedup,
      # Incremental should be at least 2x faster
      passed: speedup > 2.0
    }
  end

  # Helper functions

  defp percentile([], _), do: 0

  defp percentile(values, p) do
    sorted = Enum.sort(values)
    index = round(length(sorted) * p / 100) - 1
    Enum.at(sorted, max(0, index))
  end

  defp generate_report(results) do
    IO.puts("""

    ================================================================================
    RISK ASSESSMENT SYSTEM PERFORMANCE BENCHMARK REPORT
    ================================================================================
    Timestamp: #{results.timestamp}

    1. SINGLE DOMAIN PERFORMANCE
    --------------------------------------------------------------------------------
    Target: <#{@single_domain_target_ms}ms
    Average: #{Float.round(results.single_domain.avg_ms, 2)}ms
    P95: #{Float.round(results.single_domain.p95_ms, 2)}ms
    P99: #{Float.round(results.single_domain.p99_ms, 2)}ms
    Status: #{if results.single_domain.passed, do: "✅ PASSED", else: "❌ FAILED"}

    2. BATCH PROCESSING (100 domains)
    --------------------------------------------------------------------------------
    Target: <#{@batch_100_target_ms}ms
    Average: #{Float.round(results.batch_processing.avg_ms, 2)}ms
    Maximum: #{Float.round(results.batch_processing.max_ms, 2)}ms
    Success Rate: #{Float.round(results.batch_processing.avg_success_rate * 100, 2)}%
    Status: #{if results.batch_processing.passed, do: "✅ PASSED", else: "❌ FAILED"}

    3. CONCURRENT USERS
    --------------------------------------------------------------------------------
    Target: #{@concurrent_users_target}+ simultaneous users
    Tested: #{results.concurrent_users.concurrent_users} users
    Success Rate: #{Float.round(results.concurrent_users.success_rate, 2)}%
    Requests/Second: #{Float.round(results.concurrent_users.requests_per_second, 2)}
    Status: #{if results.concurrent_users.passed, do: "✅ PASSED", else: "❌ FAILED"}

    4. MEMORY USAGE
    --------------------------------------------------------------------------------
    Target: <#{@memory_per_assessment_mb}MB per assessment
    Average: #{Float.round(results.memory_usage.avg_mb, 2)}MB
    P95: #{Float.round(results.memory_usage.p95_mb, 2)}MB
    Maximum: #{Float.round(results.memory_usage.max_mb, 2)}MB
    Status: #{if results.memory_usage.passed, do: "✅ PASSED", else: "❌ FAILED"}

    5. CACHE PERFORMANCE
    --------------------------------------------------------------------------------
    Cache Hit: #{Float.round(results.cache_performance.cache_hit_ms, 3)}ms
    No Cache: #{Float.round(results.cache_performance.no_cache_ms, 2)}ms
    Speedup: #{Float.round(results.cache_performance.speedup, 1)}x
    Hit Rate: #{Float.round(results.cache_performance.hit_rate, 2)}%
    Status: #{if results.cache_performance.passed, do: "✅ PASSED", else: "❌ FAILED"}

    6. WORKER POOL
    --------------------------------------------------------------------------------
    Tasks: #{results.worker_pool.tasks_count}
    Pool Time: #{Float.round(results.worker_pool.pool_time_ms, 2)}ms
    Sequential (projected): #{Float.round(results.worker_pool.sequential_time_projected_ms, 2)}ms
    Speedup: #{Float.round(results.worker_pool.speedup, 1)}x
    Status: #{if results.worker_pool.passed, do: "✅ PASSED", else: "❌ FAILED"}

    7. INCREMENTAL UPDATES
    --------------------------------------------------------------------------------
    Incremental: #{Float.round(results.incremental_updates.incremental_ms, 3)}ms
    Full Recalc: #{Float.round(results.incremental_updates.full_recalc_ms, 2)}ms
    Speedup: #{Float.round(results.incremental_updates.speedup, 1)}x
    Status: #{if results.incremental_updates.passed, do: "✅ PASSED", else: "❌ FAILED"}

    ================================================================================
    """)

    results
  end

  defp validate_targets(results) do
    all_passed =
      results.single_domain.passed &&
        results.batch_processing.passed &&
        results.concurrent_users.passed &&
        results.memory_usage.passed &&
        results.cache_performance.passed &&
        results.worker_pool.passed &&
        results.incremental_updates.passed

    if all_passed do
      Logger.info("""

      🎉 ALL PERFORMANCE TARGETS MET! 🎉

      The risk assessment system meets or exceeds all specified performance requirements:
      ✅ Single domain: <2 seconds
      ✅ Batch (100 domains): <60 seconds
      ✅ Concurrent users: 50+ simultaneous
      ✅ Memory usage: <100MB per assessment

      System is PRODUCTION READY for enterprise-scale deployment.
      """)
    else
      Logger.warning("""

      ⚠️  SOME PERFORMANCE TARGETS NOT MET ⚠️

      Review the report above and optimize the failing components.
      Focus on the bottlenecks identified in the detailed metrics.
      """)
    end

    all_passed
  end
end
