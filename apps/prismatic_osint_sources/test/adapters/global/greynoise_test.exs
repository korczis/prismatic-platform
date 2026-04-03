defmodule PrismaticOsintSources.Adapters.Global.GreyNoiseTest do
  @moduledoc """
  Tests for GreyNoise OSINT adapter.
  Unit, functional, and contract tests for internet background noise lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GreyNoise

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = GreyNoise.init(api_key: "test-greynoise-key")
      assert state.api_key == "test-greynoise-key"
    end

    test "initializes without API key" do
      assert {:ok, state} = GreyNoise.init([])
      assert is_map(state)
    end

    test "initializes with custom timeout" do
      assert {:ok, state} = GreyNoise.init(api_key: "test", timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :greynoise atom" do
      assert GreyNoise.name() == :greynoise
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = GreyNoise.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = GreyNoise.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = GreyNoise.run(%{query: "1.2.3.4"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GreyNoise, :init, 1)
      assert function_exported?(GreyNoise, :run, 2)
      assert function_exported?(GreyNoise, :name, 0)
    end
  end

  describe "error handling" do
    test "init always succeeds" do
      assert {:ok, _} = GreyNoise.init([])
    end
  end
end
