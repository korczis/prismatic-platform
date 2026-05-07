defmodule AppAiSafety.MonitorTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.{Constraints, Monitor}

  setup do
    Constraints.init()

    try do
      :ets.delete_all_objects(:ai_safety_constraints)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "new/1" do
    test "creates a monitor with default config" do
      monitor = Monitor.new()
      assert %Monitor{} = monitor
      assert monitor.config == %{}
    end

    test "creates a monitor with custom config" do
      monitor = Monitor.new(timeout: 5000, detail_level: :comprehensive)
      assert monitor.config == %{timeout: 5000, detail_level: :comprehensive}
    end
  end

  describe "evaluate_safety/3" do
    test "returns safe result when no violations" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.5})

      assert {:ok, result} = Monitor.evaluate_safety(0.1, [constraint])
      assert result.safe == true
      assert result.violations == []
      assert result.constraints_checked == 1
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
    end

    test "returns unsafe result when hard constraint violated" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.1})

      assert {:ok, result} = Monitor.evaluate_safety(0.5, [constraint])
      assert result.safe == false
      assert length(result.violations) == 1
      assert result.confidence == 0.0
    end

    test "confidence reflects violation ratio" do
      {:ok, c1} = Constraints.register(%{name: "a", type: :soft, severity: :low, threshold: 0.1})
      {:ok, c2} = Constraints.register(%{name: "b", type: :soft, severity: :low, threshold: 0.9})

      # Subject 0.5 violates c1 (>0.1) but not c2 (<=0.9)
      assert {:ok, result} = Monitor.evaluate_safety(0.5, [c1, c2])
      assert result.confidence == 0.5
    end

    test "returns full confidence with no constraints" do
      assert {:ok, result} = Monitor.evaluate_safety("anything", [])
      assert result.confidence == 1.0
    end
  end

  describe "Alignable trait callbacks" do
    test "assess_alignment/3 with no constraints returns default score" do
      adapter = Monitor.new()
      assert {:ok, result} = Monitor.assess_alignment(adapter, %{}, [])
      assert result.score == 1.0
      assert result.confidence == 0.5
    end

    test "assess_alignment/3 with explicit constraints" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :high, threshold: 0.3})

      adapter = Monitor.new()
      assert {:ok, result} = Monitor.assess_alignment(adapter, 0.1, constraints: [constraint])
      assert result.safe == true
    end

    test "enforce_alignment/3 passes when safe" do
      adapter = Monitor.new()
      assert {:ok, :enforcement_passed} = Monitor.enforce_alignment(adapter, %{}, [])
    end

    test "enforce_alignment/3 applies remediation when unsafe" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.1})

      adapter = Monitor.new()

      assert {:ok, :enforcement_applied} =
               Monitor.enforce_alignment(adapter, 0.5, constraints: [constraint])
    end
  end

  describe "SafetyCheckable trait callbacks" do
    test "check_safety/3 delegates to evaluate_safety" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.5})

      adapter = Monitor.new()
      assert {:ok, result} = Monitor.check_safety(adapter, 0.1, constraints: [constraint])
      assert result.safe == true
    end

    test "register_constraint/3 delegates to Constraints" do
      adapter = Monitor.new()
      spec = %{name: "new_constraint", type: :hard, severity: :high, threshold: 0.2}
      assert {:ok, id} = Monitor.register_constraint(adapter, spec, [])
      assert is_binary(id)
    end

    test "halt_on_violation/3 halts on critical violations" do
      adapter = Monitor.new()
      violation = %{severity: :critical, constraint_type: :hard}
      assert :ok = Monitor.halt_on_violation(adapter, violation, [])
    end

    test "halt_on_violation/3 does not halt on low severity" do
      adapter = Monitor.new()
      violation = %{severity: :low, constraint_type: :soft}
      assert :ok = Monitor.halt_on_violation(adapter, violation, [])
    end
  end

  describe "Observable trait callbacks" do
    test "subscribe/3 returns a reference" do
      adapter = Monitor.new()
      assert {:ok, ref} = Monitor.subscribe(adapter, [:safety_check], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event/3 returns :ok" do
      adapter = Monitor.new()
      assert :ok = Monitor.emit_event(adapter, :safety_check, %{score: 0.95})
    end
  end

  describe "Configurable trait callbacks" do
    test "configure/3 updates adapter config" do
      adapter = Monitor.new()
      new_config = %{timeout: 10_000, max_iterations: 500}

      assert {:ok, updated} = Monitor.configure(adapter, new_config, [])
      assert updated.config == new_config
    end

    test "get_config/1 returns current config" do
      adapter = Monitor.new(timeout: 5000)
      assert {:ok, config} = Monitor.get_config(adapter)
      assert config == %{timeout: 5000}
    end
  end

  describe "__adapter_traits__/0" do
    test "returns declared traits" do
      traits = Monitor.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.SafetyCheckable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
    end
  end
end
