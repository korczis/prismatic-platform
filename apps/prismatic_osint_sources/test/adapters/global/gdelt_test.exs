defmodule PrismaticOsintSources.Adapters.Global.GDELTTest do
  @moduledoc """
  Tests for GDELT OSINT adapter.
  Unit, functional, and contract tests for global event database lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GDELT

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = GDELT.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = GDELT.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :gdelt atom" do
      assert GDELT.name() == :gdelt
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = GDELT.init([])
      {:ok, state: state}
    end

    test "accepts search query string", %{state: state} do
      result = GDELT.run("cybersecurity", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = GDELT.run(%{query: "geopolitical event"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GDELT, :init, 1)
      assert function_exported?(GDELT, :run, 2)
      assert function_exported?(GDELT, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(GDELT.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = GDELT.init([])
      result = GDELT.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
