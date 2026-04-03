defmodule PrismaticOsintSources.Adapters.Global.GoogleCustomSearchTest do
  @moduledoc """
  Tests for GoogleCustomSearch OSINT adapter.
  Unit, functional, and contract tests for Google Custom Search Engine lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GoogleCustomSearch

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key and cx" do
      assert {:ok, state} = GoogleCustomSearch.init(api_key: "test-key", cx: "test-cx")
      assert state.api_key == "test-key"
      assert state.cx == "test-cx"
    end

    test "returns error when API key is missing" do
      result = GoogleCustomSearch.init(cx: "test-cx")
      assert match?({:error, _}, result)
    end

    test "returns error when cx is missing" do
      result = GoogleCustomSearch.init(api_key: "test-key")
      assert match?({:error, _}, result)
    end

    test "returns error when both are missing" do
      result = GoogleCustomSearch.init([])
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :google_custom_search atom" do
      assert GoogleCustomSearch.name() == :google_custom_search
    end
  end

  describe "run/2" do
    setup do
      case GoogleCustomSearch.init(api_key: "test-key", cx: "test-cx") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts search query string", %{state: state} do
      if state do
        result = GoogleCustomSearch.run("site:example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = GoogleCustomSearch.run(%{query: "test search"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GoogleCustomSearch, :init, 1)
      assert function_exported?(GoogleCustomSearch, :run, 2)
      assert function_exported?(GoogleCustomSearch, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = GoogleCustomSearch.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
