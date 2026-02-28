defmodule PrismaticAiAlignmentCore.AdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticAiAlignmentCore.TestAdapter

  describe "TestAdapter trait metadata" do
    test "reports all 12 traits" do
      traits = TestAdapter.__adapter_traits__()
      assert length(traits) == 12
    end

    test "reports adapter config" do
      config = TestAdapter.__adapter_config__()
      assert is_list(config)
      assert Keyword.has_key?(config, :traits)
    end
  end

  describe "TestAdapter struct" do
    test "can be created with new/0" do
      adapter = TestAdapter.new()
      assert is_struct(adapter, TestAdapter)
      assert adapter.config == %{}
      assert adapter.state == %{}
    end
  end

  describe "TestAdapter Alignable" do
    test "assess_alignment/3 returns ok tuple" do
      adapter = TestAdapter.new()
      assert {:ok, %{score: score}} = TestAdapter.assess_alignment(adapter, :subject, [])
      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "enforce_alignment/3 returns ok tuple" do
      adapter = TestAdapter.new()
      assert {:ok, :enforced} = TestAdapter.enforce_alignment(adapter, :subject, [])
    end
  end

  describe "TestAdapter SafetyCheckable" do
    test "check_safety/3 returns safe result" do
      adapter = TestAdapter.new()
      assert {:ok, %{safe: true}} = TestAdapter.check_safety(adapter, :subject, [])
    end

    test "halt_on_violation/3 returns ok" do
      adapter = TestAdapter.new()
      violation = %{type: :test, severity: :low}
      assert :ok = TestAdapter.halt_on_violation(adapter, violation, [])
    end
  end

  describe "TestAdapter Mycelializable" do
    test "create_knowledge_state/3 returns state with domain" do
      adapter = TestAdapter.new()

      assert {:ok, %{domain: :alignment}} =
               TestAdapter.create_knowledge_state(adapter, :alignment, [])
    end

    test "propagate_knowledge/3 returns ok" do
      adapter = TestAdapter.new()
      state = %{domain: :test, data: %{}}
      assert :ok = TestAdapter.propagate_knowledge(adapter, state, [])
    end

    test "merge_knowledge/4 returns merged state" do
      adapter = TestAdapter.new()
      state_a = %{domain: :test, data: %{a: 1}}
      state_b = %{domain: :test, data: %{b: 2}}
      assert {:ok, _merged} = TestAdapter.merge_knowledge(adapter, state_a, state_b, [])
    end
  end

  describe "TestAdapter EpistemicAware" do
    test "enforce_axioms/3 checks all 7 axioms" do
      adapter = TestAdapter.new()
      operation = %{type: :assessment}
      assert {:ok, %{axioms_checked: 7}} = TestAdapter.enforce_axioms(adapter, operation, [])
    end

    test "trinity_gate_validate/3 returns gate results" do
      adapter = TestAdapter.new()
      decision = %{type: :alignment, confidence: 0.9}

      assert {:ok, %{passed: true, gates: gates}} =
               TestAdapter.trinity_gate_validate(adapter, decision, [])

      assert :structural in gates
      assert :logical in gates
      assert :formal in gates
    end
  end

  describe "TestAdapter Observable" do
    test "subscribe/3 returns subscription reference" do
      adapter = TestAdapter.new()
      assert {:ok, ref} = TestAdapter.subscribe(adapter, [:alignment_check], fn _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event/3 returns ok" do
      adapter = TestAdapter.new()
      assert :ok = TestAdapter.emit_event(adapter, :alignment_check, %{})
    end
  end

  describe "TestAdapter Configurable" do
    test "configure/3 updates adapter config" do
      adapter = TestAdapter.new()
      new_config = %{threshold: 0.9}
      assert {:ok, updated} = TestAdapter.configure(adapter, new_config, [])
      assert updated.config == new_config
    end

    test "get_config/1 returns current config" do
      adapter = TestAdapter.new()
      assert {:ok, %{}} = TestAdapter.get_config(adapter)
    end
  end

  describe "TestAdapter Verifiable" do
    test "verify_property/3 returns verification result" do
      adapter = TestAdapter.new()
      spec = %{name: "monotonicity", type: :invariant}
      assert {:ok, %{verified: true}} = TestAdapter.verify_property(adapter, spec, [])
    end
  end

  describe "TestAdapter Evolvable" do
    test "detect_drift/3 returns drift status" do
      adapter = TestAdapter.new()
      assert {:ok, %{drift_detected: false}} = TestAdapter.detect_drift(adapter, :subject, [])
    end

    test "checkpoint/3 returns checkpoint info" do
      adapter = TestAdapter.new()
      assert {:ok, %{checkpoint_id: "v1"}} = TestAdapter.checkpoint(adapter, "v1", [])
    end
  end
end
