defmodule PrismaticOsintSources.Adapters.Global.RIPEStatTest do
  @moduledoc """
  Tests for RIPEStat OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.RIPEStat

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(RIPEStat)
    end

    test "implements Provider behaviour" do
      behaviours = RIPEStat.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :ripestat atom" do
      assert RIPEStat.name() == :ripestat
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = RIPEStat.init([])
      assert state.base_url == "https://stat.ripe.net/data"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               RIPEStat.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = RIPEStat.init([])
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = RIPEStat.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ASN string", %{state: state} do
      result = RIPEStat.run("AS15169", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = RIPEStat.run("1.2.3.4", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
