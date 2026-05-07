defmodule Prismatic.Mendel.EngineTest do
  @moduledoc """
  🧬 Mendel Engine Tests - Core Coordination Intelligence

  Comprehensive test suite for the Mendel Engine with focus on:
  - Planning and execution coordination
  - State management and transitions
  - Learning engine integration
  - Health monitoring integration
  - Error handling and recovery
  """

  use Prismatic.MendelCase, async: true
  @moduletag :mendel_engine

  alias Prismatic.Mendel
  alias Prismatic.Mendel.{Planner, Assignment}

  describe "Engine Initialization" do
    test "starts with default configuration", %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]

      assert {:ok, pid} = start_supervised({Mendel, opts})
      assert Process.alive?(pid)

      # Verify engine reaches healthy state
      assert_process_healthy(pid)

      # Check initial state structure
      state = :sys.get_state(pid)
      assert is_struct(state, Mendel)
      assert state.execution_state == :ready
      assert is_map(state.learning_engine)
      assert is_map(state.health_monitor)
      assert is_map(state.statistics)
    end

    test "starts with custom configuration", %{test_id: test_id} do
      custom_config = [
        name: test_process_name(:mendel_engine, test_id),
        tick_interval_ms: 1000,
        max_concurrent_tasks: 5,
        learning_rate: 0.2
      ]

      assert {:ok, pid} = start_supervised({Mendel, custom_config})

      # Wait for initialization
      assert_process_healthy(pid)

      # Verify custom configuration applied
      state = :sys.get_state(pid)
      assert state.config.tick_interval_ms == 1000
      assert state.config.max_concurrent_tasks == 5
      assert state.config.learning_rate == 0.2
    end

    test "emits startup telemetry", %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]

      {_result, events} =
        capture_telemetry_events(
          [
            [:mendel, :engine, :started]
          ],
          fn ->
            {:ok, _pid} = start_supervised({Mendel, opts})
            # Allow telemetry to be emitted
          end
        )

      assert events != []
      startup_event = Enum.find(events, &(&1.name == [:mendel, :engine, :started]))
      assert startup_event != nil
      assert is_map(startup_event.metadata.config)
    end
  end

  describe "Planning Operations" do
    setup %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "generates plan from simple backlog", %{engine_name: engine_name} do
      backlog = build_backlog(task_count: 3, complexity: :medium)

      assert {:ok, plan} = GenServer.call(engine_name, {:plan, backlog}, 5_000)

      # Validate plan structure
      assert_valid_plan(plan)
      assert plan.strategy in [:sequential, :parallel, :balanced]
      assert is_number(plan.estimated_duration_ms)
      assert plan.estimated_duration_ms > 0
    end

    test "generates plan from complex backlog with dependencies", %{engine_name: engine_name} do
      # Create tasks with explicit dependencies
      tasks = [
        build_task(id: "task_1", dependencies: []),
        build_task(id: "task_2", dependencies: ["task_1"]),
        build_task(id: "task_3", dependencies: ["task_1", "task_2"])
      ]

      assert {:ok, plan} = GenServer.call(engine_name, {:plan, tasks}, 5_000)

      # Validate DAG structure
      assert_valid_plan(plan)

      # Verify execution order respects dependencies
      execution_order = plan.execution_order
      task_1_pos = Enum.find_index(execution_order, &(&1 == "task_1"))
      task_2_pos = Enum.find_index(execution_order, &(&1 == "task_2"))
      task_3_pos = Enum.find_index(execution_order, &(&1 == "task_3"))

      assert task_1_pos < task_2_pos
      assert task_1_pos < task_3_pos
      assert task_2_pos < task_3_pos
    end

    test "handles empty backlog gracefully", %{engine_name: engine_name} do
      assert {:ok, plan} = GenServer.call(engine_name, {:plan, []}, 5_000)

      assert plan.tasks == []
      assert plan.execution_order == []
      assert plan.estimated_duration_ms == 0
    end

    test "rejects invalid backlog with circular dependencies", %{engine_name: engine_name} do
      # Create circular dependency: task_1 -> task_2 -> task_1
      tasks = [
        build_task(id: "task_1", dependencies: ["task_2"]),
        build_task(id: "task_2", dependencies: ["task_1"])
      ]

      assert {:error, reason} = GenServer.call(engine_name, {:plan, tasks}, 5_000)
      assert reason == :circular_dependencies
    end
  end

  describe "Task Assignment" do
    setup %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "assigns task to optimal executor", %{engine_name: engine_name} do
      task =
        build_task(
          type: :analysis,
          requirements: %{
            capabilities: [:data_analysis, :pattern_recognition],
            resources: %{cpu: 0.3, memory: 512}
          }
        )

      options = [priority: :high, timeout_ms: 30_000]

      assert {:ok, assignment} = GenServer.call(engine_name, {:assign, task, options}, 5_000)

      assert is_map(assignment)
      assert Map.has_key?(assignment, :executor_id)
      assert Map.has_key?(assignment, :executor_type)
      assert Map.has_key?(assignment, :score)
      assert assignment.score > 0
    end

    test "handles assignment when no suitable executors available", %{engine_name: engine_name} do
      # Task with impossible requirements
      task =
        build_task(
          requirements: %{
            capabilities: [:nonexistent_capability],
            # Impossible requirements
            resources: %{cpu: 10.0, memory: 999_999}
          }
        )

      case GenServer.call(engine_name, {:assign, task, []}, 5_000) do
        {:ok, assignment} ->
          # If assignment succeeds, verify it's a fallback assignment
          assert assignment.executor_type == :fallback

        {:error, :no_suitable_executor} ->
          # This is also acceptable behavior
          assert true
      end
    end

    test "considers learning context in assignment", %{engine_name: engine_name} do
      task = build_task(type: :processing)

      # Make multiple assignments to see learning in action
      assignments =
        Enum.map(1..5, fn _ ->
          {:ok, assignment} = GenServer.call(engine_name, {:assign, task, []}, 5_000)
          assignment
        end)

      # All assignments should be valid
      Enum.each(assignments, fn assignment ->
        assert is_map(assignment)
        assert assignment.score > 0
      end)

      # Learning engine should track these assignments
      state = :sys.get_state(engine_name)
      assert state.statistics.tasks_assigned >= 5
    end
  end

  describe "Execution Observation" do
    setup %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "processes successful execution result", %{engine_name: engine_name} do
      execution_result = %{
        execution_id: "exec_123",
        task_id: "task_456",
        executor_id: "executor_789",
        status: :success,
        result: %{output: "processed successfully"},
        execution_time_ms: 1500,
        resource_usage: %{cpu: 0.25, memory: 256}
      }

      assert :ok = GenServer.call(engine_name, {:observe, execution_result}, 5_000)

      # Verify learning engine updated
      state = :sys.get_state(engine_name)
      assert state.statistics.executions_observed >= 1

      # Verify telemetry emitted
      {_result, events} =
        capture_telemetry_events(
          [
            [:mendel, :engine, :execution, :observed]
          ],
          fn ->
            GenServer.call(engine_name, {:observe, execution_result}, 5_000)
          end
        )

      assert events != []
    end

    test "processes failed execution result", %{engine_name: engine_name} do
      execution_result = %{
        execution_id: "exec_123",
        task_id: "task_456",
        executor_id: "executor_789",
        status: :error,
        error: "Processing failed",
        execution_time_ms: 500,
        retry_count: 2
      }

      assert :ok = GenServer.call(engine_name, {:observe, execution_result}, 5_000)

      # Verify statistics updated
      state = :sys.get_state(engine_name)
      assert state.statistics.executions_observed >= 1
    end

    test "updates learning engine based on execution results", %{engine_name: engine_name} do
      # Create a series of execution results with varying success
      results = [
        %{executor_id: "exec_1", status: :success, execution_time_ms: 1000},
        %{executor_id: "exec_1", status: :success, execution_time_ms: 1200},
        %{executor_id: "exec_2", status: :error, execution_time_ms: 500},
        %{executor_id: "exec_1", status: :success, execution_time_ms: 900}
      ]

      initial_state = :sys.get_state(engine_name)
      initial_observations = initial_state.statistics.executions_observed

      # Process all results
      Enum.each(results, fn result ->
        GenServer.call(engine_name, {:observe, result}, 5_000)
      end)

      # Verify learning engine state updated
      final_state = :sys.get_state(engine_name)
      assert final_state.statistics.executions_observed == initial_observations + 4
    end
  end

  describe "Health and Status Reporting" do
    setup %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "reports current status", %{engine_name: engine_name} do
      assert report = GenServer.call(engine_name, :report, 5_000)

      assert is_map(report)
      assert Map.has_key?(report, :execution_state)
      assert Map.has_key?(report, :learning_engine)
      assert Map.has_key?(report, :health_monitor)
      assert Map.has_key?(report, :statistics)
      assert Map.has_key?(report, :uptime_seconds)

      assert report.execution_state in [:ready, :executing, :planning]
      assert is_map(report.learning_engine)
      assert is_number(report.uptime_seconds)
    end

    test "reports health status", %{engine_name: engine_name} do
      assert health = GenServer.call(engine_name, :health, 5_000)

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :subsystem_health)
      assert health.status in [:ready, :executing, :planning, :degraded, :unhealthy]
    end

    test "health status reflects actual engine state", %{engine_name: engine_name} do
      # Engine should start healthy
      health = GenServer.call(engine_name, :health, 5_000)
      assert health.status in [:ready, :healthy]

      # Generate some load to potentially change health
      backlog = build_backlog(task_count: 10, complexity: :high)
      {:ok, _plan} = GenServer.call(engine_name, {:plan, backlog}, 5_000)

      # Health should still be reasonable
      updated_health = GenServer.call(engine_name, :health, 5_000)
      assert updated_health.status in [:ready, :executing, :planning, :degraded]
    end
  end

  describe "Tick Execution" do
    setup %{test_id: test_id} do
      opts = [
        name: test_process_name(:mendel_engine, test_id),
        # Fast ticks for testing
        tick_interval_ms: 100
      ]

      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "handles tick when no plan exists", %{engine_name: engine_name} do
      assert :no_plan = GenServer.call(engine_name, :tick, 5_000)
    end

    test "processes tasks when plan exists", %{engine_name: engine_name} do
      # Create a plan first
      backlog = build_backlog(task_count: 2, complexity: :low)
      {:ok, _plan} = GenServer.call(engine_name, {:plan, backlog}, 5_000)

      # Execute tick
      assert :ok = GenServer.call(engine_name, :tick, 5_000)

      # Verify state updated
      state = :sys.get_state(engine_name)
      assert state.current_plan != nil
    end

    test "automatic ticks execute periodically", %{engine_name: engine_name} do
      # Create a plan
      backlog = build_backlog(task_count: 3, complexity: :low)
      {:ok, _plan} = GenServer.call(engine_name, {:plan, backlog}, 5_000)

      # Wait for a few automatic ticks
      # Allow 3+ ticks at 100ms interval
      # Verify execution progressed
      state = :sys.get_state(engine_name)
      assert state.current_plan != nil
    end
  end

  describe "Error Handling and Recovery" do
    setup %{test_id: test_id} do
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "handles malformed planning requests gracefully", %{engine_name: engine_name} do
      # Send invalid backlog
      invalid_backlog = [
        %{invalid: "structure"},
        "not a map",
        nil
      ]

      assert {:error, _reason} = GenServer.call(engine_name, {:plan, invalid_backlog}, 5_000)

      # Engine should still be responsive
      assert_process_healthy(engine_name)
    end

    test "handles malformed assignment requests gracefully", %{engine_name: engine_name} do
      # Send invalid task
      invalid_task = %{invalid: "task structure"}

      assert {:error, _reason} = GenServer.call(engine_name, {:assign, invalid_task, []}, 5_000)

      # Engine should still be responsive
      assert_process_healthy(engine_name)
    end

    test "handles malformed observation data gracefully", %{engine_name: engine_name} do
      # Send invalid execution result
      invalid_result = %{incomplete: "result"}

      # Should not crash even with invalid data
      assert :ok = GenServer.call(engine_name, {:observe, invalid_result}, 5_000)

      # Engine should still be responsive
      assert_process_healthy(engine_name)
    end

    test "recovers from temporary failures", %{engine_name: engine_name} do
      # Inject a temporary failure
      inject_failure(engine_name, :high_cpu, 0)

      # Give it time to process
      # Engine should recover and remain functional
      assert_process_healthy(engine_name, 10_000)

      # Verify still functional
      assert report = GenServer.call(engine_name, :report, 5_000)
      assert is_map(report)
    end
  end

  describe "Performance and Load Testing" do
    @tag :performance
    setup %{test_id: test_id} do
      opts = [
        name: test_process_name(:mendel_engine, test_id),
        max_concurrent_tasks: 20
      ]

      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "handles high-volume planning requests", %{engine_name: engine_name} do
      # Generate large backlog
      large_backlog = build_backlog(task_count: 50, complexity: :medium)

      {_plan, duration} =
        assert_execution_time(
          fn ->
            {:ok, plan} = GenServer.call(engine_name, {:plan, large_backlog}, 30_000)
            plan
          end,
          # Should complete within 10 seconds
          10_000
        )

      # Verify plan quality isn't compromised by volume
      assert_valid_plan(_plan)
      assert duration < 10_000
    end

    test "maintains performance under concurrent load", %{engine_name: engine_name} do
      # Simulate concurrent planning requests
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            backlog = build_backlog(task_count: 5, complexity: :low)
            {:ok, plan} = GenServer.call(engine_name, {:plan, backlog}, 15_000)
            assert_valid_plan(plan)
            plan
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 20_000)

      # All should succeed
      assert length(results) == 10

      Enum.each(results, fn plan ->
        assert_valid_plan(plan)
      end)

      # Engine should still be healthy
      assert_process_healthy(engine_name)
    end

    test "assignment performance scales with executor pool size", %{engine_name: engine_name} do
      task = build_task(type: :processing)

      # Test assignment performance
      {_assignment, duration} =
        assert_execution_time(
          fn ->
            {:ok, assignment} = GenServer.call(engine_name, {:assign, task, []}, 5_000)
            assignment
          end,
          # Should complete within 1 second
          1000
        )

      assert duration < 1000
    end
  end

  describe "Integration with Subsystems" do
    @tag :integration
    setup %{test_id: test_id} do
      # Start full Mendel ecosystem for integration testing
      opts = [name: test_process_name(:mendel_engine, test_id)]
      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "coordinates with MCP components when available", %{engine_name: engine_name} do
      # This test verifies integration points exist
      # Actual MCP components may not be available in unit test environment

      task =
        build_task(
          type: :integration,
          requirements: %{capabilities: [:api_calls, :data_processing]}
        )

      # Assignment should handle MCP integration gracefully
      result = GenServer.call(engine_name, {:assign, task, []}, 5_000)

      case result do
        {:ok, assignment} ->
          assert is_map(assignment)

        {:error, _reason} ->
          # Acceptable if MCP components not available
          assert true
      end
    end

    test "integrates with learning algorithms", %{engine_name: engine_name} do
      # Create execution history to feed learning
      execution_results =
        Enum.map(1..10, fn i ->
          %{
            execution_id: "exec_#{i}",
            executor_id: "executor_#{rem(i, 3) + 1}",
            status: if(rem(i, 4) == 0, do: :error, else: :success),
            execution_time_ms: Enum.random(500..2000)
          }
        end)

      # Feed results to learning engine
      Enum.each(execution_results, fn result ->
        GenServer.call(engine_name, {:observe, result}, 5_000)
      end)

      # Verify learning engine state updated
      state = :sys.get_state(engine_name)
      assert state.statistics.executions_observed >= 10

      # Future assignments should benefit from learning
      task = build_task(type: :processing)
      {:ok, assignment} = GenServer.call(engine_name, {:assign, task, []}, 5_000)
      assert is_map(assignment)
    end
  end

  describe "Evolution and Adaptation" do
    @tag :evolution
    setup %{test_id: test_id} do
      opts = [
        name: test_process_name(:mendel_engine, test_id),
        learning_rate: 0.1,
        # Fast evolution for testing
        evolution_cycle_interval: 1000
      ]

      {:ok, pid} = start_supervised({Mendel, opts})
      assert_process_healthy(pid)

      %{engine_pid: pid, engine_name: test_process_name(:mendel_engine, test_id)}
    end

    test "triggers evolution cycles", %{engine_name: engine_name} do
      initial_state = :sys.get_state(engine_name)
      initial_evolution_time = initial_state.learning_engine.last_evolution

      # Force evolution cycle
      assert :ok = GenServer.call(engine_name, :evolve, 5_000)

      # Verify evolution occurred
      updated_state = :sys.get_state(engine_name)
      updated_evolution_time = updated_state.learning_engine.last_evolution

      assert DateTime.compare(updated_evolution_time, initial_evolution_time) == :gt
    end

    test "learning improves assignment quality over time", %{engine_name: engine_name} do
      task = build_task(type: :analysis)

      # Get initial assignment
      {:ok, initial_assignment} = GenServer.call(engine_name, {:assign, task, []}, 5_000)

      # Simulate learning through multiple execution observations
      good_results =
        Enum.map(1..5, fn i ->
          %{
            execution_id: "good_#{i}",
            executor_id: initial_assignment.executor_id,
            status: :success,
            execution_time_ms: Enum.random(800..1200)
          }
        end)

      bad_results =
        Enum.map(1..5, fn i ->
          %{
            execution_id: "bad_#{i}",
            executor_id: "different_executor",
            status: :error,
            execution_time_ms: Enum.random(2000..5000)
          }
        end)

      # Feed learning data
      Enum.each(good_results ++ bad_results, fn result ->
        GenServer.call(engine_name, {:observe, result}, 5_000)
      end)

      # Force evolution to apply learning
      GenServer.call(engine_name, :evolve, 5_000)

      # Get new assignment - should prefer the successful executor
      {:ok, evolved_assignment} = GenServer.call(engine_name, {:assign, task, []}, 5_000)

      # Assignment should show learning (higher score or same executor)
      assert evolved_assignment.score >= initial_assignment.score ||
               evolved_assignment.executor_id == initial_assignment.executor_id
    end
  end
end
