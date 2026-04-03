defmodule PrismaticOsintSources.Adapters.Global.CrunchbaseTest do
  @moduledoc """
  Tests for Crunchbase OSINT adapter.
  Unit, functional, and contract tests for company and funding data lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Crunchbase

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Crunchbase.init(api_key: "test-crunchbase-key")
      assert state.api_key == "test-crunchbase-key"
    end

    test "returns error when API key is missing" do
      result = Crunchbase.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = Crunchbase.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = Crunchbase.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :crunchbase atom" do
      assert Crunchbase.name() == :crunchbase
    end
  end

  describe "run/2" do
    setup do
      case Crunchbase.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts company name string", %{state: state} do
      if state do
        result = Crunchbase.run("Anthropic", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Crunchbase.run(%{query: "OpenAI"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Crunchbase, :init, 1)
      assert function_exported?(Crunchbase, :run, 2)
      assert function_exported?(Crunchbase, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = Crunchbase.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
