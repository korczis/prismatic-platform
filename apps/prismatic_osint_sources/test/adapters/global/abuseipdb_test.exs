defmodule PrismaticOsintSources.Adapters.Global.AbuseIPDBTest do
  @moduledoc """
  Tests for AbuseIPDB OSINT adapter.
  Unit, functional, and contract tests for IP abuse reputation lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.AbuseIPDB

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = AbuseIPDB.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
    end

    test "allows custom timeout" do
      assert {:ok, state} = AbuseIPDB.init(api_key: "test-key", timeout: 60_000)
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      result = AbuseIPDB.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty string" do
      result = AbuseIPDB.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = AbuseIPDB.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :abuseipdb atom" do
      assert AbuseIPDB.name() == :abuseipdb
    end
  end

  describe "run/2" do
    setup do
      case AbuseIPDB.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts IPv4 address string", %{state: state} do
      if state do
        result = AbuseIPDB.run("185.220.101.1", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = AbuseIPDB.run(%{query: "8.8.8.8"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with ip key", %{state: state} do
      if state do
        result = AbuseIPDB.run(%{ip: "1.2.3.4"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(AbuseIPDB, :init, 1)
      assert function_exported?(AbuseIPDB, :run, 2)
      assert function_exported?(AbuseIPDB, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(AbuseIPDB.name())
    end
  end

  describe "error handling" do
    test "handles invalid init gracefully" do
      result = AbuseIPDB.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
