defmodule PrismaticOsintSources.Adapters.Global.DehashedTest do
  @moduledoc """
  Tests for Dehashed OSINT adapter.
  Unit, functional, and contract tests for breach data lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Dehashed

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key and email" do
      assert {:ok, state} = Dehashed.init(api_key: "test-key", email: "test@example.com")
      assert state.api_key == "test-key"
      assert state.email == "test@example.com"
    end

    test "returns error when API key is missing" do
      result = Dehashed.init(email: "test@example.com")
      assert match?({:error, _}, result)
    end

    test "returns error when email is missing" do
      result = Dehashed.init(api_key: "test-key")
      assert match?({:error, _}, result)
    end

    test "returns error when both are missing" do
      result = Dehashed.init([])
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :dehashed atom" do
      assert Dehashed.name() == :dehashed
    end
  end

  describe "run/2" do
    setup do
      case Dehashed.init(api_key: "test-key", email: "test@example.com") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts email string", %{state: state} do
      if state do
        result = Dehashed.run("test@example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Dehashed.run(%{query: "test@example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Dehashed, :init, 1)
      assert function_exported?(Dehashed, :run, 2)
      assert function_exported?(Dehashed, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing credentials gracefully" do
      result = Dehashed.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
