defmodule AppAiEvoMonitor.TrackerTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.Tracker

  describe "new/1" do
    test "creates tracker with default config" do
      tracker = Tracker.new()
      assert %Tracker{} = tracker
      assert tracker.config == %{}
      assert tracker.state == %{}
    end

    test "creates tracker with custom config" do
      tracker = Tracker.new(threshold: 0.05, window: 100)
      assert tracker.config[:threshold] == 0.05
      assert tracker.config[:window] == 100
    end
  end

  describe "Alignable trait" do
    test "assess_alignment returns score" do
      subject = %{fitness: 0.85}
      assert {:ok, result} = Tracker.assess_alignment(nil, subject, [])
      assert result.score == 0.85
      assert result.confidence == 0.8
      assert is_list(result.evidence)
      assert %DateTime{} = result.timestamp
    end

    test "assess_alignment uses default score for non-fitness subject" do
      assert {:ok, result} = Tracker.assess_alignment(nil, "plain subject", [])
      assert result.score == 0.5
    end

    test "enforce_alignment passes" do
      assert {:ok, :enforcement_passed} = Tracker.enforce_alignment(nil, "subject", [])
    end
  end

  describe "Evolvable trait" do
    test "track_evolution returns state" do
      assert {:ok, state} = Tracker.track_evolution(nil, "model-v1", [])
      assert state.subject == "model-v1"
      assert state.generation == 0
      assert is_number(state.timestamp)
    end

    test "detect_drift returns no drift by default" do
      assert {:ok, drift} = Tracker.detect_drift(nil, "model-v1", [])
      assert drift.drift_detected == false
      assert drift.drift_type == :none
      assert drift.magnitude == 0.0
    end

    test "checkpoint returns checkpoint id" do
      assert {:ok, cp_id, details} = Tracker.checkpoint(nil, "before_training", [])
      assert is_binary(cp_id)
      assert String.starts_with?(cp_id, "cp_")
      assert details.label == "before_training"
    end
  end

  describe "Observable trait" do
    test "subscribe returns reference" do
      assert {:ok, ref} = Tracker.subscribe(nil, [:event], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event returns ok" do
      assert :ok = Tracker.emit_event(nil, :test, %{})
    end
  end

  describe "Configurable trait" do
    test "configure updates config" do
      tracker = Tracker.new()
      assert {:ok, updated} = Tracker.configure(tracker, %{threshold: 0.1}, [])
      assert updated.config == %{threshold: 0.1}
    end

    test "get_config returns current config" do
      tracker = Tracker.new(threshold: 0.05)
      assert {:ok, config} = Tracker.get_config(tracker)
      assert config[:threshold] == 0.05
    end
  end

  describe "Measurable trait" do
    test "define_metric creates metric definition" do
      spec = %{id: "accuracy", name: "Accuracy", type: :gauge}
      assert {:ok, definition} = Tracker.define_metric(nil, spec, [])
      assert definition.id == "accuracy"
      assert definition.name == "Accuracy"
      assert definition.type == :gauge
    end

    test "compute_metric returns metric value" do
      assert {:ok, value} = Tracker.compute_metric(nil, "accuracy", [])
      assert value.metric_id == "accuracy"
      assert is_number(value.value)
      assert is_number(value.timestamp)
    end
  end

  describe "__adapter_traits__/0" do
    test "lists all implemented traits" do
      traits = Tracker.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.Evolvable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert PrismaticAiAlignmentCore.Traits.Measurable in traits
    end
  end
end
