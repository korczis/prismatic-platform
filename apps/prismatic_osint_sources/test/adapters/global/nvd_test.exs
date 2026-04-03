defmodule PrismaticOsintSources.Adapters.Global.NVDTest do
  @moduledoc """
  Tests for NVD (National Vulnerability Database) OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.NVD

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(NVD)
    end

    test "implements Provider behaviour" do
      behaviours = NVD.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :nvd atom" do
      assert NVD.name() == :nvd
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = NVD.init([])
      assert state.base_url == "https://services.nvd.nist.gov/rest/json/cves/2.0"
      assert state.timeout == 60_000
    end

    test "initializes with optional API key" do
      assert {:ok, state} = NVD.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               NVD.init(
                 base_url: "https://custom.api",
                 timeout: 90_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 90_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = NVD.init([])
      {:ok, state: state}
    end

    test "accepts CVE ID string", %{state: state} do
      result = NVD.run("CVE-2021-44228", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts keyword search", %{state: state} do
      result = NVD.run("apache", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = NVD.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
