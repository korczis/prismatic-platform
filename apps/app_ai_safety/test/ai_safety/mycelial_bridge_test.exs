defmodule AppAiSafety.MycelialBridgeTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.MycelialBridge

  describe "propagate/1" do
    test "propagates a valid safety event" do
      assert :ok = MycelialBridge.propagate(%{type: :violation, data: %{}})
    end

    test "emits telemetry on propagation" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:ai_safety, :mycelial, :propagate]
        ])

      MycelialBridge.propagate(%{type: :safety_alert})

      assert_received {[:ai_safety, :mycelial, :propagate], ^ref, %{count: 1}, metadata}
      assert metadata.event_type == :safety_alert
    end

    test "handles event without type key" do
      assert :ok = MycelialBridge.propagate(%{data: "no type"})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate("not a map")
      assert {:error, :invalid_event} = MycelialBridge.propagate(42)
      assert {:error, :invalid_event} = MycelialBridge.propagate(nil)
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state with required fields" do
      assert {:ok, knowledge} = MycelialBridge.create_knowledge(:safety, %{score: 0.95})
      assert knowledge.domain == :safety
      assert knowledge.data == %{score: 0.95}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
      assert is_map(knowledge.vector_clock)
      assert Map.has_key?(knowledge.vector_clock, :node)
      assert Map.has_key?(knowledge.vector_clock, :counter)
    end

    test "rejects non-atom domain" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge("safety", %{})
    end

    test "rejects non-map data" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge(:safety, "not a map")
    end
  end

  describe "merge_knowledge/2" do
    test "merges two knowledge states with LWW semantics" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:safety, %{score: 0.8})
      Process.sleep(1)
      {:ok, state_b} = MycelialBridge.create_knowledge(:safety, %{score: 0.9})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert merged.data == %{score: 0.9}
    end

    test "rejects non-map inputs" do
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge("a", "b")
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge(%{}, "b")
    end

    test "winner has updated vector clock" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:safety, %{a: 1})
      {:ok, state_b} = MycelialBridge.create_knowledge(:safety, %{b: 2})

      {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert merged.vector_clock.counter != state_a.vector_clock.counter
      assert merged.vector_clock.counter != state_b.vector_clock.counter
    end
  end
end
