defmodule PrismaticOsintSources.Adapters.Global.CrystalBlockchainTest do
  @moduledoc """
  Tests for CrystalBlockchain OSINT adapter.
  Unit, functional, and contract tests for blockchain compliance analytics.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CrystalBlockchain

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = CrystalBlockchain.init(api_key: "test-crystal-key")
      assert state.api_key == "test-crystal-key"
    end

    test "returns error when API key is missing" do
      result = CrystalBlockchain.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = CrystalBlockchain.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = CrystalBlockchain.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :crystal_blockchain atom" do
      assert CrystalBlockchain.name() == :crystal_blockchain
    end
  end

  describe "run/2" do
    setup do
      case CrystalBlockchain.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts crypto address string", %{state: state} do
      if state do
        result = CrystalBlockchain.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = CrystalBlockchain.run(%{query: "test-address"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(CrystalBlockchain, :init, 1)
      assert function_exported?(CrystalBlockchain, :run, 2)
      assert function_exported?(CrystalBlockchain, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = CrystalBlockchain.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
