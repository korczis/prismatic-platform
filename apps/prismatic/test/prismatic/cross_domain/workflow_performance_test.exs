defmodule Prismatic.CrossDomain.WorkflowPerformanceTest do
  @moduledoc """
  Performance and concurrency tests for WorkflowEngine.

  Tests system behavior under load:
  - Concurrent workflow execution (10-100 workflows)
  - Parallel step execution efficiency
  - Memory usage under load
  - Latency characteristics
  - Throughput limits
  """

  use ExUnit.Case, async: false

  @moduletag :skip
  @moduletag :phase3_pending_implementation

  alias Prismatic.CrossDomain.{WebBridge, Workflow, Workflow.Step, WorkflowEngine}

  @registry_name Prismatic.CrossDomain.WorkflowRegistry
  @concurrent_workflows_small 10
  @concurrent_workflows_large 100

  setup_all do
    # Ensure Registry is started
    case Registry.start_link(keys: :unique, name: @registry_name) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    :ok
  end

  describe "concurrent workflow execution" do
    @tag timeout: 30_000
    test "handles 10 concurrent workflows" do
      workflow_ids =
        for i <- 1..@concurrent_workflows_small do
          "concurrent-workflow-#{i}-#{:rand.uniform(1_000_000)}"
        end

      # Subscribe to all workflows
      Enum.each(workflow_ids, &WebBridge.subscribe_to_workflow/1)

      # Start all workflows concurrently
      start_time = System.monotonic_time(:millisecond)

      results =
        workflow_ids
        |> Enum.map(fn workflow_id ->
          Task.async(fn ->
            workflow = create_test_workflow(workflow_id, step_count: 3)
            WorkflowEngine.start_workflow(workflow)
          end)
        end)
        |> Enum.map(&Task.await(&1, 10_000))

      # Verify all started successfully
      assert Enum.all?(results, fn
               {:ok, _pid} -> true
               _ -> false
             end)

      # Wait for all workflows to complete
      for workflow_id <- workflow_ids do
        assert_receive {:workflow_event, :workflow_completed, _}, 15_000
      end

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      # Verify reasonable performance (should complete in < 10 seconds)
      assert total_duration < 10_000,
             "10 concurrent workflows took #{total_duration}ms (expected < 10000ms)"

      # Cleanup
      cleanup_workflows(workflow_ids)
    end

    @tag :performance_intensive
    @tag timeout: 60_000
    test "handles 100 concurrent workflows" do
      workflow_ids =
        for i <- 1..@concurrent_workflows_large do
          "large-concurrent-#{i}-#{:rand.uniform(1_000_000)}"
        end

      # Start workflows in batches to avoid overwhelming system
      batch_size = 20
      start_time = System.monotonic_time(:millisecond)

      workflow_ids
      |> Enum.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        batch
        |> Enum.map(fn workflow_id ->
          Task.async(fn ->
            workflow = create_test_workflow(workflow_id, step_count: 2)
            WorkflowEngine.start_workflow(workflow)
          end)
        end)
        |> Enum.map(&Task.await(&1, 10_000))

        # Brief pause between batches
        Process.sleep(100)
      end)

      end_time = System.monotonic_time(:millisecond)
      startup_duration = end_time - start_time

      # Verify startup completed in reasonable time (< 30 seconds)
      assert startup_duration < 30_000,
             "100 workflow startups took #{startup_duration}ms (expected < 30000ms)"

      # Cleanup
      cleanup_workflows(workflow_ids)
    end
  end

  describe "parallel step execution" do
    test "executes independent steps in parallel efficiently" do
      workflow_id = "parallel-perf-#{:rand.uniform(1_000_000)}"
      WebBridge.subscribe_to_workflow(workflow_id)

      # Create workflow with 10 parallel steps
      parallel_steps =
        for i <- 1..10 do
          %Step{
            id: "parallel-step-#{i}",
            type: :web,
            domain: :notification,
            data: %{
              operation: :broadcast,
              topic: "test",
              event: :parallel_test,
              data: %{index: i}
            },
            dependencies: [],
            status: :pending
          }
        end

      workflow = %Workflow{
        id: workflow_id,
        name: "parallel-performance-test",
        steps: parallel_steps,
        status: :pending
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Wait for completion
      assert_receive {:workflow_event, :workflow_completed, final_result}, 10_000

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Verify all steps completed
      assert length(final_result.completed_steps) == 10
      assert final_result.failed_steps == []

      # Parallel execution should be efficient (< 5 seconds for 10 steps)
      assert duration < 5000,
             "10 parallel steps took #{duration}ms (expected < 5000ms)"

      cleanup_workflows([workflow_id])
    end

    test "measures parallelization benefit vs sequential" do
      # Create two workflows: one parallel, one sequential
      parallel_id = "parallel-benefit-#{:rand.uniform(1_000_000)}"
      sequential_id = "sequential-benefit-#{:rand.uniform(1_000_000)}"

      WebBridge.subscribe_to_workflow(parallel_id)
      WebBridge.subscribe_to_workflow(sequential_id)

      step_count = 5

      # Parallel workflow
      parallel_steps =
        for i <- 1..step_count do
          %Step{
            id: "p-step-#{i}",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :test, data: %{}},
            dependencies: [],
            status: :pending
          }
        end

      parallel_workflow = %Workflow{
        id: parallel_id,
        name: "parallel",
        steps: parallel_steps,
        status: :pending
      }

      # Sequential workflow
      sequential_steps =
        for i <- 1..step_count do
          deps = if i == 1, do: [], else: ["s-step-#{i - 1}"]

          %Step{
            id: "s-step-#{i}",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :test, data: %{}},
            dependencies: deps,
            status: :pending
          }
        end

      sequential_workflow = %Workflow{
        id: sequential_id,
        name: "sequential",
        steps: sequential_steps,
        status: :pending
      }

      # Execute parallel workflow
      parallel_start = System.monotonic_time(:millisecond)
      {:ok, _} = WorkflowEngine.start_workflow(parallel_workflow)
      assert_receive {:workflow_event, :workflow_completed, _}, 10_000
      parallel_duration = System.monotonic_time(:millisecond) - parallel_start

      # Execute sequential workflow
      sequential_start = System.monotonic_time(:millisecond)
      {:ok, _} = WorkflowEngine.start_workflow(sequential_workflow)
      assert_receive {:workflow_event, :workflow_completed, _}, 10_000
      sequential_duration = System.monotonic_time(:millisecond) - sequential_start

      # Parallel should be faster (or at least not slower)
      assert parallel_duration <= sequential_duration * 1.5,
             "Parallel (#{parallel_duration}ms) should be faster than sequential (#{sequential_duration}ms)"

      cleanup_workflows([parallel_id, sequential_id])
    end
  end

  describe "memory and resource usage" do
    @tag :memory_intensive
    test "maintains stable memory usage during workflow execution" do
      workflow_id = "memory-test-#{:rand.uniform(1_000_000)}"
      WebBridge.subscribe_to_workflow(workflow_id)

      # Measure baseline memory
      :erlang.garbage_collect()
      baseline_memory = :erlang.memory(:total)

      # Create large workflow
      workflow = create_test_workflow(workflow_id, step_count: 50)
      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Measure memory during execution
      Process.sleep(100)
      execution_memory = :erlang.memory(:total)

      # Wait for completion
      assert_receive {:workflow_event, :workflow_completed, _}, 20_000

      # Measure memory after completion
      :erlang.garbage_collect()
      Process.sleep(100)
      final_memory = :erlang.memory(:total)

      # Memory should not grow excessively
      # Allow up to 50MB growth during execution
      max_growth = 50 * 1024 * 1024
      memory_growth = execution_memory - baseline_memory

      assert memory_growth < max_growth,
             "Memory grew by #{div(memory_growth, 1024 * 1024)}MB (max allowed: 50MB)"

      # Memory should return to near baseline after completion
      # Allow 10MB permanent growth
      permanent_growth = final_memory - baseline_memory
      max_permanent_growth = 10 * 1024 * 1024

      assert permanent_growth < max_permanent_growth,
             "Permanent memory growth: #{div(permanent_growth, 1024 * 1024)}MB (max: 10MB)"

      cleanup_workflows([workflow_id])
    end

    test "handles process registry efficiently" do
      workflow_count = 20

      workflow_ids =
        for i <- 1..workflow_count do
          "registry-test-#{i}-#{:rand.uniform(1_000_000)}"
        end

      # Start all workflows
      for workflow_id <- workflow_ids do
        workflow = create_test_workflow(workflow_id, step_count: 1)
        {:ok, _pid} = WorkflowEngine.start_workflow(workflow)
      end

      # Verify all workflows registered
      registered_count =
        workflow_ids
        |> Enum.map(fn id -> Registry.lookup(@registry_name, id) end)
        |> Enum.count(fn
          [{_pid, _}] -> true
          [] -> false
        end)

      assert registered_count == workflow_count,
             "Expected #{workflow_count} workflows registered, got #{registered_count}"

      # Cleanup
      cleanup_workflows(workflow_ids)
    end
  end

  describe "latency characteristics" do
    test "measures workflow startup latency" do
      workflow_id = "latency-test-#{:rand.uniform(1_000_000)}"

      workflow = create_test_workflow(workflow_id, step_count: 1)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)
      startup_latency = System.monotonic_time(:millisecond) - start_time

      # Workflow should start quickly (< 100ms)
      assert startup_latency < 100,
             "Workflow startup took #{startup_latency}ms (expected < 100ms)"

      cleanup_workflows([workflow_id])
    end

    test "measures step execution latency" do
      workflow_id = "step-latency-#{:rand.uniform(1_000_000)}"
      WebBridge.subscribe_to_workflow(workflow_id)

      workflow = create_test_workflow(workflow_id, step_count: 1)

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Measure time from start to first step completion
      assert_receive {:workflow_event, :workflow_started, _}, 1000
      step_start = System.monotonic_time(:millisecond)

      assert_receive {:workflow_event, :workflow_step_completed, _}, 2000
      step_latency = System.monotonic_time(:millisecond) - step_start

      # Step should execute quickly (< 1 second)
      assert step_latency < 1000,
             "Step execution took #{step_latency}ms (expected < 1000ms)"

      cleanup_workflows([workflow_id])
    end
  end

  describe "throughput and scalability" do
    @tag :throughput_test
    test "measures workflow throughput over time" do
      workflow_count = 50
      # 10 seconds
      duration_ms = 10_000

      start_time = System.monotonic_time(:millisecond)
      completed_count = spawn_workflows_until_timeout(workflow_count, duration_ms)
      actual_duration = System.monotonic_time(:millisecond) - start_time

      workflows_per_second = completed_count / (actual_duration / 1000)

      # Should handle at least 2 workflows per second
      assert workflows_per_second >= 2.0,
             "Throughput: #{Float.round(workflows_per_second, 2)} workflows/sec (expected >= 2.0)"
    end
  end

  # Helper Functions

  defp create_test_workflow(workflow_id, opts \\ []) do
    step_count = Keyword.get(opts, :step_count, 1)

    steps =
      for i <- 1..step_count do
        %Step{
          id: "step-#{i}",
          type: :web,
          domain: :notification,
          data: %{
            operation: :broadcast,
            topic: "test",
            event: :test_event,
            data: %{index: i}
          },
          dependencies: [],
          status: :pending
        }
      end

    %Workflow{
      id: workflow_id,
      name: "test-workflow",
      steps: steps,
      status: :pending
    }
  end

  defp cleanup_workflows(workflow_ids) do
    Enum.each(workflow_ids, fn workflow_id ->
      case Registry.lookup(@registry_name, workflow_id) do
        [{pid, _}] -> Process.exit(pid, :kill)
        [] -> :ok
      end
    end)

    # Brief pause for cleanup
    Process.sleep(50)
  end

  defp spawn_workflows_until_timeout(max_workflows, timeout_ms) do
    end_time = System.monotonic_time(:millisecond) + timeout_ms
    spawn_workflows_loop(0, max_workflows, end_time)
  end

  defp spawn_workflows_loop(count, max_count, end_time) when count >= max_count do
    count
  end

  defp spawn_workflows_loop(count, max_count, end_time) do
    current_time = System.monotonic_time(:millisecond)

    if current_time >= end_time do
      count
    else
      workflow_id = "throughput-#{count}-#{:rand.uniform(1_000_000)}"
      workflow = create_test_workflow(workflow_id, step_count: 1)

      case WorkflowEngine.start_workflow(workflow) do
        {:ok, _pid} ->
          spawn_workflows_loop(count + 1, max_count, end_time)

        _ ->
          spawn_workflows_loop(count, max_count, end_time)
      end
    end
  end
end
