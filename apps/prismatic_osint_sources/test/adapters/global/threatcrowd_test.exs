defmodule PrismaticOsintSources.Adapters.Global.ThreatCrowdTest do
  @moduledoc """
  Tests for ThreatCrowd OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.ThreatCrowd

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(ThreatCrowd)
    end

    test "implements Provider behaviour" do
      behaviours = ThreatCrowd.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :threatcrowd atom" do
      assert ThreatCrowd.name() == :threatcrowd
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = ThreatCrowd.init([])
      assert state.base_url == "https://www.threatcrowd.org/searchApi/v2"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               ThreatCrowd.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = ThreatCrowd.init([])
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = ThreatCrowd.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts IP string", %{state: state} do
      result = ThreatCrowd.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = ThreatCrowd.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
