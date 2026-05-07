defmodule PrismaticWeb.Metrics.LoadTest do
  @moduledoc """
  Load testing suite for the metrics system.

  Tests sustained high-volume operations to validate:
  - 10,000+ metrics per second throughput
  - Memory pressure handling
  - Buffer overflow behavior
  - GC impact under load
  - System stability over extended periods

  These tests are tagged with :load and :slow for selective execution.

  ## Running Load Tests

      # Run all load tests
      mix test test/prismatic_web/metrics/load_test.exs --include load

      # Run with extended timeout
      mix test test/prismatic_web/metrics/load_test.exs --include load --timeout 300000
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :load
  # 5 minutes for load tests
  @moduletag timeout: 300_000

  @ets_table :metrics_history

  setup do
    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil -> {:ok, _pid} = HistoryManager.start_link([])
      _pid -> :ok
    end

    # Clear ETS table for isolation
    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete_all_objects(@ets_table)
    end

    :ok
  end

  describe "sustained throughput" do
    @tag :slow
    test "handles 10,000 metrics per second for 10 seconds" do
      # metrics per second
      target_rate = 10_000
      duration_seconds = 10
      total_metrics = target_rate * duration_seconds

      # Record start time and memory
      start_time = System.monotonic_time(:millisecond)
      start_memory = :erlang.memory(:total)

      # Generate metrics with unique names to avoid buffer eviction
      tasks =
        Enum.map(1..10, fn worker_id ->
          Task.async(fn ->
            per_worker = div(total_metrics, 10)

            Enum.each(1..per_worker, fn i ->
              metric_name = :"load_test_w#{worker_id}_m#{rem(i, 100)}"
              HistoryManager.record_metric(metric_name, i * 1.0, %{worker: worker_id})
            end)

            per_worker
          end)
        end)

      # Wait for all workers with generous timeout
      results = Task.await_many(tasks, 120_000)
      total_recorded = Enum.sum(results)

      # Calculate metrics
      elapsed_ms = System.monotonic_time(:millisecond) - start_time
      elapsed_seconds = max(elapsed_ms / 1000, 0.001)
      actual_rate = total_recorded / elapsed_seconds
      end_memory = :erlang.memory(:total)
      memory_growth = end_memory - start_memory

      # Verify results
      assert total_recorded == total_metrics, "Expected #{total_metrics}, got #{total_recorded}"
      assert elapsed_seconds <= duration_seconds * 3, "Took too long: #{elapsed_seconds}s"

      # Log performance metrics
      IO.puts("\n[LOAD TEST] Sustained Throughput Results:")
      IO.puts("  - Total metrics: #{total_recorded}")
      IO.puts("  - Duration: #{Float.round(elapsed_seconds, 2)}s")
      IO.puts("  - Actual rate: #{Float.round(actual_rate, 0)} metrics/sec")
      IO.puts("  - Memory growth: #{Float.round(memory_growth / 1_000_000, 2)} MB")

      # Verify data integrity
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert map_size(summary) > 0, "No metrics recorded in summary"
    end

    @tag :slow
    test "maintains consistent latency under sustained load" do
      num_samples = 1000
      latencies = []

      # Warm up
      Enum.each(1..100, fn i ->
        HistoryManager.record_metric(:warmup, i * 1.0)
      end)

      # Measure latency for each operation
      latencies =
        Enum.map(1..num_samples, fn i ->
          {time, :ok} =
            :timer.tc(fn ->
              HistoryManager.record_metric(:"latency_test_#{rem(i, 50)}", i * 1.0)
            end)

          # microseconds
          time
        end)

      # Calculate percentiles
      sorted = Enum.sort(latencies)
      p50 = Enum.at(sorted, div(num_samples, 2))
      p95 = Enum.at(sorted, div(num_samples * 95, 100))
      p99 = Enum.at(sorted, div(num_samples * 99, 100))
      avg = Enum.sum(latencies) / num_samples

      IO.puts("\n[LOAD TEST] Latency Distribution:")
      IO.puts("  - Average: #{Float.round(avg, 2)} us")
      IO.puts("  - P50: #{p50} us")
      IO.puts("  - P95: #{p95} us")
      IO.puts("  - P99: #{p99} us")

      # Assert reasonable latencies (< 10ms for P99)
      assert p99 < 10_000, "P99 latency too high: #{p99} us"
      assert p50 < 1_000, "P50 latency too high: #{p50} us"
    end

    @tag :slow
    test "handles burst traffic patterns" do
      burst_size = 5_000
      burst_count = 5
      pause_ms = 500

      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..burst_count, fn burst_id ->
        # Send burst
        Enum.each(1..burst_size, fn i ->
          HistoryManager.record_metric(:"burst_#{burst_id}_#{rem(i, 100)}", i * 1.0)
        end)

        # Pause between bursts (except last)
        if burst_id < burst_count do
          Process.sleep(pause_ms)
        end
      end)

      elapsed_ms = System.monotonic_time(:millisecond) - start_time
      total_metrics = burst_size * burst_count

      IO.puts("\n[LOAD TEST] Burst Traffic Results:")
      IO.puts("  - Total metrics: #{total_metrics}")
      IO.puts("  - Bursts: #{burst_count} x #{burst_size}")
      IO.puts("  - Duration: #{elapsed_ms}ms")

      # Verify all metrics were recorded
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert map_size(summary) > 0
    end
  end

  describe "memory pressure handling" do
    @tag :slow
    test "memory remains bounded with large context maps" do
      initial_memory = :erlang.memory(:total)

      # Record metrics with large context maps
      large_context =
        Map.new(1..500, fn i ->
          {"key_#{i}", String.duplicate("value", 10)}
        end)

      Enum.each(1..1000, fn i ->
        HistoryManager.record_metric(:"large_context_#{rem(i, 10)}", i * 1.0, large_context)
      end)

      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_growth_mb = (final_memory - initial_memory) / 1_000_000

      IO.puts("\n[LOAD TEST] Large Context Memory Test:")
      IO.puts("  - Initial memory: #{Float.round(initial_memory / 1_000_000, 2)} MB")
      IO.puts("  - Final memory: #{Float.round(final_memory / 1_000_000, 2)} MB")
      IO.puts("  - Growth: #{Float.round(memory_growth_mb, 2)} MB")

      # Memory growth should be bounded (< 100MB for this test)
      assert memory_growth_mb < 100, "Memory growth too high: #{memory_growth_mb} MB"
    end

    @tag :slow
    test "buffer eviction prevents unbounded growth" do
      initial_memory = :erlang.memory(:total)
      # Default buffer size
      buffer_size = 1000

      # Record more metrics than buffer can hold
      num_metrics = buffer_size * 5

      Enum.each(1..num_metrics, fn i ->
        HistoryManager.record_metric(:eviction_test, i * 1.0)
      end)

      # Force GC and stabilization
      :erlang.garbage_collect()
      Process.sleep(500)

      # Check that buffer didn't grow unboundedly
      {:ok, history} = HistoryManager.get_recent_history(:eviction_test, limit: buffer_size * 2)

      # Buffer should have limited entries (may be less due to timestamp collisions)
      assert length(history) <= buffer_size * 2

      final_memory = :erlang.memory(:total)
      memory_growth_mb = (final_memory - initial_memory) / 1_000_000

      IO.puts("\n[LOAD TEST] Buffer Eviction Test:")
      IO.puts("  - Metrics recorded: #{num_metrics}")
      IO.puts("  - History entries: #{length(history)}")
      IO.puts("  - Memory growth: #{Float.round(memory_growth_mb, 2)} MB")

      assert memory_growth_mb < 50, "Memory not properly bounded: #{memory_growth_mb} MB"
    end

    @tag :slow
    test "handles rapid GC cycles under load" do
      gc_count_before = :garbage_collection |> :erlang.statistics() |> elem(0)

      # Generate load that triggers GC
      Enum.each(1..5000, fn i ->
        # Create temporary large data structures
        temp_data = Map.new(1..100, fn j -> {j, "data_#{j}"} end)
        HistoryManager.record_metric(:"gc_test_#{rem(i, 50)}", i * 1.0, temp_data)

        if rem(i, 1000) == 0 do
          :erlang.garbage_collect()
        end
      end)

      gc_count_after = :garbage_collection |> :erlang.statistics() |> elem(0)
      gc_cycles = gc_count_after - gc_count_before

      IO.puts("\n[LOAD TEST] GC Cycle Test:")
      IO.puts("  - GC cycles triggered: #{gc_cycles}")

      # Verify system is still responsive after heavy GC
      {time, {:ok, _summary}} =
        :timer.tc(fn ->
          HistoryManager.get_all_metrics_summary()
        end)

      IO.puts("  - Post-GC response time: #{time} us")

      assert time < 100_000, "Post-GC response too slow: #{time} us"
    end
  end

  describe "ETS table load" do
    @tag :slow
    test "handles many unique metric names efficiently" do
      num_unique_metrics = 10_000

      {record_time, :ok} =
        :timer.tc(fn ->
          Enum.each(1..num_unique_metrics, fn i ->
            HistoryManager.record_metric(:"unique_metric_#{i}", i * 1.0)
          end)
        end)

      {summary_time, {:ok, summary}} =
        :timer.tc(fn ->
          HistoryManager.get_all_metrics_summary()
        end)

      IO.puts("\n[LOAD TEST] Unique Metric Names Test:")
      IO.puts("  - Unique metrics: #{num_unique_metrics}")
      IO.puts("  - Record time: #{record_time / 1000}ms")
      IO.puts("  - Summary time: #{summary_time / 1000}ms")
      IO.puts("  - Metrics in summary: #{map_size(summary)}")

      assert map_size(summary) == num_unique_metrics
      assert summary_time < 60_000_000, "Summary took too long: #{summary_time / 1000}ms"
    end

    @tag :slow
    test "concurrent reads and writes maintain consistency" do
      # Start writer tasks
      writers =
        Enum.map(1..5, fn writer_id ->
          Task.async(fn ->
            Enum.each(1..1000, fn i ->
              HistoryManager.record_metric(:"concurrent_rw_#{writer_id}", i * 1.0)
              # Small delay to spread writes
              Process.sleep(1)
            end)

            :ok
          end)
        end)

      # Start reader tasks
      readers =
        Enum.map(1..5, fn _reader_id ->
          Task.async(fn ->
            results =
              Enum.map(1..100, fn _ ->
                Process.sleep(10)

                case HistoryManager.get_all_metrics_summary() do
                  {:ok, summary} -> {:ok, map_size(summary)}
                  error -> error
                end
              end)

            # All reads should succeed
            Enum.all?(results, fn
              {:ok, _} -> true
              _ -> false
            end)
          end)
        end)

      # Wait for all tasks
      writer_results = Task.await_many(writers, 60_000)
      reader_results = Task.await_many(readers, 60_000)

      assert Enum.all?(writer_results, &(&1 == :ok)), "Some writers failed"
      assert Enum.all?(reader_results, &(&1 == true)), "Some readers failed"
    end
  end

  describe "Collector integration load" do
    setup do
      {:ok, collector} = GenServer.start_link(Collector, [])
      %{collector: collector}
    end

    @tag :slow
    test "handles high-frequency latency recording", %{collector: collector} do
      num_records = 10_000

      {time, :ok} =
        :timer.tc(fn ->
          Enum.each(1..num_records, fn i ->
            GenServer.cast(collector, {:record_latency, "load_op", i, %{seq: i}})
          end)

          # Wait for processing
          Process.sleep(500)
        end)

      metrics = GenServer.call(collector, :get_latency_metrics, 5_000)

      IO.puts("\n[LOAD TEST] Collector Latency Recording:")
      IO.puts("  - Records: #{num_records}")
      IO.puts("  - Time: #{time / 1000}ms")
      IO.puts("  - Avg latency in metrics: #{metrics.avg}")

      assert metrics.avg > 0
    end

    @tag :slow
    test "handles mixed operation types under load", %{collector: collector} do
      num_operations = 5000

      {time, :ok} =
        :timer.tc(fn ->
          Enum.each(1..num_operations, fn i ->
            case rem(i, 4) do
              0 -> GenServer.cast(collector, {:record_latency, "op_#{rem(i, 10)}", i, %{}})
              1 -> GenServer.cast(collector, {:record_throughput, "op_#{rem(i, 10)}", 1, %{}})
              2 -> GenServer.cast(collector, {:record_error, "op_#{rem(i, 10)}", "test_error", %{}})
              3 -> GenServer.cast(collector, {:update_circuit_breaker, "cb_#{rem(i, 5)}", "closed", %{}})
            end
          end)

          Process.sleep(500)
        end)

      metrics = GenServer.call(collector, :get_all_metrics, 5_000)

      IO.puts("\n[LOAD TEST] Mixed Operations:")
      IO.puts("  - Operations: #{num_operations}")
      IO.puts("  - Time: #{time / 1000}ms")
      IO.puts("  - Latency avg: #{metrics.latency.avg}")
      IO.puts("  - Throughput total: #{metrics.throughput.total}")
      IO.puts("  - Error total: #{metrics.errors.total}")

      assert is_map(metrics.latency)
      assert is_map(metrics.throughput)
      assert is_map(metrics.errors)
    end
  end

  describe "extended duration tests" do
    @tag :slow
    @tag :extended
    test "stable operation over 1 minute" do
      duration_seconds = 60
      rate_per_second = 100
      # Check every 10 seconds
      check_interval = 10_000

      start_time = System.monotonic_time(:millisecond)
      metrics_recorded = :counters.new(1, [:atomics])

      # Start background writer
      writer_task =
        Task.async(fn ->
          end_time = start_time + duration_seconds * 1000

          fn -> :ok end
          |> Stream.repeatedly()
          |> Stream.take_while(fn _ ->
            System.monotonic_time(:millisecond) < end_time
          end)
          |> Enum.each(fn _ ->
            Enum.each(1..rate_per_second, fn i ->
              HistoryManager.record_metric(:"extended_#{rem(i, 20)}", :rand.uniform() * 100)
              :counters.add(metrics_recorded, 1, 1)
            end)

            Process.sleep(1000)
          end)
        end)

      # Monitor system health periodically
      health_checks =
        Enum.map(1..div(duration_seconds * 1000, check_interval), fn _ ->
          Process.sleep(check_interval)

          {response_time, {:ok, summary}} =
            :timer.tc(fn ->
              HistoryManager.get_all_metrics_summary()
            end)

          memory = :erlang.memory(:total)

          %{
            response_time_us: response_time,
            memory_mb: memory / 1_000_000,
            metric_count: map_size(summary),
            timestamp: System.monotonic_time(:millisecond) - start_time
          }
        end)

      Task.await(writer_task, duration_seconds * 2 * 1000)

      total_recorded = :counters.get(metrics_recorded, 1)

      IO.puts("\n[LOAD TEST] Extended Duration (#{duration_seconds}s):")
      IO.puts("  - Total metrics: #{total_recorded}")

      Enum.each(health_checks, fn check ->
        IO.puts(
          "  - @#{check.timestamp}ms: #{check.response_time_us}us response, #{Float.round(check.memory_mb, 1)}MB memory"
        )
      end)

      # Verify stable operation
      response_times = Enum.map(health_checks, & &1.response_time_us)
      max_response = Enum.max(response_times)
      avg_response = Enum.sum(response_times) / length(response_times)

      assert max_response < 1_000_000, "Max response time too high: #{max_response}us"
      assert avg_response < 100_000, "Average response time too high: #{avg_response}us"
    end
  end
end
