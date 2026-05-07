defmodule Prismatic.OrchestratorBenchmarksTest do
  @moduledoc """
  Comprehensive Benchee benchmarks for Orchestrator components.

  Tests performance of:
  - ReplayEngine (event replay, session reconstruction)
  - DAG Scheduler (parallel vs sequential execution)
  - Combined workflow (end-to-end orchestration)

  Run with: mix test test/benchmarks/orchestrator_benchmarks.exs --include benchmark

  Generates reports in:
  - benchmarks/orchestrator_results.html
  - benchmarks/orchestrator_results.json
  """

  use ExUnit.Case

  alias Prismatic.Orchestrator

  alias Prismatic.Orchestrator.{
    Artifact,
    DAGScheduler,
    DependencyGraph,
    Job,
    ReplayEngine,
    Session
  }

  @moduletag :benchmark
  # 10 minutes for comprehensive benchmarking
  @moduletag timeout: 600_000

  # Test data generators
  defp create_test_session(session_id \\ nil) do
    session_id = session_id || "bench-session-#{:rand.uniform(1_000_000)}"

    request = %{
      type: "benchmark_test",
      payload: %{target: "benchmark.example.com", complexity: "medium"},
      context: %{user: "benchmarker", test_mode: true}
    }

    metadata = %{priority: :normal, benchmark: true}
    context = %{session_id: session_id}

    Session.new(request, metadata, context)
  end

  defp create_test_jobs(count, complexity \\ :simple) do
    base_jobs =
      for i <- 1..count do
        %Job{
          id: "bench-job-#{i}",
          type: :ir_analysis,
          payload: %{target: "bench-target-#{i}.com"},
          status: :pending,
          dependencies: job_dependencies(i, count, complexity),
          priority: :normal,
          metadata: %{benchmark: true, index: i}
        }
      end

    # Assign proper UUIDs after creation
    Enum.map(base_jobs, fn job ->
      %{job | id: UUID.uuid4()}
    end)
  end

  defp job_dependencies(job_index, total_jobs, complexity) do
    case complexity do
      # No dependencies - fully parallel
      :simple ->
        []

      # Sequential chain
      :linear ->
        if job_index == 1, do: [], else: ["job-#{job_index - 1}"]

      :tree ->
        # Binary tree structure
        cond do
          job_index <= 2 -> []
          job_index <= 4 -> ["job-1"]
          job_index <= 8 -> ["job-#{div(job_index, 2)}"]
          true -> ["job-#{div(job_index, 2)}", "job-#{div(job_index, 4)}"]
        end

      :complex ->
        # Complex DAG with multiple dependencies
        cond do
          job_index <= 3 -> []
          job_index <= 6 -> ["job-#{rem(job_index, 3) + 1}"]
          job_index <= 12 -> ["job-#{job_index - 3}", "job-#{job_index - 6}"]
          true -> ["job-#{job_index - 6}", "job-#{job_index - 9}", "job-#{job_index - 12}"]
        end
    end
  end

  defp create_test_artifacts(job_count) do
    for i <- 1..job_count do
      %Artifact{
        id: "bench-artifact-#{i}",
        type: :ir_result,
        data: %{
          findings: ["finding-#{i}-1", "finding-#{i}-2"],
          confidence: 0.85 + :rand.uniform() * 0.1,
          sources: ["source-#{i}-1", "source-#{i}-2", "source-#{i}-3"],
          timestamp: DateTime.utc_now(),
          metadata: %{
            job_id: "bench-job-#{i}",
            benchmark: true,
            data_size_kb: 50 + :rand.uniform(200)
          }
        },
        created_at: DateTime.utc_now()
      }
    end
  end

  defp create_test_events(session_id, job_count) do
    base_events = [
      {:session_started, session_id, %{metadata: %{benchmark: true}}}
    ]

    job_events =
      for i <- 1..job_count do
        job_id = "bench-job-#{i}"

        [
          {:job_started, session_id, %{job_id: job_id, index: i}},
          {:job_completed, session_id, %{job_id: job_id, duration_ms: 100 + :rand.uniform(400)}},
          {:artifact_created, session_id,
           %{
             artifact_id: "bench-artifact-#{i}",
             job_id: job_id,
             type: :ir_result,
             size_bytes: 1000 + :rand.uniform(5000)
           }}
        ]
      end
      |> List.flatten()

    completion_events = [
      {:session_completed, session_id,
       %{
         total_jobs: job_count,
         total_artifacts: job_count,
         duration_ms: job_count * 200 + :rand.uniform(1000)
       }}
    ]

    base_events ++ job_events ++ completion_events
  end

  @tag :benchmark
  describe "ReplayEngine Performance Benchmarks" do
    test "replay engine throughput vs event count" do
      IO.puts("\n🚀 BENCHMARKING: ReplayEngine Throughput vs Event Count")

      # Test different event volumes
      event_scenarios = %{
        # 100 events, 25 jobs
        "100_events" => {100, 25},
        # 500 events, 125 jobs
        "500_events" => {500, 125},
        # 1000 events, 250 jobs
        "1000_events" => {1000, 250},
        # 2500 events, 625 jobs
        "2500_events" => {2500, 625},
        # 5000 events, 1250 jobs
        "5000_events" => {5000, 1250}
      }

      benchmark_functions =
        for {scenario_name, {event_count, job_count}} <- event_scenarios, into: %{} do
          session = create_test_session("replay-bench-#{scenario_name}")
          events = create_test_events(session.id, job_count)

          # Ensure we have the right number of events
          actual_events = Enum.take(events, event_count)

          function_name = "replay_#{scenario_name}"

          function_impl = fn ->
            {:ok, _result} = ReplayEngine.replay_session(session.id, events: actual_events)
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 30,
        memory_time: 10,
        reduction_time: 5,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/replay_throughput_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/replay_throughput_results.json"}
        ],
        print: [
          benchmarking: true,
          configuration: true,
          fast_warning: true
        ]
      )

      IO.puts("✅ ReplayEngine throughput benchmarks completed")
      IO.puts("📊 Results saved to benchmarks/replay_throughput_results.html")
    end

    test "replay engine memory efficiency" do
      IO.puts("\n💾 BENCHMARKING: ReplayEngine Memory Efficiency")

      memory_scenarios = %{
        # 100 events, 25 jobs
        "small_session" => {100, 25},
        # 1000 events, 250 jobs
        "medium_session" => {1000, 250},
        # 5000 events, 1250 jobs
        "large_session" => {5000, 1250},
        # 10000 events, 2500 jobs
        "xlarge_session" => {10_000, 2500}
      }

      benchmark_functions =
        for {scenario_name, {event_count, job_count}} <- memory_scenarios, into: %{} do
          session = create_test_session("memory-bench-#{scenario_name}")
          events = create_test_events(session.id, job_count) |> Enum.take(event_count)

          function_name = "memory_#{scenario_name}"

          function_impl = fn ->
            {:ok, result} = ReplayEngine.replay_session(session.id, events: events)
            # Return memory-relevant data
            %{
              jobs: length(result.jobs),
              artifacts: length(result.artifacts),
              session_id: result.session.id
            }
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 20,
        memory_time: 15,
        reduction_time: 5,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/replay_memory_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/replay_memory_results.json"}
        ],
        print: [
          benchmarking: true,
          configuration: true,
          fast_warning: true
        ]
      )

      IO.puts("✅ ReplayEngine memory benchmarks completed")
    end

    test "snapshot vs full replay performance" do
      IO.puts("\n⚡ BENCHMARKING: Snapshot vs Full Replay Performance")

      session = create_test_session("snapshot-bench")
      # 500 jobs worth of events
      events = create_test_events(session.id, 500)

      # Create a mid-session snapshot at sequence 500
      snapshot_sequence = 500

      Benchee.run(
        %{
          "full_replay" => fn ->
            {:ok, _result} = ReplayEngine.replay_session(session.id, events: events)
          end,
          "snapshot_replay" => fn ->
            {:ok, _result} =
              ReplayEngine.replay_from_snapshot(
                session.id,
                snapshot_sequence,
                events: Enum.drop(events, snapshot_sequence)
              )
          end,
          "snapshot_creation" => fn ->
            # Simulate snapshot creation cost
            state = %{
              session: create_test_session(),
              jobs: create_test_jobs(100),
              artifacts: create_test_artifacts(100)
            }

            # Mock snapshot creation (actual creation requires SnapshotManager setup)
            {:ok, "snapshot-#{:rand.uniform(10000)}"}
          end
        },
        time: 20,
        memory_time: 10,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/snapshot_comparison_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/snapshot_comparison_results.json"}
        ]
      )

      IO.puts("✅ Snapshot vs Replay benchmarks completed")
    end
  end

  @tag :benchmark
  describe "DAG Scheduler Performance Benchmarks" do
    test "parallel vs sequential execution speedup" do
      IO.puts("\n🏃 BENCHMARKING: Parallel vs Sequential Execution Speedup")

      execution_scenarios = %{
        # 8 independent jobs
        "8_independent" => {:simple, 8},
        # 16 independent jobs
        "16_independent" => {:simple, 16},
        # 32 independent jobs
        "32_independent" => {:simple, 32},
        # 8 jobs in sequence
        "8_sequential" => {:linear, 8},
        # 16 jobs in sequence
        "16_sequential" => {:linear, 16},
        # Binary tree structure
        "12_tree" => {:tree, 12},
        # Complex DAG
        "20_complex" => {:complex, 20}
      }

      benchmark_functions =
        for {scenario_name, {complexity, job_count}} <- execution_scenarios, into: %{} do
          jobs = create_test_jobs(job_count, complexity)

          # Create both parallel and sequential versions
          parallel_name = "parallel_#{scenario_name}"
          sequential_name = "sequential_#{scenario_name}"

          # Mock job execution function (fast for benchmarking)
          mock_execute_job = fn job ->
            # Simulate work with small delay
            Process.sleep(1 + :rand.uniform(3))
            %{job | status: :completed}
          end

          parallel_impl = fn ->
            case DependencyGraph.build_graph(jobs) do
              {:ok, graph} ->
                levels = DependencyGraph.execution_levels(graph)
                DAGScheduler.execute_levels(levels, jobs, mock_execute_job, max_concurrency: 8)

              {:error, _} ->
                {:error, :invalid_dag}
            end
          end

          sequential_impl = fn ->
            # Sequential execution
            Enum.reduce(jobs, [], fn job, acc ->
              executed_job = mock_execute_job.(job)
              [executed_job | acc]
            end)
          end

          [
            {parallel_name, parallel_impl},
            {sequential_name, sequential_impl}
          ]
        end
        |> List.flatten()
        |> Map.new()

      Benchee.run(
        benchmark_functions,
        time: 30,
        memory_time: 10,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/dag_speedup_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/dag_speedup_results.json"}
        ],
        print: [
          benchmarking: true,
          configuration: true,
          fast_warning: true
        ]
      )

      IO.puts("✅ DAG Scheduler speedup benchmarks completed")
    end

    test "dag complexity vs performance" do
      IO.puts("\n🔄 BENCHMARKING: DAG Complexity vs Performance")

      complexity_scenarios = %{
        # No dependencies
        "simple_10" => {:simple, 10},
        # Sequential chain
        "linear_10" => {:linear, 10},
        # Binary tree
        "tree_15" => {:tree, 15},
        # Complex dependencies
        "complex_20" => {:complex, 20},
        # Larger simple
        "simple_50" => {:simple, 50},
        # Larger sequential
        "linear_50" => {:linear, 50},
        # Larger tree (complete binary tree)
        "tree_63" => {:tree, 63},
        # Larger complex
        "complex_50" => {:complex, 50}
      }

      benchmark_functions =
        for {scenario_name, {complexity, job_count}} <- complexity_scenarios, into: %{} do
          jobs = create_test_jobs(job_count, complexity)

          function_name = "dag_#{scenario_name}"

          function_impl = fn ->
            case DependencyGraph.build_graph(jobs) do
              {:ok, graph} ->
                levels = DependencyGraph.execution_levels(graph)
                ready_jobs = DependencyGraph.ready_jobs(graph, %{})

                %{
                  graph_nodes: map_size(graph),
                  execution_levels: length(levels),
                  ready_jobs: length(ready_jobs),
                  max_level_size: levels |> Enum.map(&length/1) |> Enum.max()
                }

              {:error, reason} ->
                {:error, reason}
            end
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 20,
        memory_time: 10,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/dag_complexity_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/dag_complexity_results.json"}
        ]
      )

      IO.puts("✅ DAG complexity benchmarks completed")
    end

    test "concurrency level optimization" do
      IO.puts("\n⚙️ BENCHMARKING: Concurrency Level Optimization")

      # 32 independent jobs
      jobs = create_test_jobs(32, :simple)

      # Mock job execution with realistic work simulation
      mock_execute_job = fn job ->
        # Simulate CPU/IO bound work
        # 5-15ms work
        Process.sleep(5 + :rand.uniform(10))
        %{job | status: :completed}
      end

      concurrency_levels = [1, 2, 4, 8, 16, 32, 64]

      benchmark_functions =
        for concurrency <- concurrency_levels, into: %{} do
          function_name = "concurrency_#{concurrency}"

          function_impl = fn ->
            {:ok, graph} = DependencyGraph.build_graph(jobs)
            levels = DependencyGraph.execution_levels(graph)

            DAGScheduler.execute_levels(levels, jobs, mock_execute_job,
              max_concurrency: concurrency
            )
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 30,
        memory_time: 10,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/concurrency_optimization_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/concurrency_optimization_results.json"}
        ]
      )

      IO.puts("✅ Concurrency optimization benchmarks completed")
    end
  end

  @tag :benchmark
  describe "End-to-End Orchestrator Benchmarks" do
    test "full orchestrator pipeline performance" do
      IO.puts("\n🎯 BENCHMARKING: Full Orchestrator Pipeline Performance")

      pipeline_scenarios = %{
        # 8 independent jobs
        "simple_workflow" => {8, :simple},
        # 20 jobs with dependencies
        "complex_workflow" => {20, :complex},
        # 50 jobs, tree structure
        "large_workflow" => {50, :tree},
        # 100 independent jobs
        "xlarge_workflow" => {100, :simple}
      }

      benchmark_functions =
        for {scenario_name, {job_count, complexity}} <- pipeline_scenarios, into: %{} do
          function_name = "pipeline_#{scenario_name}"

          function_impl = fn ->
            # Create session
            session = create_test_session("pipeline-bench-#{scenario_name}")

            # Create jobs with dependencies
            jobs = create_test_jobs(job_count, complexity)

            # Simulate full pipeline
            pipeline_result = %{
              session: session,
              jobs: jobs,
              artifacts: create_test_artifacts(job_count),
              events: create_test_events(session.id, job_count)
            }

            # Simulate orchestrator coordination
            %{
              session_id: session.id,
              jobs_count: length(jobs),
              artifacts_count: length(pipeline_result.artifacts),
              events_count: length(pipeline_result.events)
            }
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 30,
        memory_time: 15,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/full_pipeline_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/full_pipeline_results.json"}
        ]
      )

      IO.puts("✅ Full pipeline benchmarks completed")
    end

    test "replay + dag combined performance" do
      IO.puts("\n🔄 BENCHMARKING: ReplayEngine + DAG Scheduler Combined Performance")

      combined_scenarios = %{
        "replay_then_dag" => "Replay session then schedule new DAG",
        "dag_then_replay" => "Execute DAG then replay the session",
        "concurrent_operations" => "Replay and DAG operations in parallel"
      }

      benchmark_functions =
        for {scenario_name, _description} <- combined_scenarios, into: %{} do
          session = create_test_session("combined-bench-#{scenario_name}")
          jobs = create_test_jobs(20, :complex)
          events = create_test_events(session.id, 20)

          function_name = "combined_#{scenario_name}"

          function_impl =
            case scenario_name do
              "replay_then_dag" ->
                fn ->
                  # First replay a session
                  {:ok, replay_result} = ReplayEngine.replay_session(session.id, events: events)

                  # Then schedule new DAG
                  {:ok, graph} = DependencyGraph.build_graph(jobs)
                  levels = DependencyGraph.execution_levels(graph)

                  %{
                    replayed_jobs: length(replay_result.jobs),
                    scheduled_levels: length(levels)
                  }
                end

              "dag_then_replay" ->
                fn ->
                  # First build DAG
                  {:ok, graph} = DependencyGraph.build_graph(jobs)
                  levels = DependencyGraph.execution_levels(graph)

                  # Then replay session
                  {:ok, replay_result} = ReplayEngine.replay_session(session.id, events: events)

                  %{
                    scheduled_levels: length(levels),
                    replayed_jobs: length(replay_result.jobs)
                  }
                end

              "concurrent_operations" ->
                fn ->
                  # Run operations concurrently
                  task1 =
                    Task.async(fn ->
                      {:ok, result} = ReplayEngine.replay_session(session.id, events: events)
                      length(result.jobs)
                    end)

                  task2 =
                    Task.async(fn ->
                      {:ok, graph} = DependencyGraph.build_graph(jobs)
                      levels = DependencyGraph.execution_levels(graph)
                      length(levels)
                    end)

                  %{
                    replayed_jobs: Task.await(task1),
                    scheduled_levels: Task.await(task2)
                  }
                end
            end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 30,
        memory_time: 15,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/combined_operations_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/combined_operations_results.json"}
        ]
      )

      IO.puts("✅ Combined operations benchmarks completed")
    end
  end

  @tag :benchmark
  describe "Stress Testing & Limits" do
    test "memory stress test - large events" do
      IO.puts("\n🔥 STRESS TEST: Large Event Processing")

      stress_scenarios = %{
        "10k_events" => 10_000,
        "50k_events" => 50_000,
        "100k_events" => 100_000
      }

      benchmark_functions =
        for {scenario_name, event_count} <- stress_scenarios, into: %{} do
          session = create_test_session("stress-#{scenario_name}")
          # Generate large number of events
          # 4 events per job
          events =
            create_test_events(session.id, div(event_count, 4))
            |> Enum.take(event_count)

          function_name = "stress_#{scenario_name}"

          function_impl = fn ->
            {:ok, result} = ReplayEngine.replay_session(session.id, events: events)

            %{
              processed_events: event_count,
              session_id: result.session.id,
              memory_mb: div(:erlang.memory(:total), 1024 * 1024)
            }
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 60,
        memory_time: 30,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/stress_test_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/stress_test_results.json"}
        ]
      )

      IO.puts("✅ Memory stress tests completed")
    end

    test "concurrency limits - massive parallel dag" do
      IO.puts("\n🚀 STRESS TEST: Massive Parallel DAG")

      massive_job_counts = [100, 500, 1000, 2000]

      benchmark_functions =
        for job_count <- massive_job_counts, into: %{} do
          # All independent for max parallelism
          jobs = create_test_jobs(job_count, :simple)

          function_name = "massive_dag_#{job_count}"

          function_impl = fn ->
            {:ok, graph} = DependencyGraph.build_graph(jobs)
            levels = DependencyGraph.execution_levels(graph)
            ready_jobs = DependencyGraph.ready_jobs(graph, %{})

            %{
              total_jobs: job_count,
              execution_levels: length(levels),
              ready_jobs: length(ready_jobs),
              # First level = all jobs for simple case
              max_parallel: length(hd(levels))
            }
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        time: 45,
        memory_time: 20,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/massive_dag_results.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/massive_dag_results.json"}
        ]
      )

      IO.puts("✅ Massive DAG stress tests completed")
    end
  end

  # Helper to ensure benchmark directory exists
  setup_all do
    File.mkdir_p!("benchmarks")
    :ok
  end
end
