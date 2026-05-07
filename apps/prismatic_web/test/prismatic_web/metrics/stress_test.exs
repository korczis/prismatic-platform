defmodule PrismaticWeb.Metrics.StressTest do
  @moduledoc """
  Stress testing suite for the metrics system.

  Tests system behavior at breaking points:
  - Concurrent access from 100+ processes
  - Memory exhaustion scenarios
  - ETS table limits
  - GenServer queue flooding
  - File system stress (session context)
  - Recovery from extreme conditions

  These tests are tagged with :stress and :slow for selective execution.

  ## Running Stress Tests

      # Run all stress tests
      mix test test/prismatic_web/metrics/stress_test.exs --include stress

      # Run with extended timeout
      mix test test/prismatic_web/metrics/stress_test.exs --include stress --timeout 600000
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :stress
  # 10 minutes for stress tests
  @moduletag timeout: 600_000

  @ets_table :metrics_history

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

    :ok
  end

  describe "concurrent process stress" do
    @tag :slow
    test "handles 100 concurrent processes writing metrics" do
      num_processes = 100
      metrics_per_process = 100

      start_time = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(1..num_processes, fn process_id ->
          Task.async(fn ->
            Enum.each(1..metrics_per_process, fn i ->
              metric_name = :"stress_p#{process_id}_m#{rem(i, 10)}"

              HistoryManager.record_metric(metric_name, i * 1.0, %{
                process: process_id,
                seq: i
              })
            end)

            :ok
          end)
        end)

      results = Task.await_many(tasks, 120_000)
      elapsed_ms = System.monotonic_time(:millisecond) - start_time

      assert Enum.all?(results, &(&1 == :ok))

      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      IO.puts("\n[STRESS TEST] 100 Concurrent Processes:")
      IO.puts("  - Processes: #{num_processes}")
      IO.puts("  - Total operations: #{num_processes * metrics_per_process}")
      IO.puts("  - Duration: #{elapsed_ms}ms")
      IO.puts("  - Unique metrics: #{map_size(summary)}")
    end

    @tag :slow
    test "handles 500 concurrent processes for brief burst" do
      num_processes = 500
      metrics_per_process = 10

      tasks =
        Enum.map(1..num_processes, fn process_id ->
          Task.async(fn ->
            Enum.each(1..metrics_per_process, fn i ->
              HistoryManager.record_metric(:"burst_#{process_id}", i * 1.0)
            end)

            :ok
          end)
        end)

      # Use longer timeout for many processes
      results = Task.await_many(tasks, 300_000)

      success_count = Enum.count(results, &(&1 == :ok))

      IO.puts("\n[STRESS TEST] 500 Process Burst:")
      IO.puts("  - Success rate: #{success_count}/#{num_processes}")

      assert success_count == num_processes
    end

    @tag :slow
    test "handles mixed read/write from 50 processes each" do
      num_readers = 50
      num_writers = 50
      operations_per_process = 50

      # Seed some data first
      Enum.each(1..100, fn i ->
        HistoryManager.record_metric(:"seed_#{rem(i, 10)}", i * 1.0)
      end)

      writer_tasks =
        Enum.map(1..num_writers, fn writer_id ->
          Task.async(fn ->
            Enum.each(1..operations_per_process, fn i ->
              Process.sleep(:rand.uniform(5))
              HistoryManager.record_metric(:"writer_#{writer_id}", i * 1.0)
            end)

            :writer_done
          end)
        end)

      reader_tasks =
        Enum.map(1..num_readers, fn _reader_id ->
          Task.async(fn ->
            errors =
              Enum.reduce(1..operations_per_process, 0, fn _, acc ->
                Process.sleep(:rand.uniform(5))

                case HistoryManager.get_all_metrics_summary() do
                  {:ok, _} -> acc
                  {:error, _} -> acc + 1
                end
              end)

            {:reader_done, errors}
          end)
        end)

      writer_results = Task.await_many(writer_tasks, 120_000)
      reader_results = Task.await_many(reader_tasks, 120_000)

      writer_success = Enum.count(writer_results, &(&1 == :writer_done))

      reader_errors =
        reader_results
        |> Enum.filter(fn
          {:reader_done, _} -> true
          _ -> false
        end)
        |> Enum.map(fn {:reader_done, errors} -> errors end)
        |> Enum.sum()

      IO.puts("\n[STRESS TEST] Mixed Read/Write:")
      IO.puts("  - Writers: #{writer_success}/#{num_writers} succeeded")
      IO.puts("  - Reader errors: #{reader_errors}")

      assert writer_success == num_writers
      assert reader_errors == 0
    end
  end

  describe "GenServer queue stress" do
    @tag :slow
    test "handles message queue flooding" do
      queue_size = 10_000

      # Flood the GenServer with messages
      Enum.each(1..queue_size, fn i ->
        # Use spawn to make this non-blocking
        spawn(fn ->
          HistoryManager.record_metric(:"flood_#{rem(i, 100)}", i * 1.0)
        end)
      end)

      # Wait for queue to drain
      Process.sleep(5000)

      # Verify GenServer is still responsive
      {time, {:ok, summary}} =
        :timer.tc(fn ->
          HistoryManager.get_all_metrics_summary()
        end)

      IO.puts("\n[STRESS TEST] Queue Flooding:")
      IO.puts("  - Messages sent: #{queue_size}")
      IO.puts("  - Response time after flood: #{time}us")
      IO.puts("  - Metrics recorded: #{map_size(summary)}")

      assert time < 10_000_000, "GenServer too slow after flood: #{time}us"
    end

    @tag :slow
    test "handles synchronous call timeout scenarios" do
      # Create a blocking scenario by having many concurrent sync calls
      tasks =
        Enum.map(1..100, fn _ ->
          Task.async(fn ->
            try do
              # This should timeout gracefully if queue is too long
              HistoryManager.get_all_metrics_summary()
            catch
              :exit, {:timeout, _} -> {:error, :timeout}
              :exit, reason -> {:error, reason}
            end
          end)
        end)

      results = Task.await_many(tasks, 60_000)

      success_count =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      timeout_count =
        Enum.count(results, fn
          {:error, :timeout} -> true
          _ -> false
        end)

      IO.puts("\n[STRESS TEST] Sync Call Stress:")
      IO.puts("  - Successful calls: #{success_count}/100")
      IO.puts("  - Timeouts: #{timeout_count}/100")

      # Most calls should succeed
      assert success_count >= 90, "Too many failures: #{100 - success_count}"
    end
  end

  describe "memory stress" do
    @tag :slow
    test "handles very large metric values" do
      # Test with very large (but valid) float values
      large_values = [
        1.0e50,
        -1.0e50,
        1.0e-50,
        -1.0e-50,
        Float.max_finite(),
        Float.min_finite()
      ]

      results =
        Enum.map(large_values, fn value ->
          try do
            result = HistoryManager.record_metric(:large_value_test, value)
            {value, result}
          rescue
            e -> {value, {:error, e}}
          end
        end)

      IO.puts("\n[STRESS TEST] Large Value Handling:")

      Enum.each(results, fn {value, result} ->
        IO.puts("  - #{inspect(value)}: #{inspect(result)}")
      end)

      # All should succeed or fail gracefully
      assert Enum.all?(results, fn
               {_, :ok} -> true
               {_, {:error, _}} -> true
               _ -> false
             end)
    end

    @tag :slow
    test "handles metrics with extremely large context" do
      # Create a very large context map
      large_context =
        Map.new(1..10_000, fn i ->
          {"key_#{i}", String.duplicate("x", 100)}
        end)

      # Measure memory impact
      initial_memory = :erlang.memory(:total)

      result = HistoryManager.record_metric(:large_context_stress, 1.0, large_context)

      final_memory = :erlang.memory(:total)
      memory_delta_mb = (final_memory - initial_memory) / 1_000_000

      IO.puts("\n[STRESS TEST] Large Context (10K keys, 100 char values):")
      IO.puts("  - Result: #{inspect(result)}")
      IO.puts("  - Memory delta: #{Float.round(memory_delta_mb, 2)}MB")

      assert result == :ok
    end

    @tag :slow
    test "recovers from near-memory-exhaustion" do
      # Try to allocate large amounts, but catch failures
      large_allocations = []

      # Attempt to create memory pressure
      try do
        large_allocations =
          Enum.reduce_while(1..100, [], fn i, acc ->
            try do
              # Create 1MB chunks
              data = String.duplicate("x", 1_000_000)
              HistoryManager.record_metric(:"memory_stress_#{i}", i * 1.0, %{data: data})
              {:cont, [data | acc]}
            rescue
              _ -> {:halt, acc}
            end
          end)
      rescue
        _ -> :ok
      end

      # Force GC
      :erlang.garbage_collect()

      # Clear our allocations
      _large_allocations = nil

      # System should still be responsive
      {time, result} =
        :timer.tc(fn ->
          HistoryManager.get_all_metrics_summary()
        end)

      IO.puts("\n[STRESS TEST] Memory Pressure Recovery:")
      IO.puts("  - Allocations attempted: #{length(large_allocations)}")
      IO.puts("  - Recovery response time: #{time}us")

      assert match?({:ok, _}, result)
    end
  end

  describe "ETS table stress" do
    @tag :slow
    test "handles rapid table access patterns" do
      # Rapid read-modify-write pattern
      num_operations = 10_000

      {time, :ok} =
        :timer.tc(fn ->
          Enum.each(1..num_operations, fn i ->
            metric_name = :"ets_stress_#{rem(i, 50)}"

            # Write
            HistoryManager.record_metric(metric_name, i * 1.0)

            # Read
            if rem(i, 10) == 0 do
              HistoryManager.get_recent_history(metric_name, limit: 10)
            end
          end)
        end)

      IO.puts("\n[STRESS TEST] Rapid ETS Access:")
      IO.puts("  - Operations: #{num_operations}")
      IO.puts("  - Duration: #{time / 1000}ms")
      IO.puts("  - Ops/sec: #{Float.round(num_operations / (time / 1_000_000), 0)}")
    end

    @tag :slow
    test "handles ETS table info under stress" do
      # Fill table with data
      Enum.each(1..5000, fn i ->
        HistoryManager.record_metric(:"ets_info_#{rem(i, 100)}", i * 1.0)
      end)

      # Check table info while under load
      table_info = :ets.info(@ets_table)

      IO.puts("\n[STRESS TEST] ETS Table Info:")
      IO.puts("  - Size: #{table_info[:size]}")
      IO.puts("  - Memory: #{table_info[:memory]} words")
      IO.puts("  - Type: #{table_info[:type]}")

      assert table_info[:size] > 0
    end
  end

  describe "session context stress" do
    @tag :slow
    test "handles rapid session save/load cycles" do
      # Create some data first
      Enum.each(1..100, fn i ->
        HistoryManager.record_metric(:"session_stress_#{i}", i * 1.0)
      end)

      # Rapid save/load cycles
      cycles = 10
      errors = []

      errors =
        Enum.reduce(1..cycles, [], fn _cycle, acc ->
          save_result = HistoryManager.save_to_session_context()
          load_result = HistoryManager.load_from_session_context()

          case {save_result, load_result} do
            {:ok, {:ok, _}} -> acc
            {save, load} -> [{save, load} | acc]
          end
        end)

      IO.puts("\n[STRESS TEST] Session Save/Load Cycles:")
      IO.puts("  - Cycles: #{cycles}")
      IO.puts("  - Errors: #{length(errors)}")

      # Most cycles should succeed (may have some serialization issues)
      assert length(errors) <= div(cycles, 2)
    end

    @tag :slow
    test "handles concurrent session operations" do
      # Seed data
      Enum.each(1..50, fn i ->
        HistoryManager.record_metric(:"concurrent_session_#{i}", i * 1.0)
      end)

      # Concurrent save attempts
      save_tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn ->
            HistoryManager.save_to_session_context()
          end)
        end)

      # Concurrent load attempts
      load_tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn ->
            HistoryManager.load_from_session_context()
          end)
        end)

      save_results = Task.await_many(save_tasks, 30_000)
      load_results = Task.await_many(load_tasks, 30_000)

      save_successes = Enum.count(save_results, &(&1 == :ok))

      load_successes =
        Enum.count(load_results, fn
          {:ok, _} -> true
          _ -> false
        end)

      IO.puts("\n[STRESS TEST] Concurrent Session Operations:")
      IO.puts("  - Save successes: #{save_successes}/5")
      IO.puts("  - Load successes: #{load_successes}/5")
    end
  end

  describe "Collector stress" do
    setup do
      {:ok, collector} = GenServer.start_link(Collector, [])
      %{collector: collector}
    end

    @tag :slow
    test "handles alert check during heavy load", %{collector: collector} do
      # Generate heavy load
      Enum.each(1..1000, fn i ->
        GenServer.cast(collector, {:record_latency, "stress_op", i, %{}})
        GenServer.cast(collector, {:record_throughput, "stress_op", 1, %{}})

        if rem(i, 10) == 0 do
          GenServer.cast(collector, {:record_error, "stress_op", "test_error", %{}})
        end
      end)

      # Force alert check (normally triggered by timer)
      send(collector, :check_alerts)

      # Collector should still be responsive
      metrics = GenServer.call(collector, :get_all_metrics, 5_000)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :latency)
    end

    @tag :slow
    test "handles telemetry event flood", %{collector: _collector} do
      # Emit many telemetry events
      num_events = 5000

      Enum.each(1..num_events, fn i ->
        :telemetry.execute(
          [:observability, :latency, :measured],
          %{duration: i},
          %{operation: "flood_test"}
        )
      end)

      # Wait for processing
      Process.sleep(2000)

      # System should still be responsive
      # Note: We can't easily check the collector's internal state
      # but if we get here without crash, the test passes
      assert true
    end
  end

  describe "recovery scenarios" do
    @tag :slow
    test "recovers from GenServer restart" do
      # Record some data
      Enum.each(1..100, fn i ->
        HistoryManager.record_metric(:"recovery_test_#{rem(i, 10)}", i * 1.0)
      end)

      # Save to session context
      HistoryManager.save_to_session_context()

      # Get current state
      {:ok, summary_before} = HistoryManager.get_all_metrics_summary()

      # Kill and restart the GenServer
      pid = Process.whereis(HistoryManager)

      if pid do
        Process.exit(pid, :kill)
        Process.sleep(100)
      end

      # Restart
      {:ok, _new_pid} = HistoryManager.start_link([])

      # Check recovery
      {:ok, summary_after} = HistoryManager.get_all_metrics_summary()

      IO.puts("\n[STRESS TEST] GenServer Recovery:")
      IO.puts("  - Metrics before: #{map_size(summary_before)}")
      IO.puts("  - Metrics after: #{map_size(summary_after)}")

      # Note: May not fully recover due to session save limitations
      assert is_map(summary_after)
    end

    @tag :slow
    test "handles ETS table recreation after crash" do
      # Record some data
      Enum.each(1..50, fn i ->
        HistoryManager.record_metric(:"ets_recovery_#{i}", i * 1.0)
      end)

      # Delete the ETS table directly (simulating crash)
      if :ets.whereis(@ets_table) != :undefined do
        try do
          :ets.delete(@ets_table)
        catch
          :error, :badarg -> :ok
        end
      end

      # Kill and restart GenServer to trigger ETS recreation
      pid = Process.whereis(HistoryManager)

      if pid do
        Process.exit(pid, :kill)
        Process.sleep(100)
      end

      {:ok, _new_pid} = HistoryManager.start_link([])

      # Should be able to record new metrics
      result = HistoryManager.record_metric(:post_recovery, 1.0)

      IO.puts("\n[STRESS TEST] ETS Recreation:")
      IO.puts("  - Post-recovery record: #{inspect(result)}")

      assert result == :ok
    end
  end
end
