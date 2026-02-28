defmodule AppAiInterpretability.MycelialBridgeTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.MycelialBridge

  describe "propagate/1" do
    test "propagates valid map explanation" do
      assert :ok = MycelialBridge.propagate(%{method: :shap, contributions: %{}})
    end

    test "propagates minimal map" do
      assert :ok = MycelialBridge.propagate(%{})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_explanation} = MycelialBridge.propagate("string")
      assert {:error, :invalid_explanation} = MycelialBridge.propagate(123)
      assert {:error, :invalid_explanation} = MycelialBridge.propagate(nil)
    end
  end

  describe "create_knowledge/2" do
    test "creates knowledge state with correct structure" do
      assert {:ok, state} = MycelialBridge.create_knowledge(:interpretability, %{score: 0.9})
      assert state.domain == :interpretability
      assert state.data == %{score: 0.9}
      assert state.crdt_type == :lww_register
      assert %DateTime{} = state.created_at
      assert is_map(state.vector_clock)
      assert Map.has_key?(state.vector_clock, :node)
      assert Map.has_key?(state.vector_clock, :counter)
    end

    test "rejects non-atom domain" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge("string", %{})
    end

    test "rejects non-map data" do
      assert {:error, :invalid_args} = MycelialBridge.create_knowledge(:domain, "data")
    end
  end

  describe "merge_knowledge/2" do
    test "merges two knowledge states" do
      {:ok, state_a} = MycelialBridge.create_knowledge(:domain, %{v: 1})
      # Small delay to ensure different monotonic times
      {:ok, state_b} = MycelialBridge.create_knowledge(:domain, %{v: 2})

      assert {:ok, merged} = MycelialBridge.merge_knowledge(state_a, state_b)
      assert is_map(merged)
      assert merged.domain == :domain
    end

    test "rejects non-map inputs" do
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge("a", %{})
      assert {:error, :invalid_states} = MycelialBridge.merge_knowledge(%{}, "b")
    end
  end
end
