# Metrics Collector Benchmarking Suite
#
# ARCHER SUPREME Comprehensive Performance Benchmark for Collector
#
# Run with: mix run apps/prismatic_web/benchmarks/metrics_collector_benchmark.exs
#
# This benchmark suite validates:
# - Latency recording performance
# - Throughput recording performance
# - Error recording performance
# - Circuit breaker updates
# - Threshold violation processing
# - GenServer call/cast performance
# - Summary calculation performance
# - Concurrent metric collection
#
# Performance Targets (NO MERCY standards):
# - Event processing: >50,000 events/sec throughput
# - Recording latency: <100us per event
# - Summary calculation: <10ms for all metrics
# - Concurrent ops: Linear scaling to 100 processes

defmodule MetricsCollectorBenchmark do
  @moduledoc """
  Comprehensive benchmark suite for PrismaticWeb.Metrics.Collector.

  AIAD Compliant with NO MERCY / NO DOUBTS doctrine enforcement.
  All benchmarks include memory profiling and regression tracking.
  """

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @results_dir "apps/prismatic_web/benchmarks/results"

  # Performance targets
  @targets %{
    events_per_sec: 50_000,
    recording_latency_us: 100,
    summary_calculation_ms: 10,
    concurrent_scaling_factor: 0.8
  }

  def run do
    timestamp = generate_timestamp()

    print_header(timestamp)
    ensure_services_running()

    # Run all benchmark categories
    run_recording_benchmarks(timestamp)
    run_cast_performance_benchmarks(timestamp)
    run_call_performance_benchmarks(timestamp)
    run_summary_calculation_benchmarks(timestamp)
    run_concurrent_collection_benchmarks(timestamp)
    run_threshold_processing_benchmarks(timestamp)
    run_circuit_breaker_benchmarks(timestamp)
    run_telemetry_handler_benchmarks(timestamp)

    print_summary(timestamp)
  end

  # ===========================================================================
  # Setup Helpers
  # ===========================================================================

  defp generate_timestamp do
    DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.replace(~r/[^0-9]/, "")
  end

  defp print_header(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #           METRICS COLLECTOR BENCHMARK SUITE                                  #
    #                                                                              #
    #     ARCHER SUPREME Performance Validation                                    #
    #     NO MERCY / NO DOUBTS Doctrine Enforcement                                #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}
    Results will be saved to: #{@results_dir}/

    Performance Targets:
      - Event throughput: >#{@targets.events_per_sec} events/sec
      - Recording latency: <#{@targets.recording_latency_us}us per event
      - Summary calculation: <#{@targets.summary_calculation_ms}ms
      - Concurrent scaling: >#{@targets.concurrent_scaling_factor * 100}% efficiency

    """)
  end

  defp ensure_services_running do
    # Ensure HistoryManager is running (Collector depends on it)
    case Process.whereis(HistoryManager) do
      nil ->
        IO.puts("Starting HistoryManager...")
        {:ok, _pid} = HistoryManager.start_link([])
      _pid ->
        IO.puts("HistoryManager already running.")
    end

    # Ensure Collector is running
    case Process.whereis(Collector) do
      nil ->
        IO.puts("Starting Metrics Collector...")
        {:ok, _pid} = Collector.start_link([])
      _pid ->
        IO.puts("Metrics Collector already running.")
    end

    IO.puts("All services ready.\n")
    Process.sleep(100)  # Allow services to stabilize
  end

  # ===========================================================================
  # Benchmark 1: Recording Performance (Cast Operations)
  # ===========================================================================

  defp run_recording_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 1: Recording Performance ===\n")

    Benchee.run(
      %{
        "record_latency_simple" => fn ->
          Collector.record_latency(:bench_op, :rand.uniform() * 100)
        end,
        "record_latency_with_metadata" => fn ->
          Collector.record_latency(
            :bench_op_meta,
            :rand.uniform() * 100,
            %{endpoint: "/api/test", method: "GET", status: 200}
          )
        end,
        "record_throughput_simple" => fn ->
          Collector.record_throughput(:bench_throughput, 1)
        end,
        "record_throughput_batch" => fn ->
          Collector.record_throughput(:bench_throughput_batch, 100, %{batch: true})
        end,
        "record_error_simple" => fn ->
          Collector.record_error(:bench_error, :timeout)
        end,
        "record_error_with_context" => fn ->
          Collector.record_error(
            :bench_error_ctx,
            :connection_refused,
            %{attempt: :rand.uniform(5), target: "db-primary"}
          )
        end,
        "record_all_types_sequential" => fn ->
          Collector.record_latency(:bench_all, :rand.uniform() * 50)
          Collector.record_throughput(:bench_all, 1)
          Collector.record_error(:bench_all, :test_error)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_recording_#{timestamp}.html")}
      ],
      print: %{fast_warning: false}
    )

    IO.puts("\n[OK] Recording benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 2: Cast Performance (Fire-and-Forget)
  # ===========================================================================

  defp run_cast_performance_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 2: Cast Performance (Async) ===\n")

    Benchee.run(
      %{
        "single_cast" => fn ->
          GenServer.cast(Collector, {:record_latency, :cast_bench, 50.0, %{}})
        end,
        "burst_10_casts" => fn ->
          Enum.each(1..10, fn i ->
            GenServer.cast(Collector, {:record_latency, :"cast_burst_#{i}", i * 1.0, %{}})
          end)
        end,
        "burst_100_casts" => fn ->
          Enum.each(1..100, fn i ->
            GenServer.cast(Collector, {:record_latency, :"cast_burst_100_#{rem(i, 10)}", i * 1.0, %{}})
          end)
        end,
        "mixed_cast_types" => fn ->
          GenServer.cast(Collector, {:record_latency, :cast_mixed, 25.0, %{}})
          GenServer.cast(Collector, {:record_throughput, :cast_mixed, 5, %{}})
          GenServer.cast(Collector, {:record_error, :cast_mixed, :test, %{}})
          GenServer.cast(Collector, {:update_circuit_breaker, :cast_cb, "closed", %{}})
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_cast_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Cast performance benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 3: Call Performance (Synchronous)
  # ===========================================================================

  defp run_call_performance_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 3: Call Performance (Sync) ===\n")

    # Seed some data first
    seed_collector_data(500)
    Process.sleep(100)

    Benchee.run(
      %{
        "get_latency_metrics" => fn ->
          Collector.get_latency_metrics()
        end,
        "get_throughput_metrics" => fn ->
          Collector.get_throughput_metrics()
        end,
        "get_error_metrics" => fn ->
          Collector.get_error_metrics()
        end,
        "get_circuit_breaker_status" => fn ->
          Collector.get_circuit_breaker_status()
        end,
        "get_all_metrics" => fn ->
          Collector.get_all_metrics()
        end,
        "sequential_all_calls" => fn ->
          Collector.get_latency_metrics()
          Collector.get_throughput_metrics()
          Collector.get_error_metrics()
          Collector.get_circuit_breaker_status()
          Collector.get_all_metrics()
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_call_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Call performance benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 4: Summary Calculation Performance
  # ===========================================================================

  defp run_summary_calculation_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 4: Summary Calculation Performance ===\n")

    # Test with different data volumes
    data_sizes = [100, 500, 1000, 2000]

    Enum.each(data_sizes, fn size ->
      IO.puts("Testing with #{size} data points...")
      seed_collector_data(size)
      Process.sleep(50)

      {time_us, _result} = :timer.tc(fn ->
        Collector.get_all_metrics()
      end)

      IO.puts("  get_all_metrics with #{size} points: #{time_us}us (#{Float.round(time_us / 1000, 2)}ms)")
    end)

    IO.puts("\n--- Detailed Summary Benchmarks ---\n")

    seed_collector_data(1000)
    Process.sleep(100)

    Benchee.run(
      %{
        "calculate_all_summaries_1000_points" => fn ->
          Collector.get_all_metrics()
        end,
        "calculate_latency_summary_only" => fn ->
          Collector.get_latency_metrics()
        end,
        "calculate_throughput_summary_only" => fn ->
          Collector.get_throughput_metrics()
        end,
        "calculate_error_summary_only" => fn ->
          Collector.get_error_metrics()
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_summary_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Summary calculation benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 5: Concurrent Collection
  # ===========================================================================

  defp run_concurrent_collection_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 5: Concurrent Collection ===\n")

    Benchee.run(
      %{
        "concurrent_10_recorders" => fn ->
          tasks = for i <- 1..10 do
            Task.async(fn ->
              Enum.each(1..100, fn j ->
                Collector.record_latency(:"conc_#{i}", j * 1.0)
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_50_recorders" => fn ->
          tasks = for i <- 1..50 do
            Task.async(fn ->
              Enum.each(1..20, fn j ->
                Collector.record_latency(:"conc50_#{i}", j * 1.0)
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_read_write" => fn ->
          writer_tasks = for i <- 1..25 do
            Task.async(fn ->
              Enum.each(1..20, fn j ->
                Collector.record_latency(:"rw_#{i}", j * 1.0)
              end)
            end)
          end

          reader_tasks = for _ <- 1..25 do
            Task.async(fn ->
              Enum.each(1..10, fn _ ->
                Collector.get_latency_metrics()
              end)
            end)
          end

          Task.await_many(writer_tasks ++ reader_tasks, 15_000)
        end,
        "concurrent_mixed_operations" => fn ->
          tasks = for i <- 1..100 do
            Task.async(fn ->
              case rem(i, 4) do
                0 -> Collector.record_latency(:"mix_#{i}", :rand.uniform() * 100)
                1 -> Collector.record_throughput(:"mix_#{i}", :rand.uniform(100))
                2 -> Collector.record_error(:"mix_#{i}", :test_error)
                3 -> Collector.get_all_metrics()
              end
            end)
          end
          Task.await_many(tasks, 15_000)
        end
      },
      warmup: 2,
      time: 20,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_concurrent_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Concurrent collection benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 6: Threshold Processing
  # ===========================================================================

  defp run_threshold_processing_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 6: Threshold Processing ===\n")

    seed_collector_data(200)
    Process.sleep(100)

    Benchee.run(
      %{
        "handle_threshold_violation_with_context" => fn ->
          send(Collector, {:threshold_violation, :test_metric, 100, 150, %{
            recent_history: [120, 130, 140, 150],
            required_consecutive: 3,
            actual_consecutive: 4
          }})
        end,
        "handle_threshold_violation_simple" => fn ->
          send(Collector, {:threshold_violation, :test_metric, 100, 150})
        end,
        "rapid_threshold_violations" => fn ->
          Enum.each(1..10, fn i ->
            send(Collector, {:threshold_violation, :"rapid_#{i}", 100, 100 + i * 10})
          end)
        end,
        "update_metrics_trigger" => fn ->
          send(Collector, :update_metrics)
          Process.sleep(1)
        end,
        "check_alerts_trigger" => fn ->
          send(Collector, :check_alerts)
          Process.sleep(1)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_threshold_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Threshold processing benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 7: Circuit Breaker Operations
  # ===========================================================================

  defp run_circuit_breaker_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 7: Circuit Breaker Operations ===\n")

    Benchee.run(
      %{
        "update_circuit_breaker_closed" => fn ->
          Collector.update_circuit_breaker(:bench_cb, "closed", %{healthy: true})
        end,
        "update_circuit_breaker_open" => fn ->
          Collector.update_circuit_breaker(:bench_cb_open, "open", %{reason: "failures", count: 5})
        end,
        "update_circuit_breaker_half_open" => fn ->
          Collector.update_circuit_breaker(:bench_cb_half, "half-open", %{probe: true})
        end,
        "circuit_breaker_state_transition" => fn ->
          Collector.update_circuit_breaker(:bench_transition, "closed", %{})
          Collector.update_circuit_breaker(:bench_transition, "open", %{})
          Collector.update_circuit_breaker(:bench_transition, "half-open", %{})
          Collector.update_circuit_breaker(:bench_transition, "closed", %{})
        end,
        "get_circuit_breaker_after_updates" => fn ->
          Collector.update_circuit_breaker(:bench_get, "closed", %{})
          Collector.get_circuit_breaker_status()
        end,
        "multiple_circuit_breakers" => fn ->
          Enum.each(1..10, fn i ->
            Collector.update_circuit_breaker(:"cb_#{i}", "closed", %{index: i})
          end)
          Collector.get_circuit_breaker_status()
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_circuit_breaker_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Circuit breaker benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 8: Telemetry Handler Performance
  # ===========================================================================

  defp run_telemetry_handler_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 8: Telemetry Handler Performance ===\n")

    Benchee.run(
      %{
        "handle_request_duration_event" => fn ->
          Collector.handle_telemetry_event(
            [:prismatic_web, :request, :duration],
            %{duration: :rand.uniform() * 100},
            %{method: "GET", path: "/api/test", status: 200},
            nil
          )
        end,
        "handle_latency_measured_event" => fn ->
          Collector.handle_telemetry_event(
            [:observability, :latency, :measured],
            %{duration: :rand.uniform() * 50},
            %{operation: :db_query},
            nil
          )
        end,
        "handle_throughput_measured_event" => fn ->
          Collector.handle_telemetry_event(
            [:observability, :throughput, :measured],
            %{count: :rand.uniform(100)},
            %{operation: :api_requests},
            nil
          )
        end,
        "handle_error_rate_event" => fn ->
          Collector.handle_telemetry_event(
            [:observability, :error_rate, :measured],
            %{error_rate: :rand.uniform() * 0.1},
            %{operation: :service_calls},
            nil
          )
        end,
        "handle_request_with_error" => fn ->
          Collector.handle_telemetry_event(
            [:prismatic_web, :request, :duration],
            %{duration: :rand.uniform() * 100},
            %{method: "POST", path: "/api/data", status: 500},
            nil
          )
        end,
        "burst_telemetry_events" => fn ->
          Enum.each(1..50, fn _ ->
            Collector.handle_telemetry_event(
              [:prismatic_web, :request, :duration],
              %{duration: :rand.uniform() * 100},
              %{method: "GET", path: "/api/bench", status: 200},
              nil
            )
          end)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "collector_telemetry_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Telemetry handler benchmarks complete\n")
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp seed_collector_data(count) do
    Enum.each(1..count, fn i ->
      Collector.record_latency(:"seed_op_#{rem(i, 10)}", :rand.uniform() * 100)
      if rem(i, 5) == 0 do
        Collector.record_throughput(:"seed_throughput_#{rem(i, 5)}", :rand.uniform(50))
      end
      if rem(i, 10) == 0 do
        Collector.record_error(:"seed_error_#{rem(i, 3)}", :test_error)
      end
    end)
  end

  defp print_summary(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #                    COLLECTOR BENCHMARK SUITE COMPLETE                        #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}

    Results saved to:
      - #{@results_dir}/collector_recording_#{timestamp}.html
      - #{@results_dir}/collector_cast_#{timestamp}.html
      - #{@results_dir}/collector_call_#{timestamp}.html
      - #{@results_dir}/collector_summary_#{timestamp}.html
      - #{@results_dir}/collector_concurrent_#{timestamp}.html
      - #{@results_dir}/collector_threshold_#{timestamp}.html
      - #{@results_dir}/collector_circuit_breaker_#{timestamp}.html
      - #{@results_dir}/collector_telemetry_#{timestamp}.html

    Performance Targets:
      - Event throughput: >#{@targets.events_per_sec} events/sec
      - Recording latency: <#{@targets.recording_latency_us}us per event
      - Summary calculation: <#{@targets.summary_calculation_ms}ms
      - Concurrent scaling: >#{@targets.concurrent_scaling_factor * 100}% efficiency

    NO MERCY / NO DOUBTS: All performance targets must be met for production readiness.

    ################################################################################
    """)
  end
end

# ===========================================================================
# Run the benchmark suite
# ===========================================================================

MetricsCollectorBenchmark.run()
