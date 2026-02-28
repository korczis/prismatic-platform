defmodule Prismatic.Blackboard.Benchmarks do
  @moduledoc """
  Comprehensive benchmark suite for the Blackboard system.

  Provides standardized performance benchmarks for continuous monitoring,
  regression detection, and performance optimization guidance.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard.{Store, Runtime, Agenda}
  alias Prismatic.Blackboard.Types.{Frame, Activation}

  @moduletag :benchmark
  @moduletag :performance

  # Benchmark configuration
  @benchmark_iterations 5
  @warmup_iterations 2
  @small_dataset 100
  @medium_dataset 1_000
  @large_dataset 10_000

  setup_all do
    Application.ensure_all_started(:prismatic)
    :ok
  end

  setup do
    # Clean environment for each benchmark
    {:ok, _} = Store.init([])
    clean_all_data()

    # Standard runtime configuration for benchmarks
    {:ok, runtime_pid} = Runtime.start_link([
      max_workers: 8,
      timeout_ms: 15_000,
      max_queue_size: 200
    ])

    {:ok, agenda_pid} = Agenda.start_link([
      max_activations_per_cycle: 50,
      fairness_rotation: true
    ])

    register_benchmark_knowledge_sources()

    on_exit(fn ->
      if Process.alive?(runtime_pid), do: GenServer.stop(runtime_pid)
      if Process.alive?(agenda_pid), do: GenServer.stop(agenda_pid)
    end)

    {:ok, runtime: runtime_pid, agenda: agenda_pid}
  end

  describe "frame storage benchmarks" do
    test "frame insertion throughput benchmark" do
      IO.puts("\n=== Frame Insertion Throughput Benchmark ===")

      datasets = [
        {:small, @small_dataset},
        {:medium, @medium_dataset},
        {:large, @large_dataset}
      ]

      results = Enum.map(datasets, fn {size_name, size} ->
        IO.puts("Benchmarking #{size_name} dataset (#{size} frames)...")

        # Warmup runs
        for _ <- 1..@warmup_iterations do
          warmup_frames = generate_benchmark_frames(size, "warmup")
          Enum.each(warmup_frames, &Store.put_frame/1)
          clean_all_data()
        end

        # Actual benchmark runs
        benchmark_times = for iteration <- 1..@benchmark_iterations do
          frames = generate_benchmark_frames(size, "bench-#{iteration}")

          {duration_ms, :ok} = :timer.tc(fn ->
            Enum.each(frames, &Store.put_frame/1)
          end, :millisecond)

          clean_all_data()
          duration_ms
        end

        # Calculate statistics
        avg_time = Enum.sum(benchmark_times) / length(benchmark_times)
        min_time = Enum.min(benchmark_times)
        max_time = Enum.max(benchmark_times)
        std_dev = calculate_std_dev(benchmark_times, avg_time)

        throughput = size / (avg_time / 1000)
        avg_latency = avg_time / size

        result = %{
          dataset_size: size,
          avg_time_ms: avg_time,
          min_time_ms: min_time,
          max_time_ms: max_time,
          std_dev_ms: std_dev,
          throughput_ops_per_sec: throughput,
          avg_latency_ms: avg_latency
        }

        IO.puts("  Results: #{Float.round(throughput, 2)} ops/sec, " <>
                "#{Float.round(avg_latency, 3)}ms avg latency, " <>
                "#{Float.round(std_dev, 2)}ms std dev")

        {size_name, result}
      end)

      # Performance regression checks
      small_result = results[:small]
      medium_result = results[:medium]
      large_result = results[:large]

      # Throughput should degrade gracefully with size
      assert small_result.throughput_ops_per_sec > 1000
      assert medium_result.throughput_ops_per_sec > 500
      assert large_result.throughput_ops_per_sec > 200

      # Latency should remain reasonable
      assert small_result.avg_latency_ms < 5
      assert medium_result.avg_latency_ms < 10
      assert large_result.avg_latency_ms < 50

      # Consistency check - standard deviation should be reasonable
      assert small_result.std_dev_ms < small_result.avg_time_ms * 0.2
      assert medium_result.std_dev_ms < medium_result.avg_time_ms * 0.3
      assert large_result.std_dev_ms < large_result.avg_time_ms * 0.4

      store_benchmark_results("frame_insertion", results)
    end

    test "frame retrieval performance benchmark" do
      IO.puts("\n=== Frame Retrieval Performance Benchmark ===")

      # Pre-populate data for retrieval benchmarks
      test_frames = generate_benchmark_frames(@medium_dataset, "retrieval-test")
      Enum.each(test_frames, &Store.put_frame/1)

      frame_ids = Enum.map(test_frames, & &1.id)

      benchmark_scenarios = [
        {"cold_cache", fn -> cold_cache_retrieval_benchmark(frame_ids) end},
        {"warm_cache", fn -> warm_cache_retrieval_benchmark(frame_ids) end},
        {"random_access", fn -> random_access_benchmark(frame_ids) end},
        {"sequential_access", fn -> sequential_access_benchmark(frame_ids) end}
      ]

      results = Enum.map(benchmark_scenarios, fn {scenario_name, benchmark_fn} ->
        IO.puts("Benchmarking #{scenario_name}...")

        scenario_times = for iteration <- 1..@benchmark_iterations do
          # Clear cache for cold scenarios
          if String.contains?(scenario_name, "cold") do
            clear_cache()
          end

          {duration_ms, _} = :timer.tc(benchmark_fn, :millisecond)
          duration_ms
        end

        avg_time = Enum.sum(scenario_times) / length(scenario_times)
        throughput = @medium_dataset / (avg_time / 1000)
        std_dev = calculate_std_dev(scenario_times, avg_time)

        result = %{
          scenario: scenario_name,
          avg_time_ms: avg_time,
          throughput_ops_per_sec: throughput,
          std_dev_ms: std_dev
        }

        IO.puts("  #{scenario_name}: #{Float.round(throughput, 2)} ops/sec, " <>
                "#{Float.round(avg_time, 2)}ms total, " <>
                "#{Float.round(std_dev, 2)}ms std dev")

        {scenario_name, result}
      end)

      # Performance expectations
      cold_cache = results["cold_cache"]
      warm_cache = results["warm_cache"]

      # Warm cache should be significantly faster
      cache_speedup = warm_cache.throughput_ops_per_sec / cold_cache.throughput_ops_per_sec
      assert cache_speedup > 2.0  # At least 2x speedup from cache

      # Absolute performance thresholds
      assert cold_cache.throughput_ops_per_sec > 100
      assert warm_cache.throughput_ops_per_sec > 1000

      store_benchmark_results("frame_retrieval", results)
    end

    test "mixed workload benchmark" do
      IO.puts("\n=== Mixed Workload Benchmark ===")

      # Simulate realistic mixed workload: 60% read, 30% write, 10% update/delete
      workload_size = @medium_dataset
      read_ops = div(workload_size * 60, 100)
      write_ops = div(workload_size * 30, 100)
      update_delete_ops = workload_size - read_ops - write_ops

      # Pre-populate some data for reads and updates
      existing_frames = generate_benchmark_frames(read_ops, "existing")
      Enum.each(existing_frames, &Store.put_frame/1)
      existing_ids = Enum.map(existing_frames, & &1.id)

      mixed_workload_times = for iteration <- 1..@benchmark_iterations do
        {duration_ms, _} = :timer.tc(fn ->
          # Interleave operations randomly
          operations = []

          # Read operations
          read_operations = Enum.map(1..read_ops, fn _ ->
            {:read, Enum.random(existing_ids)}
          end)

          # Write operations
          write_operations = Enum.map(1..write_ops, fn i ->
            frame = generate_single_frame("mixed-write-#{iteration}-#{i}")
            {:write, frame}
          end)

          # Update/delete operations
          update_delete_operations = Enum.map(1..update_delete_ops, fn i ->
            if rem(i, 2) == 0 do
              {:update, Enum.random(existing_ids)}
            else
              {:delete, Enum.random(existing_ids)}
            end
          end)

          all_operations = (read_operations ++ write_operations ++ update_delete_operations)
                          |> Enum.shuffle()

          # Execute mixed workload
          Enum.each(all_operations, fn
            {:read, id} ->
              Store.get_frame(id)

            {:write, frame} ->
              Store.put_frame(frame)

            {:update, id} ->
              case Store.get_frame(id) do
                {:ok, frame} ->
                  updated = %{frame | slots: Map.put(frame.slots, "updated", true)}
                  Store.update_frame(id, updated)
                {:error, _} -> :ok
              end

            {:delete, id} ->
              Store.delete_frame(id)
          end)
        end, :millisecond)

        # Reset state for next iteration
        clean_all_data()
        Enum.each(existing_frames, &Store.put_frame/1)

        duration_ms
      end

      avg_time = Enum.sum(mixed_workload_times) / length(mixed_workload_times)
      throughput = workload_size / (avg_time / 1000)
      std_dev = calculate_std_dev(mixed_workload_times, avg_time)

      IO.puts("Mixed workload: #{Float.round(throughput, 2)} ops/sec, " <>
              "#{Float.round(avg_time, 2)}ms total, " <>
              "#{Float.round(std_dev, 2)}ms std dev")

      # Mixed workload should maintain reasonable performance
      assert throughput > 200  # Minimum mixed workload throughput

      store_benchmark_results("mixed_workload", %{
        throughput_ops_per_sec: throughput,
        avg_time_ms: avg_time,
        std_dev_ms: std_dev,
        workload_composition: %{
          read_percentage: 60,
          write_percentage: 30,
          update_delete_percentage: 10
        }
      })
    end
  end

  describe "knowledge source execution benchmarks" do
    test "activation execution throughput benchmark", %{runtime: runtime} do
      IO.puts("\n=== Activation Execution Throughput Benchmark ===")

      # Test different KS types for performance comparison
      ks_scenarios = [
        {:fast_ks, @small_dataset},
        {:medium_ks, @small_dataset},
        {:slow_ks, div(@small_dataset, 2)}  # Fewer slow operations
      ]

      results = Enum.map(ks_scenarios, fn {ks_type, count} ->
        IO.puts("Benchmarking #{ks_type} execution (#{count} activations)...")

        # Prepare frames and activations
        frames = generate_benchmark_frames(count, "#{ks_type}-bench")
        Enum.each(frames, &Store.put_frame/1)

        activations = Enum.map(frames, fn frame ->
          %Activation{
            id: "bench-#{ks_type}-#{frame.id}",
            ks_id: :"benchmark_#{ks_type}",
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end)

        # Benchmark execution
        execution_times = for iteration <- 1..@benchmark_iterations do
          {duration_ms, results} = :timer.tc(fn ->
            Enum.map(activations, fn activation ->
              frame = Enum.find(frames, &(&1.id == activation.frame_id))
              Runtime.execute_activation(runtime, activation, frame)
            end)
          end, :millisecond)

          successful = Enum.count(results, &match?({:ok, _}, &1))
          {duration_ms, successful}
        end

        durations = Enum.map(execution_times, &elem(&1, 0))
        success_rates = Enum.map(execution_times, &(elem(&1, 1) / count))

        avg_time = Enum.sum(durations) / length(durations)
        avg_success_rate = Enum.sum(success_rates) / length(success_rates)
        throughput = count / (avg_time / 1000)
        std_dev = calculate_std_dev(durations, avg_time)

        result = %{
          ks_type: ks_type,
          activation_count: count,
          avg_time_ms: avg_time,
          throughput_ops_per_sec: throughput,
          avg_success_rate: avg_success_rate,
          std_dev_ms: std_dev
        }

        IO.puts("  #{ks_type}: #{Float.round(throughput, 2)} ops/sec, " <>
                "#{Float.round(avg_success_rate * 100, 1)}% success rate")

        {ks_type, result}
      end)

      # Performance expectations based on KS complexity
      fast_result = results[:fast_ks]
      medium_result = results[:medium_ks]
      slow_result = results[:slow_ks]

      assert fast_result.throughput_ops_per_sec > 50
      assert medium_result.throughput_ops_per_sec > 20
      assert slow_result.throughput_ops_per_sec > 5

      # All KS types should have high success rates
      assert fast_result.avg_success_rate > 0.95
      assert medium_result.avg_success_rate > 0.95
      assert slow_result.avg_success_rate > 0.90

      store_benchmark_results("ks_execution", results)
    end

    test "concurrent execution scaling benchmark", %{runtime: runtime} do
      IO.puts("\n=== Concurrent Execution Scaling Benchmark ===")

      concurrency_levels = [1, 2, 4, 8]
      activations_per_level = 200

      scaling_results = Enum.map(concurrency_levels, fn concurrency ->
        IO.puts("Testing concurrency level: #{concurrency}")

        # Prepare frames for this concurrency test
        total_activations = concurrency * activations_per_level
        frames = generate_benchmark_frames(total_activations, "concurrent-#{concurrency}")
        Enum.each(frames, &Store.put_frame/1)

        activations = Enum.map(frames, fn frame ->
          %Activation{
            id: "concurrent-#{concurrency}-#{frame.id}",
            ks_id: :benchmark_medium_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.utc_now()
          }
        end)

        # Run concurrent benchmark
        concurrent_times = for iteration <- 1..@benchmark_iterations do
          batches = Enum.chunk_every(activations, activations_per_level)

          {duration_ms, batch_results} = :timer.tc(fn ->
            tasks = Enum.map(batches, fn batch ->
              Task.async(fn ->
                Enum.map(batch, fn activation ->
                  frame = Enum.find(frames, &(&1.id == activation.frame_id))
                  Runtime.execute_activation(runtime, activation, frame)
                end)
              end)
            end)

            Task.await_many(tasks, 60_000)
          end, :millisecond)

          all_results = List.flatten(batch_results)
          successful = Enum.count(all_results, &match?({:ok, _}, &1))

          {duration_ms, successful}
        end

        durations = Enum.map(concurrent_times, &elem(&1, 0))
        successes = Enum.map(concurrent_times, &elem(&1, 1))

        avg_time = Enum.sum(durations) / length(durations)
        avg_successful = Enum.sum(successes) / length(successes)
        throughput = avg_successful / (avg_time / 1000)

        result = %{
          concurrency_level: concurrency,
          total_activations: total_activations,
          avg_time_ms: avg_time,
          avg_successful: avg_successful,
          throughput_ops_per_sec: throughput
        }

        IO.puts("  Concurrency #{concurrency}: #{Float.round(throughput, 2)} ops/sec")

        clean_all_data()
        result
      end)

      # Analyze scaling efficiency
      baseline_throughput = hd(scaling_results).throughput_ops_per_sec
      scaling_efficiency = Enum.map(scaling_results, fn result ->
        expected_throughput = baseline_throughput * result.concurrency_level
        actual_efficiency = result.throughput_ops_per_sec / expected_throughput
        %{
          concurrency: result.concurrency_level,
          efficiency: actual_efficiency,
          throughput: result.throughput_ops_per_sec
        }
      end)

      IO.puts("\nScaling efficiency analysis:")
      Enum.each(scaling_efficiency, fn %{concurrency: c, efficiency: e, throughput: t} ->
        IO.puts("  #{c}x: #{Float.round(e * 100, 1)}% efficiency, #{Float.round(t, 2)} ops/sec")
      end)

      # Scaling should maintain reasonable efficiency
      max_concurrency_result = List.last(scaling_results)
      max_efficiency = List.last(scaling_efficiency).efficiency

      assert max_concurrency_result.throughput_ops_per_sec > baseline_throughput * 2
      assert max_efficiency > 0.5  # At least 50% scaling efficiency

      store_benchmark_results("concurrent_scaling", %{
        scaling_results: scaling_results,
        scaling_efficiency: scaling_efficiency
      })
    end
  end

  describe "agenda system benchmarks" do
    test "scheduling throughput benchmark", %{agenda: agenda} do
      IO.puts("\n=== Agenda Scheduling Throughput Benchmark ===")

      scheduling_scenarios = [
        {:small_load, @small_dataset},
        {:medium_load, @medium_dataset},
        {:large_load, @large_dataset}
      ]

      results = Enum.map(scheduling_scenarios, fn {scenario, activation_count} ->
        IO.puts("Benchmarking #{scenario} (#{activation_count} activations)...")

        scenario_times = for iteration <- 1..@benchmark_iterations do
          # Generate activations for this iteration
          activations = for i <- 1..activation_count do
            %Activation{
              id: "sched-#{scenario}-#{iteration}-#{i}",
              ks_id: Enum.random([:ks_a, :ks_b, :ks_c, :ks_d]),
              frame_id: "frame-#{i}",
              salience: :rand.uniform(),
              status: :pending,
              created_at: DateTime.utc_now()
            }
          end

          # Benchmark submission
          {submission_time, :ok} = :timer.tc(fn ->
            Enum.each(activations, &Agenda.add_activation(agenda, &1))
          end, :millisecond)

          # Benchmark scheduling
          {scheduling_time, scheduled_count} = :timer.tc(fn ->
            schedule_all_activations_benchmark(agenda, activation_count)
          end, :millisecond)

          %{
            submission_time_ms: submission_time,
            scheduling_time_ms: scheduling_time,
            scheduled_count: scheduled_count,
            total_time_ms: submission_time + scheduling_time
          }
        end

        # Calculate averages
        avg_submission = scenario_times |> Enum.map(& &1.submission_time_ms) |> avg()
        avg_scheduling = scenario_times |> Enum.map(& &1.scheduling_time_ms) |> avg()
        avg_total = scenario_times |> Enum.map(& &1.total_time_ms) |> avg()
        avg_scheduled = scenario_times |> Enum.map(& &1.scheduled_count) |> avg()

        submission_throughput = activation_count / (avg_submission / 1000)
        scheduling_throughput = avg_scheduled / (avg_scheduling / 1000)
        overall_throughput = activation_count / (avg_total / 1000)

        result = %{
          scenario: scenario,
          activation_count: activation_count,
          avg_submission_time_ms: avg_submission,
          avg_scheduling_time_ms: avg_scheduling,
          avg_total_time_ms: avg_total,
          avg_scheduled_count: avg_scheduled,
          submission_throughput: submission_throughput,
          scheduling_throughput: scheduling_throughput,
          overall_throughput: overall_throughput
        }

        IO.puts("  #{scenario}: #{Float.round(overall_throughput, 2)} ops/sec overall, " <>
                "#{Float.round(submission_throughput, 2)} submission/sec, " <>
                "#{Float.round(scheduling_throughput, 2)} scheduling/sec")

        {scenario, result}
      end)

      # Performance expectations
      small_result = results[:small_load]
      medium_result = results[:medium_load]
      large_result = results[:large_load]

      assert small_result.overall_throughput > 1000
      assert medium_result.overall_throughput > 500
      assert large_result.overall_throughput > 100

      store_benchmark_results("agenda_scheduling", results)
    end

    test "fairness algorithm performance benchmark", %{agenda: agenda} do
      IO.puts("\n=== Fairness Algorithm Performance Benchmark ===")

      # Test fairness under different skew conditions
      fairness_scenarios = [
        {:balanced, %{ks_a: 0.25, ks_b: 0.25, ks_c: 0.25, ks_d: 0.25}},
        {:moderate_skew, %{ks_a: 0.4, ks_b: 0.3, ks_c: 0.2, ks_d: 0.1}},
        {:heavy_skew, %{ks_a: 0.7, ks_b: 0.2, ks_c: 0.08, ks_d: 0.02}}
      ]

      results = Enum.map(fairness_scenarios, fn {scenario_name, distribution} ->
        IO.puts("Testing fairness scenario: #{scenario_name}")

        fairness_times = for iteration <- 1..@benchmark_iterations do
          # Generate activations according to distribution
          total_activations = 1000
          activations = generate_distributed_activations(total_activations, distribution, iteration)

          # Submit all activations
          Enum.each(activations, &Agenda.add_activation(agenda, &1))

          # Measure fairness scheduling performance
          {scheduling_time, scheduled_order} = :timer.tc(fn ->
            collect_all_scheduled_activations_benchmark(agenda)
          end, :millisecond)

          # Analyze fairness distribution
          ks_counts = scheduled_order
                     |> Enum.group_by(& &1.ks_id)
                     |> Enum.map(fn {ks, acts} -> {ks, length(acts)} end)
                     |> Enum.into(%{})

          total_scheduled = length(scheduled_order)
          fairness_distribution = ks_counts
                                 |> Enum.map(fn {ks, count} -> {ks, count / total_scheduled} end)
                                 |> Enum.into(%{})

          %{
            scheduling_time_ms: scheduling_time,
            total_scheduled: total_scheduled,
            fairness_distribution: fairness_distribution,
            ks_counts: ks_counts
          }
        end

        # Calculate fairness metrics
        avg_scheduling_time = fairness_times |> Enum.map(& &1.scheduling_time_ms) |> avg()
        avg_total_scheduled = fairness_times |> Enum.map(& &1.total_scheduled) |> avg()

        # Calculate average fairness distribution
        avg_fairness_dist = calculate_average_distribution(fairness_times)

        # Calculate fairness score (how well it prevented starvation)
        fairness_score = calculate_fairness_score(avg_fairness_dist, distribution)

        throughput = avg_total_scheduled / (avg_scheduling_time / 1000)

        result = %{
          scenario: scenario_name,
          input_distribution: distribution,
          avg_scheduling_time_ms: avg_scheduling_time,
          avg_total_scheduled: avg_total_scheduled,
          throughput_ops_per_sec: throughput,
          fairness_distribution: avg_fairness_dist,
          fairness_score: fairness_score
        }

        IO.puts("  #{scenario_name}: #{Float.round(throughput, 2)} ops/sec, " <>
                "fairness score: #{Float.round(fairness_score, 3)}")

        {scenario_name, result}
      end)

      # Verify fairness algorithm maintains performance and fairness
      balanced_result = results[:balanced]
      heavy_skew_result = results[:heavy_skew]

      # Fairness shouldn't significantly impact performance
      performance_ratio = heavy_skew_result.throughput_ops_per_sec / balanced_result.throughput_ops_per_sec
      assert performance_ratio > 0.8  # Less than 20% performance degradation

      # Heavy skew should still maintain reasonable fairness
      assert heavy_skew_result.fairness_score > 0.6  # Reasonable fairness despite skew

      store_benchmark_results("fairness_algorithm", results)
    end
  end

  describe "end-to-end system benchmarks" do
    test "complete workflow benchmark", %{runtime: runtime, agenda: agenda} do
      IO.puts("\n=== Complete Workflow Benchmark ===")

      workflow_scenarios = [
        {:small_workflow, 100},
        {:medium_workflow, 500},
        {:large_workflow, 1000}
      ]

      results = Enum.map(workflow_scenarios, fn {scenario_name, frame_count} ->
        IO.puts("Benchmarking #{scenario_name} (#{frame_count} frames)...")

        workflow_times = for iteration <- 1..@benchmark_iterations do
          # Complete workflow: create frames → store → activate → execute → collect results
          {total_time, workflow_result} = :timer.tc(fn ->
            # Step 1: Frame creation
            {frame_creation_time, frames} = :timer.tc(fn ->
              generate_benchmark_frames(frame_count, "workflow-#{iteration}")
            end, :millisecond)

            # Step 2: Frame storage
            {storage_time, :ok} = :timer.tc(fn ->
              Enum.each(frames, &Store.put_frame/1)
            end, :millisecond)

            # Step 3: Activation generation and submission
            {activation_time, :ok} = :timer.tc(fn ->
              activations = Enum.map(frames, fn frame ->
                %Activation{
                  id: "workflow-#{iteration}-#{frame.id}",
                  ks_id: :benchmark_fast_ks,
                  frame_id: frame.id,
                  salience: :rand.uniform(),
                  status: :pending,
                  created_at: DateTime.utc_now()
                }
              end)
              Enum.each(activations, &Agenda.add_activation(agenda, &1))
            end, :millisecond)

            # Step 4: Execution
            {execution_time, execution_results} = :timer.tc(fn ->
              execute_workflow_activations(runtime, agenda, frame_count)
            end, :millisecond)

            %{
              frame_creation_time_ms: frame_creation_time,
              storage_time_ms: storage_time,
              activation_time_ms: activation_time,
              execution_time_ms: execution_time,
              successful_executions: length(execution_results),
              total_time_ms: frame_creation_time + storage_time + activation_time + execution_time
            }
          end, :millisecond)

          Map.put(workflow_result, :measured_total_time_ms, total_time)
        end

        # Calculate averages
        avg_frame_creation = workflow_times |> Enum.map(& &1.frame_creation_time_ms) |> avg()
        avg_storage = workflow_times |> Enum.map(& &1.storage_time_ms) |> avg()
        avg_activation = workflow_times |> Enum.map(& &1.activation_time_ms) |> avg()
        avg_execution = workflow_times |> Enum.map(& &1.execution_time_ms) |> avg()
        avg_total = workflow_times |> Enum.map(& &1.total_time_ms) |> avg()
        avg_successful = workflow_times |> Enum.map(& &1.successful_executions) |> avg()

        overall_throughput = frame_count / (avg_total / 1000)
        success_rate = avg_successful / frame_count

        result = %{
          scenario: scenario_name,
          frame_count: frame_count,
          avg_frame_creation_time_ms: avg_frame_creation,
          avg_storage_time_ms: avg_storage,
          avg_activation_time_ms: avg_activation,
          avg_execution_time_ms: avg_execution,
          avg_total_time_ms: avg_total,
          avg_successful_executions: avg_successful,
          overall_throughput_ops_per_sec: overall_throughput,
          success_rate: success_rate
        }

        IO.puts("  #{scenario_name}: #{Float.round(overall_throughput, 2)} ops/sec overall, " <>
                "#{Float.round(success_rate * 100, 1)}% success rate")

        clean_all_data()
        {scenario_name, result}
      end)

      # End-to-end performance expectations
      small_result = results[:small_workflow]
      medium_result = results[:medium_workflow]
      large_result = results[:large_workflow]

      assert small_result.overall_throughput_ops_per_sec > 20
      assert medium_result.overall_throughput_ops_per_sec > 10
      assert large_result.overall_throughput_ops_per_sec > 5

      # All workflows should have high success rates
      assert small_result.success_rate > 0.95
      assert medium_result.success_rate > 0.90
      assert large_result.success_rate > 0.85

      store_benchmark_results("complete_workflow", results)
    end
  end

  ## Helper Functions

  defp generate_benchmark_frames(count, prefix) do
    for i <- 1..count do
      generate_single_frame("#{prefix}-#{i}")
    end
  end

  defp generate_single_frame(id) do
    %Frame{
      id: id,
      type: Enum.random([:benchmark_data, :test_input, :analysis_target]),
      level: Enum.random([:raw, :features, :analysis]),
      slots: %{
        "benchmark_data" => "test data for #{id}",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "value" => :rand.uniform(1000)
      },
      tags: [:benchmark],
      meta: Prismatic.Blackboard.Types.Meta.new("benchmark"),
      provenance: Prismatic.Blackboard.Types.Provenance.new()
    }
  end

  defp clean_all_data do
    try do
      :mnesia.clear_table(:frames)
      :mnesia.clear_table(:activations)
      :mnesia.clear_table(:transcripts)
    rescue
      _ -> :ok
    end
  end

  defp clear_cache do
    # Clear ETS cache if it exists
    try do
      :ets.delete_all_objects(:frame_cache)
    rescue
      _ -> :ok
    end
  end

  defp register_benchmark_knowledge_sources do
    Runtime.register_ks(:benchmark_fast_ks, BenchmarkFastKS, %{enabled: true})
    Runtime.register_ks(:benchmark_medium_ks, BenchmarkMediumKS, %{enabled: true})
    Runtime.register_ks(:benchmark_slow_ks, BenchmarkSlowKS, %{enabled: true})
  end

  defp cold_cache_retrieval_benchmark(frame_ids) do
    Enum.each(frame_ids, &Store.get_frame/1)
  end

  defp warm_cache_retrieval_benchmark(frame_ids) do
    # First pass to warm cache
    Enum.each(frame_ids, &Store.get_frame/1)
    # Second pass for benchmark
    Enum.each(frame_ids, &Store.get_frame/1)
  end

  defp random_access_benchmark(frame_ids) do
    shuffled_ids = Enum.shuffle(frame_ids)
    Enum.each(shuffled_ids, &Store.get_frame/1)
  end

  defp sequential_access_benchmark(frame_ids) do
    Enum.each(frame_ids, &Store.get_frame/1)
  end

  defp schedule_all_activations_benchmark(agenda, expected_count) do
    schedule_activations_recursive(agenda, 0, expected_count)
  end

  defp schedule_activations_recursive(agenda, scheduled_count, expected_count) do
    if scheduled_count >= expected_count do
      scheduled_count
    else
      case Agenda.get_next_activations(agenda, min(expected_count - scheduled_count, 50)) do
        [] -> scheduled_count
        activations ->
          new_count = scheduled_count + length(activations)
          Enum.each(activations, fn activation ->
            Agenda.complete_activation(agenda, activation.id, {:ok, []})
          end)
          schedule_activations_recursive(agenda, new_count, expected_count)
      end
    end
  end

  defp collect_all_scheduled_activations_benchmark(agenda) do
    collect_scheduled_recursive(agenda, [])
  end

  defp collect_scheduled_recursive(agenda, collected) do
    case Agenda.get_next_activations(agenda, 50) do
      [] -> collected
      activations ->
        Enum.each(activations, fn activation ->
          Agenda.complete_activation(agenda, activation.id, {:ok, []})
        end)
        collect_scheduled_recursive(agenda, collected ++ activations)
    end
  end

  defp generate_distributed_activations(total_count, distribution, iteration) do
    Enum.flat_map(distribution, fn {ks_id, percentage} ->
      count = round(total_count * percentage)
      for i <- 1..count do
        %Activation{
          id: "fair-#{iteration}-#{ks_id}-#{i}",
          ks_id: ks_id,
          frame_id: "frame-#{i}",
          salience: case ks_id do
            :ks_a -> 0.8 + (:rand.uniform() * 0.2)  # High priority
            :ks_b -> 0.5 + (:rand.uniform() * 0.3)  # Medium-high priority
            :ks_c -> 0.2 + (:rand.uniform() * 0.3)  # Medium-low priority
            :ks_d -> 0.0 + (:rand.uniform() * 0.2)  # Low priority
          end,
          status: :pending,
          created_at: DateTime.utc_now()
        }
      end
    end)
  end

  defp execute_workflow_activations(runtime, agenda, expected_count) do
    execute_workflow_recursive(runtime, agenda, expected_count, [])
  end

  defp execute_workflow_recursive(_runtime, _agenda, 0, results), do: results
  defp execute_workflow_recursive(runtime, agenda, remaining, results) do
    case Agenda.get_next_activations(agenda, min(remaining, 20)) do
      [] -> results
      activations ->
        batch_results = Enum.map(activations, fn activation ->
          # Simulate frame for execution
          frame = generate_single_frame(activation.frame_id)
          result = Runtime.execute_activation(runtime, activation, frame)

          case result do
            {:ok, _} -> Agenda.complete_activation(agenda, activation.id, result)
            {:error, _} -> Agenda.complete_activation(agenda, activation.id, result)
          end

          result
        end)

        successful_results = Enum.filter(batch_results, &match?({:ok, _}, &1))
        new_remaining = remaining - length(activations)
        execute_workflow_recursive(runtime, agenda, new_remaining, results ++ successful_results)
    end
  end

  defp calculate_std_dev(values, mean) do
    variance = values
               |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
               |> Enum.sum()
               |> Kernel./(length(values))

    :math.sqrt(variance)
  end

  defp calculate_average_distribution(fairness_times) do
    all_distributions = Enum.map(fairness_times, & &1.fairness_distribution)

    # Get all KS IDs
    all_ks_ids = all_distributions
                |> Enum.flat_map(&Map.keys/1)
                |> Enum.uniq()

    # Calculate average for each KS
    Enum.map(all_ks_ids, fn ks_id ->
      values = Enum.map(all_distributions, &Map.get(&1, ks_id, 0))
      avg_value = Enum.sum(values) / length(values)
      {ks_id, avg_value}
    end)
    |> Enum.into(%{})
  end

  defp calculate_fairness_score(actual_distribution, expected_distribution) do
    # Calculate how well the actual distribution prevents starvation
    # Score is based on how close the minimum representation is to expected minimum

    expected_min = expected_distribution |> Map.values() |> Enum.min()
    actual_min = actual_distribution |> Map.values() |> Enum.min()

    # Fairness score: how well we prevented complete starvation
    min_score = min(actual_min / expected_min, 1.0)

    # Also consider overall distribution similarity
    distribution_score = 1.0 - calculate_distribution_divergence(actual_distribution, expected_distribution)

    # Weighted combination
    0.7 * min_score + 0.3 * distribution_score
  end

  defp calculate_distribution_divergence(actual, expected) do
    keys = Map.keys(expected)
    divergences = Enum.map(keys, fn key ->
      actual_val = Map.get(actual, key, 0)
      expected_val = Map.get(expected, key, 0)
      abs(actual_val - expected_val)
    end)

    Enum.sum(divergences) / length(divergences)
  end

  defp avg(values) do
    Enum.sum(values) / length(values)
  end

  defp store_benchmark_results(benchmark_name, results) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    # Store results in a format that could be used for performance tracking
    benchmark_data = %{
      benchmark: benchmark_name,
      timestamp: timestamp,
      results: results,
      system_info: %{
        elixir_version: System.version(),
        otp_version: System.otp_release(),
        architecture: :erlang.system_info(:system_architecture)
      }
    }

    # In a real system, this would be stored in a database or file
    IO.puts("Benchmark results stored for: #{benchmark_name}")

    # Return for potential use in CI/monitoring systems
    benchmark_data
  end
end

# Benchmark Knowledge Sources

defmodule BenchmarkFastKS do
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :benchmark_data"]
  def salience(_frame), do: 0.8

  def execute(_frame) do
    # Minimal processing time
    {:ok, []}
  end
end

defmodule BenchmarkMediumKS do
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :test_input"]
  def salience(_frame), do: 0.5

  def execute(_frame) do
    # Medium processing time
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      Enum.random(10..30) -> :ok
    end
    {:ok, []}
  end
end

defmodule BenchmarkSlowKS do
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :analysis_target"]
  def salience(_frame), do: 0.3

  def execute(_frame) do
    # Slow processing time
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      Enum.random(50..150) -> :ok
    end
    {:ok, []}
  end
end
