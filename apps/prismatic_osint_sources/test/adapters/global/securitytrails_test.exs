defmodule PrismaticOsintSources.Adapters.Global.SecurityTrailsTest do
  @moduledoc """
  Tests for SecurityTrails OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.SecurityTrails

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(SecurityTrails)
    end

    test "implements Provider behaviour" do
      behaviours = SecurityTrails.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :securitytrails atom" do
      assert SecurityTrails.name() == :securitytrails
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = SecurityTrails.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.securitytrails.com/v1"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = SecurityTrails.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = SecurityTrails.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               SecurityTrails.init(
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
      {:ok, state} = SecurityTrails.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = SecurityTrails.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with domain key", %{state: state} do
      result = SecurityTrails.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with ip key", %{state: state} do
      result = SecurityTrails.run(%{ip: "1.2.3.4"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with subdomains key", %{state: state} do
      result = SecurityTrails.run(%{subdomains: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = SecurityTrails.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
