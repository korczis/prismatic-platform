defmodule AppAiEvoMonitor.MycelialBridgeTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.MycelialBridge

  describe "propagate/1" do
    test "propagates a valid event" do
      assert :ok = MycelialBridge.propagate(%{type: :bifurcation, data: %{}})
    end

    test "propagates event with system_id" do
      assert :ok = MycelialBridge.propagate(%{system_id: "ai-001", type: :drift})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate("not a map")
    end

    test "rejects nil input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate(nil)
    end

    test "rejects list input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate([1, 2, 3])
    end
  end

  describe "create_knowledge/2" do
    test "creates knowledge state with valid args" do
      assert {:ok, state} = MycelialBridge.create_knowledge(:evolution, %{generation: 5})
      assert state.domain == :evolution
      assert state.data == %{generation: 5}
      assert state.crdt_type == :lww_register
      assert %DateTime{} = state.created_at
      assert is_map(state.vector_clock)
    end

    test "rejects non-atom domain" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge("not_atom", %{})
    end

    test "rejects non-map data" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge(:evolution, "not a map")
    end
  end

  describe "merge_knowledge/2" do
    test "merges two knowledge states" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:evolution, %{gen: 1})
      Process.sleep(1)
      {:ok, state_b} = MycelialBridge.create_knowledge(:evolution, %{gen: 2})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert is_map(merged.vector_clock)
    end

    test "rejects non-map inputs" do
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge("a", "b")
    end

    test "handles equal timestamps" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:evolution, %{gen: 1})
      assert {:ok, _merged} = MycelialBridge.merge_knowledge(state_a, state_a)
    end
  end
end
