defmodule Prismatic.Orchestrator.IntegrationBenchmarks do
  @moduledoc """
  Comprehensive performance validation for ExecutionPlanBuilder and DAGScheduler integration.

  Validates:
  - ExecutionPlanBuilder plan generation performance (<10ms target)
  - DAGScheduler parallel execution performance
  - Complete IR → Plan → DAG → Execution pipeline
  - Concurrent workflow execution
  - Memory usage and leak detection
  - Load testing with 100+ concurrent operations
  """

  use Benchee

  alias Prismatic.Orchestrator.{
    DAGScheduler,
    DependencyGraph,
    ExecutionPlanBuilder,
    Job,
    Session
  }

  @moduledoc """
  ## Benchmark Groups

  1. **ExecutionPlanBuilder Performance**
     - All 6 plan types should generate in <10ms
     - Memory usage <5MB for complex plans
     - Concurrent plan generation should scale linearly

  2. **DAGScheduler Performance**
     - Parallel execution should scale with cores
     - Large plans (50+ jobs) should execute without degradation
     - Dependency resolution should be O(N)

  3. **Integration Performance**
     - Simple plans: <100ms end-to-end
     - Complex plans (20+ jobs): <500ms
     - Concurrent workflows should not interfere

  4. **Load Testing**
     - 100 concurrent plan generations
     - 50 concurrent workflow executions
     - Memory pressure with large job counts
  """

  def run do
    session = create_test_session()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("ORCHESTRATOR INTEGRATION PERFORMANCE VALIDATION")
    IO.puts(String.duplicate("=", 80))

    # Run benchmark groups
    plan_generation_benchmarks(session)
    dag_scheduler_benchmarks(session)
    integration_benchmarks(session)
    load_testing_benchmarks(session)
    memory_benchmarks(session)

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("BENCHMARK COMPLETE")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end

  # ============================================================================
  # GROUP 1: ExecutionPlanBuilder Performance
  # ============================================================================

  defp plan_generation_benchmarks(session) do
    IO.puts("\n📊 GROUP 1: ExecutionPlanBuilder Performance")
    IO.puts("Target: All plan types <10ms, Memory <5MB")
    IO.puts(String.duplicate("-", 80))

    Benchee.run(
      %{
        "osint_basic" => fn ->
          ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
            identifier: "test@example.com",
            identifier_type: :email
          })
        end,
        "osint_deep" => fn ->
          ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
            identifier: "test@example.com",
            identifier_type: :email,
            agents: ["agent1", "agent2", "agent3"]
          })
        end,
        "ir_analysis" => fn ->
          ExecutionPlanBuilder.build_plan(:ir_analysis, session, %{
            ir_spec: %{operation: :test}
          })
        end,
        "pvm_workflow" => fn ->
          ExecutionPlanBuilder.build_plan(:pvm_workflow, session, %{
            ir_spec: %{workflow: :test}
          })
        end,
        "hybrid_investigation" => fn ->
          ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{
            identifier: "test@example.com"
          })
        end,
        "custom" => fn ->
          ExecutionPlanBuilder.build_plan(:custom, session, %{
            ir_spec: create_test_ir_spec(10)
          })
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      print: [fast_warning: false],
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true, comparison: false}
      ]
    )

    # Concurrent plan generation test
    IO.puts("\n🔥 Concurrent Plan Generation (10 parallel)")

    {time_us, results} =
      :timer.tc(fn ->
        1..10
        |> Task.async_stream(
          fn _ ->
            ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
              identifier: "test@example.com",
              identifier_type: :email
            })
          end,
          max_concurrency: 10
        )
        |> Enum.to_list()
      end)

    time_ms = time_us / 1000

    successful =
      Enum.count(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

    IO.puts("  Time: #{Float.round(time_ms, 2)}ms total")
    IO.puts("  Success: #{successful}/10")

    IO.puts(
      "  ✓ Status: #{if successful == 10 && time_ms < 100, do: "PASS", else: "NEEDS ATTENTION"}"
    )
  end

  # ============================================================================
  # GROUP 2: DAGScheduler Performance
  # ============================================================================

  defp dag_scheduler_benchmarks(session) do
    IO.puts("\n📊 GROUP 2: DAGScheduler Performance")
    IO.puts("Target: O(N) resolution, Parallel scaling")
    IO.puts(String.duplicate("-", 80))

    # Create test job sets
    jobs_small = create_test_jobs(session, 5)
    jobs_medium = create_test_jobs(session, 20)
    jobs_large = create_test_jobs(session, 50)

    Benchee.run(
      %{
        "5_jobs_sequential" => fn ->
          state = %{
            session: session,
            jobs: jobs_small,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 1)
        end,
        "5_jobs_parallel" => fn ->
          state = %{
            session: session,
            jobs: jobs_small,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 4)
        end,
        "20_jobs_parallel" => fn ->
          state = %{
            session: session,
            jobs: jobs_medium,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 4)
        end,
        "50_jobs_parallel" => fn ->
          state = %{
            session: session,
            jobs: jobs_large,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 8)
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      print: [fast_warning: false],
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true, comparison: true}
      ]
    )

    # Dependency resolution complexity test
    IO.puts("\n🔍 Dependency Resolution Complexity (O(N) validation)")
    test_dependency_resolution_complexity()
  end

  # ============================================================================
  # GROUP 3: Integration Performance
  # ============================================================================

  defp integration_benchmarks(session) do
    IO.puts("\n📊 GROUP 3: End-to-End Integration Performance")
    IO.puts("Target: Simple <100ms, Complex <500ms")
    IO.puts(String.duplicate("-", 80))

    Benchee.run(
      %{
        "E2E_simple_plan" => fn ->
          # IR → Plan → DAG → Execute
          {:ok, jobs} =
            ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
              identifier: "test@example.com",
              identifier_type: :email
            })

          state = %{
            session: session,
            jobs: jobs,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state)
        end,
        "E2E_complex_plan" => fn ->
          # IR → Plan → DAG → Execute (20+ jobs)
          {:ok, jobs} =
            ExecutionPlanBuilder.build_plan(:custom, session, %{
              ir_spec: create_test_ir_spec(20)
            })

          state = %{
            session: session,
            jobs: jobs,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 8)
        end,
        "E2E_hybrid_investigation" => fn ->
          {:ok, jobs} =
            ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{
              identifier: "test@example.com"
            })

          state = %{
            session: session,
            jobs: jobs,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state)
        end
      },
      time: 10,
      memory_time: 3,
      warmup: 2,
      print: [fast_warning: false],
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true, comparison: true}
      ]
    )
  end

  # ============================================================================
  # GROUP 4: Load Testing
  # ============================================================================

  defp load_testing_benchmarks(session) do
    IO.puts("\n📊 GROUP 4: Load Testing")
    IO.puts("Target: 100 concurrent generations, 50 concurrent executions")
    IO.puts(String.duplicate("-", 80))

    # Test 1: 100 concurrent plan generations
    IO.puts("\n🔥 Test 1: 100 Concurrent Plan Generations")

    {time_us, results} =
      :timer.tc(fn ->
        1..100
        |> Task.async_stream(
          fn i ->
            ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
              identifier: "test#{i}@example.com",
              identifier_type: :email
            })
          end,
          max_concurrency: 20,
          timeout: 10_000
        )
        |> Enum.to_list()
      end)

    time_ms = time_us / 1000

    successful =
      Enum.count(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

    throughput = successful / (time_ms / 1000)

    IO.puts("  Total time: #{Float.round(time_ms, 2)}ms")
    IO.puts("  Successful: #{successful}/100")
    IO.puts("  Throughput: #{Float.round(throughput, 2)} plans/sec")
    IO.puts("  ✓ Status: #{if successful == 100, do: "PASS", else: "NEEDS ATTENTION"}")

    # Test 2: 50 concurrent workflow executions
    IO.puts("\n🔥 Test 2: 50 Concurrent Workflow Executions")

    {time_us, results} =
      :timer.tc(fn ->
        1..50
        |> Task.async_stream(
          fn i ->
            {:ok, jobs} =
              ExecutionPlanBuilder.build_plan(:osint_basic, create_test_session(), %{
                identifier: "test#{i}@example.com",
                identifier_type: :email
              })

            state = %{
              session: create_test_session(),
              jobs: jobs,
              artifacts: [],
              completed_jobs: [],
              errors: []
            }

            DAGScheduler.execute(state)
          end,
          max_concurrency: 10,
          timeout: 15_000
        )
        |> Enum.to_list()
      end)

    time_ms = time_us / 1000

    successful =
      Enum.count(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

    throughput = successful / (time_ms / 1000)

    IO.puts("  Total time: #{Float.round(time_ms, 2)}ms")
    IO.puts("  Successful: #{successful}/50")
    IO.puts("  Throughput: #{Float.round(throughput, 2)} workflows/sec")
    IO.puts("  ✓ Status: #{if successful == 50, do: "PASS", else: "NEEDS ATTENTION"}")
  end

  # ============================================================================
  # GROUP 5: Memory Benchmarks
  # ============================================================================

  defp memory_benchmarks(session) do
    IO.puts("\n📊 GROUP 5: Memory Usage Analysis")
    IO.puts("Target: <5MB for complex plans, No leaks")
    IO.puts(String.duplicate("-", 80))

    # Memory test 1: Complex plan generation
    IO.puts("\n🧠 Test 1: Complex Plan Memory Usage")
    :erlang.garbage_collect()
    before_memory = :erlang.memory(:total)

    {:ok, jobs} =
      ExecutionPlanBuilder.build_plan(:custom, session, %{
        ir_spec: create_test_ir_spec(100)
      })

    after_memory = :erlang.memory(:total)
    memory_used = (after_memory - before_memory) / (1024 * 1024)

    IO.puts("  Jobs created: #{length(jobs)}")
    IO.puts("  Memory used: #{Float.round(memory_used, 2)} MB")
    IO.puts("  ✓ Status: #{if memory_used < 5, do: "PASS", else: "NEEDS ATTENTION"}")

    # Memory test 2: Repeated plan generation (leak detection)
    IO.puts("\n🧠 Test 2: Memory Leak Detection (1000 iterations)")
    :erlang.garbage_collect()
    before_memory = :erlang.memory(:total)

    1..1000
    |> Enum.each(fn _ ->
      ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
        identifier: "test@example.com",
        identifier_type: :email
      })
    end)

    :erlang.garbage_collect()
    after_memory = :erlang.memory(:total)
    memory_leak = (after_memory - before_memory) / (1024 * 1024)

    IO.puts("  Iterations: 1000")
    IO.puts("  Memory delta: #{Float.round(memory_leak, 2)} MB")

    IO.puts(
      "  ✓ Status: #{if memory_leak < 10, do: "PASS (no significant leak)", else: "NEEDS ATTENTION"}"
    )

    # Memory test 3: Large execution state
    IO.puts("\n🧠 Test 3: Large Execution State Memory")

    {:ok, jobs} =
      ExecutionPlanBuilder.build_plan(:custom, session, %{
        ir_spec: create_test_ir_spec(50)
      })

    state = %{
      session: session,
      jobs: jobs,
      artifacts: [],
      completed_jobs: [],
      errors: []
    }

    :erlang.garbage_collect()
    before_memory = :erlang.memory(:total)

    {:ok, final_state} = DAGScheduler.execute(state)

    after_memory = :erlang.memory(:total)
    memory_used = (after_memory - before_memory) / (1024 * 1024)

    IO.puts("  Jobs executed: #{length(final_state.completed_jobs)}")
    IO.puts("  Artifacts: #{length(final_state.artifacts)}")
    IO.puts("  Memory used: #{Float.round(memory_used, 2)} MB")
    IO.puts("  ✓ Status: #{if memory_used < 20, do: "PASS", else: "NEEDS ATTENTION"}")
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_session do
    Session.new(
      %{type: "test"},
      %{test: true},
      %{created_at: DateTime.utc_now()}
    )
  end

  defp create_test_jobs(session, count) do
    1..count
    |> Enum.map(fn i ->
      deps = if i > 1, do: ["job-#{i - 1}"], else: []

      Job.new(
        session.id,
        i,
        :data_collection,
        %{operation: :test, index: i},
        dependencies: deps
      )
    end)
  end

  defp create_test_ir_spec(node_count) do
    nodes =
      1..node_count
      |> Enum.map(fn i ->
        deps = if i > 1, do: ["node-#{i - 1}"], else: []

        %{
          id: "node-#{i}",
          type: :analysis,
          config: %{operation: :test},
          depends_on: deps
        }
      end)

    %{nodes: nodes, metadata: %{test: true}}
  end

  defp test_dependency_resolution_complexity do
    session = create_test_session()

    # Test O(N) scaling for dependency resolution
    sizes = [10, 20, 50, 100]

    results =
      Enum.map(sizes, fn size ->
        jobs = create_test_jobs(session, size)

        {time_us, {:ok, _levels}} =
          :timer.tc(fn ->
            DependencyGraph.execution_levels(jobs)
          end)

        {size, time_us / 1000}
      end)

    IO.puts("\n  Job Count | Resolution Time")
    IO.puts("  " <> String.duplicate("-", 30))

    Enum.each(results, fn {size, time_ms} ->
      IO.puts("  #{String.pad_leading("#{size}", 9)} | #{Float.round(time_ms, 3)}ms")
    end)

    # Calculate scaling factor (should be close to linear)
    [{size1, time1}, {size2, time2} | _] = results
    scaling_factor = time2 / time1 / (size2 / size1)

    IO.puts("\n  Scaling factor: #{Float.round(scaling_factor, 2)}x (target: ~1.0 for O(N))")

    IO.puts(
      "  ✓ Status: #{if scaling_factor < 1.5, do: "PASS (linear scaling)", else: "NEEDS ATTENTION"}"
    )
  end
end

# Run benchmarks
Prismatic.Orchestrator.IntegrationBenchmarks.run()
