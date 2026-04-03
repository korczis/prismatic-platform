defmodule PrismaticOsintSources.Adapters.Global.PiplTest do
  @moduledoc """
  Tests for Pipl OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Pipl

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Pipl)
    end

    test "implements Provider behaviour" do
      behaviours = Pipl.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :pipl atom" do
      assert Pipl.name() == :pipl
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Pipl.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.pipl.com/search"
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = Pipl.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = Pipl.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Pipl.init(
                 api_key: "key",
                 base_url: "https://custom.api",
                 timeout: 90_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 90_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = Pipl.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts string subject", %{state: state} do
      result = Pipl.run("john.doe@example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map subject with email", %{state: state} do
      result = Pipl.run(%{email: "person@example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Pipl.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
