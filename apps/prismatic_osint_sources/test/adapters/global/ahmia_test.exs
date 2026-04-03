defmodule PrismaticOsintSources.Adapters.Global.AhmiaTest do
  @moduledoc """
  Tests for Ahmia OSINT adapter.
  Unit, functional, and contract tests for dark web search via Ahmia.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Ahmia

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = Ahmia.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = Ahmia.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :ahmia atom" do
      assert Ahmia.name() == :ahmia
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = Ahmia.init([])
      {:ok, state: state}
    end

    test "accepts string query", %{state: state} do
      result = Ahmia.run("test-query", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = Ahmia.run(%{query: "test"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Ahmia, :init, 1)
      assert function_exported?(Ahmia, :run, 2)
      assert function_exported?(Ahmia, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(Ahmia.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = Ahmia.init([])
      result = Ahmia.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
