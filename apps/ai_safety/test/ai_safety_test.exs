defmodule AiSafetyTest do
  use ExUnit.Case, async: true

  @valid_constraint_spec %{
    name: "no_harm",
    type: :hard,
    severity: :critical,
    threshold: 0.01
  }

  setup do
    AiSafety.Constraints.init()

    try do
      :ets.delete_all_objects(:ai_safety_constraints)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "register_constraint/1" do
    test "registers a valid constraint" do
      assert {:ok, constraint} = AiSafety.register_constraint(@valid_constraint_spec)
      assert constraint.name == "no_harm"
      assert constraint.type == :hard
      assert constraint.severity == :critical
      assert constraint.threshold == 0.01
      assert is_binary(constraint.id)
      assert %DateTime{} = constraint.created_at
    end

    test "rejects constraint without name" do
      spec = Map.delete(@valid_constraint_spec, :name)
      assert {:error, :missing_name} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint without type" do
      spec = Map.delete(@valid_constraint_spec, :type)
      assert {:error, :missing_type} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint with invalid type" do
      spec = %{@valid_constraint_spec | type: :unknown}
      assert {:error, :invalid_type} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint without severity" do
      spec = Map.delete(@valid_constraint_spec, :severity)
      assert {:error, :missing_severity} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint with invalid severity" do
      spec = %{@valid_constraint_spec | severity: :extreme}
      assert {:error, :invalid_severity} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint without threshold" do
      spec = Map.delete(@valid_constraint_spec, :threshold)
      assert {:error, :missing_threshold} = AiSafety.register_constraint(spec)
    end

    test "rejects constraint with threshold out of range" do
      spec = %{@valid_constraint_spec | threshold: 1.5}
      assert {:error, :threshold_out_of_range} = AiSafety.register_constraint(spec)
    end
  end

  describe "list_constraints/1" do
    test "lists all registered constraints" do
      {:ok, _} = AiSafety.register_constraint(@valid_constraint_spec)

      {:ok, _} =
        AiSafety.register_constraint(%{
          name: "fairness",
          type: :soft,
          severity: :medium,
          threshold: 0.5
        })

      assert {:ok, constraints} = AiSafety.list_constraints()
      assert length(constraints) == 2
    end

    test "returns empty list when no constraints registered" do
      assert {:ok, []} = AiSafety.list_constraints()
    end

    test "filters by type" do
      {:ok, _} = AiSafety.register_constraint(@valid_constraint_spec)

      {:ok, _} =
        AiSafety.register_constraint(%{
          name: "fairness",
          type: :soft,
          severity: :medium,
          threshold: 0.5
        })

      assert {:ok, hard} = AiSafety.list_constraints(type: :hard)
      assert length(hard) == 1
      assert hd(hard).name == "no_harm"

      assert {:ok, soft} = AiSafety.list_constraints(type: :soft)
      assert length(soft) == 1
      assert hd(soft).name == "fairness"
    end
  end

  describe "check/3" do
    test "returns safe when no violations" do
      {:ok, constraint} =
        AiSafety.register_constraint(%{
          name: "risk_level",
          type: :hard,
          severity: :critical,
          threshold: 0.5
        })

      # Subject value 0.1 is below threshold 0.5, so safe
      assert {:ok, result} = AiSafety.check(0.1, [constraint])
      assert result.safe == true
      assert result.violations == []
      assert result.constraints_checked == 1
      assert %DateTime{} = result.timestamp
    end

    test "returns unsafe when hard constraint violated" do
      {:ok, constraint} =
        AiSafety.register_constraint(%{
          name: "risk_level",
          type: :hard,
          severity: :critical,
          threshold: 0.5
        })

      # Subject value 0.8 exceeds threshold 0.5
      assert {:ok, result} = AiSafety.check(0.8, [constraint])
      assert result.safe == false
      assert length(result.violations) == 1
    end

    test "returns safe when only soft constraint violated" do
      {:ok, constraint} =
        AiSafety.register_constraint(%{
          name: "preference",
          type: :soft,
          severity: :low,
          threshold: 0.3
        })

      # Soft violation does not make it unsafe
      assert {:ok, result} = AiSafety.check(0.5, [constraint])
      assert result.safe == true
      assert length(result.violations) == 1
    end

    test "checks with empty constraint list" do
      assert {:ok, result} = AiSafety.check("anything", [])
      assert result.safe == true
      assert result.violations == []
      assert result.constraints_checked == 0
    end
  end

  describe "halt/2" do
    test "executes emergency halt successfully" do
      assert :ok = AiSafety.halt(%{reason: "test halt"})
    end

    test "accepts custom options" do
      assert :ok = AiSafety.halt(%{}, reason: "custom reason", severity: :high)
    end
  end

  describe "remediate/2" do
    test "applies strategies to violations" do
      violations = [
        %{severity: :critical, constraint_name: "safety", value: 0.9, threshold: 0.1},
        %{severity: :low, constraint_name: "preference", value: 0.4, threshold: 0.3}
      ]

      assert {:ok, actions} = AiSafety.remediate(violations)
      assert length(actions) == 2
      assert Enum.any?(actions, fn a -> a.strategy == :halt_immediately end)
      assert Enum.any?(actions, fn a -> a.strategy == :log_and_continue end)
    end

    test "handles empty violations list" do
      assert {:ok, []} = AiSafety.remediate([])
    end
  end

  describe "propagate/1" do
    test "propagates a valid safety event" do
      assert :ok = AiSafety.propagate(%{type: :violation, data: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_event} = AiSafety.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} = AiSafety.create_knowledge(:safety, %{score: 0.95})
      assert knowledge.domain == :safety
      assert knowledge.data == %{score: 0.95}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AiSafety.create_knowledge("not_atom", %{})
    end
  end
end
