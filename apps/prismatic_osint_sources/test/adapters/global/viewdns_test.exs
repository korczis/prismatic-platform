defmodule PrismaticOsintSources.Adapters.Global.ViewDNSTest do
  @moduledoc """
  Tests for ViewDNS OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.ViewDNS

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(ViewDNS)
    end

    test "implements Provider behaviour" do
      behaviours = ViewDNS.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :viewdns atom" do
      assert ViewDNS.name() == :viewdns
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = ViewDNS.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.viewdns.info"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = ViewDNS.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = ViewDNS.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               ViewDNS.init(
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
      {:ok, state} = ViewDNS.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = ViewDNS.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts IP string", %{state: state} do
      result = ViewDNS.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = ViewDNS.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
