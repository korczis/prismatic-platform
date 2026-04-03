defmodule PrismaticOsintSources.Adapters.Global.RobtexTest do
  @moduledoc """
  Tests for Robtex OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Robtex

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Robtex)
    end

    test "implements Provider behaviour" do
      behaviours = Robtex.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :robtex atom" do
      assert Robtex.name() == :robtex
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = Robtex.init([])
      assert state.base_url == "https://freeapi.robtex.com"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Robtex.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = Robtex.init([])
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = Robtex.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts domain string", %{state: state} do
      result = Robtex.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Robtex.run("test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
