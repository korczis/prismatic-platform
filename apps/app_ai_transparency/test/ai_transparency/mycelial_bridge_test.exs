defmodule AppAiTransparency.MycelialBridgeTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.MycelialBridge

  describe "propagate/1" do
    test "propagates a valid event map" do
      assert :ok = MycelialBridge.propagate(%{entity_id: "test", data: %{}})
    end

    test "propagates event without entity_id" do
      assert :ok = MycelialBridge.propagate(%{type: :update})
    end

    test "rejects string input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate("not a map")
    end

    test "rejects nil input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate(nil)
    end

    test "rejects list input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate([1, 2, 3])
    end

    test "rejects atom input" do
      assert {:error, :invalid_event} = MycelialBridge.propagate(:invalid)
    end
  end

  describe "create_knowledge/2" do
    test "creates knowledge state with domain and data" do
      assert {:ok, state} = MycelialBridge.create_knowledge(:transparency, %{score: 0.95})
      assert state.domain == :transparency
      assert state.data == %{score: 0.95}
      assert state.crdt_type == :lww_register
      assert %DateTime{} = state.created_at
      assert is_map(state.vector_clock)
      assert Map.has_key?(state.vector_clock, :node)
      assert Map.has_key?(state.vector_clock, :counter)
    end

    test "creates knowledge with empty data" do
      assert {:ok, state} = MycelialBridge.create_knowledge(:empty, %{})
      assert state.data == %{}
    end

    test "rejects non-atom domain" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge("string", %{})
    end

    test "rejects non-map data" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge(:domain, "data")
    end
  end

  describe "merge_knowledge/2" do
    test "merges two states using LWW strategy" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:domain, %{value: "a"})
      Process.sleep(1)
      {:ok, state_b} = MycelialBridge.create_knowledge(:domain, %{value: "b"})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert is_map(merged.vector_clock)
    end

    test "winner has updated vector clock" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:domain, %{value: "a"})
      {:ok, state_b} = MycelialBridge.create_knowledge(:domain, %{value: "b"})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert merged.vector_clock.node == node()
    end

    test "rejects non-map first argument" do
      {:ok, state} = MycelialBridge.create_knowledge(:domain, %{})
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge("bad", state)
    end

    test "rejects non-map second argument" do
      {:ok, state} = MycelialBridge.create_knowledge(:domain, %{})
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge(state, "bad")
    end
  end
end
