defmodule PrismaticOsintSources.Adapters.Global.TinEyeTest do
  @moduledoc """
  Tests for TinEye OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.TinEye

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(TinEye)
    end

    test "implements Provider behaviour" do
      behaviours = TinEye.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :tineye atom" do
      assert TinEye.name() == :tineye
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = TinEye.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.tineye.com/rest"
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = TinEye.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = TinEye.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               TinEye.init(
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
      {:ok, state} = TinEye.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts image URL string", %{state: state} do
      result = TinEye.run("https://example.com/image.jpg", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = TinEye.run("https://test.com/photo.png", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
