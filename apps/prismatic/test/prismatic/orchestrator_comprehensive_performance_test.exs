defmodule Prismatic.Orchestrator.ComprehensivePerformanceTest do
  @moduledoc """
  Comprehensive performance validation for ExecutionPlanBuilder and DAGScheduler integration.

  Mission Requirements:
  1. ExecutionPlanBuilder: All 6 plan types <10ms, Memory <5MB
  2. DAGScheduler: O(N) dependency resolution, parallel scaling
  3. Integration: Simple <100ms, Complex <500ms
  4. Load: 100 concurrent generations, 50 concurrent executions
  5. Regression: No performance degradation vs baseline
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{
    ExecutionPlanBuilder,
    DAGScheduler,
    Session,
    Job,
    DependencyGraph
  }

  @tag :performance
  @tag timeout: 120_000

  # ============================================================================
  # REQUIREMENT 1: ExecutionPlanBuilder Performance (<10ms per plan)
  # ============================================================================

  describe "ExecutionPlanBuilder Performance" do
    test "all 6 plan types generate in <10ms" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("REQUIREMENT 1: ExecutionPlanBuilder Performance")
      IO.puts("Target: All plan types <10ms, Memory <5MB")
      IO.puts(String.duplicate("=", 80))

      plan_types = [
        {:osint_basic, %{identifier: "test@example.com", identifier_type: :email}},
        {:osint_deep,
         %{identifier: "test@example.com", identifier_type: :email, agents: ["a1", "a2", "a3"]}},
        {:ir_analysis, %{ir_spec: %{operation: :test}}},
        {:pvm_workflow, %{ir_spec: %{workflow: :test}}},
        {:hybrid_investigation, %{identifier: "test@example.com"}},
        {:custom, %{ir_spec: create_ir_spec(10)}}
      ]

      results =
        Enum.map(plan_types, fn {type, options} ->
          {time_us, {:ok, jobs}} =
            :timer.tc(fn ->
              ExecutionPlanBuilder.build_plan(type, session, options)
            end)

          time_ms = time_us / 1000
          {type, time_ms, length(jobs)}
        end)

      IO.puts("\n  Plan Type              | Time (ms) | Jobs | Status")
      IO.puts("  " <> String.duplicate("-", 60))

      Enum.each(results, fn {type, time_ms, job_count} ->
        status = if time_ms < 10, do: "✓ PASS", else: "✗ SLOW"

        IO.puts(
          "  #{String.pad_trailing(Atom.to_string(type), 21)} | " <>
            "#{Float.round(time_ms, 3) |> to_string() |> String.pad_leading(9)} | " <>
            "#{String.pad_leading(to_string(job_count), 4)} | #{status}"
        )
      end)

      max_time = results |> Enum.map(fn {_, t, _} -> t end) |> Enum.max()
      avg_time = results |> Enum.map(fn {_, t, _} -> t end) |> Enum.sum() |> Kernel./(6)

      IO.puts("\n  Max time: #{Float.round(max_time, 3)}ms")
      IO.puts("  Avg time: #{Float.round(avg_time, 3)}ms")
      IO.puts("  ✓ Overall: #{if max_time < 10, do: "PASS", else: "NEEDS ATTENTION"}\n")

      # Assert all plans are fast enough
      assert max_time < 10, "Plan generation exceeds 10ms target: #{max_time}ms"
    end

    test "memory usage <5MB for complex plans" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("Memory Usage Test: Complex Plan Generation")
      IO.puts(String.duplicate("=", 80))

      :erlang.garbage_collect()
      before_memory = :erlang.memory(:total)

      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:custom, session, %{
          ir_spec: create_ir_spec(100)
        })

      after_memory = :erlang.memory(:total)
      memory_mb = (after_memory - before_memory) / (1024 * 1024)

      IO.puts("\n  Jobs created: #{length(jobs)}")
      IO.puts("  Memory used: #{Float.round(memory_mb, 2)} MB")
      IO.puts("  Target: <5 MB")
      IO.puts("  ✓ Status: #{if memory_mb < 5, do: "PASS", else: "NEEDS ATTENTION"}\n")

      assert memory_mb < 5, "Memory usage exceeds 5MB: #{memory_mb}MB"
    end

    test "concurrent plan generation (10 parallel)" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("Concurrent Plan Generation Test")
      IO.puts(String.duplicate("=", 80))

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
            max_concurrency: 10,
            timeout: 5_000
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

      IO.puts("\n  Parallel generations: 10")
      IO.puts("  Total time: #{Float.round(time_ms, 2)}ms")
      IO.puts("  Success rate: #{successful}/10")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} plans/sec")

      IO.puts(
        "  ✓ Status: #{if successful == 10 && time_ms < 100, do: "PASS", else: "NEEDS ATTENTION"}\n"
      )

      assert successful == 10
      assert time_ms < 100
    end
  end

  # ============================================================================
  # REQUIREMENT 2: DAGScheduler Performance (O(N) resolution)
  # ============================================================================

  describe "DAGScheduler Performance" do
    test "dependency resolution is O(N)" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("REQUIREMENT 2: DAGScheduler Dependency Resolution")
      IO.puts("Target: O(N) complexity scaling")
      IO.puts(String.duplicate("=", 80))

      sizes = [10, 20, 50, 100]

      results =
        Enum.map(sizes, fn size ->
          jobs = create_chain_jobs(session, size)

          {time_us, {:ok, _levels}} =
            :timer.tc(fn ->
              DependencyGraph.execution_levels(jobs)
            end)

          {size, time_us / 1000}
        end)

      IO.puts("\n  Job Count | Resolution Time (ms)")
      IO.puts("  " <> String.duplicate("-", 40))

      Enum.each(results, fn {size, time_ms} ->
        IO.puts("  #{String.pad_leading("#{size}", 9)} | #{Float.round(time_ms, 3)}")
      end)

      # Calculate scaling factor (should be ~1.0 for O(N))
      [{size1, time1}, {size2, time2} | _] = results
      scaling_factor = time2 / time1 / (size2 / size1)

      IO.puts("\n  Scaling factor: #{Float.round(scaling_factor, 2)}x")
      IO.puts("  Target: ~1.0x (linear O(N) scaling)")

      IO.puts(
        "  ✓ Status: #{if scaling_factor < 1.5, do: "PASS (O(N) confirmed)", else: "NEEDS ATTENTION"}\n"
      )

      assert scaling_factor < 1.5
    end

    test "parallel execution scales with job count" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("Parallel Execution Scaling Test")
      IO.puts(String.duplicate("=", 80))

      job_counts = [5, 20, 50]

      results =
        Enum.map(job_counts, fn count ->
          jobs = create_test_jobs(session, count)

          state = %{
            session: session,
            jobs: jobs,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          {time_us, {:ok, final_state}} =
            :timer.tc(fn ->
              DAGScheduler.execute(state, max_concurrency: 8)
            end)

          time_ms = time_us / 1000
          {count, time_ms, length(final_state.completed_jobs)}
        end)

      IO.puts("\n  Jobs | Time (ms) | Completed | Status")
      IO.puts("  " <> String.duplicate("-", 50))

      Enum.each(results, fn {count, time_ms, completed} ->
        status = if completed == count, do: "✓", else: "✗"

        IO.puts(
          "  #{String.pad_leading("#{count}", 4)} | " <>
            "#{Float.round(time_ms, 2) |> to_string() |> String.pad_leading(9)} | " <>
            "#{String.pad_leading("#{completed}", 9)} | #{status}"
        )
      end)

      max_time = results |> Enum.map(fn {_, t, _} -> t end) |> Enum.max()
      all_completed = Enum.all?(results, fn {count, _, completed} -> count == completed end)

      IO.puts("\n  Max execution time: #{Float.round(max_time, 2)}ms")
      IO.puts("  All jobs completed: #{all_completed}")

      IO.puts(
        "  ✓ Status: #{if all_completed && max_time < 1000, do: "PASS", else: "NEEDS ATTENTION"}\n"
      )

      assert all_completed
    end
  end

  # ============================================================================
  # REQUIREMENT 3: Integration Performance (E2E <100ms simple, <500ms complex)
  # ============================================================================

  describe "End-to-End Integration Performance" do
    test "simple plan completes in <100ms" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("REQUIREMENT 3: E2E Simple Plan Performance")
      IO.puts("Target: <100ms")
      IO.puts(String.duplicate("=", 80))

      {time_us, {:ok, final_state}} =
        :timer.tc(fn ->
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
        end)

      time_ms = time_us / 1000

      IO.puts("\n  Plan type: osint_basic")
      IO.puts("  Jobs: #{length(final_state.completed_jobs)}")
      IO.puts("  E2E time: #{Float.round(time_ms, 2)}ms")
      IO.puts("  Target: <100ms")
      IO.puts("  ✓ Status: #{if time_ms < 100, do: "PASS", else: "NEEDS ATTENTION"}\n")

      assert time_ms < 100
    end

    test "complex plan completes in <500ms" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("E2E Complex Plan Performance")
      IO.puts("Target: <500ms")
      IO.puts(String.duplicate("=", 80))

      {time_us, {:ok, final_state}} =
        :timer.tc(fn ->
          {:ok, jobs} =
            ExecutionPlanBuilder.build_plan(:custom, session, %{
              ir_spec: create_ir_spec(20)
            })

          state = %{
            session: session,
            jobs: jobs,
            artifacts: [],
            completed_jobs: [],
            errors: []
          }

          DAGScheduler.execute(state, max_concurrency: 8)
        end)

      time_ms = time_us / 1000

      IO.puts("\n  Jobs: #{length(final_state.completed_jobs)}")
      IO.puts("  E2E time: #{Float.round(time_ms, 2)}ms")
      IO.puts("  Target: <500ms")
      IO.puts("  ✓ Status: #{if time_ms < 500, do: "PASS", else: "NEEDS ATTENTION"}\n")

      assert time_ms < 500
    end
  end

  # ============================================================================
  # REQUIREMENT 4: Load Testing
  # ============================================================================

  describe "Load Testing" do
    test "100 concurrent plan generations" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("REQUIREMENT 4: Load Test - 100 Concurrent Plan Generations")
      IO.puts(String.duplicate("=", 80))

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

      failed = 100 - successful
      throughput = successful / (time_ms / 1000)

      IO.puts("\n  Total generations: 100")
      IO.puts("  Successful: #{successful}")
      IO.puts("  Failed: #{failed}")
      IO.puts("  Total time: #{Float.round(time_ms, 2)}ms")
      IO.puts("  Avg per plan: #{Float.round(time_ms / 100, 2)}ms")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} plans/sec")

      IO.puts(
        "  ✓ Status: #{if successful == 100, do: "PASS", else: "NEEDS ATTENTION (#{failed} failures)"}\n"
      )

      assert successful == 100
    end

    test "50 concurrent workflow executions" do
      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("Load Test - 50 Concurrent Workflow Executions")
      IO.puts(String.duplicate("=", 80))

      {time_us, results} =
        :timer.tc(fn ->
          1..50
          |> Task.async_stream(
            fn i ->
              session = create_test_session()

              {:ok, jobs} =
                ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
                  identifier: "test#{i}@example.com",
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

      failed = 50 - successful
      throughput = successful / (time_ms / 1000)

      IO.puts("\n  Total workflows: 50")
      IO.puts("  Successful: #{successful}")
      IO.puts("  Failed: #{failed}")
      IO.puts("  Total time: #{Float.round(time_ms, 2)}ms")
      IO.puts("  Avg per workflow: #{Float.round(time_ms / 50, 2)}ms")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} workflows/sec")

      IO.puts(
        "  ✓ Status: #{if successful == 50, do: "PASS", else: "NEEDS ATTENTION (#{failed} failures)"}\n"
      )

      assert successful == 50
    end
  end

  # ============================================================================
  # REQUIREMENT 5: Memory Leak Detection
  # ============================================================================

  describe "Memory Leak Detection" do
    test "repeated plan generation shows no significant memory growth" do
      session = create_test_session()

      IO.puts("\n" <> String.duplicate("=", 80))
      IO.puts("REQUIREMENT 5: Memory Leak Detection")
      IO.puts("Test: 1000 iterations of plan generation")
      IO.puts(String.duplicate("=", 80))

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
      memory_delta_mb = (after_memory - before_memory) / (1024 * 1024)

      IO.puts("\n  Iterations: 1000")
      IO.puts("  Memory delta: #{Float.round(memory_delta_mb, 2)} MB")
      IO.puts("  Target: <10 MB (no significant leak)")

      IO.puts(
        "  ✓ Status: #{if memory_delta_mb < 10, do: "PASS (no leak detected)", else: "NEEDS ATTENTION"}\n"
      )

      assert memory_delta_mb < 10
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_session do
    Session.new(%{type: "test"}, %{test: true}, %{created_at: DateTime.utc_now()})
  end

  defp create_test_jobs(session, count) do
    jobs =
      1..count
      |> Enum.map(fn i ->
        Job.new(
          session.id,
          i,
          :data_collection,
          %{operation: :test, index: i},
          dependencies: []
        )
      end)

    # Update dependencies after all jobs are created
    jobs
    |> Enum.map(fn job ->
      if job.seq > 1 do
        prev_job = Enum.find(jobs, fn j -> j.seq == job.seq - 1 end)
        %{job | dependencies: [prev_job.id]}
      else
        job
      end
    end)
  end

  defp create_chain_jobs(session, count) do
    jobs =
      1..count
      |> Enum.map(fn i ->
        Job.new(
          session.id,
          i,
          :data_collection,
          %{operation: :test},
          dependencies: []
        )
      end)

    # Update dependencies after all jobs are created
    jobs
    |> Enum.map(fn job ->
      if job.seq > 1 do
        prev_job = Enum.find(jobs, fn j -> j.seq == job.seq - 1 end)
        %{job | dependencies: [prev_job.id]}
      else
        job
      end
    end)
  end

  defp create_ir_spec(node_count) do
    # Create nodes without dependencies first
    nodes_no_deps =
      1..node_count
      |> Enum.map(fn i ->
        %{
          id: "node-#{i}",
          type: :analysis,
          config: %{operation: :test},
          depends_on: []
        }
      end)

    # Add dependencies using actual node IDs
    nodes =
      nodes_no_deps
      |> Enum.map(fn node ->
        node_num = node.id |> String.replace("node-", "") |> String.to_integer()

        deps =
          if node_num > 1 do
            ["node-#{node_num - 1}"]
          else
            []
          end

        %{node | depends_on: deps}
      end)

    %{nodes: nodes, metadata: %{test: true}}
  end
end
