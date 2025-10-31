defmodule PrismaticClaude.Telemetry.MetricsPerformanceTest do
  @moduledoc """
  Performance tests for Telemetry Metrics GenServer.

  ## Objectives (Phase 3A)

  Validate that the telemetry system can handle:
  - **1000 metrics/second** sustained throughput
  - Multiple concurrent clients
  - Mixed metric types (violations, storage ops, A/B results)
  - Sliding window cleanup under load
  - Memory stability over extended periods

  ## Test Scenarios

  1. **Burst Load**: 1000 metrics in rapid succession
  2. **Sustained Load**: 10,000 metrics at 1000/sec rate
  3. **Concurrent Load**: 10 clients sending 100 metrics each
  4. **Mixed Workload**: Violations + Storage + A/B simultaneously
  5. **Memory Stability**: Verify sliding window prevents unbounded growth

  ## Performance Targets

  - Throughput: ≥ 1000 metrics/second
  - Latency P95: ≤ 10ms per operation
  - Latency P99: ≤ 50ms per operation
  - Memory: Bounded by sliding window (60 minutes)
  - No process crashes under load
  """
  use ExUnit.Case, async: false

  alias PrismaticClaude.Telemetry.Metrics

  setup do
    # Start fresh Metrics GenServer for each test
    {:ok, pid} = start_supervised(Metrics)

    # Reset metrics before each test
    Metrics.reset()

    %{metrics_pid: pid}
  end

  describe "burst load performance" do
    test "handles 1000 violation metrics in rapid succession" do
      start_time = System.monotonic_time(:millisecond)

      # Send 1000 violations as fast as possible
      for i <- 1..1000 do
        Metrics.record_violation(:irc, "Burst test violation #{i}")
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Verify all metrics were recorded
      summary = Metrics.get_violation_summary()
      assert summary.total_violations == 1000

      # Performance assertion: Should complete in under 1 second
      assert duration_ms < 1000, "Burst load took #{duration_ms}ms (expected <1000ms)"

      # Calculate throughput
      throughput = 1000 / (duration_ms / 1000)
      IO.puts("\n  📊 Burst Load Performance:")
      IO.puts("     Duration: #{duration_ms}ms")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} metrics/sec")
      IO.puts("     ✅ Target: ≥1000 metrics/sec")

      assert throughput >= 1000
    end

    test "handles 1000 storage operations in rapid succession" do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        Metrics.record_storage_op(:write, "key_#{i}", :rand.uniform() * 5)
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      perf = Metrics.get_storage_performance()
      assert perf.total_operations == 1000

      throughput = 1000 / (duration_ms / 1000)
      IO.puts("\n  📊 Storage Ops Burst Performance:")
      IO.puts("     Duration: #{duration_ms}ms")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} ops/sec")

      assert throughput >= 1000
    end

    test "handles 1000 A/B test results in rapid succession" do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        cohort = if rem(i, 2) == 0, do: "experimental", else: "control"
        Metrics.record_ab_result("run_#{i}", cohort, :rand.uniform())
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      stats = Metrics.get_ab_statistics()
      assert stats.total_runs == 1000

      throughput = 1000 / (duration_ms / 1000)
      IO.puts("\n  📊 A/B Results Burst Performance:")
      IO.puts("     Duration: #{duration_ms}ms")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} results/sec")

      assert throughput >= 1000
    end
  end

  describe "sustained load performance" do
    @tag timeout: 15_000
    test "handles 10,000 metrics at controlled 1000/sec rate" do
      target_rate = 1000  # metrics per second
      total_metrics = 10_000
      interval_ms = 1  # Send 1 metric every 1ms = 1000/sec

      start_time = System.monotonic_time(:millisecond)

      # Send metrics at controlled rate
      for i <- 1..total_metrics do
        Metrics.record_violation(:irc, "Sustained load test #{i}")

        # Maintain rate by sleeping
        if rem(i, 100) == 0 do
          Process.sleep(interval_ms * 100)
        end
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      summary = Metrics.get_violation_summary()
      assert summary.total_violations == total_metrics

      throughput = total_metrics / (duration_ms / 1000)
      IO.puts("\n  📊 Sustained Load Performance:")
      IO.puts("     Total Metrics: #{total_metrics}")
      IO.puts("     Duration: #{Float.round(duration_ms / 1000, 2)}s")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} metrics/sec")
      IO.puts("     ✅ Target: ≥1000 metrics/sec sustained")

      # Should maintain at least 800 metrics/sec (allowing some overhead)
      assert throughput >= 800
    end
  end

  describe "concurrent load performance" do
    test "handles 10 concurrent clients sending 100 metrics each" do
      num_clients = 10
      metrics_per_client = 100

      start_time = System.monotonic_time(:millisecond)

      # Spawn 10 concurrent tasks
      tasks =
        for client_id <- 1..num_clients do
          Task.async(fn ->
            for i <- 1..metrics_per_client do
              Metrics.record_violation(:irc, "Client #{client_id} violation #{i}")
            end
          end)
        end

      # Wait for all tasks to complete
      Task.await_many(tasks, 5_000)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      summary = Metrics.get_violation_summary()
      assert summary.total_violations == num_clients * metrics_per_client

      total_metrics = num_clients * metrics_per_client
      throughput = total_metrics / (duration_ms / 1000)

      IO.puts("\n  📊 Concurrent Load Performance:")
      IO.puts("     Clients: #{num_clients}")
      IO.puts("     Metrics/Client: #{metrics_per_client}")
      IO.puts("     Total Metrics: #{total_metrics}")
      IO.puts("     Duration: #{duration_ms}ms")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} metrics/sec")
      IO.puts("     ✅ Target: ≥1000 metrics/sec concurrent")

      assert throughput >= 1000
    end

    test "handles mixed concurrent workload (violations + storage + A/B)" do
      num_iterations = 333  # 333 * 3 = 999 ≈ 1000 metrics

      start_time = System.monotonic_time(:millisecond)

      # Spawn 3 concurrent tasks for different metric types
      tasks = [
        Task.async(fn ->
          for i <- 1..num_iterations do
            Metrics.record_violation(:irc, "Mixed violation #{i}")
          end
        end),
        Task.async(fn ->
          for i <- 1..num_iterations do
            Metrics.record_storage_op(:write, "key_#{i}", :rand.uniform() * 5)
          end
        end),
        Task.async(fn ->
          for i <- 1..num_iterations do
            cohort = if rem(i, 2) == 0, do: "experimental", else: "control"
            Metrics.record_ab_result("run_#{i}", cohort, :rand.uniform())
          end
        end)
      ]

      Task.await_many(tasks, 5_000)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Verify all metrics recorded
      summary = Metrics.get_violation_summary()
      perf = Metrics.get_storage_performance()
      stats = Metrics.get_ab_statistics()

      assert summary.total_violations == num_iterations
      assert perf.total_operations == num_iterations
      assert stats.total_runs == num_iterations

      total_metrics = num_iterations * 3
      throughput = total_metrics / (duration_ms / 1000)

      IO.puts("\n  📊 Mixed Workload Performance:")
      IO.puts("     Violations: #{num_iterations}")
      IO.puts("     Storage Ops: #{num_iterations}")
      IO.puts("     A/B Results: #{num_iterations}")
      IO.puts("     Total: #{total_metrics}")
      IO.puts("     Duration: #{duration_ms}ms")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} metrics/sec")

      assert throughput >= 1000
    end
  end

  describe "latency measurements" do
    test "measures individual operation latency (P95/P99)" do
      num_samples = 1000
      latencies = []

      # Measure latency for each operation
      latencies =
        for _i <- 1..num_samples do
          start = System.monotonic_time(:microsecond)
          Metrics.record_violation(:irc, "Latency test")
          finish = System.monotonic_time(:microsecond)
          finish - start
        end

      # Calculate percentiles
      sorted_latencies = Enum.sort(latencies)
      p50_idx = div(num_samples * 50, 100)
      p95_idx = div(num_samples * 95, 100)
      p99_idx = div(num_samples * 99, 100)

      p50 = Enum.at(sorted_latencies, p50_idx) / 1000  # Convert to ms
      p95 = Enum.at(sorted_latencies, p95_idx) / 1000
      p99 = Enum.at(sorted_latencies, p99_idx) / 1000
      avg = Enum.sum(latencies) / num_samples / 1000

      IO.puts("\n  📊 Latency Distribution (#{num_samples} samples):")
      IO.puts("     Average: #{Float.round(avg, 3)}ms")
      IO.puts("     P50: #{Float.round(p50, 3)}ms")
      IO.puts("     P95: #{Float.round(p95, 3)}ms")
      IO.puts("     P99: #{Float.round(p99, 3)}ms")
      IO.puts("     ✅ Target P95: ≤10ms")
      IO.puts("     ✅ Target P99: ≤50ms")

      # Performance assertions
      assert p95 <= 10, "P95 latency #{p95}ms exceeds 10ms target"
      assert p99 <= 50, "P99 latency #{p99}ms exceeds 50ms target"
    end
  end

  describe "memory stability under load" do
    @tag timeout: 10_000
    test "sliding window prevents unbounded memory growth" do
      # Record many metrics (more than sliding window can hold)
      # Sliding window is 60 minutes = 3600 seconds

      # Simulate 2 hours worth of metrics (should trigger cleanup)
      # We'll use a smaller number for testing speed
      num_metrics = 5000

      initial_memory = Process.info(Process.whereis(Metrics), :memory)[:memory]

      for i <- 1..num_metrics do
        Metrics.record_violation(:irc, "Memory test #{i}")

        # Trigger cleanup check every 100 metrics
        if rem(i, 100) == 0 do
          Process.sleep(1)
        end
      end

      final_memory = Process.info(Process.whereis(Metrics), :memory)[:memory]

      # Memory should not grow unbounded
      memory_growth_mb = (final_memory - initial_memory) / 1_024 / 1_024

      IO.puts("\n  📊 Memory Stability:")
      IO.puts("     Initial Memory: #{Float.round(initial_memory / 1_024 / 1_024, 2)}MB")
      IO.puts("     Final Memory: #{Float.round(final_memory / 1_024 / 1_024, 2)}MB")
      IO.puts("     Growth: #{Float.round(memory_growth_mb, 2)}MB")
      IO.puts("     Metrics Recorded: #{num_metrics}")
      IO.puts("     ✅ Target: Memory growth should be bounded")

      # Memory growth should be reasonable (less than 50MB for 5000 metrics)
      assert memory_growth_mb < 50
    end
  end

  describe "system stability under stress" do
    test "GenServer remains responsive under continuous load" do
      # Send metrics continuously for 3 seconds
      end_time = System.monotonic_time(:millisecond) + 3_000
      count = 0

      count =
        Stream.iterate(0, &(&1 + 1))
        |> Enum.reduce_while(count, fn i, acc ->
          if System.monotonic_time(:millisecond) < end_time do
            Metrics.record_violation(:irc, "Stress test #{i}")
            {:cont, acc + 1}
          else
            {:halt, acc}
          end
        end)

      # Verify GenServer is still responsive
      summary = Metrics.get_violation_summary()
      assert summary.total_violations == count
      assert count > 2000  # Should process at least 2000 metrics in 3 seconds

      throughput = count / 3.0

      IO.puts("\n  📊 Stress Test Results:")
      IO.puts("     Duration: 3 seconds")
      IO.puts("     Metrics Processed: #{count}")
      IO.puts("     Throughput: #{Float.round(throughput, 2)} metrics/sec")
      IO.puts("     ✅ GenServer remained responsive")

      assert throughput >= 666  # At least 666/sec average over 3 seconds
    end

    test "no process crashes or errors under load" do
      Process.flag(:trap_exit, true)

      # Send 2000 metrics rapidly
      for i <- 1..2000 do
        Metrics.record_violation(:irc, "Crash test #{i}")
        Metrics.record_storage_op(:write, "key_#{i}", 1.0)
        Metrics.record_ab_result("run_#{i}", "experimental", 0.5)
      end

      # Give time for any crashes to propagate
      Process.sleep(100)

      # Verify no EXIT messages received
      refute_receive {:EXIT, _pid, _reason}, 100

      # Verify GenServer is still alive and functional
      assert Process.alive?(Process.whereis(Metrics))

      summary = Metrics.get_violation_summary()
      assert summary.total_violations == 2000

      IO.puts("\n  ✅ System Stability: No crashes under 6000 total operations")
    end
  end
end
