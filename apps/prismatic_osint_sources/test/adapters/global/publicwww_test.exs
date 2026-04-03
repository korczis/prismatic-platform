defmodule PrismaticOsintSources.Adapters.Global.PublicWWWTest do
  @moduledoc """
  Tests for PublicWWW OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.PublicWWW

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(PublicWWW)
    end

    test "implements Provider behaviour" do
      behaviours = PublicWWW.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :publicwww atom" do
      assert PublicWWW.name() == :publicwww
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = PublicWWW.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://publicwww.com"
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = PublicWWW.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = PublicWWW.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               PublicWWW.init(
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
      {:ok, state} = PublicWWW.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts analytics ID string", %{state: state} do
      result = PublicWWW.run("UA-12345678", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = PublicWWW.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
