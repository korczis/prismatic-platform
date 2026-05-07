defmodule Prismatic.Blackboard.LoadTest do
  @moduledoc """
  Load testing for the Blackboard system under stress conditions.

  Tests system behavior under extreme load, resource exhaustion scenarios,
  concurrent access patterns, and resilience under failure conditions.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard.Agenda
  alias Prismatic.Blackboard.Runtime
  alias Prismatic.Blackboard.Store
  alias Prismatic.Blackboard.Types.Activation
  alias Prismatic.Blackboard.Types.Frame
  alias Prismatic.Blackboard.Types.Meta
  alias Prismatic.Blackboard.Types.Provenance

  @moduletag :load_test
  @moduletag :stress_test

  # Load test configuration
  @stress_load 50_000
  @max_concurrent_processes 50
  # 5 minutes
  @stress_timeout_ms 300_000
  @memory_pressure_frames 100_000

  setup_all do
    Application.ensure_all_started(:prismatic)
    :ok
  end

  setup do
    # Clean storage
    {:ok, _} = Store.init([])
    clean_all_data()

    # High-capacity runtime for load testing
    {:ok, runtime_pid} =
      Runtime.start_link(
        max_workers: 16,
        timeout_ms: 30_000,
        max_queue_size: 1000
      )

    {:ok, agenda_pid} =
      Agenda.start_link(
        max_activations_per_cycle: 200,
        fairness_rotation: true
      )

    register_load_test_knowledge_sources()

    on_exit(fn ->
      if Process.alive?(runtime_pid), do: GenServer.stop(runtime_pid)
      if Process.alive?(agenda_pid), do: GenServer.stop(agenda_pid)
    end)

    {:ok, runtime: runtime_pid, agenda: agenda_pid}
  end

  describe "extreme load scenarios" do
    @tag :slow
    @tag timeout: @stress_timeout_ms
    test "massive frame storage stress test" do
      IO.puts("Starting massive frame storage test with #{@stress_load} frames...")

      # Monitor system resources during test
      monitor_pid = spawn_link(fn -> monitor_system_resources("storage_stress") end)

      # Generate frames in batches to avoid memory exhaustion
      batch_size = 5_000
      total_batches = div(@stress_load, batch_size)

      {total_duration, batch_results} =
        :timer.tc(
          fn ->
            for batch_num <- 1..total_batches do
              IO.puts("Processing batch #{batch_num}/#{total_batches}...")

              {batch_duration, :ok} =
                :timer.tc(
                  fn ->
                    batch_frames = generate_load_test_frames(batch_size, "stress-batch-#{batch_num}")
                    Enum.each(batch_frames, &Store.put_frame/1)
                  end,
                  :millisecond
                )

              # Verify a sample of frames were stored correctly
              sample_frame = List.first(batch_frames)
              {:ok, retrieved} = Store.get_frame(sample_frame.id)
              assert retrieved.id == sample_frame.id

              %{batch: batch_num, duration_ms: batch_duration, frames: batch_size}
            end
          end,
          :millisecond
        )

      send(monitor_pid, :stop)

      # Calculate performance metrics
      total_throughput = @stress_load / (total_duration / 1000)
      avg_batch_duration = total_duration / total_batches

      IO.puts("\n=== Massive Storage Stress Test Results ===")
      IO.puts("Total frames: #{@stress_load}")
      IO.puts("Total duration: #{format_duration(total_duration)}")
      IO.puts("Overall throughput: #{Float.round(total_throughput, 2)} frames/sec")
      IO.puts("Average batch duration: #{Float.round(avg_batch_duration, 2)}ms")

      # Verify system survived the stress test
      # Minimum acceptable throughput
      assert total_throughput > 100
      # Max 1 minute per batch
      assert avg_batch_duration < 60_000

      # Verify data integrity with random sampling
      verify_data_integrity_sample(1000, "stress-batch")
    end

    @tag :slow
    @tag timeout: @stress_timeout_ms
    test "concurrent access storm" do
      IO.puts("Starting concurrent access storm with #{@max_concurrent_processes} processes...")

      frames_per_process = 1_000
      total_frames = @max_concurrent_processes * frames_per_process

      monitor_pid = spawn_link(fn -> monitor_system_resources("concurrent_storm") end)

      {total_duration, process_results} =
        :timer.tc(
          fn ->
            # Launch all processes simultaneously
            tasks =
              for process_id <- 1..@max_concurrent_processes do
                Task.async(fn ->
                  process_frames = generate_load_test_frames(frames_per_process, "storm-proc-#{process_id}")

                  # Each process does: store, retrieve, update, delete operations
                  {store_time, :ok} =
                    :timer.tc(
                      fn ->
                        Enum.each(process_frames, &Store.put_frame/1)
                      end,
                      :millisecond
                    )

                  {retrieve_time, retrieved_frames} =
                    :timer.tc(
                      fn ->
                        Enum.map(process_frames, fn frame ->
                          {:ok, retrieved} = Store.get_frame(frame.id)
                          retrieved
                        end)
                      end,
                      :millisecond
                    )

                  {update_time, :ok} =
                    :timer.tc(
                      fn ->
                        Enum.each(retrieved_frames, fn frame ->
                          updated_frame = %{frame | slots: Map.put(frame.slots, "updated", true)}
                          Store.update_frame(frame.id, updated_frame)
                        end)
                      end,
                      :millisecond
                    )

                  {delete_time, :ok} =
                    :timer.tc(
                      fn ->
                        Enum.each(process_frames, fn frame ->
                          Store.delete_frame(frame.id)
                        end)
                      end,
                      :millisecond
                    )

                  %{
                    process_id: process_id,
                    frames_processed: frames_per_process,
                    store_time_ms: store_time,
                    retrieve_time_ms: retrieve_time,
                    update_time_ms: update_time,
                    delete_time_ms: delete_time,
                    total_time_ms: store_time + retrieve_time + update_time + delete_time
                  }
                end)
              end

            Task.await_many(tasks, @stress_timeout_ms)
          end,
          :millisecond
        )

      send(monitor_pid, :stop)

      # Analyze results
      successful_processes = length(process_results)
      # 4 ops per frame
      total_operations = successful_processes * frames_per_process * 4
      overall_throughput = total_operations / (total_duration / 1000)

      avg_store_time = Enum.sum(Enum.map(process_results, & &1.store_time_ms)) / successful_processes
      avg_retrieve_time = Enum.sum(Enum.map(process_results, & &1.retrieve_time_ms)) / successful_processes
      avg_update_time = Enum.sum(Enum.map(process_results, & &1.update_time_ms)) / successful_processes
      avg_delete_time = Enum.sum(Enum.map(process_results, & &1.delete_time_ms)) / successful_processes

      IO.puts("\n=== Concurrent Access Storm Results ===")
      IO.puts("Concurrent processes: #{@max_concurrent_processes}")
      IO.puts("Successful processes: #{successful_processes}")
      IO.puts("Total operations: #{total_operations}")
      IO.puts("Total duration: #{format_duration(total_duration)}")
      IO.puts("Overall throughput: #{Float.round(overall_throughput, 2)} ops/sec")
      IO.puts("Avg store time: #{Float.round(avg_store_time, 2)}ms")
      IO.puts("Avg retrieve time: #{Float.round(avg_retrieve_time, 2)}ms")
      IO.puts("Avg update time: #{Float.round(avg_update_time, 2)}ms")
      IO.puts("Avg delete time: #{Float.round(avg_delete_time, 2)}ms")

      # Verify system stability under extreme concurrency
      # All processes should complete
      assert successful_processes == @max_concurrent_processes
      # Minimum acceptable concurrent throughput
      assert overall_throughput > 500
      # Store operations should complete reasonably
      assert avg_store_time < 30_000
      # Retrieve should be faster
      assert avg_retrieve_time < 10_000
    end

    @tag :slow
    @tag timeout: @stress_timeout_ms
    test "memory pressure scenarios" do
      IO.puts("Starting memory pressure test with #{@memory_pressure_frames} large frames...")

      initial_memory = :erlang.memory(:total)
      memory_samples = [{0, initial_memory}]

      monitor_pid = spawn_link(fn -> monitor_system_resources("memory_pressure") end)

      # Create frames with large payloads to pressure memory
      {creation_duration, large_frames} =
        :timer.tc(
          fn ->
            for i <- 1..@memory_pressure_frames do
              %Frame{
                id: "memory-pressure-#{i}",
                type: :large_payload,
                level: :raw,
                slots: %{
                  # 50KB per frame
                  "large_data" => String.duplicate("x", 50_000),
                  "index" => i,
                  "nested_structure" => generate_large_nested_structure(100),
                  "timestamp" => DateTime.to_iso8601(DateTime.truncate(DateTime.utc_now(), :second))
                },
                tags: [:memory_pressure, :large_payload],
                meta: Meta.new("memory_pressure_test"),
                provenance: Provenance.new()
              }
            end
          end,
          :millisecond
        )

      after_creation_memory = :erlang.memory(:total)
      memory_samples = [{1, after_creation_memory} | memory_samples]

      # Store frames in batches with memory monitoring
      batch_size = 1_000
      batches = Enum.chunk_every(large_frames, batch_size)

      {storage_duration, :ok} =
        :timer.tc(
          fn ->
            batches
            |> Enum.with_index(1)
            |> Enum.each(fn {batch, batch_num} ->
              Enum.each(batch, &Store.put_frame/1)

              # Force GC every few batches
              if rem(batch_num, 5) == 0 do
                :erlang.garbage_collect()
                current_memory = :erlang.memory(:total)
                memory_samples = [{batch_num + 1, current_memory} | memory_samples]
                IO.puts("Batch #{batch_num}: Memory = #{format_bytes(current_memory)}")
              end
            end)
          end,
          :millisecond
        )

      after_storage_memory = :erlang.memory(:total)
      memory_samples = [{99, after_storage_memory} | memory_samples]

      # Test retrieval under memory pressure
      sample_ids = large_frames |> Enum.take(1000) |> Enum.map(& &1.id)

      {retrieval_duration, retrieved_frames} =
        :timer.tc(
          fn ->
            Enum.map(sample_ids, &Store.get_frame/1)
          end,
          :millisecond
        )

      after_retrieval_memory = :erlang.memory(:total)
      memory_samples = [{100, after_retrieval_memory} | memory_samples]

      send(monitor_pid, :stop)

      # Clean up and measure memory release
      {cleanup_duration, :ok} =
        :timer.tc(
          fn ->
            Enum.each(large_frames, fn frame ->
              Store.delete_frame(frame.id)
            end)

            :erlang.garbage_collect()

            # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Allow cleanup to complete
          end,
          :millisecond
        )

      final_memory = :erlang.memory(:total)

      # Analyze memory usage patterns
      memory_growth = after_storage_memory - initial_memory
      peak_memory = memory_samples |> Enum.map(&elem(&1, 1)) |> Enum.max()
      # Expected vs actual
      memory_efficiency = @memory_pressure_frames * 60_000 / memory_growth

      successful_retrievals = Enum.count(retrieved_frames, &match?({:ok, _}, &1))

      IO.puts("\n=== Memory Pressure Test Results ===")
      IO.puts("Frames created: #{@memory_pressure_frames}")
      IO.puts("Frame creation time: #{format_duration(creation_duration)}")
      IO.puts("Storage time: #{format_duration(storage_duration)}")
      IO.puts("Retrieval time: #{format_duration(retrieval_duration)}")
      IO.puts("Cleanup time: #{format_duration(cleanup_duration)}")
      IO.puts("Initial memory: #{format_bytes(initial_memory)}")
      IO.puts("Peak memory: #{format_bytes(peak_memory)}")
      IO.puts("Final memory: #{format_bytes(final_memory)}")
      IO.puts("Memory growth: #{format_bytes(memory_growth)}")
      IO.puts("Memory efficiency: #{Float.round(memory_efficiency, 2)}")
      IO.puts("Successful retrievals: #{successful_retrievals}/#{length(sample_ids)}")

      # Verify system handled memory pressure appropriately
      # Less than 8GB growth
      assert memory_growth < 8_000_000_000
      # 95% retrieval success
      assert successful_retrievals >= length(sample_ids) * 0.95
      # Cleanup should free most memory
      assert final_memory < initial_memory + 100_000_000
    end
  end

  describe "knowledge source execution under load" do
    @tag :slow
    @tag timeout: @stress_timeout_ms
    test "massive activation processing", %{runtime: runtime, agenda: agenda} do
      activation_count = 10_000
      IO.puts("Starting massive activation processing with #{activation_count} activations...")

      # Create frames for activations
      frames = generate_load_test_frames(activation_count, "massive-activation")
      Enum.each(frames, &Store.put_frame/1)

      # Create activations with mixed KS types
      activations =
        Enum.map(frames, fn frame ->
          ks_id = Enum.random([:load_test_fast_ks, :load_test_medium_ks, :load_test_slow_ks])

          %Activation{
            id: "massive-activation-#{frame.id}",
            ks_id: ks_id,
            frame_id: frame.id,
            salience: :rand.uniform(),
            status: :pending,
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end)

      monitor_pid = spawn_link(fn -> monitor_system_resources("massive_activation") end)

      # Submit all activations to agenda
      {submission_duration, :ok} =
        :timer.tc(
          fn ->
            Enum.each(activations, &Agenda.add_activation(agenda, &1))
          end,
          :millisecond
        )

      # Process activations in parallel
      {processing_duration, execution_results} =
        :timer.tc(
          fn ->
            # Launch multiple processors to handle the load
            processor_count = 8
            activations_per_processor = div(activation_count, processor_count)

            tasks =
              for proc_id <- 1..processor_count do
                Task.async(fn ->
                  process_activations_batch(runtime, agenda, activations_per_processor, proc_id)
                end)
              end

            Task.await_many(tasks, @stress_timeout_ms)
          end,
          :millisecond
        )

      send(monitor_pid, :stop)

      # Flatten results from all processors
      all_results = List.flatten(execution_results)
      successful_executions = Enum.count(all_results, &match?({:ok, _}, &1))
      failed_executions = Enum.count(all_results, &match?({:error, _}, &1))
      timeout_executions = Enum.count(all_results, &match?({:error, :timeout}, &1))

      total_duration = submission_duration + processing_duration
      overall_throughput = successful_executions / (total_duration / 1000)

      IO.puts("\n=== Massive Activation Processing Results ===")
      IO.puts("Total activations: #{activation_count}")
      IO.puts("Submission time: #{format_duration(submission_duration)}")
      IO.puts("Processing time: #{format_duration(processing_duration)}")
      IO.puts("Total duration: #{format_duration(total_duration)}")
      IO.puts("Successful executions: #{successful_executions}")
      IO.puts("Failed executions: #{failed_executions}")
      IO.puts("Timeout executions: #{timeout_executions}")
      IO.puts("Overall throughput: #{Float.round(overall_throughput, 2)} activations/sec")

      # Verify load handling
      # 80% success rate under load
      assert successful_executions >= activation_count * 0.80
      # Minimum throughput under massive load
      assert overall_throughput > 20
      # Less than 5% timeouts
      assert timeout_executions < activation_count * 0.05
    end

    @tag :slow
    test "worker pool exhaustion and recovery", %{runtime: runtime} do
      # From runtime configuration
      worker_count = 16
      # 10x more work than workers
      overload_factor = 10
      work_items = worker_count * overload_factor

      IO.puts("Testing worker pool exhaustion with #{work_items} concurrent slow tasks...")

      # Create frames for slow processing
      frames = generate_load_test_frames(work_items, "pool-exhaustion")
      Enum.each(frames, &Store.put_frame/1)

      # Create activations that will exhaust the worker pool
      slow_activations =
        Enum.map(frames, fn frame ->
          %Activation{
            id: "pool-exhaustion-#{frame.id}",
            # Very slow KS
            ks_id: :load_test_very_slow_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end)

      # Monitor worker pool status during test
      pool_monitor =
        spawn_link(fn ->
          monitor_worker_pool_status(runtime, "pool_exhaustion_test")
        end)

      # Submit all work simultaneously to exhaust pool
      start_time = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(slow_activations, fn activation ->
          Task.async(fn ->
            frame = Enum.find(frames, &(&1.id == activation.frame_id))
            Runtime.execute_activation(runtime, activation, frame)
          end)
        end)

      # Wait for some tasks to complete, then check pool recovery
      # Removed: # Removed: Process.sleep(5000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Let some tasks start

      # Check that pool is fully utilized
      pool_status = Runtime.get_worker_status(runtime)
      assert pool_status.available_workers < pool_status.max_workers

      # Cancel some tasks to test recovery
      cancelled_count = div(length(tasks), 2)
      {tasks_to_cancel, tasks_to_complete} = Enum.split(tasks, cancelled_count)

      Enum.each(tasks_to_cancel, &Task.shutdown(&1, :brutal_kill))

      # Wait for remaining tasks and measure recovery
      {completion_time, completed_results} =
        :timer.tc(
          fn ->
            Task.await_many(tasks_to_complete, @stress_timeout_ms)
          end,
          :millisecond
        )

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      send(pool_monitor, :stop)

      # Check final pool status
      final_status = Runtime.get_worker_status(runtime)

      successful_completions = Enum.count(completed_results, &match?({:ok, _}, &1))

      IO.puts("\n=== Worker Pool Exhaustion Test Results ===")
      IO.puts("Worker pool size: #{worker_count}")
      IO.puts("Work items submitted: #{work_items}")
      IO.puts("Tasks cancelled: #{cancelled_count}")
      IO.puts("Tasks completed: #{length(tasks_to_complete)}")
      IO.puts("Successful completions: #{successful_completions}")
      IO.puts("Total test time: #{format_duration(total_time)}")
      IO.puts("Final available workers: #{final_status.available_workers}/#{final_status.max_workers}")

      # Verify pool recovered properly
      assert final_status.available_workers == final_status.max_workers
      # 70% success after cancellations
      assert successful_completions >= length(tasks_to_complete) * 0.70
    end
  end

  describe "resilience and failure scenarios" do
    @tag :slow
    test "storage failure simulation and recovery" do
      IO.puts("Testing storage failure simulation and recovery...")

      # Store initial data
      initial_frames = generate_load_test_frames(1000, "failure-test")
      Enum.each(initial_frames, &Store.put_frame/1)

      # Verify initial storage
      sample_ids = initial_frames |> Enum.take(10) |> Enum.map(& &1.id)
      initial_retrievals = Enum.map(sample_ids, &Store.get_frame/1)
      assert Enum.all?(initial_retrievals, &match?({:ok, _}, &1))

      # Simulate storage stress that might cause failures
      stress_frames = generate_load_test_frames(5000, "stress-failure")

      # Rapidly insert frames to stress the system
      stress_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            batch = Enum.slice(stress_frames, (i - 1) * 500, 500)

            try do
              Enum.each(batch, &Store.put_frame/1)
              :ok
            rescue
              e -> {:error, e}
            end
          end)
        end

      stress_results = Task.await_many(stress_tasks, 30_000)
      successful_stress_ops = Enum.count(stress_results, &(&1 == :ok))

      IO.puts("Stress operations - Successful: #{successful_stress_ops}/10")

      # Test recovery - verify original data is still accessible
      recovery_retrievals = Enum.map(sample_ids, &Store.get_frame/1)
      recovered_count = Enum.count(recovery_retrievals, &match?({:ok, _}, &1))

      # Test new operations work after stress
      recovery_frames = generate_load_test_frames(100, "recovery-test")

      {recovery_time, recovery_result} =
        :timer.tc(
          fn ->
            try do
              Enum.each(recovery_frames, &Store.put_frame/1)
              :ok
            rescue
              e -> {:error, e}
            end
          end,
          :millisecond
        )

      IO.puts("\n=== Storage Failure Recovery Results ===")
      IO.puts("Original data recovered: #{recovered_count}/#{length(sample_ids)}")
      IO.puts("Recovery operations time: #{format_duration(recovery_time)}")
      IO.puts("Recovery result: #{inspect(recovery_result)}")

      # Verify system recovered properly
      # 95% of original data recovered
      assert recovered_count >= length(sample_ids) * 0.95
      # New operations should work
      assert recovery_result == :ok
      # Recovery should be fast
      assert recovery_time < 10_000
    end

    test "agenda system overload handling", %{agenda: agenda} do
      overload_count = 50_000
      IO.puts("Testing agenda overload with #{overload_count} activations...")

      # Generate massive number of activations
      overload_activations =
        for i <- 1..overload_count do
          %Activation{
            id: "overload-#{i}",
            ks_id: Enum.random([:ks_a, :ks_b, :ks_c, :ks_d, :ks_e]),
            frame_id: "frame-#{i}",
            salience: :rand.uniform(),
            status: :pending,
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end

      # Submit activations rapidly
      {submission_time, submission_result} =
        :timer.tc(
          fn ->
            try do
              Enum.each(overload_activations, &Agenda.add_activation(agenda, &1))
              :ok
            rescue
              e -> {:error, e}
            end
          end,
          :millisecond
        )

      # Test agenda responsiveness under load
      {response_time, scheduled_batch} =
        :timer.tc(
          fn ->
            Agenda.get_next_activations(agenda, 100)
          end,
          :millisecond
        )

      # Test fairness under extreme load
      fairness_batches =
        for _ <- 1..10 do
          Agenda.get_next_activations(agenda, 50)
        end

      all_scheduled = List.flatten(fairness_batches)

      ks_distribution =
        all_scheduled
        |> Enum.group_by(& &1.ks_id)
        |> Map.new(fn {ks, acts} -> {ks, length(acts)} end)

      IO.puts("\n=== Agenda Overload Test Results ===")
      IO.puts("Activations submitted: #{overload_count}")
      IO.puts("Submission time: #{format_duration(submission_time)}")
      IO.puts("Submission result: #{inspect(submission_result)}")
      IO.puts("Response time for batch: #{response_time}ms")
      IO.puts("Scheduled in fairness test: #{length(all_scheduled)}")
      IO.puts("KS distribution: #{inspect(ks_distribution)}")

      # Verify agenda handled overload gracefully
      # Should accept all activations
      assert submission_result == :ok
      # Should remain responsive
      assert response_time < 1000
      # Should continue scheduling
      assert not Enum.empty?(all_scheduled)
      # Should maintain fairness
      assert map_size(ks_distribution) > 1
    end
  end

  ## Helper Functions

  defp generate_load_test_frames(count, prefix) do
    for i <- 1..count do
      %Frame{
        id: "#{prefix}-#{i}",
        type: Enum.random([:load_test_data, :stress_test, :performance_data]),
        level: Enum.random([:raw, :features, :analysis]),
        slots: %{
          "index" => i,
          "load_test_data" => String.duplicate("load", 100),
          "timestamp" => DateTime.to_iso8601(DateTime.truncate(DateTime.utc_now(), :second)),
          "random_value" => :rand.uniform(1000)
        },
        # Use string instead of atom for safety
        tags: [:load_test, prefix],
        meta: Meta.new("load_test"),
        provenance: Provenance.new()
      }
    end
  end

  defp generate_large_nested_structure(depth) when depth <= 0, do: "leaf_value"

  defp generate_large_nested_structure(depth) do
    %{
      "level" => depth,
      "data" => List.duplicate("nested_data", 10),
      "nested" => generate_large_nested_structure(depth - 1)
    }
  end

  defp clean_all_data do
    :mnesia.clear_table(:frames)
    :mnesia.clear_table(:activations)
    :mnesia.clear_table(:transcripts)
  rescue
    _ -> :ok
  end

  defp register_load_test_knowledge_sources do
    Runtime.register_ks(:load_test_fast_ks, LoadTestFastKS, %{enabled: true})
    Runtime.register_ks(:load_test_medium_ks, LoadTestMediumKS, %{enabled: true})
    Runtime.register_ks(:load_test_slow_ks, LoadTestSlowKS, %{enabled: true})
    Runtime.register_ks(:load_test_very_slow_ks, LoadTestVerySlowKS, %{enabled: true})
  end

  defp process_activations_batch(runtime, agenda, target_count, processor_id) do
    process_batch_recursive(runtime, agenda, target_count, processor_id, [])
  end

  defp process_batch_recursive(_runtime, _agenda, 0, _processor_id, results), do: results

  defp process_batch_recursive(runtime, agenda, remaining, processor_id, results) do
    case Agenda.get_next_activations(agenda, min(remaining, 20)) do
      [] ->
        # No more activations available
        results

      activations ->
        batch_results =
          Enum.map(activations, fn activation ->
            # Simulate frame retrieval and execution
            frame = %Frame{
              id: activation.frame_id,
              type: :load_test,
              level: :raw,
              slots: %{"processor" => processor_id},
              tags: [:load_test],
              meta: Meta.new("load_test"),
              provenance: Provenance.new()
            }

            result = Runtime.execute_activation(runtime, activation, frame)

            # Mark activation as completed
            case result do
              {:ok, _} -> Agenda.complete_activation(agenda, activation.id, result)
              {:error, _} -> Agenda.complete_activation(agenda, activation.id, result)
            end

            result
          end)

        new_remaining = remaining - length(activations)
        process_batch_recursive(runtime, agenda, new_remaining, processor_id, results ++ batch_results)
    end
  end

  defp verify_data_integrity_sample(sample_size, prefix) do
    sample_ids =
      for i <- 1..sample_size do
        batch_num = :rand.uniform(10)
        frame_num = :rand.uniform(1000)
        "#{prefix}-#{batch_num}-#{frame_num}"
      end

    successful_retrievals =
      Enum.count(sample_ids, fn id ->
        case Store.get_frame(id) do
          {:ok, _} -> true
          {:error, :not_found} -> false
        end
      end)

    integrity_percentage = successful_retrievals / sample_size * 100
    IO.puts("Data integrity check: #{successful_retrievals}/#{sample_size} (#{Float.round(integrity_percentage, 2)}%)")

    assert integrity_percentage > 95.0
  end

  defp monitor_system_resources(test_name) do
    monitor_loop(test_name, 0)
  end

  defp monitor_loop(test_name, sample_count) do
    receive do
      :stop -> :ok
    after
      # Sample every 5 seconds
      5000 ->
        memory = :erlang.memory(:total)
        process_count = :erlang.system_info(:process_count)

        # Log every 30 seconds
        if rem(sample_count, 6) == 0 do
          IO.puts("[#{test_name}] Memory: #{format_bytes(memory)}, Processes: #{process_count}")
        end

        monitor_loop(test_name, sample_count + 1)
    end
  end

  defp monitor_worker_pool_status(runtime, test_name) do
    pool_monitor_loop(runtime, test_name, 0)
  end

  defp pool_monitor_loop(runtime, test_name, sample_count) do
    receive do
      :stop -> :ok
    after
      # Sample every 2 seconds
      2000 ->
        status = Runtime.get_worker_status(runtime)
        utilized = status.max_workers - status.available_workers

        IO.puts("[#{test_name}] Workers: #{utilized}/#{status.max_workers} utilized")

        pool_monitor_loop(runtime, test_name, sample_count + 1)
    end
  end

  defp format_duration(ms) when ms >= 60_000 do
    minutes = div(ms, 60_000)
    seconds = div(rem(ms, 60_000), 1000)
    "#{minutes}m #{seconds}s"
  end

  defp format_duration(ms) when ms >= 1000 do
    seconds = ms / 1000
    "#{Float.round(seconds, 2)}s"
  end

  defp format_duration(ms), do: "#{ms}ms"

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes >= 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} bytes"
    end
  end
end

# Load Test Knowledge Sources

defmodule LoadTestFastKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :load_test_data"]
  def salience(_frame), do: 0.8

  def execute(_frame) do
    # Very fast processing - minimal delay
    {:ok, []}
  end
end

defmodule LoadTestMediumKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :stress_test"]
  def salience(_frame), do: 0.5

  def execute(_frame) do
    # Medium processing time
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      Enum.random(10..50) -> :ok
    end
    {:ok, []}
  end
end

defmodule LoadTestSlowKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :performance_data"]
  def salience(_frame), do: 0.3

  def execute(_frame) do
    # Slow processing time
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      Enum.random(100..500) -> :ok
    end
    {:ok, []}
  end
end

defmodule LoadTestVerySlowKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :load_test_data", "type: :stress_test"]
  def salience(_frame), do: 0.1

  def execute(_frame) do
    # Very slow processing for pool exhaustion tests
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      Enum.random(2000..5000) -> :ok
    end
    {:ok, []}
  end
end
