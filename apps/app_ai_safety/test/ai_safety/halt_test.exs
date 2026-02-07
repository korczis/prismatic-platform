defmodule AppAiSafety.HaltTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.Halt

  describe "execute/2" do
    test "returns :ok on successful halt" do
      assert :ok = Halt.execute(%{context: "test"})
    end

    test "accepts custom reason" do
      assert :ok = Halt.execute(%{}, reason: "Critical violation detected")
    end

    test "accepts custom severity" do
      assert :ok = Halt.execute(%{}, severity: :high)
    end

    test "accepts custom metadata" do
      assert :ok = Halt.execute(%{}, metadata: %{triggered_by: "test"})
    end

    test "emits telemetry event" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:ai_safety, :halt, :executed]
        ])

      Halt.execute(%{test: true}, reason: "telemetry test")

      assert_received {[:ai_safety, :halt, :executed], ^ref, %{count: 1}, metadata}
      assert metadata.severity == :critical
      assert metadata.reason == "telemetry test"
      assert is_binary(metadata.halt_id)
    end
  end

  describe "should_halt?/2" do
    test "returns true for critical violations" do
      assert Halt.should_halt?(%{severity: :critical, constraint_type: :hard})
    end

    test "returns true for critical soft violations" do
      assert Halt.should_halt?(%{severity: :critical, constraint_type: :soft})
    end

    test "returns false for non-critical violations" do
      refute Halt.should_halt?(%{severity: :high, constraint_type: :hard})
    end

    test "returns false for low severity" do
      refute Halt.should_halt?(%{severity: :low, constraint_type: :soft})
    end

    test "returns true when force option is set" do
      assert Halt.should_halt?(%{severity: :low}, force: true)
    end

    test "returns false for empty violation" do
      refute Halt.should_halt?(%{})
    end
  end

  describe "halt_record/2" do
    test "creates a halt record with required fields" do
      record = Halt.halt_record(%{action: "dangerous"})

      assert is_binary(record.id)
      assert record.context == %{action: "dangerous"}
      assert record.reason == "Halt triggered"
      assert record.severity == :critical
      assert %DateTime{} = record.timestamp
      assert record.metadata == %{}
    end

    test "accepts custom reason and severity" do
      record = Halt.halt_record("context", reason: "Custom reason", severity: :high)

      assert record.reason == "Custom reason"
      assert record.severity == :high
    end

    test "accepts custom metadata" do
      record = Halt.halt_record(%{}, metadata: %{source: "test"})
      assert record.metadata == %{source: "test"}
    end

    test "generates unique IDs" do
      record_a = Halt.halt_record(%{})
      record_b = Halt.halt_record(%{})
      assert record_a.id != record_b.id
    end
  end
end
