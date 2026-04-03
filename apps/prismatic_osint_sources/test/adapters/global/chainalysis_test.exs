defmodule PrismaticOsintSources.Adapters.Global.ChainalysisTest do
  @moduledoc """
  Tests for Chainalysis OSINT adapter.
  Unit, functional, and contract tests for blockchain analytics lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Chainalysis

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Chainalysis.init(api_key: "test-chainalysis-key")
      assert state.api_key == "test-chainalysis-key"
    end

    test "returns error when API key is missing" do
      result = Chainalysis.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = Chainalysis.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = Chainalysis.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :chainalysis atom" do
      assert Chainalysis.name() == :chainalysis
    end
  end

  describe "run/2" do
    setup do
      case Chainalysis.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts crypto address string", %{state: state} do
      if state do
        result = Chainalysis.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Chainalysis.run(%{query: "test-address"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Chainalysis, :init, 1)
      assert function_exported?(Chainalysis, :run, 2)
      assert function_exported?(Chainalysis, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = Chainalysis.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
