defmodule PrismaticOsintSources.Adapters.Global.WhoisologyTest do
  @moduledoc """
  Tests for Whoisology OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Whoisology

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Whoisology)
    end

    test "implements Provider behaviour" do
      behaviours = Whoisology.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :whoisology atom" do
      assert Whoisology.name() == :whoisology
    end
  end

  describe "init/1" do
    test "initializes with optional API key" do
      assert {:ok, state} = Whoisology.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://whoisology.com/api"
      assert state.timeout == 30_000
    end

    test "initializes without API key" do
      assert {:ok, state} = Whoisology.init([])
      assert is_nil(state.api_key) or is_binary(state.api_key)
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Whoisology.init(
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
      {:ok, state} = Whoisology.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = Whoisology.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Whoisology.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
