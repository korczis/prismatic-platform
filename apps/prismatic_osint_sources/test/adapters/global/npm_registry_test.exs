defmodule PrismaticOsintSources.Adapters.Global.NPMRegistryTest do
  @moduledoc """
  Tests for NPMRegistry OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.NPMRegistry

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(NPMRegistry)
    end

    test "implements Provider behaviour" do
      behaviours = NPMRegistry.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :npm_registry atom" do
      assert NPMRegistry.name() == :npm_registry
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = NPMRegistry.init([])
      assert state.registry_url == "https://registry.npmjs.org"
      assert state.api_url == "https://api.npms.io/v2"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               NPMRegistry.init(
                 registry_url: "https://custom.registry",
                 api_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.registry_url == "https://custom.registry"
      assert state.api_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = NPMRegistry.init([])
      {:ok, state: state}
    end

    test "accepts package name string", %{state: state} do
      result = NPMRegistry.run("lodash", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = NPMRegistry.run("express", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
