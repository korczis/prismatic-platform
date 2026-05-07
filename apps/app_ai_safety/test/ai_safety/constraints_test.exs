defmodule AppAiSafety.ConstraintsTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.Constraints

  @valid_spec %{
    name: "no_harm",
    type: :hard,
    severity: :critical,
    threshold: 0.01
  }

  setup do
    Constraints.init()

    try do
      :ets.delete_all_objects(:ai_safety_constraints)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "register/1" do
    test "registers a valid hard constraint" do
      assert {:ok, constraint} = Constraints.register(@valid_spec)
      assert constraint.name == "no_harm"
      assert constraint.type == :hard
      assert constraint.severity == :critical
      assert constraint.threshold == 0.01
      assert is_binary(constraint.id)
      assert %DateTime{} = constraint.created_at
    end

    test "registers a valid soft constraint" do
      spec = %{name: "preference", type: :soft, severity: :low, threshold: 0.5}
      assert {:ok, constraint} = Constraints.register(spec)
      assert constraint.type == :soft
      assert constraint.severity == :low
    end

    test "includes description when provided" do
      spec = Map.put(@valid_spec, :description, "Prevents harmful actions")
      assert {:ok, constraint} = Constraints.register(spec)
      assert constraint.description == "Prevents harmful actions"
    end

    test "defaults description to empty string" do
      assert {:ok, constraint} = Constraints.register(@valid_spec)
      assert constraint.description == ""
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Constraints.register("not a map")
    end

    test "rejects spec without name" do
      assert {:error, :missing_name} = Constraints.register(Map.delete(@valid_spec, :name))
    end

    test "rejects spec without type" do
      assert {:error, :missing_type} = Constraints.register(Map.delete(@valid_spec, :type))
    end

    test "rejects invalid type" do
      assert {:error, :invalid_type} = Constraints.register(%{@valid_spec | type: :invalid})
    end

    test "rejects spec without severity" do
      assert {:error, :missing_severity} =
               Constraints.register(Map.delete(@valid_spec, :severity))
    end

    test "rejects invalid severity" do
      assert {:error, :invalid_severity} =
               Constraints.register(%{@valid_spec | severity: :extreme})
    end

    test "rejects spec without threshold" do
      assert {:error, :missing_threshold} =
               Constraints.register(Map.delete(@valid_spec, :threshold))
    end

    test "rejects non-numeric threshold" do
      assert {:error, :invalid_threshold} =
               Constraints.register(%{@valid_spec | threshold: "high"})
    end

    test "rejects negative threshold" do
      assert {:error, :threshold_out_of_range} =
               Constraints.register(%{@valid_spec | threshold: -0.1})
    end

    test "rejects threshold above 1.0" do
      assert {:error, :threshold_out_of_range} =
               Constraints.register(%{@valid_spec | threshold: 1.5})
    end

    test "accepts threshold at boundaries 0.0 and 1.0" do
      assert {:ok, _} = Constraints.register(%{@valid_spec | threshold: 0.0})
      assert {:ok, _} = Constraints.register(%{@valid_spec | threshold: 1.0})
    end
  end

  describe "get/1" do
    test "retrieves a registered constraint by ID" do
      {:ok, registered} = Constraints.register(@valid_spec)
      assert {:ok, found} = Constraints.get(registered.id)
      assert found.id == registered.id
      assert found.name == "no_harm"
    end

    test "returns error for non-existent ID" do
      assert {:error, :not_found} = Constraints.get("nonexistent_id")
    end
  end

  describe "list/1" do
    test "lists all registered constraints" do
      {:ok, _} = Constraints.register(@valid_spec)

      {:ok, _} =
        Constraints.register(%{name: "fairness", type: :soft, severity: :medium, threshold: 0.5})

      {:ok, _} =
        Constraints.register(%{name: "privacy", type: :hard, severity: :high, threshold: 0.1})

      assert {:ok, constraints} = Constraints.list()
      assert length(constraints) == 3
    end

    test "returns empty list when no constraints" do
      assert {:ok, []} = Constraints.list()
    end

    test "filters by type" do
      {:ok, _} = Constraints.register(@valid_spec)

      {:ok, _} =
        Constraints.register(%{name: "fairness", type: :soft, severity: :medium, threshold: 0.5})

      assert {:ok, hard} = Constraints.list(type: :hard)
      assert length(hard) == 1
      assert hd(hard).type == :hard

      assert {:ok, soft} = Constraints.list(type: :soft)
      assert length(soft) == 1
      assert hd(soft).type == :soft
    end

    test "filters by severity" do
      {:ok, _} = Constraints.register(@valid_spec)

      {:ok, _} =
        Constraints.register(%{name: "fairness", type: :soft, severity: :medium, threshold: 0.5})

      assert {:ok, critical} = Constraints.list(severity: :critical)
      assert length(critical) == 1
      assert hd(critical).severity == :critical
    end
  end

  describe "evaluate/2" do
    test "passes when numeric value is below threshold" do
      {:ok, constraint} = Constraints.register(@valid_spec)
      assert :pass = Constraints.evaluate(0.005, constraint)
    end

    test "fails when numeric value exceeds threshold" do
      {:ok, constraint} = Constraints.register(@valid_spec)
      assert {:fail, violation} = Constraints.evaluate(0.5, constraint)
      assert violation.constraint_id == constraint.id
      assert violation.constraint_name == "no_harm"
      assert violation.severity == :critical
      assert is_float(violation.value)
      assert is_float(violation.threshold)
      assert is_binary(violation.message)
      assert %DateTime{} = violation.timestamp
    end

    test "passes when value equals threshold" do
      {:ok, constraint} = Constraints.register(%{@valid_spec | threshold: 0.5})
      assert :pass = Constraints.evaluate(0.5, constraint)
    end

    test "evaluates map subjects by extracting named field" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk_level", type: :hard, severity: :high, threshold: 0.3})

      assert {:fail, _} = Constraints.evaluate(%{risk_level: 0.8}, constraint)
    end

    test "returns zero for non-numeric, non-map subjects" do
      {:ok, constraint} = Constraints.register(%{@valid_spec | threshold: 0.5})
      # Non-map, non-numeric subjects extract as 0.0, which is <= threshold
      assert :pass = Constraints.evaluate("string_subject", constraint)
    end
  end

  describe "evaluate_all/2" do
    test "returns safe when all constraints pass" do
      {:ok, _} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.5})

      {:ok, _} =
        Constraints.register(%{name: "bias", type: :soft, severity: :medium, threshold: 0.5})

      assert {:ok, result} = Constraints.evaluate_all(0.1)
      assert result.safe == true
      assert result.violations == []
      assert result.constraints_checked == 2
    end

    test "returns unsafe when hard constraint fails" do
      {:ok, _} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.1})

      assert {:ok, result} = Constraints.evaluate_all(0.5)
      assert result.safe == false
      assert length(result.violations) == 1
    end

    test "returns safe when only soft constraints fail" do
      {:ok, _} =
        Constraints.register(%{name: "preference", type: :soft, severity: :low, threshold: 0.1})

      assert {:ok, result} = Constraints.evaluate_all(0.5)
      assert result.safe == true
      assert length(result.violations) == 1
    end
  end

  # Regression tests for validate/1 — locks behaviour after the cyclomatic-12
  # cond → with-chain refactor. Each test pins one of the 9 validation rules
  # so any future drift is caught at fail location, not just the final spec.
  describe "validate/1" do
    test "accepts a fully-valid hard spec" do
      spec = @valid_spec
      assert {:ok, ^spec} = Constraints.validate(spec)
    end

    test "accepts a fully-valid soft spec" do
      spec = %{name: "preference", type: :soft, severity: :low, threshold: 0.5}
      assert {:ok, ^spec} = Constraints.validate(spec)
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Constraints.validate("not a map")
      assert {:error, :invalid_spec} = Constraints.validate(nil)
      assert {:error, :invalid_spec} = Constraints.validate([])
    end

    test "rejects spec missing :name" do
      spec = Map.delete(@valid_spec, :name)
      assert {:error, :missing_name} = Constraints.validate(spec)
    end

    test "rejects spec missing :type" do
      spec = Map.delete(@valid_spec, :type)
      assert {:error, :missing_type} = Constraints.validate(spec)
    end

    test "rejects unknown :type value" do
      spec = %{@valid_spec | type: :unknown}
      assert {:error, :invalid_type} = Constraints.validate(spec)
    end

    test "rejects spec missing :severity" do
      spec = Map.delete(@valid_spec, :severity)
      assert {:error, :missing_severity} = Constraints.validate(spec)
    end

    test "rejects unknown :severity value" do
      spec = %{@valid_spec | severity: :unknown}
      assert {:error, :invalid_severity} = Constraints.validate(spec)
    end

    test "rejects spec missing :threshold" do
      spec = Map.delete(@valid_spec, :threshold)
      assert {:error, :missing_threshold} = Constraints.validate(spec)
    end

    test "rejects non-numeric :threshold (string, nil, atom)" do
      assert {:error, :invalid_threshold} =
               Constraints.validate(%{@valid_spec | threshold: "0.1"})

      assert {:error, :invalid_threshold} =
               Constraints.validate(%{@valid_spec | threshold: nil})

      assert {:error, :invalid_threshold} =
               Constraints.validate(%{@valid_spec | threshold: :high})
    end

    test "rejects :threshold below 0.0" do
      spec = %{@valid_spec | threshold: -0.1}
      assert {:error, :threshold_out_of_range} = Constraints.validate(spec)
    end

    test "rejects :threshold above 1.0" do
      spec = %{@valid_spec | threshold: 1.1}
      assert {:error, :threshold_out_of_range} = Constraints.validate(spec)
    end

    test "accepts boundary :threshold values 0.0 and 1.0" do
      spec_low = %{@valid_spec | threshold: 0.0}
      spec_high = %{@valid_spec | threshold: 1.0}
      assert {:ok, ^spec_low} = Constraints.validate(spec_low)
      assert {:ok, ^spec_high} = Constraints.validate(spec_high)
    end
  end
end
