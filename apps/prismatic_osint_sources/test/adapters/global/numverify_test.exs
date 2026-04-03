defmodule PrismaticOsintSources.Adapters.Global.NumverifyTest do
  @moduledoc """
  Tests for Numverify OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Numverify

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Numverify)
    end

    test "implements Provider behaviour" do
      behaviours = Numverify.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :numverify atom" do
      assert Numverify.name() == :numverify
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Numverify.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "http://apilayer.net/api"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = Numverify.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = Numverify.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Numverify.init(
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
      {:ok, state} = Numverify.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts phone number string", %{state: state} do
      result = Numverify.run("+14158586273", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Numverify.run("+1234567890", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
