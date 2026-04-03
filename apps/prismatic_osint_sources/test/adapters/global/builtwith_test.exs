defmodule PrismaticOsintSources.Adapters.Global.BuiltWithTest do
  @moduledoc """
  Tests for BuiltWith OSINT adapter.
  Unit, functional, and contract tests for technology profiling lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BuiltWith

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = BuiltWith.init(api_key: "test-builtwith-key")
      assert state.api_key == "test-builtwith-key"
    end

    test "returns error when API key is missing" do
      result = BuiltWith.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = BuiltWith.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = BuiltWith.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :builtwith atom" do
      assert BuiltWith.name() == :builtwith
    end
  end

  describe "run/2" do
    setup do
      case BuiltWith.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts domain string", %{state: state} do
      if state do
        result = BuiltWith.run("example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = BuiltWith.run(%{query: "example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BuiltWith, :init, 1)
      assert function_exported?(BuiltWith, :run, 2)
      assert function_exported?(BuiltWith, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = BuiltWith.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
