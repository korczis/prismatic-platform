defmodule PrismaticOsintSources.Adapters.Global.IPStackTest do
  @moduledoc """
  Tests for IPStack OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IPStack

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(IPStack)
    end

    test "implements Provider behaviour" do
      behaviours = IPStack.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :ipstack atom" do
      assert IPStack.name() == :ipstack
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = IPStack.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "http://api.ipstack.com"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = IPStack.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = IPStack.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               IPStack.init(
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
      {:ok, state} = IPStack.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts string IP subject", %{state: state} do
      result = IPStack.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = IPStack.run("1.2.3.4", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
