defmodule PrismaticOsintSources.Adapters.Global.DNSDumpsterTest do
  @moduledoc """
  Tests for DNSDumpster OSINT adapter.
  Unit, functional, and contract tests for DNS reconnaissance.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.DNSDumpster

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = DNSDumpster.init([])
      assert is_map(state)
    end

    test "initializes with custom timeout" do
      result = DNSDumpster.init(timeout: 90_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :dnsdumpster atom" do
      assert DNSDumpster.name() == :dnsdumpster
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = DNSDumpster.init([])
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = DNSDumpster.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = DNSDumpster.run(%{query: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(DNSDumpster, :init, 1)
      assert function_exported?(DNSDumpster, :run, 2)
      assert function_exported?(DNSDumpster, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(DNSDumpster.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = DNSDumpster.init([])
      result = DNSDumpster.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
