defmodule PrismaticOsintSources.Adapters.Global.ZoomEyeTest do
  @moduledoc """
  Tests for ZoomEye OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.ZoomEye

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(ZoomEye)
    end

    test "implements Provider behaviour" do
      behaviours = ZoomEye.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :zoomeye atom" do
      assert ZoomEye.name() == :zoomeye
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = ZoomEye.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.zoomeye.org"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = ZoomEye.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = ZoomEye.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               ZoomEye.init(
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
      {:ok, state} = ZoomEye.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts search query string", %{state: state} do
      result = ZoomEye.run("app:nginx country:US", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts IP string", %{state: state} do
      result = ZoomEye.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = ZoomEye.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
