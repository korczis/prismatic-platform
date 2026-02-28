defmodule Prismatic.CrossDomain.WorkflowTest do
  @moduledoc """
  Unit tests for Workflow specification and validation.

  Tests workflow struct creation, validation, dependency management,
  and circular dependency detection.
  """

  use ExUnit.Case, async: true

  @moduletag :skip
  @moduletag :phase3_pending_implementation

  alias Prismatic.CrossDomain.{Workflow, Workflow.Step}

  describe "new/1" do
    test "creates workflow with required fields" do
      attrs = %{
        id: "workflow-1",
        name: "test-workflow",
        steps: []
      }

      assert {:ok, workflow} = Workflow.new(attrs)
      assert workflow.id == "workflow-1"
      assert workflow.name == "test-workflow"
      assert workflow.steps == []
      assert workflow.status == :pending
    end

    test "creates workflow with optional fields" do
      attrs = %{
        id: "workflow-2",
        name: "test-workflow",
        description: "Test description",
        steps: [],
        context: %{user_id: "user-123"},
        metadata: %{priority: :high}
      }

      assert {:ok, workflow} = Workflow.new(attrs)
      assert workflow.description == "Test description"
      assert workflow.context == %{user_id: "user-123"}
      assert workflow.metadata == %{priority: :high}
    end

    test "returns error when missing required fields" do
      attrs = %{name: "incomplete"}

      assert {:error, :missing_required_fields} = Workflow.new(attrs)
    end
  end

  describe "validate/1" do
    test "validates workflow with valid steps and dependencies" do
      workflow = %Workflow{
        id: "wf-1",
        name: "valid-workflow",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{operation: :put},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :web,
            domain: :notification,
            data: %{operation: :broadcast},
            dependencies: ["step-1"],
            status: :pending
          }
        ],
        status: :pending
      }

      assert :ok = Workflow.validate(workflow)
    end

    test "detects invalid dependencies" do
      workflow = %Workflow{
        id: "wf-2",
        name: "invalid-deps",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["non-existent-step"],
            status: :pending
          }
        ],
        status: :pending
      }

      assert {:error, errors} = Workflow.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "invalid dependencies"))
    end

    test "detects circular dependencies" do
      workflow = %Workflow{
        id: "wf-3",
        name: "circular-deps",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-2"],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :web,
            domain: :notification,
            data: %{},
            dependencies: ["step-1"],
            status: :pending
          }
        ],
        status: :pending
      }

      assert {:error, errors} = Workflow.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "circular dependencies"))
    end

    test "validates agent step requires agent_requirements" do
      workflow = %Workflow{
        id: "wf-4",
        name: "missing-agent-reqs",
        steps: [
          %Step{
            id: "step-1",
            type: :agent,
            domain: :intelligence,
            data: %{},
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      assert {:error, errors} = Workflow.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "agent_requirements"))
    end
  end

  describe "get_ready_steps/2" do
    test "returns steps with no dependencies" do
      workflow = %Workflow{
        id: "wf-5",
        name: "parallel-steps",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-3",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-1"],
            status: :pending
          }
        ],
        status: :pending
      }

      completed_steps = MapSet.new()
      ready_steps = Workflow.get_ready_steps(workflow, completed_steps)

      assert length(ready_steps) == 2
      assert Enum.any?(ready_steps, &(&1.id == "step-1"))
      assert Enum.any?(ready_steps, &(&1.id == "step-2"))
    end

    test "returns steps with satisfied dependencies" do
      workflow = %Workflow{
        id: "wf-6",
        name: "sequential-steps",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-1"],
            status: :pending
          },
          %Step{
            id: "step-3",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-1", "step-2"],
            status: :pending
          }
        ],
        status: :pending
      }

      # After step-1 completes - update workflow to mark it completed
      workflow = Workflow.update_step_status(workflow, "step-1", :completed)
      completed_steps = MapSet.new(["step-1"])
      ready_steps = Workflow.get_ready_steps(workflow, completed_steps)

      assert length(ready_steps) == 1
      assert Enum.any?(ready_steps, &(&1.id == "step-2"))
    end

    test "returns empty list when no steps ready" do
      workflow = %Workflow{
        id: "wf-7",
        name: "blocked-steps",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :completed
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-1"],
            status: :running
          },
          %Step{
            id: "step-3",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: ["step-2"],
            status: :pending
          }
        ],
        status: :running
      }

      completed_steps = MapSet.new(["step-1"])
      ready_steps = Workflow.get_ready_steps(workflow, completed_steps)

      assert ready_steps == []
    end
  end

  describe "update_step_status/3" do
    test "updates step status by id" do
      workflow = %Workflow{
        id: "wf-8",
        name: "status-update",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      updated_workflow = Workflow.update_step_status(workflow, "step-1", :running)
      updated_step = Enum.find(updated_workflow.steps, &(&1.id == "step-1"))

      assert updated_step.status == :running
    end

    test "only updates specified step" do
      workflow = %Workflow{
        id: "wf-9",
        name: "selective-update",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          }
        ],
        status: :pending
      }

      updated_workflow = Workflow.update_step_status(workflow, "step-1", :completed)
      step1 = Enum.find(updated_workflow.steps, &(&1.id == "step-1"))
      step2 = Enum.find(updated_workflow.steps, &(&1.id == "step-2"))

      assert step1.status == :completed
      assert step2.status == :pending
    end
  end

  describe "completion_percentage/1" do
    test "returns 100% for empty workflow" do
      workflow = %Workflow{
        id: "wf-10",
        name: "empty",
        steps: [],
        status: :pending
      }

      assert Workflow.completion_percentage(workflow) == 100.0
    end

    test "calculates percentage based on completed steps" do
      workflow = %Workflow{
        id: "wf-11",
        name: "partial",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :completed
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :completed
          },
          %Step{
            id: "step-3",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "step-4",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          }
        ],
        status: :running
      }

      assert Workflow.completion_percentage(workflow) == 50.0
    end

    test "counts failed and cancelled steps as finished" do
      workflow = %Workflow{
        id: "wf-12",
        name: "mixed-status",
        steps: [
          %Step{
            id: "step-1",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :completed
          },
          %Step{
            id: "step-2",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :failed
          },
          %Step{
            id: "step-3",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :cancelled
          },
          %Step{
            id: "step-4",
            type: :storage,
            domain: :persistence,
            data: %{},
            dependencies: [],
            status: :pending
          }
        ],
        status: :running
      }

      assert Workflow.completion_percentage(workflow) == 75.0
    end
  end
end
