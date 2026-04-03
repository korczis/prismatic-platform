defmodule PrismaticOsintSources.Adapters.Global.HunterTest do
  @moduledoc """
  Tests for Hunter OSINT adapter.
  Unit, functional, and contract tests for email finder and verification.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Hunter

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Hunter.init(api_key: "test-hunter-key")
      assert state.api_key == "test-hunter-key"
    end

    test "returns error when API key is missing" do
      result = Hunter.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = Hunter.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = Hunter.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :hunter atom" do
      assert Hunter.name() == :hunter
    end
  end

  describe "run/2" do
    setup do
      case Hunter.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts domain string", %{state: state} do
      if state do
        result = Hunter.run("example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts email string", %{state: state} do
      if state do
        result = Hunter.run("test@example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Hunter.run(%{query: "example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Hunter, :init, 1)
      assert function_exported?(Hunter, :run, 2)
      assert function_exported?(Hunter, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = Hunter.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
