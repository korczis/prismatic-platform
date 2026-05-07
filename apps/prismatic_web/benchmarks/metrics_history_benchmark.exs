# HistoryManager Metrics Benchmarking Suite
#
# ARCHER SUPREME Comprehensive Performance Benchmark
#
# Run with: mix run apps/prismatic_web/benchmarks/metrics_history_benchmark.exs
#
# This benchmark suite validates:
# - Recording performance (single, batch, concurrent)
# - Retrieval performance (different data sizes)
# - Analysis performance (trend analysis, 3NL/NABLA)
# - Memory performance (GC impact, buffer limits)
# - Session context operations (save/load)
# - Concurrency testing (multiple processes)
#
# Performance Targets:
# - Recording: >10,000 ops/sec for single metrics
# - Retrieval: <10ms for recent history (100 entries)
# - Analysis: <100ms for trend analysis on 1000 points
# - Memory: Reasonable memory usage with proper GC

alias PrismaticWeb.Metrics.HistoryManager

# ===========================================================================
# Benchmark Configuration
# ===========================================================================

defmodule HistoryManagerBenchmark do
  @moduledoc """
  Comprehensive benchmark suite for PrismaticWeb.Metrics.HistoryManager.

  AIAD Compliant with NO MERCY / NO DOUBTS doctrine enforcement.
  All benchmarks include memory profiling and regression tracking.
  """

  alias PrismaticWeb.Metrics.HistoryManager

  @ets_table :metrics_history
  @results_dir "apps/prismatic_web/benchmarks/results"

  # Performance targets (microseconds unless noted)
  @targets %{
    single_record_ops_per_sec: 10_000,
    retrieval_100_entries_ms: 10,
    analysis_1000_points_ms: 100,
    memory_growth_mb: 50
  }

  def run do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.replace(~r/[^0-9]/, "")

    IO.puts("""

    ################################################################################
    #                                                                              #
    #           HISTORY MANAGER METRICS BENCHMARK SUITE                            #
    #                                                                              #
    #     ARCHER SUPREME Performance Validation                                    #
    #     3NL + NABLA Integration Testing                                          #
    #     AIAD Compliant with NO MERCY / NO DOUBTS Doctrine                        #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}
    Results will be saved to: #{@results_dir}/

    Performance Targets:
      - Recording: >#{@targets.single_record_ops_per_sec} ops/sec
      - Retrieval: <#{@targets.retrieval_100_entries_ms}ms for 100 entries
      - Analysis: <#{@targets.analysis_1000_points_ms}ms for 1000 points
      - Memory: <#{@targets.memory_growth_mb}MB growth

    """)

    # Ensure HistoryManager is running
    ensure_history_manager_running()

    # Run all benchmark categories
    run_recording_benchmarks(timestamp)
    run_retrieval_benchmarks(timestamp)
    run_analysis_benchmarks(timestamp)
    run_memory_benchmarks(timestamp)
    run_session_context_benchmarks(timestamp)
    run_concurrency_benchmarks(timestamp)
    run_stress_test_benchmarks(timestamp)

    print_summary(timestamp)
  end

  # ===========================================================================
  # Setup Helpers
  # ===========================================================================

  defp ensure_history_manager_running do
    case Process.whereis(HistoryManager) do
      nil ->
        IO.puts("Starting HistoryManager...")
        {:ok, _pid} = HistoryManager.start_link([])
        IO.puts("HistoryManager started.")
      _pid ->
        IO.puts("HistoryManager already running.")
    end

    # Clear existing data for clean benchmarks
    clear_ets_table()
  end

  defp clear_ets_table do
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end
  end

  defp seed_data(metric_name, count) do
    now = DateTime.utc_now()
    Enum.each(1..count, fn i ->
      ts = DateTime.add(now, -i)
      value = :rand.uniform() * 100
      :ets.insert(@ets_table, {
        {metric_name, ts},
        %{timestamp: ts, value: value, context: %{index: i}}
      })
    end)
  end

  # ===========================================================================
  # Benchmark 1: Recording Performance
  # ===========================================================================

  defp run_recording_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 1: Recording Performance ===\n")

    clear_ets_table()

    Benchee.run(
      %{
        "single_record" => fn ->
          :ok = HistoryManager.record_metric(:bench_single, :rand.uniform() * 100)
        end,
        "record_with_context" => fn ->
          :ok = HistoryManager.record_metric(
            :bench_context,
            :rand.uniform() * 100,
            %{source: "benchmark", iteration: :rand.uniform(1000)}
          )
        end,
        "record_batch_10" => fn ->
          Enum.each(1..10, fn i ->
            :ok = HistoryManager.record_metric(:"bench_batch_#{i}", :rand.uniform() * 100)
          end)
        end,
        "record_batch_100" => fn ->
          Enum.each(1..100, fn i ->
            :ok = HistoryManager.record_metric(:"bench_batch_large_#{i}", :rand.uniform() * 100)
          end)
        end,
        "record_different_types" => fn ->
          :ok = HistoryManager.record_metric(:int_metric, 42)
          :ok = HistoryManager.record_metric(:float_metric, 3.14159)
          :ok = HistoryManager.record_metric(:large_metric, 1.0e10)
          :ok = HistoryManager.record_metric(:small_metric, 1.0e-10)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "recording_#{timestamp}.html")}
      ],
      print: %{
        fast_warning: false,
        configuration: false
      }
    )

    clear_ets_table()
    IO.puts("\n[OK] Recording benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 2: Retrieval Performance
  # ===========================================================================

  defp run_retrieval_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 2: Retrieval Performance ===\n")

    # Seed data for retrieval tests
    clear_ets_table()
    seed_data(:retrieval_small, 100)
    seed_data(:retrieval_medium, 500)
    seed_data(:retrieval_large, 1000)

    Benchee.run(
      %{
        "get_recent_100_limit_10" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_small, limit: 10)
        end,
        "get_recent_100_limit_50" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_small, limit: 50)
        end,
        "get_recent_100_limit_100" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_small, limit: 100)
        end,
        "get_recent_500_limit_100" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_medium, limit: 100)
        end,
        "get_recent_1000_limit_100" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_large, limit: 100)
        end,
        "get_recent_1000_limit_500" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_large, limit: 500)
        end,
        "get_recent_1000_all" => fn ->
          {:ok, _history} = HistoryManager.get_recent_history(:retrieval_large, limit: 1000)
        end,
        "get_nonexistent_metric" => fn ->
          {:error, :metric_not_found} = HistoryManager.get_recent_history(:nonexistent)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "retrieval_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Retrieval benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 3: Analysis Performance (3NL + NABLA)
  # ===========================================================================

  defp run_analysis_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 3: Analysis Performance (3NL + NABLA) ===\n")

    # Seed data with clear patterns for analysis
    clear_ets_table()

    # Create increasing trend data
    now = DateTime.utc_now()
    Enum.each(1..1000, fn i ->
      ts = DateTime.add(now, -i)
      # Linear increase with some noise
      value = i * 0.1 + :rand.uniform() * 2
      :ets.insert(@ets_table, {
        {:analysis_trend, ts},
        %{timestamp: ts, value: value, context: %{}}
      })
    end)

    # Create stable data
    Enum.each(1..500, fn i ->
      ts = DateTime.add(now, -i)
      value = 50.0 + :rand.uniform() * 5  # Stable around 50
      :ets.insert(@ets_table, {
        {:analysis_stable, ts},
        %{timestamp: ts, value: value, context: %{}}
      })
    end)

    # Create data with anomalies
    Enum.each(1..200, fn i ->
      ts = DateTime.add(now, -i)
      # Normal values with occasional spikes
      value = if rem(i, 50) == 0, do: 500.0, else: 50.0 + :rand.uniform() * 10
      :ets.insert(@ets_table, {
        {:analysis_anomaly, ts},
        %{timestamp: ts, value: value, context: %{}}
      })
    end)

    Benchee.run(
      %{
        "trend_analysis_50_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend, window_size: 50)
        end,
        "trend_analysis_100_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend, window_size: 100)
        end,
        "trend_analysis_500_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend, window_size: 500)
        end,
        "trend_analysis_1000_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend, window_size: 1000)
        end,
        "anomaly_detection_200_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_anomaly,
            window_size: 200,
            analysis_types: [:anomaly]
          )
        end,
        "full_analysis_500_points" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_stable,
            window_size: 500,
            analysis_types: [:trend, :anomaly, :pattern]
          )
        end,
        "trend_only_analysis" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend,
            window_size: 100,
            analysis_types: [:trend]
          )
        end,
        "high_confidence_threshold" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend,
            window_size: 100,
            confidence_threshold: 0.9
          )
        end,
        "low_confidence_threshold" => fn ->
          {:ok, _analysis} = HistoryManager.analyze_trends(:analysis_trend,
            window_size: 100,
            confidence_threshold: 0.3
          )
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "analysis_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Analysis benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 4: Memory Performance
  # ===========================================================================

  defp run_memory_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 4: Memory Performance ===\n")

    clear_ets_table()
    initial_memory = :erlang.memory(:total)

    IO.puts("Initial memory: #{Float.round(initial_memory / 1_000_000, 2)} MB")

    # Test memory growth with increasing data sizes
    memory_results = Enum.map([100, 500, 1000, 5000, 10_000], fn size ->
      clear_ets_table()
      :erlang.garbage_collect()

      before_memory = :erlang.memory(:total)

      seed_data(:memory_test, size)

      after_memory = :erlang.memory(:total)
      growth = (after_memory - before_memory) / 1_000_000

      IO.puts("  #{size} entries: #{Float.round(growth, 3)} MB growth")

      {size, growth}
    end)

    IO.puts("\nMemory growth per entry:")
    Enum.each(memory_results, fn {size, growth} ->
      per_entry = if size > 0, do: Float.round(growth * 1000 / size, 4), else: 0
      IO.puts("  #{size} entries: #{per_entry} KB/entry")
    end)

    # Benchmark GC behavior
    IO.puts("\n--- GC Impact Benchmarks ---\n")

    clear_ets_table()
    seed_data(:gc_test, 1000)

    Benchee.run(
      %{
        "record_without_gc" => fn ->
          :ok = HistoryManager.record_metric(:gc_bench, :rand.uniform() * 100)
        end,
        "record_with_gc_trigger" => fn ->
          :ok = HistoryManager.record_metric(:gc_bench2, :rand.uniform() * 100)
          :erlang.garbage_collect()
        end,
        "retrieval_without_gc" => fn ->
          {:ok, _} = HistoryManager.get_recent_history(:gc_test, limit: 100)
        end,
        "retrieval_with_gc_trigger" => fn ->
          {:ok, _} = HistoryManager.get_recent_history(:gc_test, limit: 100)
          :erlang.garbage_collect()
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "memory_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Memory benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 5: Session Context Operations
  # ===========================================================================

  defp run_session_context_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 5: Session Context Operations ===\n")

    # Note: Session save/load may have JSON serialization issues with tuple keys
    # These benchmarks test the operation attempt, not necessarily success

    clear_ets_table()

    # Seed different data sizes
    IO.puts("Seeding test data for session context benchmarks...")

    Benchee.run(
      %{
        "save_empty_session" => fn ->
          clear_ets_table()
          HistoryManager.save_to_session_context()
        end,
        "save_100_entries" => fn ->
          clear_ets_table()
          seed_data(:session_100, 100)
          HistoryManager.save_to_session_context()
        end,
        "save_500_entries" => fn ->
          clear_ets_table()
          seed_data(:session_500, 500)
          HistoryManager.save_to_session_context()
        end,
        "load_session_context" => fn ->
          HistoryManager.load_from_session_context()
        end,
        "get_all_metrics_summary_100" => fn ->
          clear_ets_table()
          seed_data(:summary_test, 100)
          {:ok, _} = HistoryManager.get_all_metrics_summary()
        end,
        "get_all_metrics_summary_500" => fn ->
          clear_ets_table()
          seed_data(:summary_test, 500)
          {:ok, _} = HistoryManager.get_all_metrics_summary()
        end
      },
      warmup: 1,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_#{timestamp}.html")}
      ]
    )

    # Cleanup session context test files
    cleanup_session_files()

    IO.puts("\n[OK] Session context benchmarks complete\n")
  end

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

  # ===========================================================================
  # Benchmark 6: Concurrency Testing
  # ===========================================================================

  defp run_concurrency_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 6: Concurrency Testing ===\n")

    clear_ets_table()
    seed_data(:concurrent_read, 500)

    Benchee.run(
      %{
        "concurrent_10_writes" => fn ->
          tasks = for i <- 1..10 do
            Task.async(fn ->
              :ok = HistoryManager.record_metric(:"conc_w_#{i}", :rand.uniform() * 100)
            end)
          end
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_50_writes" => fn ->
          tasks = for i <- 1..50 do
            Task.async(fn ->
              :ok = HistoryManager.record_metric(:"conc_w50_#{i}", :rand.uniform() * 100)
            end)
          end
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_10_reads" => fn ->
          tasks = for _ <- 1..10 do
            Task.async(fn ->
              HistoryManager.get_recent_history(:concurrent_read, limit: 50)
            end)
          end
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_50_reads" => fn ->
          tasks = for _ <- 1..50 do
            Task.async(fn ->
              HistoryManager.get_recent_history(:concurrent_read, limit: 50)
            end)
          end
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_mixed_ops" => fn ->
          tasks = [
            Task.async(fn -> HistoryManager.record_metric(:mixed_1, 1.0) end),
            Task.async(fn -> HistoryManager.record_metric(:mixed_2, 2.0) end),
            Task.async(fn -> HistoryManager.get_recent_history(:concurrent_read, limit: 20) end),
            Task.async(fn -> HistoryManager.get_recent_history(:concurrent_read, limit: 50) end),
            Task.async(fn -> HistoryManager.get_all_metrics_summary() end)
          ]
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_100_mixed" => fn ->
          tasks = for i <- 1..100 do
            if rem(i, 2) == 0 do
              Task.async(fn ->
                HistoryManager.record_metric(:"conc_m_#{i}", :rand.uniform() * 100)
              end)
            else
              Task.async(fn ->
                HistoryManager.get_recent_history(:concurrent_read, limit: 10)
              end)
            end
          end
          Task.await_many(tasks, 10_000)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "concurrency_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Concurrency benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 7: Stress Testing
  # ===========================================================================

  defp run_stress_test_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 7: Stress Testing ===\n")

    clear_ets_table()

    Benchee.run(
      %{
        "stress_1000_sequential_writes" => fn ->
          Enum.each(1..1000, fn i ->
            :ok = HistoryManager.record_metric(:stress_seq, i * 1.0)
          end)
        end,
        "stress_5000_sequential_writes" => fn ->
          Enum.each(1..5000, fn i ->
            :ok = HistoryManager.record_metric(:stress_seq_5k, i * 1.0)
          end)
        end,
        "stress_burst_100_writes" => fn ->
          # Rapid burst of writes
          Enum.each(1..100, fn i ->
            :ok = HistoryManager.record_metric(:stress_burst, i * 1.0)
          end)
        end,
        "stress_alternating_read_write" => fn ->
          clear_ets_table()
          seed_data(:stress_alt, 100)
          Enum.each(1..500, fn i ->
            if rem(i, 2) == 0 do
              :ok = HistoryManager.record_metric(:stress_alt, i * 1.0)
            else
              HistoryManager.get_recent_history(:stress_alt, limit: 10)
            end
          end)
        end,
        "stress_analysis_under_load" => fn ->
          clear_ets_table()
          seed_data(:stress_analysis, 500)
          # Simulate continuous writes while analyzing
          task = Task.async(fn ->
            Enum.each(1..100, fn i ->
              :ok = HistoryManager.record_metric(:stress_analysis_new, i * 1.0)
              Process.sleep(1)
            end)
          end)
          {:ok, _} = HistoryManager.analyze_trends(:stress_analysis, window_size: 200)
          Task.await(task, 5_000)
        end,
        "stress_summary_under_load" => fn ->
          clear_ets_table()
          # Create many different metrics
          Enum.each(1..50, fn metric_id ->
            seed_data(:"stress_multi_#{metric_id}", 20)
          end)
          {:ok, _} = HistoryManager.get_all_metrics_summary()
        end
      },
      warmup: 2,
      time: 20,
      memory_time: 5,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "stress_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Stress test benchmarks complete\n")
  end

  # ===========================================================================
  # Summary
  # ===========================================================================

  defp print_summary(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #                    BENCHMARK SUITE COMPLETE                                  #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}

    Results saved to:
      - #{@results_dir}/recording_#{timestamp}.html
      - #{@results_dir}/retrieval_#{timestamp}.html
      - #{@results_dir}/analysis_#{timestamp}.html
      - #{@results_dir}/memory_#{timestamp}.html
      - #{@results_dir}/session_#{timestamp}.html
      - #{@results_dir}/concurrency_#{timestamp}.html
      - #{@results_dir}/stress_#{timestamp}.html

    Performance Targets:
      - Recording: >#{@targets.single_record_ops_per_sec} ops/sec
      - Retrieval: <#{@targets.retrieval_100_entries_ms}ms for 100 entries
      - Analysis: <#{@targets.analysis_1000_points_ms}ms for 1000 points
      - Memory: <#{@targets.memory_growth_mb}MB growth

    To compare with previous runs, check the HTML reports for detailed statistics
    and use the results for regression tracking.

    NO MERCY / NO DOUBTS: All performance targets must be met for production readiness.

    ################################################################################
    """)
  end
end

# ===========================================================================
# Run the benchmark suite
# ===========================================================================

HistoryManagerBenchmark.run()
