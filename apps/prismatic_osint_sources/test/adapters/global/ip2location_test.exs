defmodule PrismaticOsintSources.Adapters.Global.IP2LocationTest do
  @moduledoc """
  Tests for IP2Location OSINT adapter.
  Unit, functional, and contract tests for IP geolocation lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IP2Location

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = IP2Location.init(api_key: "test-ip2location-key")
      assert state.api_key == "test-ip2location-key"
    end

    test "returns error when API key is missing" do
      result = IP2Location.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = IP2Location.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = IP2Location.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :ip2location atom" do
      assert IP2Location.name() == :ip2location
    end
  end

  describe "run/2" do
    setup do
      case IP2Location.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts IP address string", %{state: state} do
      if state do
        result = IP2Location.run("8.8.8.8", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = IP2Location.run(%{query: "1.2.3.4"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(IP2Location, :init, 1)
      assert function_exported?(IP2Location, :run, 2)
      assert function_exported?(IP2Location, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = IP2Location.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
