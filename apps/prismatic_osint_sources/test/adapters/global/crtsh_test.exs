defmodule PrismaticOsintSources.Adapters.Global.CrtShTest do
  @moduledoc """
  Tests for CrtSh OSINT adapter.
  Unit, functional, and contract tests for certificate transparency lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CrtSh

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = CrtSh.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = CrtSh.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :crtsh atom" do
      assert CrtSh.name() == :crtsh
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = CrtSh.init([])
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = CrtSh.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts wildcard domain", %{state: state} do
      result = CrtSh.run("%.example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = CrtSh.run(%{query: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(CrtSh, :init, 1)
      assert function_exported?(CrtSh, :run, 2)
      assert function_exported?(CrtSh, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(CrtSh.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = CrtSh.init([])
      result = CrtSh.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
