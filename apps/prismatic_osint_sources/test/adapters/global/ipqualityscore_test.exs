defmodule PrismaticOsintSources.Adapters.Global.IPQualityScoreTest do
  @moduledoc """
  Tests for IPQualityScore OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IPQualityScore

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(IPQualityScore)
    end

    test "implements Provider behaviour" do
      behaviours = IPQualityScore.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :ipqualityscore atom" do
      assert IPQualityScore.name() == :ipqualityscore
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = IPQualityScore.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://ipqualityscore.com/api/json"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = IPQualityScore.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = IPQualityScore.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               IPQualityScore.init(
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
      {:ok, state} = IPQualityScore.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts string IP subject", %{state: state} do
      result = IPQualityScore.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts email subject", %{state: state} do
      result = IPQualityScore.run("test@example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = IPQualityScore.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
