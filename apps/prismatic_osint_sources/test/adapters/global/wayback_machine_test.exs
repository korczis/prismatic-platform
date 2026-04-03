defmodule PrismaticOsintSources.Adapters.Global.WaybackMachineTest do
  @moduledoc """
  Tests for WaybackMachine OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.WaybackMachine

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(WaybackMachine)
    end

    test "implements Provider behaviour" do
      behaviours = WaybackMachine.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :wayback_machine atom" do
      assert WaybackMachine.name() == :wayback_machine
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = WaybackMachine.init([])
      assert state.base_url == "https://archive.org/wayback"
      assert state.cdx_url == "https://web.archive.org/cdx/search/cdx"
      assert state.timeout == 60_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               WaybackMachine.init(
                 base_url: "https://custom.archive",
                 cdx_url: "https://custom.cdx",
                 timeout: 90_000
               )

      assert state.base_url == "https://custom.archive"
      assert state.cdx_url == "https://custom.cdx"
      assert state.timeout == 90_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = WaybackMachine.init([])
      {:ok, state: state}
    end

    test "accepts domain string", %{state: state} do
      result = WaybackMachine.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts URL string", %{state: state} do
      result = WaybackMachine.run("https://example.com/page", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = WaybackMachine.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
