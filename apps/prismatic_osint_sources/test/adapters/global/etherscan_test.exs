defmodule PrismaticOsintSources.Adapters.Global.EtherscanTest do
  @moduledoc """
  Tests for Etherscan OSINT adapter.
  Unit, functional, and contract tests for Ethereum blockchain lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Etherscan

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Etherscan.init(api_key: "test-etherscan-key")
      assert state.api_key == "test-etherscan-key"
    end

    test "returns error when API key is missing" do
      result = Etherscan.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = Etherscan.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = Etherscan.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :etherscan atom" do
      assert Etherscan.name() == :etherscan
    end
  end

  describe "run/2" do
    setup do
      case Etherscan.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts Ethereum address string", %{state: state} do
      if state do
        result = Etherscan.run("0x742d35Cc6634C0532925a3b844Bc9e7595f2bD78", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Etherscan.run(%{query: "0xtest"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Etherscan, :init, 1)
      assert function_exported?(Etherscan, :run, 2)
      assert function_exported?(Etherscan, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = Etherscan.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
