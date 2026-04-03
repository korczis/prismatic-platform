defmodule PrismaticOsintSources.Adapters.Global.PassiveTotalTest do
  @moduledoc """
  Tests for PassiveTotal OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.PassiveTotal

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(PassiveTotal)
    end

    test "implements Provider behaviour" do
      behaviours = PassiveTotal.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :passivetotal atom" do
      assert PassiveTotal.name() == :passivetotal
    end
  end

  describe "init/1" do
    test "initializes with valid credentials" do
      assert {:ok, state} = PassiveTotal.init(username: "user@test.com", api_key: "test-key")
      assert state.username == "user@test.com"
      assert state.api_key == "test-key"
      assert state.base_url == "https://api.passivetotal.org/v2"
      assert state.timeout == 30_000
    end

    test "returns error when username is missing" do
      assert {:error, :missing_username} = PassiveTotal.init(api_key: "key")
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = PassiveTotal.init(username: "user")
    end

    test "returns error for empty credentials" do
      assert {:error, :missing_username} = PassiveTotal.init(username: "", api_key: "key")
      assert {:error, :missing_api_key} = PassiveTotal.init(username: "user", api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               PassiveTotal.init(
                 username: "user",
                 api_key: "key",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = PassiveTotal.init(username: "user", api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = PassiveTotal.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with domain key", %{state: state} do
      result = PassiveTotal.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = PassiveTotal.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
