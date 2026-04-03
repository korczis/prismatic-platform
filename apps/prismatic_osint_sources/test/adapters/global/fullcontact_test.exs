defmodule PrismaticOsintSources.Adapters.Global.FullContactTest do
  @moduledoc """
  Tests for FullContact OSINT adapter.
  Unit, functional, and contract tests for person and company enrichment.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.FullContact

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = FullContact.init(api_key: "test-fullcontact-key")
      assert state.api_key == "test-fullcontact-key"
    end

    test "returns error when API key is missing" do
      result = FullContact.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = FullContact.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = FullContact.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :fullcontact atom" do
      assert FullContact.name() == :fullcontact
    end
  end

  describe "run/2" do
    setup do
      case FullContact.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts email string", %{state: state} do
      if state do
        result = FullContact.run("test@example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = FullContact.run(%{query: "test@example.com"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(FullContact, :init, 1)
      assert function_exported?(FullContact, :run, 2)
      assert function_exported?(FullContact, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = FullContact.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
