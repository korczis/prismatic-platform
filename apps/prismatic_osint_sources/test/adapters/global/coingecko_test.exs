defmodule PrismaticOsintSources.Adapters.Global.CoinGeckoTest do
  @moduledoc """
  Tests for CoinGecko OSINT adapter.
  Unit, functional, and contract tests for cryptocurrency data lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CoinGecko

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = CoinGecko.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = CoinGecko.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :coingecko atom" do
      assert CoinGecko.name() == :coingecko
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = CoinGecko.init([])
      {:ok, state: state}
    end

    test "accepts cryptocurrency name string", %{state: state} do
      result = CoinGecko.run("bitcoin", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = CoinGecko.run(%{query: "ethereum"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(CoinGecko, :init, 1)
      assert function_exported?(CoinGecko, :run, 2)
      assert function_exported?(CoinGecko, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(CoinGecko.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = CoinGecko.init([])
      result = CoinGecko.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
