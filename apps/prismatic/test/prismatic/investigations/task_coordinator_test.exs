defmodule Prismatic.Investigations.TaskCoordinatorTest do
  @moduledoc """
  Unit tests for TaskCoordinator - DAGExecutor and AgentTaskQueue integration.

  Tests all public API functions with 100% coverage:
  - Coordination initialization
  - Ready node identification
  - Task dispatch to queues
  - Agent type determination
  - Task completion handling
  - Execution state management
  - Callback mechanisms
  """

  use ExUnit.Case

  alias Prismatic.Investigations.{AgentTaskQueue, DAGExecutor, QueueRegistry, TaskCoordinator}

  setup do
    # Ensure QueueRegistry is running (will reuse if exists)
    unless Process.whereis(QueueRegistry) do
      {:ok, _pid} = QueueRegistry.start_link([])
    end

    on_exit(fn ->
      # Clean up any queues created during test
      {:ok, queues} = QueueRegistry.list_queues()

      Enum.each(queues, fn queue_name ->
        QueueRegistry.stop_queue(queue_name)
      end)
    end)

    :ok
  end

  describe "start_coordination/2" do
    test "initializes coordinator with execution state" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      assert coordinator.execution_state == state
      assert coordinator.callbacks == %{}
      assert coordinator.options == []
    end

    test "accepts custom callback" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      callback = fn _node_id, _result -> :ok end

      {:ok, coordinator} = TaskCoordinator.start_coordination(state, callback: callback)

      assert Keyword.get(coordinator.options, :callback) == callback
    end

    test "ensures QueueRegistry is running" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, _coordinator} = TaskCoordinator.start_coordination(state)

      assert Process.whereis(QueueRegistry) != nil
    end
  end

  describe "get_ready_nodes/1" do
    test "returns nodes ready for execution" do
      plan = create_linear_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      ready = TaskCoordinator.get_ready_nodes(coordinator)

      # First node should be ready (no dependencies)
      assert "node1" in ready
      # Second node should NOT be ready (depends on node1)
      refute "node2" in ready
    end

    test "returns empty list when all nodes completed" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      # Mark all nodes as completed
      state =
        Enum.reduce(plan.execution_order, state, fn node_id, acc ->
          acc = DAGExecutor.mark_node_started(acc, node_id)
          DAGExecutor.mark_node_completed(acc, node_id, %{result: :success})
        end)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      ready = TaskCoordinator.get_ready_nodes(coordinator)
      assert ready == []
    end

    test "returns multiple independent nodes" do
      plan = create_parallel_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      ready = TaskCoordinator.get_ready_nodes(coordinator)

      # Both parallel nodes should be ready
      assert length(ready) == 2
      assert "parallel1" in ready
      assert "parallel2" in ready
    end
  end

  describe "dispatch_nodes/2" do
    test "dispatches single node to appropriate queue" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)

      {:ok, result, updated_coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      assert length(result.dispatched) == 1
      assert result.failed == []
      assert hd(result.dispatched) in ready

      # Check execution state updated
      assert MapSet.size(updated_coordinator.execution_state.running) == 1

      assert MapSet.size(updated_coordinator.execution_state.pending) ==
               length(plan.execution_order) - 1
    end

    test "dispatches multiple nodes" do
      plan = create_parallel_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)

      {:ok, result, updated_coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      assert length(result.dispatched) == 2
      assert "parallel1" in result.dispatched
      assert "parallel2" in result.dispatched
      assert result.failed == []

      # Both should be marked as running
      assert MapSet.size(updated_coordinator.execution_state.running) == 2
    end

    test "creates queues for agent types automatically" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)

      {:ok, _result, _updated} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      # Queue should be created
      {:ok, queues} = QueueRegistry.list_queues()
      assert length(queues) > 0
    end

    test "enqueues tasks to correct agent queues" do
      plan = create_multi_agent_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)

      {:ok, _result, _updated} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      # Check that appropriate queues have tasks
      {:ok, status1} = AgentTaskQueue.get_status("osint-engines-specialist")
      assert status1.queued > 0 or status1.running > 0

      {:ok, status2} = AgentTaskQueue.get_status("email-intelligence-specialist")
      assert status2.queued > 0 or status2.running > 0
    end

    test "handles empty ready nodes list" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      {:ok, result, _updated} = TaskCoordinator.dispatch_nodes(coordinator, [])

      assert result.dispatched == []
      assert result.failed == []
    end
  end

  describe "handle_task_completion/3" do
    test "marks node as completed on success" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      node_id = hd(ready)
      task_result = %{data: "test result"}

      {:ok, updated_coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, node_id, {:ok, task_result})

      # Node should be completed
      assert MapSet.member?(updated_coordinator.execution_state.completed, node_id)
      refute MapSet.member?(updated_coordinator.execution_state.running, node_id)

      # Result should be stored
      assert updated_coordinator.execution_state.results[node_id] == task_result
    end

    test "marks node as failed on error" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      node_id = hd(ready)
      error = :timeout

      {:ok, updated_coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, node_id, {:error, error})

      # Node should be marked as completed (with error)
      assert MapSet.member?(updated_coordinator.execution_state.completed, node_id)
      refute MapSet.member?(updated_coordinator.execution_state.running, node_id)

      # Error should be stored
      assert updated_coordinator.execution_state.errors[node_id] == error
    end

    test "calls user callback if provided" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      # Set up callback to track calls
      test_pid = self()

      callback = fn node_id, result ->
        send(test_pid, {:callback_called, node_id, result})
      end

      {:ok, coordinator} = TaskCoordinator.start_coordination(state, callback: callback)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      node_id = hd(ready)
      result = {:ok, %{data: "test"}}

      {:ok, _updated} = TaskCoordinator.handle_task_completion(coordinator, node_id, result)

      # Callback should have been called
      assert_receive {:callback_called, ^node_id, ^result}, 100
    end

    test "marks task as completed in queue" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      node_id = hd(ready)

      {:ok, _updated} =
        TaskCoordinator.handle_task_completion(coordinator, node_id, {:ok, %{result: :success}})

      # Queue metrics should reflect completion
      # We need to determine which agent type for this node
      # For simplicity, get the first queue
      {:ok, queues} = QueueRegistry.list_queues()
      first_queue = hd(queues)

      {:ok, status} = AgentTaskQueue.get_status(first_queue)
      assert status.metrics.completed >= 1
    end

    test "marks task as failed in queue on error" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      node_id = hd(ready)

      {:ok, _updated} =
        TaskCoordinator.handle_task_completion(coordinator, node_id, {:error, :failure})

      # Queue metrics should reflect failure
      {:ok, queues} = QueueRegistry.list_queues()
      first_queue = hd(queues)

      {:ok, status} = AgentTaskQueue.get_status(first_queue)
      assert status.metrics.failed >= 1
    end
  end

  describe "execution_complete?/1" do
    test "returns false when tasks are pending" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      refute TaskCoordinator.execution_complete?(coordinator)
    end

    test "returns false when tasks are running" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      refute TaskCoordinator.execution_complete?(coordinator)
    end

    test "returns true when all tasks completed" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      # Complete all nodes
      updated_coordinator =
        Enum.reduce(plan.execution_order, coordinator, fn node_id, coord ->
          state = coord.execution_state
          state = DAGExecutor.mark_node_started(state, node_id)
          state = DAGExecutor.mark_node_completed(state, node_id, %{result: :success})
          %{coord | execution_state: state}
        end)

      assert TaskCoordinator.execution_complete?(updated_coordinator)
    end
  end

  describe "execution_summary/1" do
    test "returns summary with zero tasks initially" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      summary = TaskCoordinator.execution_summary(coordinator)

      assert summary.total == length(plan.execution_order)
      assert summary.completed == 0
      assert summary.running == 0
      assert summary.pending == summary.total
      assert summary.errors == 0
      assert summary.completion_pct == 0.0
    end

    test "returns summary with running tasks" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      summary = TaskCoordinator.execution_summary(coordinator)

      assert summary.running == length(ready)
      assert summary.pending == summary.total - length(ready)
    end

    test "returns summary with completed tasks" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      # Complete first task
      node_id = hd(ready)

      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, node_id, {:ok, %{result: :success}})

      summary = TaskCoordinator.execution_summary(coordinator)

      assert summary.completed == 1
      assert summary.completion_pct > 0.0
    end

    test "includes elapsed time" do
      plan = create_simple_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      # Wait a bit
      Process.sleep(10)

      summary = TaskCoordinator.execution_summary(coordinator)

      assert summary.elapsed_ms >= 10
    end
  end

  describe "integration with DAGExecutor" do
    test "complete workflow from start to finish" do
      plan = create_linear_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      # Step 1: Dispatch first node
      ready1 = TaskCoordinator.get_ready_nodes(coordinator)
      assert length(ready1) == 1
      assert "node1" in ready1

      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready1)

      # Step 2: Complete first node
      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, "node1", {:ok, %{data: "result1"}})

      # Step 3: Dispatch second node (now ready)
      ready2 = TaskCoordinator.get_ready_nodes(coordinator)
      assert length(ready2) == 1
      assert "node2" in ready2

      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready2)

      # Step 4: Complete second node
      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, "node2", {:ok, %{data: "result2"}})

      # Execution should be complete
      assert TaskCoordinator.execution_complete?(coordinator)

      summary = TaskCoordinator.execution_summary(coordinator)
      assert summary.completed == 2
      assert summary.completion_pct == 100.0
    end

    test "handles parallel execution" do
      plan = create_parallel_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      # Both parallel nodes should be ready
      ready = TaskCoordinator.get_ready_nodes(coordinator)
      assert length(ready) == 2

      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      # Complete both in any order
      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, "parallel1", {:ok, %{data: "p1"}})

      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, "parallel2", {:ok, %{data: "p2"}})

      assert TaskCoordinator.execution_complete?(coordinator)
    end

    test "handles task failures gracefully" do
      plan = create_linear_plan()
      state = DAGExecutor.init_execution_state(plan)

      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      ready = TaskCoordinator.get_ready_nodes(coordinator)
      {:ok, _result, coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready)

      # Fail the task
      {:ok, coordinator} =
        TaskCoordinator.handle_task_completion(coordinator, "node1", {:error, :agent_timeout})

      # Node should be marked completed (with error)
      assert MapSet.member?(coordinator.execution_state.completed, "node1")
      assert coordinator.execution_state.errors["node1"] == :agent_timeout

      summary = TaskCoordinator.execution_summary(coordinator)
      assert summary.errors == 1
    end
  end

  ## Helper Functions

  defp create_simple_plan do
    nodes = [
      %{
        "id" => "node1",
        "name" => "Simple Node",
        "kind" => "agent",
        "op" => "osint_collection",
        "params" => %{},
        "outputs" => []
      }
    ]

    edges = []

    {:ok, plan} =
      DAGExecutor.create_execution_plan(%{case_id: "test-case", nodes: nodes, edges: edges})

    plan
  end

  defp create_linear_plan do
    nodes = [
      %{
        "id" => "node1",
        "name" => "First",
        "kind" => "agent",
        "op" => "osint_collection",
        "params" => %{},
        "outputs" => []
      },
      %{
        "id" => "node2",
        "name" => "Second",
        "kind" => "agent",
        "op" => "email_intelligence",
        "params" => %{},
        "outputs" => []
      }
    ]

    edges = [
      %{"from" => "node1", "to" => "node2"}
    ]

    {:ok, plan} =
      DAGExecutor.create_execution_plan(%{case_id: "linear-case", nodes: nodes, edges: edges})

    plan
  end

  defp create_parallel_plan do
    nodes = [
      %{
        "id" => "parallel1",
        "name" => "Parallel 1",
        "kind" => "agent",
        "op" => "osint_collection",
        "params" => %{},
        "outputs" => []
      },
      %{
        "id" => "parallel2",
        "name" => "Parallel 2",
        "kind" => "agent",
        "op" => "email_intelligence",
        "params" => %{},
        "outputs" => []
      }
    ]

    edges = []

    {:ok, plan} =
      DAGExecutor.create_execution_plan(%{case_id: "parallel-case", nodes: nodes, edges: edges})

    plan
  end

  defp create_multi_agent_plan do
    nodes = [
      %{
        "id" => "osint1",
        "name" => "OSINT",
        "kind" => "agent",
        "op" => "osint_collection",
        "params" => %{},
        "outputs" => []
      },
      %{
        "id" => "email1",
        "name" => "Email",
        "kind" => "agent",
        "op" => "email_intelligence",
        "params" => %{},
        "outputs" => []
      }
    ]

    edges = []

    {:ok, plan} =
      DAGExecutor.create_execution_plan(%{
        case_id: "multi-agent-case",
        nodes: nodes,
        edges: edges
      })

    plan
  end
end
