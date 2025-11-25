defmodule Prismatic.CrossDomain.Workflow.StepTest do
  @moduledoc """
  Unit tests for Workflow Step specification and validation.

  Tests step struct creation, validation, condition checking,
  and duration calculation.
  """

  use ExUnit.Case, async: true

  alias Prismatic.CrossDomain.Workflow.Step

  describe "validate/1" do
    test "validates valid storage step" do
      step = %Step{
        id: "step-1",
        type: :storage,
        domain: :persistence,
        data: %{operation: :put},
        dependencies: [],
        status: :pending
      }

      assert :ok = Step.validate(step)
    end

    test "validates valid web step" do
      step = %Step{
        id: "step-2",
        type: :web,
        domain: :notification,
        data: %{operation: :broadcast},
        dependencies: [],
        status: :pending
      }

      assert :ok = Step.validate(step)
    end

    test "validates valid agent step with requirements" do
      step = %Step{
        id: "step-3",
        type: :agent,
        domain: :intelligence,
        agent_requirements: ["osint-dns-specialist"],
        data: %{domain: "example.com"},
        dependencies: [],
        status: :pending
      }

      assert :ok = Step.validate(step)
    end

    test "validates valid quality step" do
      step = %Step{
        id: "step-4",
        type: :quality,
        domain: :validation,
        data: %{checks: ["compile", "test"]},
        dependencies: [],
        status: :pending
      }

      assert :ok = Step.validate(step)
    end

    test "rejects invalid step type" do
      step = %Step{
        id: "step-5",
        type: :invalid_type,
        domain: :unknown,
        dependencies: [],
        status: :pending
      }

      assert {:error, errors} = Step.validate(step)
      assert Enum.any?(errors, &String.contains?(&1, "invalid step type"))
    end

    test "rejects agent step without agent_requirements" do
      step = %Step{
        id: "step-6",
        type: :agent,
        domain: :intelligence,
        agent_requirements: nil,
        dependencies: [],
        status: :pending
      }

      assert {:error, errors} = Step.validate(step)
      assert Enum.any?(errors, &String.contains?(&1, "agent_requirements"))
    end

    test "rejects agent step with empty agent_requirements" do
      step = %Step{
        id: "step-7",
        type: :agent,
        domain: :intelligence,
        agent_requirements: [],
        dependencies: [],
        status: :pending
      }

      assert {:error, errors} = Step.validate(step)
      assert Enum.any?(errors, &String.contains?(&1, "non-empty agent_requirements"))
    end

    test "rejects step with non-list dependencies" do
      step = %Step{
        id: "step-8",
        type: :storage,
        domain: :persistence,
        dependencies: "not-a-list",
        status: :pending
      }

      assert {:error, errors} = Step.validate(step)
      assert Enum.any?(errors, &String.contains?(&1, "dependencies must be a list"))
    end
  end

  describe "conditions_met?/2" do
    test "returns true when no conditions" do
      step = %Step{
        id: "step-1",
        type: :storage,
        domain: :persistence,
        conditions: %{},
        dependencies: [],
        status: :pending
      }

      context = %{some_value: 123}

      assert Step.conditions_met?(step, context) == true
    end

    test "returns true when numeric condition met" do
      step = %Step{
        id: "step-2",
        type: :storage,
        domain: :persistence,
        conditions: %{min_confidence: 0.8},
        dependencies: [],
        status: :pending
      }

      context = %{min_confidence: 0.9}

      assert Step.conditions_met?(step, context) == true
    end

    test "returns false when numeric condition not met" do
      step = %Step{
        id: "step-3",
        type: :storage,
        domain: :persistence,
        conditions: %{min_confidence: 0.8},
        dependencies: [],
        status: :pending
      }

      context = %{min_confidence: 0.7}

      assert Step.conditions_met?(step, context) == false
    end

    test "returns true when list condition met (value in list)" do
      step = %Step{
        id: "step-4",
        type: :storage,
        domain: :persistence,
        conditions: %{status: [:success, :warning]},
        dependencies: [],
        status: :pending
      }

      context = %{status: :success}

      assert Step.conditions_met?(step, context) == true
    end

    test "returns false when list condition not met (value not in list)" do
      step = %Step{
        id: "step-5",
        type: :storage,
        domain: :persistence,
        conditions: %{status: [:success, :warning]},
        dependencies: [],
        status: :pending
      }

      context = %{status: :error}

      assert Step.conditions_met?(step, context) == false
    end

    test "returns true when exact match condition met" do
      step = %Step{
        id: "step-6",
        type: :storage,
        domain: :persistence,
        conditions: %{required_flag: true},
        dependencies: [],
        status: :pending
      }

      context = %{required_flag: true}

      assert Step.conditions_met?(step, context) == true
    end

    test "returns false when exact match condition not met" do
      step = %Step{
        id: "step-7",
        type: :storage,
        domain: :persistence,
        conditions: %{required_flag: true},
        dependencies: [],
        status: :pending
      }

      context = %{required_flag: false}

      assert Step.conditions_met?(step, context) == false
    end

    test "returns true when all conditions met" do
      step = %Step{
        id: "step-8",
        type: :storage,
        domain: :persistence,
        conditions: %{
          min_confidence: 0.8,
          status: [:success, :warning],
          required_flag: true
        },
        dependencies: [],
        status: :pending
      }

      context = %{
        min_confidence: 0.9,
        status: :success,
        required_flag: true
      }

      assert Step.conditions_met?(step, context) == true
    end

    test "returns false when any condition not met" do
      step = %Step{
        id: "step-9",
        type: :storage,
        domain: :persistence,
        conditions: %{
          min_confidence: 0.8,
          status: [:success, :warning]
        },
        dependencies: [],
        status: :pending
      }

      context = %{
        min_confidence: 0.9,
        status: :error
      }

      assert Step.conditions_met?(step, context) == false
    end
  end

  describe "duration_ms/1" do
    test "returns nil when step not started" do
      step = %Step{
        id: "step-1",
        type: :storage,
        domain: :persistence,
        started_at: nil,
        completed_at: nil,
        dependencies: [],
        status: :pending
      }

      assert Step.duration_ms(step) == nil
    end

    test "returns nil when step not completed" do
      step = %Step{
        id: "step-2",
        type: :storage,
        domain: :persistence,
        started_at: DateTime.utc_now(),
        completed_at: nil,
        dependencies: [],
        status: :running
      }

      assert Step.duration_ms(step) == nil
    end

    test "calculates duration when both timestamps present" do
      started_at = DateTime.utc_now()
      completed_at = DateTime.add(started_at, 2500, :millisecond)

      step = %Step{
        id: "step-3",
        type: :storage,
        domain: :persistence,
        started_at: started_at,
        completed_at: completed_at,
        dependencies: [],
        status: :completed
      }

      assert Step.duration_ms(step) == 2500
    end

    test "handles zero duration" do
      timestamp = DateTime.utc_now()

      step = %Step{
        id: "step-4",
        type: :storage,
        domain: :persistence,
        started_at: timestamp,
        completed_at: timestamp,
        dependencies: [],
        status: :completed
      }

      assert Step.duration_ms(step) == 0
    end
  end
end
