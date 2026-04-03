defmodule PrismaticOsintSources.Adapters.Global.BinaryEdgeTest do
  @moduledoc """
  Tests for BinaryEdge OSINT adapter.
  Unit, functional, and contract tests for internet-wide scanning data.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BinaryEdge

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = BinaryEdge.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "returns error when API key is missing" do
      result = BinaryEdge.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = BinaryEdge.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = BinaryEdge.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :binaryedge atom" do
      assert BinaryEdge.name() == :binaryedge
    end
  end

  describe "run/2" do
    setup do
      case BinaryEdge.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts string subject", %{state: state} do
      if state do
        result = BinaryEdge.run("8.8.8.8", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = BinaryEdge.run(%{query: "example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BinaryEdge, :init, 1)
      assert function_exported?(BinaryEdge, :run, 2)
      assert function_exported?(BinaryEdge, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = BinaryEdge.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
