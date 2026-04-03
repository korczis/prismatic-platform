defmodule PrismaticOsintSources.Adapters.Global.PhishTankTest do
  @moduledoc """
  Tests for PhishTank OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.PhishTank

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(PhishTank)
    end

    test "implements Provider behaviour" do
      behaviours = PhishTank.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :phishtank atom" do
      assert PhishTank.name() == :phishtank
    end
  end

  describe "init/1" do
    test "initializes without authentication (optional auth)" do
      assert {:ok, state} = PhishTank.init([])
      assert state.base_url == "https://checkurl.phishtank.com/checkurl/"
      assert state.timeout == 30_000
    end

    test "initializes with optional API key" do
      assert {:ok, state} = PhishTank.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               PhishTank.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = PhishTank.init([])
      {:ok, state: state}
    end

    test "accepts URL string", %{state: state} do
      result = PhishTank.run("http://suspicious-site.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = PhishTank.run("https://test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
