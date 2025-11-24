defmodule Prismatic.Blackboard.PerformanceTest do
  @moduledoc """
  Performance and load testing for the Blackboard system.

  Tests system behavior under various load conditions, measures throughput,
  latency, memory usage, and concurrent operation performance.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Blackboard.Agenda
  alias Prismatic.Blackboard.Runtime
  alias Prismatic.Blackboard.Store
  alias Prismatic.Blackboard.Types.Activation
  alias Prismatic.Blackboard.Types.Frame
  alias Prismatic.Blackboard.Types.Meta
  alias Prismatic.Blackboard.Types.Provenance
  alias Test.Support.BlackboardGenerators

  @moduletag :performance
  @moduletag :load_test

  # Performance test configuration
  @small_load 100
  @medium_load 1_000
  @large_load 10_000
  @concurrent_processes 10
  @timeout_ms 60_000

  setup_all do
    Application.ensure_all_started(:prismatic)
    :ok
  end

  setup do
    # Initialize clean storage for each test
    {:ok, _} = Store.init([])
    clean_all_data()

    # Start runtime with performance configuration
    {:ok, runtime_pid} =
      Runtime.start_link(
        max_workers: 8,
        timeout_ms: 10_000,
        max_queue_size: 500
      )

    {:ok, agenda_pid} =
      Agenda.start_link(
        max_activations_per_cycle: 100,
        fairness_rotation: true
      )

    register_test_knowledge_sources()

    on_exit(fn ->
      if Process.alive?(runtime_pid), do: GenServer.stop(runtime_pid)
      if Process.alive?(agenda_pid), do: GenServer.stop(agenda_pid)
    end)

    {:ok, runtime: runtime_pid, agenda: agenda_pid}
  end

  describe "frame storage performance" do
    test "measures frame insertion throughput" do
      frame_counts = [@small_load, @medium_load, @large_load]

      results =
        Enum.map(frame_counts, fn count ->
          frames = generate_test_frames(count)

          {duration_ms, :ok} =
            :timer.tc(
              fn ->
                Enum.each(frames, &Store.put_frame/1)
              end,
              :millisecond
            )

          throughput = count / (duration_ms / 1000)
          avg_latency = duration_ms / count

          IO.puts(
            "Frame insertion - Count: #{count}, Duration: #{duration_ms}ms, " <>
              "Throughput: #{Float.round(throughput, 2)} ops/sec, " <>
              "Avg Latency: #{Float.round(avg_latency, 3)}ms"
          )

          %{
            count: count,
            duration_ms: duration_ms,
            throughput_ops_per_sec: throughput,
            avg_latency_ms: avg_latency
          }
        end)

      # Verify performance characteristics
      [small, medium, large] = results

      # Throughput should scale reasonably (not linearly due to overhead)
      assert small.throughput_ops_per_sec > 500
      assert medium.throughput_ops_per_sec > 200
      assert large.throughput_ops_per_sec > 100

      # Latency should remain reasonable
      assert small.avg_latency_ms < 10
      assert medium.avg_latency_ms < 50
      assert large.avg_latency_ms < 100
    end

    test "measures frame retrieval performance with cache" do
      # Pre-populate with frames
      frames = generate_test_frames(@medium_load)
      Enum.each(frames, &Store.put_frame/1)

      frame_ids = Enum.map(frames, & &1.id)

      # Measure cold cache performance
      {cold_duration_ms, _} =
        :timer.tc(
          fn ->
            Enum.each(frame_ids, &Store.get_frame/1)
          end,
          :millisecond
        )

      # Measure warm cache performance
      {warm_duration_ms, _} =
        :timer.tc(
          fn ->
            Enum.each(frame_ids, &Store.get_frame/1)
          end,
          :millisecond
        )

      cold_throughput = @medium_load / (cold_duration_ms / 1000)
      warm_throughput = @medium_load / (warm_duration_ms / 1000)

      IO.puts(
        "Frame retrieval - Cold cache: #{Float.round(cold_throughput, 2)} ops/sec, " <>
          "Warm cache: #{Float.round(warm_throughput, 2)} ops/sec, " <>
          "Speedup: #{Float.round(warm_throughput / cold_throughput, 2)}x"
      )

      # Cache should provide significant speedup
      assert warm_throughput > cold_throughput * 1.5
      # At least 1K ops/sec from cache
      assert warm_throughput > 1_000
    end

    test "concurrent frame operations performance" do
      frame_count_per_process = div(@medium_load, @concurrent_processes)

      {duration_ms, results} =
        :timer.tc(
          fn ->
            tasks =
              for i <- 1..@concurrent_processes do
                Task.async(fn ->
                  frames = generate_test_frames(frame_count_per_process, "proc-#{i}")

                  # Measure insertion time for this process
                  {insert_time, :ok} =
                    :timer.tc(
                      fn ->
                        Enum.each(frames, &Store.put_frame/1)
                      end,
                      :millisecond
                    )

                  # Measure retrieval time for this process
                  frame_ids = Enum.map(frames, & &1.id)

                  {retrieve_time, _} =
                    :timer.tc(
                      fn ->
                        Enum.map(frame_ids, &Store.get_frame/1)
                      end,
                      :millisecond
                    )

                  %{
                    process_id: i,
                    insert_time_ms: insert_time,
                    retrieve_time_ms: retrieve_time,
                    frames_processed: frame_count_per_process
                  }
                end)
              end

            Task.await_many(tasks, @timeout_ms)
          end,
          :millisecond
        )

      total_frames = @concurrent_processes * frame_count_per_process
      overall_throughput = total_frames / (duration_ms / 1000)

      avg_insert_time = Enum.sum(Enum.map(results, & &1.insert_time_ms)) / @concurrent_processes
      avg_retrieve_time = Enum.sum(Enum.map(results, & &1.retrieve_time_ms)) / @concurrent_processes

      IO.puts(
        "Concurrent operations - Processes: #{@concurrent_processes}, " <>
          "Total frames: #{total_frames}, Duration: #{duration_ms}ms, " <>
          "Overall throughput: #{Float.round(overall_throughput, 2)} ops/sec"
      )

      IO.puts(
        "Average insert time: #{Float.round(avg_insert_time, 2)}ms, " <>
          "Average retrieve time: #{Float.round(avg_retrieve_time, 2)}ms"
      )

      # Concurrent operations should maintain reasonable performance
      assert overall_throughput > 500
      # 5 seconds max for batch insert
      assert avg_insert_time < 5000
      # 2 seconds max for batch retrieve
      assert avg_retrieve_time < 2000
    end
  end

  describe "knowledge source execution performance" do
    test "measures activation execution throughput", %{runtime: runtime} do
      # Create frames and activations for testing
      frames = generate_test_frames(@small_load)
      Enum.each(frames, &Store.put_frame/1)

      activations =
        Enum.map(frames, fn frame ->
          %Activation{
            id: "perf-activation-#{frame.id}",
            ks_id: :test_echo_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end)

      # Measure sequential execution
      {sequential_duration_ms, sequential_results} =
        :timer.tc(
          fn ->
            Enum.map(activations, fn activation ->
              frame = Enum.find(frames, &(&1.id == activation.frame_id))
              Runtime.execute_activation(runtime, activation, frame)
            end)
          end,
          :millisecond
        )

      successful_executions = Enum.count(sequential_results, &match?({:ok, _}, &1))
      sequential_throughput = successful_executions / (sequential_duration_ms / 1000)

      IO.puts(
        "Sequential KS execution - Count: #{@small_load}, " <>
          "Successful: #{successful_executions}, " <>
          "Duration: #{sequential_duration_ms}ms, " <>
          "Throughput: #{Float.round(sequential_throughput, 2)} ops/sec"
      )

      # Verify execution performance
      # 95% success rate
      assert successful_executions >= @small_load * 0.95
      # At least 10 ops/sec
      assert sequential_throughput > 10
    end

    test "measures concurrent activation execution", %{runtime: runtime} do
      # Create frames for concurrent execution test
      frames = generate_test_frames(@medium_load)
      Enum.each(frames, &Store.put_frame/1)

      activations =
        Enum.map(frames, fn frame ->
          %Activation{
            id: "concurrent-activation-#{frame.id}",
            ks_id: :test_echo_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end)

      # Execute in parallel batches
      batch_size = div(length(activations), @concurrent_processes)
      batches = Enum.chunk_every(activations, batch_size)

      {concurrent_duration_ms, batch_results} =
        :timer.tc(
          fn ->
            tasks =
              Enum.map(batches, fn batch ->
                Task.async(fn ->
                  Enum.map(batch, fn activation ->
                    frame = Enum.find(frames, &(&1.id == activation.frame_id))
                    Runtime.execute_activation(runtime, activation, frame)
                  end)
                end)
              end)

            Task.await_many(tasks, @timeout_ms)
          end,
          :millisecond
        )

      all_results = List.flatten(batch_results)
      successful_concurrent = Enum.count(all_results, &match?({:ok, _}, &1))
      concurrent_throughput = successful_concurrent / (concurrent_duration_ms / 1000)

      IO.puts(
        "Concurrent KS execution - Total activations: #{length(activations)}, " <>
          "Successful: #{successful_concurrent}, " <>
          "Duration: #{concurrent_duration_ms}ms, " <>
          "Throughput: #{Float.round(concurrent_throughput, 2)} ops/sec"
      )

      # Concurrent execution should be significantly faster
      # 90% success rate
      assert successful_concurrent >= length(activations) * 0.90
      # Better than sequential
      assert concurrent_throughput > 20
    end

    test "worker pool performance under load", %{runtime: runtime} do
      # Test worker pool behavior with more work than workers
      # From runtime configuration
      worker_count = 8
      # 5x oversubscription
      work_items = worker_count * 5

      frames = generate_test_frames(work_items)
      Enum.each(frames, &Store.put_frame/1)

      activations =
        Enum.map(frames, fn frame ->
          %Activation{
            id: "pool-test-#{frame.id}",
            # Use slow KS to test queueing
            ks_id: :test_slow_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end)

      # Submit all work simultaneously
      start_time = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(activations, fn activation ->
          Task.async(fn ->
            frame = Enum.find(frames, &(&1.id == activation.frame_id))
            Runtime.execute_activation(runtime, activation, frame)
          end)
        end)

      # Monitor worker pool status during execution
      pool_status_samples = []

      monitor_task =
        Task.async(fn ->
          for _ <- 1..10 do
            status = Runtime.get_worker_status(runtime)
            [{System.monotonic_time(:millisecond), status} | pool_status_samples]
          end
        end)

      # Wait for completion
      results = Task.await_many(tasks, @timeout_ms)
      pool_samples = Task.await(monitor_task, 5000)

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      throughput = successful_count / (total_duration / 1000)

      # Analyze pool utilization
      max_utilization =
        pool_samples
        |> Enum.map(fn {_time, status} ->
          status.max_workers - status.available_workers
        end)
        |> Enum.max()

      IO.puts(
        "Worker pool performance - Work items: #{work_items}, " <>
          "Workers: #{worker_count}, Duration: #{total_duration}ms, " <>
          "Throughput: #{Float.round(throughput, 2)} ops/sec, " <>
          "Max utilization: #{max_utilization}/#{worker_count}"
      )

      # Pool should handle oversubscription effectively
      # 80% success rate
      assert successful_count >= work_items * 0.80
      # Should fully utilize workers
      assert max_utilization == worker_count
      # Reasonable throughput despite slow operations
      assert throughput > 5
    end
  end

  describe "agenda system performance" do
    test "agenda scheduling performance under load", %{agenda: agenda} do
      # Create large number of activations for scheduling
      activation_count = @medium_load

      activations =
        for i <- 1..activation_count do
          %Activation{
            id: "agenda-test-#{i}",
            ks_id: Enum.random([:ks_1, :ks_2, :ks_3, :ks_4, :ks_5]),
            frame_id: "frame-#{i}",
            salience: :rand.uniform(),
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end

      # Measure agenda submission performance
      {submit_duration_ms, :ok} =
        :timer.tc(
          fn ->
            Enum.each(activations, &Agenda.add_activation(agenda, &1))
          end,
          :millisecond
        )

      submit_throughput = activation_count / (submit_duration_ms / 1000)

      # Measure agenda scheduling performance
      scheduled_count = 0

      {schedule_duration_ms, final_count} =
        :timer.tc(
          fn ->
            # Run scheduling cycles until all activations are processed
            schedule_all_activations(agenda, 0, activation_count)
          end,
          :millisecond
        )

      schedule_throughput = final_count / (schedule_duration_ms / 1000)

      IO.puts(
        "Agenda performance - Activations: #{activation_count}, " <>
          "Submit time: #{submit_duration_ms}ms (#{Float.round(submit_throughput, 2)} ops/sec), " <>
          "Schedule time: #{schedule_duration_ms}ms (#{Float.round(schedule_throughput, 2)} ops/sec), " <>
          "Scheduled: #{final_count}"
      )

      # Agenda should handle large loads efficiently
      # Fast submission
      assert submit_throughput > 1_000
      # Reasonable scheduling
      assert schedule_throughput > 100
      # All activations scheduled
      assert final_count == activation_count
    end

    test "fairness algorithm performance" do
      # Test fairness with heavily skewed salience distribution
      ks_types = [:high_priority_ks, :medium_priority_ks, :low_priority_ks]

      activations =
        for i <- 1..1000 do
          ks_type = Enum.random(ks_types)

          salience =
            case ks_type do
              # 0.9-1.0
              :high_priority_ks -> 0.9 + :rand.uniform() * 0.1
              # 0.4-0.6
              :medium_priority_ks -> 0.4 + :rand.uniform() * 0.2
              # 0.0-0.2
              :low_priority_ks -> 0.0 + :rand.uniform() * 0.2
            end

          %Activation{
            id: "fairness-test-#{i}",
            ks_id: ks_type,
            frame_id: "frame-#{i}",
            salience: salience,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end

      {:ok, agenda} =
        Agenda.start_link(
          max_activations_per_cycle: 50,
          fairness_rotation: true
        )

      # Submit all activations
      Enum.each(activations, &Agenda.add_activation(agenda, &1))

      # Track scheduling order to measure fairness
      scheduled_order = []

      {duration_ms, final_order} =
        :timer.tc(
          fn ->
            collect_scheduled_activations(agenda, [])
          end,
          :millisecond
        )

      # Analyze fairness distribution
      ks_distribution =
        final_order
        |> Enum.group_by(& &1.ks_id)
        |> Map.new(fn {ks_id, acts} -> {ks_id, length(acts)} end)

      total_scheduled = length(final_order)
      throughput = total_scheduled / (duration_ms / 1000)

      IO.puts(
        "Fairness performance - Duration: #{duration_ms}ms, " <>
          "Throughput: #{Float.round(throughput, 2)} ops/sec, " <>
          "Scheduled: #{total_scheduled}"
      )

      IO.puts("Distribution: #{inspect(ks_distribution)}")

      # Each KS type should get reasonable representation
      high_pct = (ks_distribution[:high_priority_ks] || 0) / total_scheduled
      medium_pct = (ks_distribution[:medium_priority_ks] || 0) / total_scheduled
      low_pct = (ks_distribution[:low_priority_ks] || 0) / total_scheduled

      # Fairness should prevent complete starvation
      # High priority gets more, but not all
      assert high_pct > 0.4 && high_pct < 0.8
      # Medium gets fair share
      assert medium_pct > 0.1 && medium_pct < 0.4
      # Low priority gets some representation (anti-starvation)
      assert low_pct > 0.05

      GenServer.stop(agenda)
    end
  end

  describe "memory usage performance" do
    test "memory consumption under load" do
      initial_memory = :erlang.memory(:total)

      # Load test with large frames
      large_frames =
        for i <- 1..@small_load do
          %Frame{
            id: "memory-test-#{i}",
            type: :large_data,
            level: :raw,
            slots: %{
              # 10KB per frame
              "data" => String.duplicate("x", 10_000),
              "index" => i,
              "metadata" => %{
                "nested" => %{
                  "deep" => %{
                    "structure" => List.duplicate("value", 100)
                  }
                }
              }
            },
            tags: [:memory_test, :large],
            meta: Meta.new("performance_test"),
            provenance: Provenance.new()
          }
        end

      # Store all frames and measure memory growth
      Enum.each(large_frames, &Store.put_frame/1)
      after_storage_memory = :erlang.memory(:total)

      # Retrieve all frames to test cache memory usage
      retrieved_frames =
        Enum.map(large_frames, fn frame ->
          {:ok, retrieved} = Store.get_frame(frame.id)
          retrieved
        end)

      after_retrieval_memory = :erlang.memory(:total)

      # Clean up and force garbage collection
      clean_all_data()
      :erlang.garbage_collect()

      # Removed: # Removed: Process.sleep(100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Allow cleanup to complete
      after_cleanup_memory = :erlang.memory(:total)

      # Calculate memory usage
      storage_growth = after_storage_memory - initial_memory
      cache_growth = after_retrieval_memory - after_storage_memory
      cleanup_effectiveness = after_retrieval_memory - after_cleanup_memory

      IO.puts(
        "Memory usage - Initial: #{format_bytes(initial_memory)}, " <>
          "After storage: #{format_bytes(after_storage_memory)} " <>
          "(+#{format_bytes(storage_growth)}), " <>
          "After cache: #{format_bytes(after_retrieval_memory)} " <>
          "(+#{format_bytes(cache_growth)}), " <>
          "After cleanup: #{format_bytes(after_cleanup_memory)} " <>
          "(-#{format_bytes(cleanup_effectiveness)})"
      )

      # Verify memory usage is reasonable
      # ~15KB per frame with overhead
      frame_size_estimate = @small_load * 15_000
      # Allow 2x overhead
      assert storage_growth < frame_size_estimate * 2
      # Cache shouldn't duplicate all data
      assert cache_growth < frame_size_estimate
      # Should clean up most memory
      assert cleanup_effectiveness > storage_growth * 0.5

      # Verify all frames were handled correctly
      assert length(retrieved_frames) == @small_load
    end

    test "memory leak detection during extended operation" do
      initial_memory = :erlang.memory(:total)
      memory_samples = [initial_memory]

      # Run extended operation cycles
      for cycle <- 1..10 do
        # Create and process frames
        frames = generate_test_frames(100, "cycle-#{cycle}")
        Enum.each(frames, &Store.put_frame/1)

        # Retrieve some frames
        sample_ids = frames |> Enum.take(50) |> Enum.map(& &1.id)
        Enum.each(sample_ids, &Store.get_frame/1)

        # Clean up this cycle's data
        Enum.each(frames, fn frame ->
          Store.delete_frame(frame.id)
        end)

        # Force garbage collection
        :erlang.garbage_collect()
        # Sample memory usage
        current_memory = :erlang.memory(:total)
        memory_samples = [current_memory | memory_samples]

        if rem(cycle, 3) == 0 do
          IO.puts("Cycle #{cycle}: Memory = #{format_bytes(current_memory)}")
        end
      end

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Analyze memory trend
      memory_trend =
        memory_samples
        |> Enum.reverse()
        |> Enum.with_index()
        |> Enum.map(fn {mem, idx} -> mem - initial_memory end)

      max_growth = Enum.max(memory_trend)
      avg_growth = Enum.sum(memory_trend) / length(memory_trend)

      IO.puts(
        "Memory leak analysis - Initial: #{format_bytes(initial_memory)}, " <>
          "Final: #{format_bytes(final_memory)}, " <>
          "Growth: #{format_bytes(memory_growth)}, " <>
          "Max growth: #{format_bytes(max_growth)}, " <>
          "Avg growth: #{format_bytes(avg_growth)}"
      )

      # Memory growth should be minimal (allow for some VM overhead)
      # Less than 50MB growth
      assert memory_growth < 50_000_000
      # Max spike less than 100MB
      assert max_growth < 100_000_000
      # Average growth less than 25MB
      assert avg_growth < 25_000_000
    end
  end

  describe "end-to-end performance scenarios" do
    test "complete blackboard workflow performance", %{runtime: runtime, agenda: agenda} do
      scenario_start = System.monotonic_time(:millisecond)

      # Step 1: Bulk frame creation
      IO.puts("Step 1: Creating #{@medium_load} frames...")

      {frame_creation_time, frames} =
        :timer.tc(
          fn ->
            generate_test_frames(@medium_load, "e2e-test")
          end,
          :millisecond
        )

      # Step 2: Frame storage
      IO.puts("Step 2: Storing frames...")

      {storage_time, :ok} =
        :timer.tc(
          fn ->
            Enum.each(frames, &Store.put_frame/1)
          end,
          :millisecond
        )

      # Step 3: Activation generation
      IO.puts("Step 3: Generating activations...")

      {activation_gen_time, activations} =
        :timer.tc(
          fn ->
            frames
            # Activate half the frames
            |> Enum.take(div(@medium_load, 2))
            |> Enum.map(fn frame ->
              %Activation{
                id: "e2e-activation-#{frame.id}",
                ks_id: Enum.random([:test_echo_ks, :test_slow_ks]),
                frame_id: frame.id,
                salience: :rand.uniform(),
                status: :pending,
                created_at: DateTime.utc_now()
              }
            end)
          end,
          :millisecond
        )

      # Step 4: Agenda scheduling
      IO.puts("Step 4: Scheduling activations...")

      {scheduling_time, :ok} =
        :timer.tc(
          fn ->
            Enum.each(activations, &Agenda.add_activation(agenda, &1))
          end,
          :millisecond
        )

      # Step 5: Execution simulation
      IO.puts("Step 5: Executing activations...")

      {execution_time, execution_results} =
        :timer.tc(
          fn ->
            # Process activations in smaller batches to simulate real-time processing
            activations
            |> Enum.chunk_every(50)
            |> Enum.flat_map(fn batch ->
              Enum.map(batch, fn activation ->
                frame = Enum.find(frames, &(&1.id == activation.frame_id))
                Runtime.execute_activation(runtime, activation, frame)
              end)
            end)
          end,
          :millisecond
        )

      scenario_end = System.monotonic_time(:millisecond)
      total_scenario_time = scenario_end - scenario_start

      # Calculate metrics
      successful_executions = Enum.count(execution_results, &match?({:ok, _}, &1))
      overall_throughput = @medium_load / (total_scenario_time / 1000)

      # Report comprehensive performance metrics
      IO.puts("\n=== End-to-End Performance Report ===")
      IO.puts("Frame creation: #{frame_creation_time}ms")
      IO.puts("Frame storage: #{storage_time}ms (#{Float.round(@medium_load / (storage_time / 1000), 2)} ops/sec)")
      IO.puts("Activation generation: #{activation_gen_time}ms")

      IO.puts(
        "Agenda scheduling: #{scheduling_time}ms (#{Float.round(length(activations) / (scheduling_time / 1000), 2)} ops/sec)"
      )

      IO.puts("Activation execution: #{execution_time}ms (#{successful_executions}/#{length(activations)} successful)")
      IO.puts("Total scenario time: #{total_scenario_time}ms")
      IO.puts("Overall throughput: #{Float.round(overall_throughput, 2)} operations/sec")

      # Performance assertions
      # Complete in under 1 minute
      assert total_scenario_time < 60_000
      # 85% success rate
      assert successful_executions >= length(activations) * 0.85
      # Minimum overall throughput
      assert overall_throughput > 50
    end
  end

  ## Helper Functions

  defp generate_test_frames(count, prefix \\ "test") do
    for i <- 1..count do
      %Frame{
        id: "#{prefix}-frame-#{i}",
        type: Enum.random([:user_input, :sensor_data, :analysis_result]),
        level: Enum.random([:raw, :features, :analysis]),
        slots: %{
          "index" => i,
          "data" => "test data #{i}",
          "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
        },
        tags: [:performance_test],
        meta: Meta.new("performance_test"),
        provenance: Provenance.new()
      }
    end
  end

  defp clean_all_data do
    :mnesia.clear_table(:frames)
    :mnesia.clear_table(:activations)
    :mnesia.clear_table(:transcripts)
  rescue
    _ -> :ok
  end

  defp register_test_knowledge_sources do
    # Register simple test KS for performance testing
    Runtime.register_ks(:test_echo_ks, TestEchoKS, %{enabled: true})
    Runtime.register_ks(:test_slow_ks, TestSlowKS, %{enabled: true})
  end

  defp schedule_all_activations(agenda, scheduled_count, total_count) do
    if scheduled_count >= total_count do
      scheduled_count
    else
      case Agenda.get_next_activations(agenda, 10) do
        [] ->
          # No more activations available
          scheduled_count

        activations when is_list(activations) ->
          new_count = scheduled_count + length(activations)
          # Mark activations as processed
          Enum.each(activations, fn activation ->
            Agenda.complete_activation(agenda, activation.id, {:ok, []})
          end)

          schedule_all_activations(agenda, new_count, total_count)
      end
    end
  end

  defp collect_scheduled_activations(agenda, collected) do
    case Agenda.get_next_activations(agenda, 20) do
      [] ->
        collected

      activations when is_list(activations) ->
        # Mark as completed and continue collecting
        Enum.each(activations, fn activation ->
          Agenda.complete_activation(agenda, activation.id, {:ok, []})
        end)

        collect_scheduled_activations(agenda, collected ++ activations)
    end
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} bytes"
    end
  end
end

# Test Knowledge Sources for performance testing

defmodule TestEchoKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input", "type: :analysis_result"]
  def salience(_frame), do: 0.5

  def execute(frame) do
    # Simple echo operation - minimal processing time
    output_frame = %Prismatic.Blackboard.Types.Frame{
      id: "echo-#{frame.id}",
      type: :echo_response,
      level: :features,
      slots: %{"original" => frame.slots, "processed_at" => DateTime.utc_now()},
      tags: [:echo, :test],
      meta: Prismatic.Blackboard.Types.Meta.new("test_echo_ks"),
      provenance: Prismatic.Blackboard.Types.Provenance.new()
    }

    {:ok, [output_frame]}
  end
end

defmodule TestSlowKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :sensor_data"]
  def salience(_frame), do: 0.3

  def execute(_frame) do
    # Simulate processing time (but not too slow for performance tests)
    # 10-50ms random delay
    Process.sleep(Enum.random(10..50))
    {:ok, []}
  end
end
