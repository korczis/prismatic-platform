defmodule PrismaticOsintSources.Adapters.Global.DomainBigDataTest do
  @moduledoc """
  Tests for DomainBigData OSINT adapter.
  Unit, functional, and contract tests for domain intelligence lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.DomainBigData

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = DomainBigData.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = DomainBigData.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :domainbigdata atom" do
      assert DomainBigData.name() == :domainbigdata
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = DomainBigData.init([])
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = DomainBigData.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = DomainBigData.run(%{query: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(DomainBigData, :init, 1)
      assert function_exported?(DomainBigData, :run, 2)
      assert function_exported?(DomainBigData, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(DomainBigData.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = DomainBigData.init([])
      result = DomainBigData.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
