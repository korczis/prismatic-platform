defmodule Prismatic.CrossDomain.WorkflowEngineTest do
  @moduledoc """
  End-to-end integration tests for WorkflowEngine.

  Tests complete workflow execution including:
  - Multi-step workflows with dependencies
  - Parallel vs sequential step execution
  - Real-time progress broadcasting via PubSub
  - Cross-domain coordination (Storage + Web + Agent bridges)
  - Workflow lifecycle management (pending → running → completed/failed)
  - Registry-based process discovery
  """

  use ExUnit.Case, async: false

  @moduletag :skip
  @moduletag :phase3_pending_implementation

  alias Prismatic.CrossDomain.{WebBridge, Workflow, Workflow.Step, WorkflowEngine}

  @registry_name Prismatic.CrossDomain.WorkflowRegistry

  setup do
    # Start Registry if not already started
    registry_pid =
      case Registry.start_link(keys: :unique, name: @registry_name) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Subscribe to workflow events for testing
    workflow_id = "test-workflow-#{:rand.uniform(1_000_000)}"
    WebBridge.subscribe_to_workflow(workflow_id)

    on_exit(fn ->
      # Cleanup: stop any running workflows
      case Registry.lookup(@registry_name, workflow_id) do
        [{pid, _}] when is_pid(pid) and node(pid) == node() ->
          if Process.alive?(pid), do: Process.exit(pid, :kill)

        _ ->
          :ok
      end
    end)

    {:ok, workflow_id: workflow_id, registry_pid: registry_pid}
  end

  describe "start_workflow/1" do
    test "starts workflow and transitions to :running status", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "test-simple-workflow",
        steps: [
          %Step{
            id: "step-1",
            type: :web,
            domain: :notification,
            data: %{
              operation: :broadcast,
              topic: "test",
              event: :test_event,
              data: %{message: "test"}
            },
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      assert {:ok, pid} = WorkflowEngine.start_workflow(workflow)
      assert is_pid(pid)

      # Verify workflow registered
      assert [{^pid, _}] = Registry.lookup(@registry_name, workflow_id)

      # Verify workflow started event broadcast
      assert_receive {:workflow_event, :workflow_started, data}, 1000
      assert data.name == "test-simple-workflow"
      assert data.steps_count == 1
    end

    test "returns error for invalid workflow", %{workflow_id: workflow_id} do
      invalid_workflow = %Workflow{
        id: workflow_id,
        name: "invalid",
        steps: [
          %Step{
            id: "step-1",
            type: :agent,
            domain: :intelligence,
            data: %{},
            dependencies: [],
            status: :pending
            # Missing required agent_requirements
          }
        ],
        status: :pending
      }

      assert {:error, {:validation_failed, errors}} =
               WorkflowEngine.start_workflow(invalid_workflow)

      assert is_list(errors)
      assert Enum.any?(errors, &String.contains?(&1, "agent_requirements"))
    end

    test "handles workflow with circular dependencies", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "circular",
        steps: [
          %Step{
            id: "step-1",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :test, data: %{}},
            dependencies: ["step-2"],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :test, data: %{}},
            dependencies: ["step-1"],
            status: :pending
          }
        ],
        status: :pending
      }

      assert {:error, {:validation_failed, errors}} = WorkflowEngine.start_workflow(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "circular dependencies"))
    end
  end

  describe "get_workflow_status/1" do
    test "returns current workflow status", %{workflow_id: workflow_id} do
      workflow = create_simple_workflow(workflow_id)

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      assert {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.workflow.id == workflow_id
      assert status.workflow.status == :running
      assert is_list(status.completed_steps)
      assert is_list(status.running_steps)
      assert is_float(status.progress_percentage)
      assert is_integer(status.duration_ms)
    end

    test "returns error for non-existent workflow" do
      assert {:error, :not_found} = WorkflowEngine.get_workflow_status("nonexistent")
    end
  end

  describe "cancel_workflow/1" do
    test "cancels running workflow", %{workflow_id: workflow_id} do
      workflow = create_simple_workflow(workflow_id)
      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      assert :ok = WorkflowEngine.cancel_workflow(workflow_id)

      # Verify cancellation event broadcast
      assert_receive {:workflow_event, :workflow_cancelled, data}, 1000
      assert data.cancelled_at
    end

    test "returns error when cancelling non-existent workflow" do
      assert {:error, :not_found} = WorkflowEngine.cancel_workflow("nonexistent")
    end
  end

  describe "multi-step workflow execution" do
    test "executes sequential steps in dependency order", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "sequential-workflow",
        steps: [
          %Step{
            id: "step-1",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :step1, data: %{step: 1}},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :step2, data: %{step: 2}},
            dependencies: ["step-1"],
            status: :pending
          },
          %Step{
            id: "step-3",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :step3, data: %{step: 3}},
            dependencies: ["step-2"],
            status: :pending
          }
        ],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Verify workflow started
      assert_receive {:workflow_event, :workflow_started, _}, 1000

      # Verify steps complete in order
      assert_receive {:workflow_event, :workflow_step_completed, %{step_id: "step-1"}}, 2000
      assert_receive {:workflow_event, :workflow_step_completed, %{step_id: "step-2"}}, 2000
      assert_receive {:workflow_event, :workflow_step_completed, %{step_id: "step-3"}}, 2000

      # Verify workflow completion
      assert_receive {:workflow_event, :workflow_completed, final_result}, 2000
      assert "step-1" in final_result.completed_steps
      assert "step-2" in final_result.completed_steps
      assert "step-3" in final_result.completed_steps
      assert Enum.empty?(final_result.failed_steps)
    end

    test "executes parallel steps concurrently", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "parallel-workflow",
        steps: [
          %Step{
            id: "parallel-1",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p1, data: %{}},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "parallel-2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p2, data: %{}},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "parallel-3",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p3, data: %{}},
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Verify workflow started
      assert_receive {:workflow_event, :workflow_started, _}, 1000

      # All parallel steps should complete (order not guaranteed)
      step_ids =
        for _ <- 1..3 do
          assert_receive {:workflow_event, :workflow_step_completed, %{step_id: step_id}}, 2000
          step_id
        end

      assert "parallel-1" in step_ids
      assert "parallel-2" in step_ids
      assert "parallel-3" in step_ids

      # Verify workflow completion
      assert_receive {:workflow_event, :workflow_completed, _}, 2000
    end

    test "executes mixed parallel and sequential steps", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "mixed-workflow",
        steps: [
          # Phase 1: Parallel execution
          %Step{
            id: "phase1-step1",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p1s1, data: %{}},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "phase1-step2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p1s2, data: %{}},
            dependencies: [],
            status: :pending
          },
          # Phase 2: Sequential execution (depends on Phase 1)
          %Step{
            id: "phase2-step",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :p2s1, data: %{}},
            dependencies: ["phase1-step1", "phase1-step2"],
            status: :pending
          }
        ],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Verify workflow started
      assert_receive {:workflow_event, :workflow_started, _}, 1000

      # Phase 1 steps complete (parallel, order not guaranteed)
      phase1_steps =
        for _ <- 1..2 do
          assert_receive {:workflow_event, :workflow_step_completed, %{step_id: step_id}}, 2000
          step_id
        end

      assert "phase1-step1" in phase1_steps
      assert "phase1-step2" in phase1_steps

      # Phase 2 step completes after Phase 1
      assert_receive {:workflow_event, :workflow_step_completed, %{step_id: "phase2-step"}}, 2000

      # Verify workflow completion
      assert_receive {:workflow_event, :workflow_completed, _}, 2000
    end
  end

  describe "real-time progress broadcasting" do
    test "broadcasts progress updates during execution", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "progress-workflow",
        steps: [
          %Step{
            id: "step-1",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :s1, data: %{}},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast, topic: "test", event: :s2, data: %{}},
            dependencies: ["step-1"],
            status: :pending
          }
        ],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Should receive at least one progress update
      assert_receive {:workflow_event, :workflow_progress, progress}, 2000
      assert is_integer(progress.completed_steps)
      assert is_integer(progress.total_steps)
      assert is_list(progress.running_steps)
      assert is_float(progress.percentage) or is_integer(progress.percentage)
    end
  end

  describe "workflow completion scenarios" do
    test "completes workflow successfully with all steps passed", %{workflow_id: workflow_id} do
      workflow = create_simple_workflow(workflow_id)

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Wait for completion
      assert_receive {:workflow_event, :workflow_completed, final_result}, 3000

      assert is_list(final_result.completed_steps)
      assert !Enum.empty?(final_result.completed_steps)
      assert final_result.failed_steps == []
      assert is_integer(final_result.duration_ms)
      assert final_result.duration_ms > 0
    end

    test "completes empty workflow immediately", %{workflow_id: workflow_id} do
      workflow = %Workflow{
        id: workflow_id,
        name: "empty-workflow",
        steps: [],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Should complete immediately
      assert_receive {:workflow_event, :workflow_completed, final_result}, 1000
      assert final_result.completed_steps == []
      assert final_result.failed_steps == []
    end
  end

  describe "error handling" do
    test "handles step failure gracefully" do
      # Note: Current implementation treats all step failures as critical
      # This test validates the failure path works correctly
      workflow_id = "failure-test-#{:rand.uniform(1_000_000)}"
      WebBridge.subscribe_to_workflow(workflow_id)

      workflow = %Workflow{
        id: workflow_id,
        name: "failing-workflow",
        steps: [
          %Step{
            id: "failing-step",
            type: :storage,
            domain: :persistence,
            data: %{
              operation: :invalid_operation,
              adapter: :nonexistent
            },
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      {:ok, _pid} = WorkflowEngine.start_workflow(workflow)

      # Should receive workflow failed event
      assert_receive {:workflow_event, :workflow_failed, error_info}, 3000
      assert is_map(error_info)
      assert error_info.reason
      assert "failing-step" in error_info.failed_steps
    end
  end

  # Helper Functions

  defp create_simple_workflow(workflow_id) do
    %Workflow{
      id: workflow_id,
      name: "simple-test-workflow",
      steps: [
        %Step{
          id: "simple-step",
          type: :web,
          domain: :notification,
          data: %{
            operation: :broadcast,
            topic: "test",
            event: :test_event,
            data: %{test: true}
          },
          dependencies: [],
          status: :pending
        }
      ],
      status: :pending
    }
  end
end
