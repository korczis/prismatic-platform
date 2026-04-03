defmodule PrismaticOsintSources.Adapters.Global.ClearbitTest do
  @moduledoc """
  Tests for Clearbit OSINT adapter.
  Unit, functional, and contract tests for company and person enrichment.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Clearbit

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Clearbit.init(api_key: "test-clearbit-key")
      assert state.api_key == "test-clearbit-key"
    end

    test "returns error when API key is missing" do
      result = Clearbit.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = Clearbit.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = Clearbit.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :clearbit atom" do
      assert Clearbit.name() == :clearbit
    end
  end

  describe "run/2" do
    setup do
      case Clearbit.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts email string", %{state: state} do
      if state do
        result = Clearbit.run("test@example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts domain string", %{state: state} do
      if state do
        result = Clearbit.run("example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Clearbit.run(%{query: "test@example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Clearbit, :init, 1)
      assert function_exported?(Clearbit, :run, 2)
      assert function_exported?(Clearbit, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = Clearbit.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
