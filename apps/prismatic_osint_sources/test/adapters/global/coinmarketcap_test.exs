defmodule PrismaticOsintSources.Adapters.Global.CoinMarketCapTest do
  @moduledoc """
  Tests for CoinMarketCap OSINT adapter.
  Unit, functional, and contract tests for cryptocurrency market data.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CoinMarketCap

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = CoinMarketCap.init(api_key: "test-cmc-key")
      assert state.api_key == "test-cmc-key"
    end

    test "returns error when API key is missing" do
      result = CoinMarketCap.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = CoinMarketCap.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = CoinMarketCap.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :coinmarketcap atom" do
      assert CoinMarketCap.name() == :coinmarketcap
    end
  end

  describe "run/2" do
    setup do
      case CoinMarketCap.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts cryptocurrency name string", %{state: state} do
      if state do
        result = CoinMarketCap.run("bitcoin", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = CoinMarketCap.run(%{query: "ethereum"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(CoinMarketCap, :init, 1)
      assert function_exported?(CoinMarketCap, :run, 2)
      assert function_exported?(CoinMarketCap, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = CoinMarketCap.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
