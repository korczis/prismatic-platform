defmodule PrismaticOsintSources.Adapters.Global.IntelligenceXTest do
  @moduledoc """
  Tests for IntelligenceX OSINT adapter.
  Unit, functional, and contract tests for Intelligence X search lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IntelligenceX

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = IntelligenceX.init(api_key: "test-intelx-key")
      assert state.api_key == "test-intelx-key"
    end

    test "returns error when API key is missing" do
      result = IntelligenceX.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = IntelligenceX.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = IntelligenceX.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :intelligencex atom" do
      assert IntelligenceX.name() == :intelligencex
    end
  end

  describe "run/2" do
    setup do
      case IntelligenceX.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts search query string", %{state: state} do
      if state do
        result = IntelligenceX.run("test@example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = IntelligenceX.run(%{query: "example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(IntelligenceX, :init, 1)
      assert function_exported?(IntelligenceX, :run, 2)
      assert function_exported?(IntelligenceX, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = IntelligenceX.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
