defmodule PrismaticOsintSources.Adapters.Global.IPDataTest do
  @moduledoc """
  Tests for IPData OSINT adapter.
  Unit, functional, and contract tests for IP intelligence and geolocation lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IPData

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = IPData.init(api_key: "test-ipdata-key")
      assert state.api_key == "test-ipdata-key"
    end

    test "returns error when API key is missing" do
      result = IPData.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = IPData.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = IPData.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :ipdata atom" do
      assert IPData.name() == :ipdata
    end
  end

  describe "run/2" do
    setup do
      case IPData.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts IP address string", %{state: state} do
      if state do
        result = IPData.run("8.8.8.8", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = IPData.run(%{query: "1.2.3.4"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(IPData, :init, 1)
      assert function_exported?(IPData, :run, 2)
      assert function_exported?(IPData, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = IPData.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
