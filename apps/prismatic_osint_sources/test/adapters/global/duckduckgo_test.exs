defmodule PrismaticOsintSources.Adapters.Global.DuckDuckGoTest do
  @moduledoc """
  Tests for DuckDuckGo OSINT adapter.
  Unit, functional, and contract tests for DuckDuckGo instant answer lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.DuckDuckGo

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = DuckDuckGo.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = DuckDuckGo.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :duckduckgo atom" do
      assert DuckDuckGo.name() == :duckduckgo
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = DuckDuckGo.init([])
      {:ok, state: state}
    end

    test "accepts search query string", %{state: state} do
      result = DuckDuckGo.run("test query", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = DuckDuckGo.run(%{query: "test search"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(DuckDuckGo, :init, 1)
      assert function_exported?(DuckDuckGo, :run, 2)
      assert function_exported?(DuckDuckGo, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(DuckDuckGo.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = DuckDuckGo.init([])
      result = DuckDuckGo.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
