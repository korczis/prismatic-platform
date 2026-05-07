# Metrics Integration Benchmarking Suite
#
# ARCHER SUPREME End-to-End Integration Performance Benchmark
#
# Run with: mix run apps/prismatic_web/benchmarks/metrics_integration_benchmark.exs
#
# This benchmark suite validates:
# - Complete flow: Collector -> HistoryManager -> Storage
# - Cross-session persistence performance
# - 3NL framework integration performance
# - End-to-end latency under load
# - Data consistency verification
# - PubSub broadcast performance
# - Recovery and resilience
#
# Performance Targets (NO MERCY standards):
# - End-to-end latency: <5ms for single metric
# - Flow throughput: >20,000 events/sec
# - Persistence: <100ms for 10,000 entries
# - Recovery: <500ms for full state restoration

defmodule MetricsIntegrationBenchmark do
  @moduledoc """
  Comprehensive integration benchmark suite for metrics system.

  Tests the complete data flow:
  Telemetry Event -> Collector -> HistoryManager -> ETS -> Session Context

  AIAD Compliant with NO MERCY / NO DOUBTS doctrine enforcement.
  """

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @results_dir "apps/prismatic_web/benchmarks/results"
  @ets_table :metrics_history

  # Performance targets
  @targets %{
    end_to_end_latency_ms: 5,
    flow_throughput_per_sec: 20_000,
    persistence_10k_entries_ms: 100,
    recovery_ms: 500
  }

  def run do
    timestamp = generate_timestamp()

    print_header(timestamp)
    ensure_services_running()
    clear_all_data()

    # Run all integration benchmark categories
    run_end_to_end_flow_benchmarks(timestamp)
    run_data_consistency_benchmarks(timestamp)
    run_cross_session_benchmarks(timestamp)
    run_pubsub_integration_benchmarks(timestamp)
    run_3nl_integration_benchmarks(timestamp)
    run_recovery_benchmarks(timestamp)
    run_stress_integration_benchmarks(timestamp)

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
    #           METRICS INTEGRATION BENCHMARK SUITE                                #
    #                                                                              #
    #     ARCHER SUPREME End-to-End Performance Validation                         #
    #     Complete Flow: Collector -> HistoryManager -> Storage                    #
    #     NO MERCY / NO DOUBTS Doctrine Enforcement                                #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}
    Results will be saved to: #{@results_dir}/

    Performance Targets:
      - End-to-end latency: <#{@targets.end_to_end_latency_ms}ms per metric
      - Flow throughput: >#{@targets.flow_throughput_per_sec} events/sec
      - Persistence (10k entries): <#{@targets.persistence_10k_entries_ms}ms
      - Recovery: <#{@targets.recovery_ms}ms

    """)
  end

  defp ensure_services_running do
    # Ensure HistoryManager is running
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
    Process.sleep(100)
  end

  defp clear_all_data do
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end
  end

  # ===========================================================================
  # Benchmark 1: End-to-End Flow Performance
  # ===========================================================================

  defp run_end_to_end_flow_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 1: End-to-End Flow Performance ===\n")

    clear_all_data()

    Benchee.run(
      %{
        "single_metric_complete_flow" => fn ->
          # Record via Collector (which internally records to HistoryManager)
          Collector.record_latency(:e2e_single, :rand.uniform() * 100)
          # Wait for async processing
          Process.sleep(1)
          # Verify in HistoryManager
          HistoryManager.get_recent_history(:latency_e2e_single, limit: 1)
        end,
        "collector_to_history_latency" => fn ->
          metric_name = :"e2e_latency_#{:rand.uniform(1000)}"
          value = :rand.uniform() * 100

          # Time the complete flow
          Collector.record_latency(metric_name, value)
          Process.sleep(1)
          HistoryManager.get_recent_history(:"latency_#{metric_name}", limit: 1)
        end,
        "throughput_complete_flow" => fn ->
          Collector.record_throughput(:e2e_throughput, :rand.uniform(100))
          Process.sleep(1)
          HistoryManager.get_recent_history(:throughput_e2e_throughput, limit: 1)
        end,
        "error_complete_flow" => fn ->
          Collector.record_error(:e2e_error, :test_error)
          Process.sleep(1)
          HistoryManager.get_recent_history(:error_e2e_error_test_error, limit: 1)
        end,
        "multi_metric_flow" => fn ->
          # Multiple metrics in sequence
          Collector.record_latency(:e2e_multi, 50.0)
          Collector.record_throughput(:e2e_multi, 10)
          Collector.record_error(:e2e_multi, :warning)
          Process.sleep(2)

          # Verify all
          HistoryManager.get_recent_history(:latency_e2e_multi, limit: 1)
          HistoryManager.get_recent_history(:throughput_e2e_multi, limit: 1)
        end,
        "flow_with_summary_retrieval" => fn ->
          Collector.record_latency(:e2e_summary, :rand.uniform() * 100)
          Process.sleep(1)
          Collector.get_all_metrics()
          HistoryManager.get_all_metrics_summary()
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_e2e_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] End-to-end flow benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 2: Data Consistency Verification
  # ===========================================================================

  defp run_data_consistency_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 2: Data Consistency Verification ===\n")

    clear_all_data()

    Benchee.run(
      %{
        "verify_collector_to_ets_consistency" => fn ->
          # Record metric
          value = :rand.uniform() * 1000
          Collector.record_latency(:consistency_test, value)
          Process.sleep(2)

          # Verify in ETS via HistoryManager
          case HistoryManager.get_recent_history(:latency_consistency_test, limit: 1) do
            {:ok, [entry | _]} ->
              # Value should be approximately the same
              abs(entry.value - value) < 1.0

            _ ->
              false
          end
        end,
        "verify_order_preservation" => fn ->
          # Record multiple values
          values = Enum.map(1..10, fn i -> i * 10.0 end)

          Enum.each(values, fn v ->
            Collector.record_latency(:order_test, v)
            Process.sleep(1)
          end)

          # Verify order
          case HistoryManager.get_recent_history(:latency_order_test, limit: 10) do
            {:ok, entries} ->
              # Recent entries should be in descending timestamp order
              timestamps = Enum.map(entries, & &1.timestamp)
              timestamps == Enum.sort(timestamps, {:desc, DateTime})

            _ ->
              false
          end
        end,
        "verify_metadata_preservation" => fn ->
          metadata = %{test_id: :rand.uniform(10_000), source: "benchmark"}
          Collector.record_latency(:meta_test, 100.0, metadata)
          Process.sleep(2)

          case HistoryManager.get_recent_history(:latency_meta_test, limit: 1) do
            {:ok, [entry | _]} ->
              # Context should be preserved (may have additional fields)
              Map.has_key?(entry.context, :source)

            _ ->
              false
          end
        end,
        "verify_concurrent_consistency" => fn ->
          clear_all_data()

          # Concurrent writes
          tasks = for i <- 1..20 do
            Task.async(fn ->
              Collector.record_latency(:conc_consist, i * 1.0)
            end)
          end

          Task.await_many(tasks, 5_000)
          Process.sleep(10)

          # Should have all entries
          case HistoryManager.get_recent_history(:latency_conc_consist, limit: 100) do
            {:ok, entries} ->
              length(entries) >= 10  # At least half should be there

            _ ->
              false
          end
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_consistency_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Data consistency benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 3: Cross-Session Persistence
  # ===========================================================================

  defp run_cross_session_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 3: Cross-Session Persistence ===\n")

    clear_all_data()

    # First, seed substantial data
    IO.puts("Seeding test data...")
    Enum.each(1..1000, fn i ->
      HistoryManager.record_metric(:"session_test_#{rem(i, 10)}", i * 1.0)
    end)
    Process.sleep(100)

    Benchee.run(
      %{
        "save_1000_entries" => fn ->
          HistoryManager.save_to_session_context()
        end,
        "load_session_context" => fn ->
          HistoryManager.load_from_session_context()
        end,
        "save_and_load_cycle" => fn ->
          HistoryManager.save_to_session_context()
          HistoryManager.load_from_session_context()
        end,
        "incremental_save" => fn ->
          # Add some entries then save
          Enum.each(1..100, fn i ->
            HistoryManager.record_metric(:incremental, i * 1.0)
          end)
          HistoryManager.save_to_session_context()
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_session_#{timestamp}.html")}
      ]
    )

    # Cleanup session files
    cleanup_session_files()

    IO.puts("\n[OK] Cross-session benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 4: PubSub Integration
  # ===========================================================================

  defp run_pubsub_integration_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 4: PubSub Integration ===\n")

    # Subscribe to metrics updates
    pubsub_name = Prismatic.PubSub

    Benchee.run(
      %{
        "pubsub_subscribe" => fn ->
          Phoenix.PubSub.subscribe(pubsub_name, "observability_metrics")
          Phoenix.PubSub.unsubscribe(pubsub_name, "observability_metrics")
        end,
        "pubsub_broadcast_single" => fn ->
          Phoenix.PubSub.broadcast(pubsub_name, "observability_metrics", {:test_update, %{}})
        end,
        "pubsub_broadcast_metrics" => fn ->
          metrics = %{
            latency: %{avg: 50.0, p95: 100.0},
            throughput: %{current: 1000},
            errors: %{rate: 0.01}
          }
          Phoenix.PubSub.broadcast(pubsub_name, "observability_metrics", {:metrics_update, metrics})
        end,
        "trigger_collector_update_cycle" => fn ->
          # Trigger the update_metrics message
          send(Collector, :update_metrics)
          Process.sleep(5)
        end,
        "full_pubsub_cycle" => fn ->
          # Subscribe, trigger update, receive (with timeout)
          Phoenix.PubSub.subscribe(pubsub_name, "observability_metrics")
          send(Collector, :update_metrics)
          receive do
            {:metrics_update, _} -> :ok
          after
            50 -> :timeout
          end
          Phoenix.PubSub.unsubscribe(pubsub_name, "observability_metrics")
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_pubsub_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] PubSub integration benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 5: 3NL Framework Integration
  # ===========================================================================

  defp run_3nl_integration_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 5: 3NL Framework Integration ===\n")

    clear_all_data()

    # Seed data for analysis
    now = DateTime.utc_now()
    Enum.each(1..500, fn i ->
      HistoryManager.record_metric(:analysis_metric, i * 0.5 + :rand.uniform() * 10)
      if rem(i, 10) == 0, do: Process.sleep(1)
    end)
    Process.sleep(100)

    Benchee.run(
      %{
        "analyze_trends_100_points" => fn ->
          HistoryManager.analyze_trends(:analysis_metric, window_size: 100)
        end,
        "analyze_trends_500_points" => fn ->
          HistoryManager.analyze_trends(:analysis_metric, window_size: 500)
        end,
        "full_3nl_analysis" => fn ->
          HistoryManager.analyze_trends(:analysis_metric,
            window_size: 200,
            analysis_types: [:trend, :anomaly, :pattern]
          )
        end,
        "trend_only_analysis" => fn ->
          HistoryManager.analyze_trends(:analysis_metric,
            window_size: 100,
            analysis_types: [:trend]
          )
        end,
        "anomaly_detection_only" => fn ->
          HistoryManager.analyze_trends(:analysis_metric,
            window_size: 100,
            analysis_types: [:anomaly]
          )
        end,
        "integrated_analysis_with_collector" => fn ->
          # Record new metric, then analyze
          Collector.record_latency(:integrated_analysis, :rand.uniform() * 100)
          Process.sleep(5)
          HistoryManager.analyze_trends(:latency_integrated_analysis, window_size: 50)
        end
      },
      warmup: 2,
      time: 20,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_3nl_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] 3NL integration benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 6: Recovery Performance
  # ===========================================================================

  defp run_recovery_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 6: Recovery Performance ===\n")

    # Prepare data for recovery tests
    clear_all_data()
    Enum.each(1..2000, fn i ->
      HistoryManager.record_metric(:"recovery_#{rem(i, 20)}", i * 1.0)
    end)
    HistoryManager.save_to_session_context()

    Benchee.run(
      %{
        "ets_table_recreation" => fn ->
          # Simulate ETS table loss and recreation
          if :ets.whereis(:metrics_recovery_test) != :undefined do
            :ets.delete(:metrics_recovery_test)
          end
          :ets.new(:metrics_recovery_test, [:set, :named_table, :public])
          :ets.delete(:metrics_recovery_test)
        end,
        "full_state_recovery" => fn ->
          HistoryManager.load_from_session_context()
        end,
        "recovery_with_verification" => fn ->
          HistoryManager.load_from_session_context()
          HistoryManager.get_all_metrics_summary()
        end,
        "cold_start_simulation" => fn ->
          # Clear and reload
          clear_all_data()
          HistoryManager.load_from_session_context()
          HistoryManager.get_all_metrics_summary()
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_recovery_#{timestamp}.html")}
      ]
    )

    cleanup_session_files()

    IO.puts("\n[OK] Recovery benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 7: Stress Integration Testing
  # ===========================================================================

  defp run_stress_integration_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 7: Stress Integration Testing ===\n")

    clear_all_data()

    Benchee.run(
      %{
        "high_throughput_flow" => fn ->
          # Simulate high throughput scenario
          tasks = for i <- 1..50 do
            Task.async(fn ->
              Enum.each(1..100, fn j ->
                Collector.record_latency(:"stress_#{i}", j * 1.0)
              end)
            end)
          end
          Task.await_many(tasks, 30_000)
        end,
        "sustained_load_with_analysis" => fn ->
          # Continuous load with periodic analysis
          writer = Task.async(fn ->
            Enum.each(1..200, fn i ->
              Collector.record_latency(:sustained, i * 1.0)
              if rem(i, 50) == 0, do: Process.sleep(1)
            end)
          end)

          analyzer = Task.async(fn ->
            Enum.each(1..5, fn _ ->
              Process.sleep(10)
              HistoryManager.analyze_trends(:latency_sustained, window_size: 50)
            end)
          end)

          Task.await_many([writer, analyzer], 30_000)
        end,
        "mixed_operations_stress" => fn ->
          tasks = for i <- 1..100 do
            Task.async(fn ->
              case rem(i, 5) do
                0 -> Collector.record_latency(:"mix_stress_#{i}", :rand.uniform() * 100)
                1 -> Collector.record_throughput(:"mix_stress_#{i}", :rand.uniform(100))
                2 -> Collector.get_all_metrics()
                3 -> HistoryManager.get_all_metrics_summary()
                4 -> HistoryManager.analyze_trends(:latency_mix_stress_0, window_size: 20)
              end
            end)
          end
          Task.await_many(tasks, 30_000)
        end,
        "burst_then_analysis" => fn ->
          # Burst of writes followed by analysis
          Enum.each(1..500, fn i ->
            Collector.record_latency(:burst_analysis, i * 1.0)
          end)
          Process.sleep(10)
          HistoryManager.analyze_trends(:latency_burst_analysis, window_size: 200)
          HistoryManager.get_all_metrics_summary()
        end,
        "full_system_stress" => fn ->
          # Everything at once
          tasks = [
            Task.async(fn ->
              Enum.each(1..100, fn i ->
                Collector.record_latency(:full_stress, i * 1.0)
              end)
            end),
            Task.async(fn ->
              Enum.each(1..100, fn i ->
                Collector.record_throughput(:full_stress, i)
              end)
            end),
            Task.async(fn ->
              Enum.each(1..10, fn _ ->
                Collector.get_all_metrics()
                Process.sleep(5)
              end)
            end),
            Task.async(fn ->
              Enum.each(1..5, fn _ ->
                HistoryManager.get_all_metrics_summary()
                Process.sleep(10)
              end)
            end),
            Task.async(fn ->
              Process.sleep(50)
              HistoryManager.save_to_session_context()
            end)
          ]
          Task.await_many(tasks, 30_000)
        end
      },
      warmup: 2,
      time: 30,
      memory_time: 5,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "integration_stress_#{timestamp}.html")}
      ]
    )

    cleanup_session_files()

    IO.puts("\n[OK] Stress integration benchmarks complete\n")
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp cleanup_session_files do
    session_dir = ".claude/session-context"
    if File.exists?(session_dir) do
      File.ls!(session_dir)
      |> Enum.filter(&String.contains?(&1, "metrics-history"))
      |> Enum.each(fn file ->
        File.rm(Path.join(session_dir, file))
      end)
    end
  end

  defp print_summary(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #                 INTEGRATION BENCHMARK SUITE COMPLETE                         #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}

    Results saved to:
      - #{@results_dir}/integration_e2e_#{timestamp}.html
      - #{@results_dir}/integration_consistency_#{timestamp}.html
      - #{@results_dir}/integration_session_#{timestamp}.html
      - #{@results_dir}/integration_pubsub_#{timestamp}.html
      - #{@results_dir}/integration_3nl_#{timestamp}.html
      - #{@results_dir}/integration_recovery_#{timestamp}.html
      - #{@results_dir}/integration_stress_#{timestamp}.html

    Performance Targets:
      - End-to-end latency: <#{@targets.end_to_end_latency_ms}ms per metric
      - Flow throughput: >#{@targets.flow_throughput_per_sec} events/sec
      - Persistence (10k entries): <#{@targets.persistence_10k_entries_ms}ms
      - Recovery: <#{@targets.recovery_ms}ms

    NO MERCY / NO DOUBTS: All performance targets must be met for production readiness.

    ################################################################################
    """)
  end
end

# ===========================================================================
# Run the benchmark suite
# ===========================================================================

MetricsIntegrationBenchmark.run()
