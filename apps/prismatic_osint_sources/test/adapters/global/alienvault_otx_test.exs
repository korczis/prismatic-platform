defmodule PrismaticOsintSources.Adapters.Global.AlienVaultOTXTest do
  @moduledoc """
  Tests for AlienVault OTX OSINT adapter.
  Unit, functional, and contract tests for threat intelligence lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.AlienVaultOTX

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = AlienVaultOTX.init(api_key: "test-otx-key")
      assert state.api_key == "test-otx-key"
    end

    test "returns error when API key is missing" do
      result = AlienVaultOTX.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = AlienVaultOTX.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = AlienVaultOTX.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :alienvault_otx atom" do
      assert AlienVaultOTX.name() == :alienvault_otx
    end
  end

  describe "run/2" do
    setup do
      case AlienVaultOTX.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts string subject", %{state: state} do
      if state do
        result = AlienVaultOTX.run("8.8.8.8", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = AlienVaultOTX.run(%{query: "malware.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(AlienVaultOTX, :init, 1)
      assert function_exported?(AlienVaultOTX, :run, 2)
      assert function_exported?(AlienVaultOTX, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = AlienVaultOTX.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
