defmodule AppAiMetacognitive.MycelialBridgeTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.MycelialBridge

  describe "propagate/1" do
    test "propagates a valid map" do
      assert :ok = MycelialBridge.propagate(%{type: :reasoning_analysis, data: %{}})
    end

    test "propagates an empty map" do
      assert :ok = MycelialBridge.propagate(%{})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_analysis} = MycelialBridge.propagate("not a map")
    end

    test "rejects nil input" do
      assert {:error, :invalid_analysis} = MycelialBridge.propagate(nil)
    end

    test "rejects list input" do
      assert {:error, :invalid_analysis} = MycelialBridge.propagate([1, 2, 3])
    end
  end

  describe "create_knowledge/2" do
    test "creates knowledge state with valid arguments" do
      assert {:ok, knowledge} = MycelialBridge.create_knowledge(:metacognitive, %{score: 0.85})
      assert knowledge.domain == :metacognitive
      assert knowledge.data == %{score: 0.85}
      assert knowledge.crdt_type == :lww_register
      assert is_map(knowledge.vector_clock)
      assert Map.has_key?(knowledge.vector_clock, :node)
      assert Map.has_key?(knowledge.vector_clock, :counter)
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects non-atom domain" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge("not_atom", %{})
    end

    test "rejects non-map data" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge(:domain, "not a map")
    end

    test "creates knowledge for different domains" do
      assert {:ok, k1} = MycelialBridge.create_knowledge(:bias, %{detected: true})
      assert {:ok, k2} = MycelialBridge.create_knowledge(:uncertainty, %{total: 0.3})
      assert k1.domain == :bias
      assert k2.domain == :uncertainty
    end
  end

  describe "merge_knowledge/2" do
    test "merges two knowledge states" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:meta, %{a: 1})
      Process.sleep(1)
      {:ok, state_b} = MycelialBridge.create_knowledge(:meta, %{b: 2})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert is_map(merged)
      assert merged.domain == :meta
    end

    test "winner has latest vector clock" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:meta, %{a: 1})
      Process.sleep(1)
      {:ok, state_b} = MycelialBridge.create_knowledge(:meta, %{b: 2})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      # state_b has later counter, so its data should win
      assert merged.data == %{b: 2}
    end

    test "rejects non-map inputs" do
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge("a", "b")
    end
  end
end
