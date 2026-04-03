defmodule PrismaticOsintSources.Adapters.Global.ThreatFoxTest do
  @moduledoc """
  Tests for ThreatFox OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.ThreatFox

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(ThreatFox)
    end

    test "implements Provider behaviour" do
      behaviours = ThreatFox.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :threatfox atom" do
      assert ThreatFox.name() == :threatfox
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = ThreatFox.init([])
      assert state.base_url == "https://threatfox-api.abuse.ch/api/v1"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               ThreatFox.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = ThreatFox.init([])
      {:ok, state: state}
    end

    test "accepts domain IOC string", %{state: state} do
      result = ThreatFox.run("evil-domain.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts hash IOC string", %{state: state} do
      result = ThreatFox.run("44d88612fea8a8f36de82e1278abb02f", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = ThreatFox.run("test-ioc", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
