defmodule BenchmarkTest.MyceliumPerformanceBenchmarkTest do
  @moduledoc """
  Performance benchmark tests for Mycelium pattern propagation.

  Validates performance characteristics:
  - Pattern propagation throughput (target: >1000 patterns/sec)
  - Cross-domain latency (target: <20ms)
  - Memory usage profiling
  - Concurrent propagation efficiency

  ## Performance Targets

  | Operation | Target | Threshold |
  |-----------|--------|-----------|
  | Single propagation | <5ms | <10ms |
  | Batch propagation (100) | <200ms | <500ms |
  | Pattern discovery | <50ms | <100ms |
  | Conflict resolution | <1ms | <5ms |
  | Memory per pattern | <10KB | <50KB |
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Propagator

  @moduletag :benchmark
  @moduletag timeout: 300_000  # 5 minutes

  # Performance targets
  @single_propagation_target_ms 5
  @batch_propagation_target_ms 200
  @pattern_discovery_target_ms 50
  @conflict_resolution_target_ms 1
  @throughput_target_ops_per_sec 1000
  @memory_per_pattern_target_kb 10

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]
  @warmup_iterations 10
  @benchmark_iterations 100

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp create_test_pattern(domain \\ :osint, opts \\ []) do
    index = Keyword.get(opts, :index, :rand.uniform(100_000))

    %{
      domain: domain,
      agent_id: "#{domain}-benchmark-agent-#{index}",
      success_metrics: %{
        accuracy: 0.7 + :rand.uniform() * 0.3,
        processing_time_ms: 100 + :rand.uniform(2000),
        efficiency: 0.7 + :rand.uniform() * 0.3
      },
      context: %{
        pattern_type: Enum.random([:optimization, :coordination, :intelligence]),
        discovered_at: DateTime.utc_now(),
        benchmark: true
      },
      fingerprint: "benchmark-pattern-#{domain}-#{index}"
    }
  end

  defp measure_time(fun) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration_us = end_time - start_time
    {result, duration_us}
  end

  defp run_benchmark(name, fun, iterations \\ @benchmark_iterations) do
    # Warmup
    for _ <- 1..@warmup_iterations, do: fun.()

    # Benchmark
    measurements = for _ <- 1..iterations do
      {_result, duration_us} = measure_time(fun)
      duration_us
    end

    sorted = Enum.sort(measurements)

    %{
      name: name,
      iterations: iterations,
      min_us: Enum.min(sorted),
      max_us: Enum.max(sorted),
      avg_us: div(Enum.sum(sorted), iterations),
      median_us: Enum.at(sorted, div(iterations, 2)),
      p95_us: Enum.at(sorted, div(iterations * 95, 100)),
      p99_us: Enum.at(sorted, div(iterations * 99, 100))
    }
  end

  defp format_duration(microseconds) when microseconds < 1_000 do
    "#{microseconds}us"
  end

  defp format_duration(microseconds) when microseconds < 1_000_000 do
    "#{Float.round(microseconds / 1_000, 2)}ms"
  end

  defp format_duration(microseconds) do
    "#{Float.round(microseconds / 1_000_000, 2)}s"
  end

  defp print_benchmark_result(stats) do
    IO.puts("")
    IO.puts("  #{stats.name}")
    IO.puts("    Iterations: #{stats.iterations}")
    IO.puts("    Min: #{format_duration(stats.min_us)}")
    IO.puts("    Avg: #{format_duration(stats.avg_us)}")
    IO.puts("    Median: #{format_duration(stats.median_us)}")
    IO.puts("    P95: #{format_duration(stats.p95_us)}")
    IO.puts("    P99: #{format_duration(stats.p99_us)}")
    IO.puts("    Max: #{format_duration(stats.max_us)}")
  end

  # ============================================================================
  # Single Operation Benchmarks
  # ============================================================================

  describe "single operation benchmarks" do
    @tag :benchmark
    test "single pattern propagation latency" do
      pattern = create_test_pattern(:osint)
      target_domains = [:nabla]

      stats = run_benchmark("Single Pattern Propagation", fn ->
        {:ok, _results} = Propagator.propagate_patterns([pattern], target_domains,
          emit_telemetry: false
        )
      end)

      print_benchmark_result(stats)

      # Verify performance target
      target_us = @single_propagation_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target #{format_duration(target_us)}"
    end

    @tag :benchmark
    test "pattern adaptation latency" do
      pattern = create_test_pattern(:osint)

      stats = run_benchmark("Pattern Adaptation", fn ->
        {:ok, _adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)
      end)

      print_benchmark_result(stats)

      # Adaptation should be very fast
      assert stats.p99_us < 1_000,  # 1ms
        "P99 latency #{format_duration(stats.p99_us)} exceeds 1ms target"
    end

    @tag :benchmark
    test "conflict resolution latency" do
      existing_pattern = create_test_pattern(:osint, index: 1)
      incoming_pattern = create_test_pattern(:osint, index: 2)

      stats = run_benchmark("Conflict Resolution", fn ->
        {:ok, _resolved} = Propagator.resolve_conflict(existing_pattern, incoming_pattern, :merge)
      end)

      print_benchmark_result(stats)

      target_us = @conflict_resolution_target_ms * 1_000
      assert stats.p99_us < target_us * 5,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target #{format_duration(target_us)}"
    end

    @tag :benchmark
    test "pattern discovery latency" do
      stats = run_benchmark("Pattern Discovery", fn ->
        {:ok, _patterns} = Propagator.discover_patterns(:osint, limit: 10)
      end)

      print_benchmark_result(stats)

      target_us = @pattern_discovery_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target #{format_duration(target_us)}"
    end
  end

  # ============================================================================
  # Batch Operation Benchmarks
  # ============================================================================

  describe "batch operation benchmarks" do
    @tag :benchmark
    test "batch propagation throughput (100 patterns)" do
      patterns = Enum.map(1..100, fn i -> create_test_pattern(:osint, index: i) end)
      target_domains = [:nabla, :catch]

      stats = run_benchmark("Batch Propagation (100 patterns)", fn ->
        {:ok, _results} = Propagator.propagate_patterns(patterns, target_domains,
          emit_telemetry: false
        )
      end, 20)  # Fewer iterations for batch

      print_benchmark_result(stats)

      target_us = @batch_propagation_target_ms * 1_000
      assert stats.p99_us < target_us * 2.5,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target #{format_duration(target_us)}"

      # Calculate throughput
      throughput = 100 * 2 * 1_000_000 / stats.avg_us  # patterns * domains per second
      IO.puts("    Throughput: #{Float.round(throughput, 0)} propagations/sec")

      assert throughput > @throughput_target_ops_per_sec / 2,
        "Throughput #{throughput} below minimum target"
    end

    @tag :benchmark
    test "multi-domain propagation latency" do
      pattern = create_test_pattern(:osint)
      all_other_domains = Enum.reject(@domains, &(&1 == :osint))

      stats = run_benchmark("Multi-Domain Propagation (6 domains)", fn ->
        {:ok, _results} = Propagator.propagate_patterns([pattern], all_other_domains,
          emit_telemetry: false
        )
      end)

      print_benchmark_result(stats)

      # Should scale reasonably with domain count
      per_domain_latency = stats.avg_us / length(all_other_domains)
      IO.puts("    Per-domain latency: #{format_duration(round(per_domain_latency))}")

      assert per_domain_latency < 10_000,  # 10ms per domain max
        "Per-domain latency too high"
    end

    @tag :benchmark
    test "large batch propagation (500 patterns)" do
      patterns = Enum.map(1..500, fn i -> create_test_pattern(:osint, index: i) end)
      target_domains = [:nabla]

      stats = run_benchmark("Large Batch Propagation (500 patterns)", fn ->
        {:ok, _results} = Propagator.propagate_patterns(patterns, target_domains,
          emit_telemetry: false
        )
      end, 10)

      print_benchmark_result(stats)

      # Calculate throughput
      throughput = 500 * 1_000_000 / stats.avg_us
      IO.puts("    Throughput: #{Float.round(throughput, 0)} patterns/sec")

      assert throughput > @throughput_target_ops_per_sec / 2,
        "Throughput #{throughput} below minimum target"
    end
  end

  # ============================================================================
  # Memory Benchmarks
  # ============================================================================

  describe "memory benchmarks" do
    @tag :benchmark
    test "memory usage per pattern" do
      # Force GC before measurement
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Create and propagate patterns
      pattern_count = 100
      patterns = Enum.map(1..pattern_count, fn i ->
        create_test_pattern(:osint, index: i)
      end)

      {:ok, results} = Propagator.propagate_patterns(patterns, [:nabla],
        emit_telemetry: false
      )

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase = final_memory - initial_memory
      memory_per_pattern = div(memory_increase, pattern_count)
      memory_per_pattern_kb = memory_per_pattern / 1024

      IO.puts("")
      IO.puts("  Memory Usage (#{pattern_count} patterns)")
      IO.puts("    Total increase: #{div(memory_increase, 1024)}KB")
      IO.puts("    Per pattern: #{Float.round(memory_per_pattern_kb, 2)}KB")
      IO.puts("    Results count: #{length(results)}")

      # Verify memory target
      assert memory_per_pattern_kb < @memory_per_pattern_target_kb * 5,
        "Memory per pattern #{memory_per_pattern_kb}KB exceeds target"
    end

    @tag :benchmark
    test "memory stability under repeated operations" do
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Perform many operations
      for _ <- 1..100 do
        pattern = create_test_pattern(:osint)
        {:ok, _} = Propagator.propagate_patterns([pattern], [:nabla], emit_telemetry: false)
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase_mb = (final_memory - initial_memory) / (1024 * 1024)

      IO.puts("")
      IO.puts("  Memory Stability (100 operations)")
      IO.puts("    Memory increase: #{Float.round(memory_increase_mb, 2)}MB")

      # Should not grow excessively
      assert memory_increase_mb < 50,
        "Memory grew by #{memory_increase_mb}MB, possible leak"
    end
  end

  # ============================================================================
  # Concurrent Operation Benchmarks
  # ============================================================================

  describe "concurrent operation benchmarks" do
    @tag :benchmark
    test "concurrent propagation performance" do
      concurrency = 10
      patterns_per_task = 10

      {results, duration_us} = measure_time(fn ->
        tasks = for i <- 1..concurrency do
          Task.async(fn ->
            patterns = Enum.map(1..patterns_per_task, fn j ->
              create_test_pattern(:osint, index: i * 1000 + j)
            end)

            {:ok, results} = Propagator.propagate_patterns(patterns, [:nabla],
              emit_telemetry: false
            )

            length(results)
          end)
        end

        Task.await_many(tasks, 30_000)
      end)

      total_propagations = Enum.sum(results)
      throughput = total_propagations * 1_000_000 / duration_us

      IO.puts("")
      IO.puts("  Concurrent Propagation (#{concurrency} tasks)")
      IO.puts("    Total propagations: #{total_propagations}")
      IO.puts("    Duration: #{format_duration(duration_us)}")
      IO.puts("    Throughput: #{Float.round(throughput, 0)} ops/sec")

      assert throughput > @throughput_target_ops_per_sec,
        "Concurrent throughput #{throughput} below target #{@throughput_target_ops_per_sec}"
    end

    @tag :benchmark
    test "concurrent conflict resolution" do
      concurrency = 20

      {_results, duration_us} = measure_time(fn ->
        tasks = for i <- 1..concurrency do
          Task.async(fn ->
            existing = create_test_pattern(:osint, index: i)
            incoming = create_test_pattern(:osint, index: i + 1000)

            for _ <- 1..50 do
              {:ok, _} = Propagator.resolve_conflict(existing, incoming, :merge)
            end
          end)
        end

        Task.await_many(tasks, 30_000)
      end)

      total_operations = concurrency * 50
      throughput = total_operations * 1_000_000 / duration_us

      IO.puts("")
      IO.puts("  Concurrent Conflict Resolution (#{concurrency} tasks)")
      IO.puts("    Total operations: #{total_operations}")
      IO.puts("    Duration: #{format_duration(duration_us)}")
      IO.puts("    Throughput: #{Float.round(throughput, 0)} ops/sec")

      # Conflict resolution should be very fast
      assert throughput > 10_000,
        "Conflict resolution throughput too low"
    end
  end

  # ============================================================================
  # Scaling Benchmarks
  # ============================================================================

  describe "scaling benchmarks" do
    @tag :benchmark
    test "linear scaling with pattern count" do
      counts = [10, 50, 100, 200]

      results = for count <- counts do
        patterns = Enum.map(1..count, fn i -> create_test_pattern(:osint, index: i) end)

        {_, duration_us} = measure_time(fn ->
          {:ok, _} = Propagator.propagate_patterns(patterns, [:nabla], emit_telemetry: false)
        end)

        %{count: count, duration_us: duration_us, per_pattern_us: duration_us / count}
      end

      IO.puts("")
      IO.puts("  Linear Scaling Analysis")

      for result <- results do
        IO.puts("    #{result.count} patterns: #{format_duration(result.duration_us)} (#{format_duration(round(result.per_pattern_us))}/pattern)")
      end

      # Check that per-pattern time doesn't grow too much
      first_per_pattern = hd(results).per_pattern_us
      last_per_pattern = List.last(results).per_pattern_us

      scaling_factor = last_per_pattern / first_per_pattern
      IO.puts("    Scaling factor (#{hd(counts)} -> #{List.last(counts)}): #{Float.round(scaling_factor, 2)}x")

      # Should be close to linear (factor < 2x)
      assert scaling_factor < 3.0,
        "Non-linear scaling detected: #{scaling_factor}x"
    end

    @tag :benchmark
    test "domain count scaling" do
      pattern = create_test_pattern(:osint)
      domain_counts = [1, 2, 4, 6]

      results = for count <- domain_counts do
        targets = Enum.take(Enum.reject(@domains, &(&1 == :osint)), count)

        {_, duration_us} = measure_time(fn ->
          {:ok, _} = Propagator.propagate_patterns([pattern], targets, emit_telemetry: false)
        end)

        %{domains: count, duration_us: duration_us, per_domain_us: duration_us / count}
      end

      IO.puts("")
      IO.puts("  Domain Scaling Analysis")

      for result <- results do
        IO.puts("    #{result.domains} domains: #{format_duration(result.duration_us)} (#{format_duration(round(result.per_domain_us))}/domain)")
      end

      # Should scale linearly with domain count
      first_per_domain = hd(results).per_domain_us
      last_per_domain = List.last(results).per_domain_us

      scaling_factor = last_per_domain / first_per_domain
      IO.puts("    Scaling factor: #{Float.round(scaling_factor, 2)}x")

      assert scaling_factor < 2.0,
        "Non-linear domain scaling: #{scaling_factor}x"
    end
  end

  # ============================================================================
  # Summary Report
  # ============================================================================

  describe "benchmark summary" do
    @tag :benchmark
    test "generate performance report" do
      IO.puts("")
      IO.puts("=" |> String.duplicate(60))
      IO.puts("MYCELIUM PERFORMANCE BENCHMARK SUMMARY")
      IO.puts("=" |> String.duplicate(60))
      IO.puts("")
      IO.puts("Performance Targets:")
      IO.puts("  - Single propagation: <#{@single_propagation_target_ms}ms (P99)")
      IO.puts("  - Batch propagation (100): <#{@batch_propagation_target_ms}ms (P99)")
      IO.puts("  - Pattern discovery: <#{@pattern_discovery_target_ms}ms (P99)")
      IO.puts("  - Conflict resolution: <#{@conflict_resolution_target_ms}ms (P99)")
      IO.puts("  - Throughput: >#{@throughput_target_ops_per_sec} ops/sec")
      IO.puts("  - Memory per pattern: <#{@memory_per_pattern_target_kb}KB")
      IO.puts("")
      IO.puts("=" |> String.duplicate(60))

      # This test always passes, it's for documentation
      assert true
    end
  end
end
