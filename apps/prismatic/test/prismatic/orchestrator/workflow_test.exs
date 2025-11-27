defmodule Prismatic.Orchestrator.WorkflowTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Workflow, WorkflowStep}

  describe "new/3" do
    test "creates workflow with required fields" do
      definition = %{
        name: "test_workflow",
        steps: [
          %{id: "step1", name: "First Step", agent_pattern: "test-*"}
        ]
      }

      workflow = Workflow.new(definition)

      assert workflow.name == "test_workflow"
      assert is_binary(workflow.id)
      assert String.starts_with?(workflow.id, "workflow-")
      assert workflow.status == :pending
      assert length(workflow.steps) == 1
      assert is_struct(workflow.created_at, DateTime)
    end

    test "creates workflow with dependencies" do
      definition = %{
        name: "dependent_workflow",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"},
          %{id: "step3", name: "Third", agent_pattern: "test-*"}
        ],
        dependencies: %{
          "step2" => ["step1"],
          "step3" => ["step2"]
        }
      }

      workflow = Workflow.new(definition)

      assert map_size(workflow.dependencies) == 2
      assert workflow.dependencies["step2"] == ["step1"]
      assert workflow.dependencies["step3"] == ["step2"]
    end

    test "creates workflow with metadata and execution context" do
      definition = %{name: "test", steps: [%{id: "s1", name: "test", agent_pattern: "test-*"}]}
      metadata = %{created_by: "alpha_squad", version: "1.0.0"}
      execution_context = %{session_id: "sess-123", priority: :high}

      workflow = Workflow.new(definition, metadata, execution_context)

      assert workflow.metadata == metadata
      assert workflow.execution_context == execution_context
    end

    test "raises error when name is missing" do
      definition = %{steps: [%{id: "s1", name: "test", agent_pattern: "test-*"}]}

      assert_raise KeyError, fn ->
        Workflow.new(definition)
      end
    end
  end

  describe "validate/1" do
    test "validates correct workflow" do
      definition = %{
        name: "valid_workflow",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"}
        ],
        dependencies: %{"step2" => ["step1"]}
      }

      workflow = Workflow.new(definition)

      assert Workflow.validate(workflow) == :ok
    end

    test "detects duplicate step IDs" do
      definition = %{
        name: "duplicate_steps",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step1", name: "Duplicate", agent_pattern: "test-*"}
        ]
      }

      workflow = Workflow.new(definition)

      assert {:error, :duplicate_step_ids} = Workflow.validate(workflow)
    end

    test "detects invalid dependencies" do
      definition = %{
        name: "invalid_deps",
        steps: [%{id: "step1", name: "First", agent_pattern: "test-*"}],
        dependencies: %{"step1" => ["nonexistent_step"]}
      }

      workflow = Workflow.new(definition)

      assert {:error, :invalid_dependency} = Workflow.validate(workflow)
    end

    test "detects circular dependencies" do
      definition = %{
        name: "circular",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"}
        ],
        dependencies: %{
          "step1" => ["step2"],
          "step2" => ["step1"]
        }
      }

      workflow = Workflow.new(definition)

      assert {:error, :circular_dependency} = Workflow.validate(workflow)
    end

    test "rejects workflow with no steps" do
      definition = %{name: "no_steps", steps: []}

      workflow = Workflow.new(definition)

      assert {:error, :no_steps} = Workflow.validate(workflow)
    end
  end

  describe "update_status/2" do
    test "updates workflow status and timestamp" do
      definition = %{name: "test", steps: [%{id: "s1", name: "test", agent_pattern: "test-*"}]}
      workflow = Workflow.new(definition)

      assert workflow.status == :pending

      # Sleep to ensure different timestamp
      Process.sleep(1100)
      {:ok, updated} = Workflow.update_status(workflow, :running)

      assert updated.status == :running
      assert DateTime.compare(updated.updated_at, workflow.updated_at) in [:gt, :eq]
    end
  end

  describe "execution_order/1" do
    test "returns correct execution order for simple dependency chain" do
      definition = %{
        name: "sequential",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"},
          %{id: "step3", name: "Third", agent_pattern: "test-*"}
        ],
        dependencies: %{
          "step2" => ["step1"],
          "step3" => ["step2"]
        }
      }

      workflow = Workflow.new(definition)

      assert {:ok, order} = Workflow.execution_order(workflow)
      assert order == ["step1", "step2", "step3"]
    end

    test "returns correct execution order for parallel steps" do
      definition = %{
        name: "parallel",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"},
          %{id: "step3", name: "Third", agent_pattern: "test-*"}
        ],
        dependencies: %{
          "step3" => ["step1", "step2"]
        }
      }

      workflow = Workflow.new(definition)

      assert {:ok, order} = Workflow.execution_order(workflow)
      assert length(order) == 3
      # step1 and step2 can be in any order, but step3 must be last
      assert List.last(order) == "step3"
      assert "step1" in order
      assert "step2" in order
    end

    test "returns error for circular dependencies" do
      definition = %{
        name: "circular",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"}
        ],
        dependencies: %{
          "step1" => ["step2"],
          "step2" => ["step1"]
        }
      }

      workflow = Workflow.new(definition)

      assert {:error, :circular_dependency} = Workflow.execution_order(workflow)
    end
  end

  describe "summary/1" do
    test "returns workflow summary" do
      definition = %{
        name: "test_workflow",
        description: "Test description",
        steps: [
          %{id: "step1", name: "First", agent_pattern: "test-*"},
          %{id: "step2", name: "Second", agent_pattern: "test-*"}
        ],
        dependencies: %{"step2" => ["step1"]},
        tags: ["test", "alpha"]
      }

      workflow = Workflow.new(definition, %{version: "1.0.0"})

      summary = Workflow.summary(workflow)

      assert summary.name == "test_workflow"
      assert summary.description == "Test description"
      assert summary.status == :pending
      assert summary.step_count == 2
      assert summary.dependency_count == 1
      assert summary.version == "1.0.0"
      assert summary.tags == ["test", "alpha"]
      assert is_struct(summary.created_at, DateTime)
    end
  end
end
