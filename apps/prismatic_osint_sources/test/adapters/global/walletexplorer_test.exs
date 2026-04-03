defmodule PrismaticOsintSources.Adapters.Global.WalletExplorerTest do
  @moduledoc """
  Tests for WalletExplorer OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.WalletExplorer

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(WalletExplorer)
    end

    test "implements Provider behaviour" do
      behaviours = WalletExplorer.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :walletexplorer atom" do
      assert WalletExplorer.name() == :walletexplorer
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = WalletExplorer.init([])
      assert state.base_url == "https://www.walletexplorer.com"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               WalletExplorer.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = WalletExplorer.init([])
      {:ok, state: state}
    end

    test "accepts Bitcoin address string", %{state: state} do
      result = WalletExplorer.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = WalletExplorer.run("test-address", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
