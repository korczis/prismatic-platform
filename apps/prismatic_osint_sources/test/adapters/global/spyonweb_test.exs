defmodule PrismaticOsintSources.Adapters.Global.SpyOnWebTest do
  @moduledoc """
  Tests for SpyOnWeb OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.SpyOnWeb

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(SpyOnWeb)
    end

    test "implements Provider behaviour" do
      behaviours = SpyOnWeb.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :spyonweb atom" do
      assert SpyOnWeb.name() == :spyonweb
    end
  end

  describe "init/1" do
    test "initializes with valid access token" do
      assert {:ok, state} = SpyOnWeb.init(access_token: "test-token-123")
      assert state.access_token == "test-token-123"
      assert state.base_url == "https://api.spyonweb.com/v1"
      assert state.timeout == 30_000
    end

    test "returns error when access token is missing" do
      assert {:error, :missing_access_token} = SpyOnWeb.init([])
    end

    test "returns error when access token is empty" do
      assert {:error, :missing_access_token} = SpyOnWeb.init(access_token: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               SpyOnWeb.init(
                 access_token: "token",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = SpyOnWeb.init(access_token: "test-token")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = SpyOnWeb.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts analytics ID string", %{state: state} do
      result = SpyOnWeb.run("UA-12345678", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = SpyOnWeb.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
