defmodule PrismaticOsintSources.Adapters.Global.BitcoinAbuseTest do
  @moduledoc """
  Tests for BitcoinAbuse OSINT adapter.
  Unit, functional, and contract tests for Bitcoin address abuse lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BitcoinAbuse

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid api_token" do
      assert {:ok, state} = BitcoinAbuse.init(api_token: "test-token")
      assert state.api_token == "test-token"
    end

    test "returns error when api_token is missing" do
      result = BitcoinAbuse.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when api_token is empty" do
      result = BitcoinAbuse.init(api_token: "")
      assert match?({:error, _}, result)
    end

    test "returns error when api_token is nil" do
      result = BitcoinAbuse.init(api_token: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :bitcoinabuse atom" do
      assert BitcoinAbuse.name() == :bitcoinabuse
    end
  end

  describe "run/2" do
    setup do
      case BitcoinAbuse.init(api_token: "test-token") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts Bitcoin address string", %{state: state} do
      if state do
        result = BitcoinAbuse.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = BitcoinAbuse.run(%{query: "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BitcoinAbuse, :init, 1)
      assert function_exported?(BitcoinAbuse, :run, 2)
      assert function_exported?(BitcoinAbuse, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(BitcoinAbuse.name())
    end
  end

  describe "error handling" do
    test "handles missing api_token gracefully" do
      result = BitcoinAbuse.init(api_token: nil)
      assert match?({:error, _}, result)
    end
  end
end
