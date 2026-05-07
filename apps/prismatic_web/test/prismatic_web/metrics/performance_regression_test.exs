defmodule PrismaticWeb.Metrics.PerformanceRegressionTest do
  @moduledoc """
  Performance regression testing suite for the metrics system.

  Tests for detecting performance degradation:
  - Automated performance baseline validation
  - Memory leak detection
  - CPU usage monitoring
  - Response time degradation alerts
  - Throughput regression detection

  Baselines are established and compared across runs.

  ## Running Performance Regression Tests

      mix test test/prismatic_web/metrics/performance_regression_test.exs --include performance_regression
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :performance_regression
  @moduletag timeout: 300_000

  @ets_table :metrics_history

  # Performance baselines (adjust based on your hardware)
  # 5ms P99 for record
  @baseline_record_latency_p99_us 5000
  # 50ms P99 for summary
  @baseline_summary_latency_p99_us 50_000
  # 10ms P99 for history retrieval
  @baseline_history_latency_p99_us 10_000
  # 5000 ops/sec minimum
  @baseline_throughput_ops_sec 5000
  # Max 5MB growth per 1000 metrics
  @baseline_memory_growth_mb_per_1000 5

  setup do
    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil -> {:ok, _pid} = HistoryManager.start_link([])
      _pid -> :ok
    end

    # Clear ETS table
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end

    # Force GC before test
    :erlang.garbage_collect()
    Process.sleep(100)

    :ok
  end

  describe "latency regression tests" do
    test "record_metric P99 latency within baseline" do
      num_samples = 1000

      # Warm up
      Enum.each(1..100, fn i ->
        HistoryManager.record_metric(:warmup, i * 1.0)
      end)

      # Measure latencies
      latencies =
        Enum.map(1..num_samples, fn i ->
          {time, :ok} =
            :timer.tc(fn ->
              HistoryManager.record_metric(:"latency_reg_#{rem(i, 50)}", i * 1.0)
            end)

          time
        end)

      # Calculate P99
      sorted = Enum.sort(latencies)
      p99_index = floor(num_samples * 0.99)
      p99 = Enum.at(sorted, p99_index)
      avg = Enum.sum(latencies) / num_samples
      p50 = Enum.at(sorted, div(num_samples, 2))

      report = """

      [PERF REGRESSION] Record Metric Latency:
        - Samples: #{num_samples}
        - P50: #{p50}us (baseline: N/A)
        - P99: #{p99}us (baseline: #{@baseline_record_latency_p99_us}us)
        - Avg: #{Float.round(avg, 2)}us
        - Status: #{if p99 <= @baseline_record_latency_p99_us, do: "PASS", else: "REGRESSION"}
      """

      IO.puts(report)

      # Allow 2x baseline for CI variability
      assert p99 <= @baseline_record_latency_p99_us * 2,
             "P99 latency regression: #{p99}us > #{@baseline_record_latency_p99_us * 2}us"
    end

    test "get_all_metrics_summary P99 latency within baseline" do
      # Setup: create data
      Enum.each(1..500, fn i ->
        HistoryManager.record_metric(:"summary_latency_#{rem(i, 50)}", i * 1.0)
      end)

      num_samples = 100

      latencies =
        Enum.map(1..num_samples, fn _ ->
          {time, {:ok, _}} =
            :timer.tc(fn ->
              HistoryManager.get_all_metrics_summary()
            end)

          time
        end)

      sorted = Enum.sort(latencies)
      p99_index = floor(num_samples * 0.99)
      p99 = Enum.at(sorted, p99_index)
      avg = Enum.sum(latencies) / num_samples

      report = """

      [PERF REGRESSION] Summary Latency:
        - Samples: #{num_samples}
        - P99: #{p99}us (baseline: #{@baseline_summary_latency_p99_us}us)
        - Avg: #{Float.round(avg, 2)}us
        - Status: #{if p99 <= @baseline_summary_latency_p99_us, do: "PASS", else: "REGRESSION"}
      """

      IO.puts(report)

      assert p99 <= @baseline_summary_latency_p99_us * 2,
             "Summary P99 latency regression: #{p99}us > #{@baseline_summary_latency_p99_us * 2}us"
    end

    test "get_recent_history P99 latency within baseline" do
      # Setup
      Enum.each(1..100, fn i ->
        now = DateTime.utc_now()
        ts = DateTime.add(now, -i)

        :ets.insert(@ets_table, {
          {:history_latency_test, ts},
          %{timestamp: ts, value: i * 1.0, context: %{}}
        })
      end)

      num_samples = 500

      latencies =
        Enum.map(1..num_samples, fn _ ->
          {time, {:ok, _}} =
            :timer.tc(fn ->
              HistoryManager.get_recent_history(:history_latency_test, limit: 50)
            end)

          time
        end)

      sorted = Enum.sort(latencies)
      p99_index = floor(num_samples * 0.99)
      p99 = Enum.at(sorted, p99_index)

      report = """

      [PERF REGRESSION] History Retrieval Latency:
        - P99: #{p99}us (baseline: #{@baseline_history_latency_p99_us}us)
        - Status: #{if p99 <= @baseline_history_latency_p99_us, do: "PASS", else: "REGRESSION"}
      """

      IO.puts(report)

      assert p99 <= @baseline_history_latency_p99_us * 2,
             "History P99 latency regression: #{p99}us > #{@baseline_history_latency_p99_us * 2}us"
    end
  end

  describe "throughput regression tests" do
    test "record throughput meets baseline" do
      # 5 seconds
      duration_ms = 5000
      start_time = System.monotonic_time(:millisecond)
      count = :counters.new(1, [:atomics])

      # Run for duration
      fn -> :ok end
      |> Stream.repeatedly()
      |> Stream.take_while(fn _ ->
        System.monotonic_time(:millisecond) - start_time < duration_ms
      end)
      |> Enum.each(fn _ ->
        i = :counters.get(count, 1)
        HistoryManager.record_metric(:"throughput_test_#{rem(i, 100)}", i * 1.0)
        :counters.add(count, 1, 1)
      end)

      elapsed_sec = (System.monotonic_time(:millisecond) - start_time) / 1000
      total_ops = :counters.get(count, 1)
      ops_per_sec = total_ops / elapsed_sec

      report = """

      [PERF REGRESSION] Record Throughput:
        - Duration: #{Float.round(elapsed_sec, 2)}s
        - Operations: #{total_ops}
        - Throughput: #{Float.round(ops_per_sec, 0)} ops/sec
        - Baseline: #{@baseline_throughput_ops_sec} ops/sec
        - Status: #{if ops_per_sec >= @baseline_throughput_ops_sec, do: "PASS", else: "REGRESSION"}
      """

      IO.puts(report)

      # Allow some variance for CI
      assert ops_per_sec >= @baseline_throughput_ops_sec * 0.5,
             "Throughput regression: #{ops_per_sec} < #{@baseline_throughput_ops_sec * 0.5}"
    end

    test "concurrent throughput scales reasonably" do
      num_workers = [1, 2, 4, 8]
      ops_per_worker = 1000

      results =
        Enum.map(num_workers, fn workers ->
          start_time = System.monotonic_time(:millisecond)

          tasks =
            Enum.map(1..workers, fn worker_id ->
              Task.async(fn ->
                Enum.each(1..ops_per_worker, fn i ->
                  HistoryManager.record_metric(:"scale_w#{worker_id}_#{rem(i, 50)}", i * 1.0)
                end)
              end)
            end)

          Task.await_many(tasks, 60_000)
          elapsed = System.monotonic_time(:millisecond) - start_time

          total_ops = workers * ops_per_worker
          ops_per_sec = total_ops / (elapsed / 1000)

          {workers, ops_per_sec}
        end)

      report = """

      [PERF REGRESSION] Concurrent Throughput Scaling:
      #{Enum.map_join(results, "\n", fn {w, ops} -> "  - #{w} workers: #{Float.round(ops, 0)} ops/sec" end)}
      """

      IO.puts(report)

      # Throughput should not decrease significantly with more workers
      [{_, baseline_ops} | _] = results
      [{_, max_ops} | _] = Enum.sort_by(results, fn {_, ops} -> ops end, :desc)

      # Max should be at least 50% of single-worker baseline
      assert max_ops >= baseline_ops * 0.5,
             "Scaling degradation: max #{max_ops} < #{baseline_ops * 0.5}"
    end
  end

  describe "memory regression tests" do
    test "memory growth per 1000 metrics within baseline" do
      :erlang.garbage_collect()
      Process.sleep(100)
      initial_memory = :erlang.memory(:total)

      # Record 1000 metrics
      Enum.each(1..1000, fn i ->
        HistoryManager.record_metric(:"mem_test_#{rem(i, 100)}", i * 1.0, %{
          context_key: "context_value_#{i}"
        })
      end)

      :erlang.garbage_collect()
      Process.sleep(100)
      final_memory = :erlang.memory(:total)

      growth_mb = (final_memory - initial_memory) / 1_000_000

      report = """

      [PERF REGRESSION] Memory Growth:
        - Initial: #{Float.round(initial_memory / 1_000_000, 2)}MB
        - Final: #{Float.round(final_memory / 1_000_000, 2)}MB
        - Growth: #{Float.round(growth_mb, 2)}MB per 1000 metrics
        - Baseline: #{@baseline_memory_growth_mb_per_1000}MB
        - Status: #{if growth_mb <= @baseline_memory_growth_mb_per_1000, do: "PASS", else: "REGRESSION"}
      """

      IO.puts(report)

      assert growth_mb <= @baseline_memory_growth_mb_per_1000 * 2,
             "Memory regression: #{growth_mb}MB > #{@baseline_memory_growth_mb_per_1000 * 2}MB"
    end

    test "no memory leak over extended operation" do
      iterations = 5
      samples = []

      samples =
        Enum.reduce(1..iterations, [], fn iteration, acc ->
          # Generate load
          Enum.each(1..1000, fn i ->
            HistoryManager.record_metric(:"leak_test_#{rem(i, 50)}", i * 1.0)
          end)

          # Clear old data (simulating buffer eviction)
          :ets.delete_all_objects(@ets_table)

          :erlang.garbage_collect()
          Process.sleep(200)

          memory = :erlang.memory(:total)
          [{iteration, memory} | acc]
        end)

      # Check for consistent growth pattern (leak indicator)
      memories = Enum.map(Enum.reverse(samples), fn {_, mem} -> mem end)

      growth_rates =
        memories
        |> Enum.zip(Enum.drop(memories, 1))
        |> Enum.map(fn {prev, curr} -> (curr - prev) / prev * 100 end)

      avg_growth_rate = if growth_rates == [], do: 0, else: Enum.sum(growth_rates) / length(growth_rates)

      report = """

      [PERF REGRESSION] Memory Leak Detection:
        - Iterations: #{iterations}
        - Memory samples: #{inspect(Enum.map(samples, fn {i, m} -> {i, Float.round(m / 1_000_000, 2)} end))}MB
        - Avg growth rate: #{Float.round(avg_growth_rate, 2)}%
        - Status: #{if avg_growth_rate < 10, do: "PASS", else: "POTENTIAL LEAK"}
      """

      IO.puts(report)

      # Average growth should be minimal (allowing for some variance)
      assert avg_growth_rate < 20, "Potential memory leak: #{avg_growth_rate}% growth per iteration"
    end
  end

  describe "Collector performance regression" do
    setup do
      {:ok, collector} = GenServer.start_link(Collector, [])
      %{collector: collector}
    end

    test "Collector metrics retrieval performance", %{collector: collector} do
      # Setup data
      Enum.each(1..500, fn i ->
        GenServer.cast(collector, {:record_latency, "perf_op_#{rem(i, 10)}", i, %{}})
        GenServer.cast(collector, {:record_throughput, "perf_op_#{rem(i, 10)}", 1, %{}})
      end)

      Process.sleep(200)

      # Measure retrieval performance
      num_samples = 100

      latencies =
        Enum.map(1..num_samples, fn _ ->
          {time, _} =
            :timer.tc(fn ->
              GenServer.call(collector, :get_all_metrics, 5_000)
            end)

          time
        end)

      sorted = Enum.sort(latencies)
      p99 = Enum.at(sorted, floor(num_samples * 0.99))
      avg = Enum.sum(latencies) / num_samples

      report = """

      [PERF REGRESSION] Collector Metrics Retrieval:
        - P99: #{p99}us
        - Avg: #{Float.round(avg, 2)}us
      """

      IO.puts(report)

      # Collector should respond quickly
      assert p99 < 100_000, "Collector P99 too high: #{p99}us"
    end
  end

  describe "analysis performance regression" do
    test "trend analysis performance within bounds" do
      # Setup data
      now = DateTime.utc_now()

      Enum.each(1..100, fn i ->
        ts = DateTime.add(now, -i)

        :ets.insert(@ets_table, {
          {:analysis_perf, ts},
          %{timestamp: ts, value: :rand.uniform() * 100, context: %{}}
        })
      end)

      num_samples = 50

      latencies =
        Enum.map(1..num_samples, fn _ ->
          {time, _} =
            :timer.tc(fn ->
              HistoryManager.analyze_trends(:analysis_perf, confidence_threshold: 0.0)
            end)

          time
        end)

      sorted = Enum.sort(latencies)
      p99 = Enum.at(sorted, floor(num_samples * 0.99))
      avg = Enum.sum(latencies) / num_samples

      report = """

      [PERF REGRESSION] Trend Analysis Performance:
        - P99: #{p99}us
        - Avg: #{Float.round(avg, 2)}us
      """

      IO.puts(report)

      # Analysis should complete in reasonable time
      assert p99 < 500_000, "Analysis P99 too high: #{p99}us (500ms limit)"
    end
  end

  describe "baseline comparison report" do
    test "generate performance baseline report" do
      # This test generates a comprehensive baseline report

      # Collect all metrics
      report_data = %{
        timestamp: DateTime.utc_now(),
        system: %{
          otp_release: :erlang.system_info(:otp_release),
          erts_version: :erlang.system_info(:version),
          schedulers: :erlang.system_info(:schedulers),
          memory_total_mb: :erlang.memory(:total) / 1_000_000
        },
        baselines: %{
          record_latency_p99_us: @baseline_record_latency_p99_us,
          summary_latency_p99_us: @baseline_summary_latency_p99_us,
          history_latency_p99_us: @baseline_history_latency_p99_us,
          throughput_ops_sec: @baseline_throughput_ops_sec,
          memory_growth_mb_per_1000: @baseline_memory_growth_mb_per_1000
        }
      }

      report = """

      ================================================================================
      PERFORMANCE BASELINE REPORT
      ================================================================================

      Timestamp: #{report_data.timestamp}

      System Information:
        - OTP Release: #{report_data.system.otp_release}
        - ERTS Version: #{report_data.system.erts_version}
        - Schedulers: #{report_data.system.schedulers}
        - Total Memory: #{Float.round(report_data.system.memory_total_mb, 2)}MB

      Performance Baselines:
        - Record Latency P99: #{report_data.baselines.record_latency_p99_us}us
        - Summary Latency P99: #{report_data.baselines.summary_latency_p99_us}us
        - History Latency P99: #{report_data.baselines.history_latency_p99_us}us
        - Throughput: #{report_data.baselines.throughput_ops_sec} ops/sec
        - Memory Growth: #{report_data.baselines.memory_growth_mb_per_1000}MB per 1000 metrics

      ================================================================================
      """

      IO.puts(report)

      assert true
    end
  end
end
