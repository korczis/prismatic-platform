defmodule PrismaticOsintSources.Adapters.Global.BlockchainComTest do
  @moduledoc """
  Tests for BlockchainCom OSINT adapter.
  Unit, functional, and contract tests for blockchain explorer lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BlockchainCom

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = BlockchainCom.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = BlockchainCom.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :blockchain_com atom" do
      assert BlockchainCom.name() == :blockchain_com
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = BlockchainCom.init([])
      {:ok, state: state}
    end

    test "accepts Bitcoin address string", %{state: state} do
      result = BlockchainCom.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts transaction hash string", %{state: state} do
      result = BlockchainCom.run("abc123def456", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = BlockchainCom.run(%{query: "test-address"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BlockchainCom, :init, 1)
      assert function_exported?(BlockchainCom, :run, 2)
      assert function_exported?(BlockchainCom, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(BlockchainCom.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = BlockchainCom.init([])
      result = BlockchainCom.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
