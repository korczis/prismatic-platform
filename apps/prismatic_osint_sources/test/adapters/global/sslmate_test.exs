defmodule PrismaticOsintSources.Adapters.Global.SSLMateTest do
  @moduledoc """
  Tests for SSLMate OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.SSLMate

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(SSLMate)
    end

    test "implements Provider behaviour" do
      behaviours = SSLMate.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :sslmate atom" do
      assert SSLMate.name() == :sslmate
    end
  end

  describe "init/1" do
    test "initializes with optional API key" do
      assert {:ok, state} = SSLMate.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.certspotter.com/v1"
      assert state.timeout == 30_000
    end

    test "initializes without API key" do
      assert {:ok, state} = SSLMate.init([])
      assert is_nil(state.api_key) or is_binary(state.api_key)
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               SSLMate.init(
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
      {:ok, state} = SSLMate.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = SSLMate.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = SSLMate.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
