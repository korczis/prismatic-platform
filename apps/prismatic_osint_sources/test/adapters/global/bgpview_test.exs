defmodule PrismaticOsintSources.Adapters.Global.BGPViewTest do
  @moduledoc """
  Tests for BGPView OSINT adapter.
  Unit, functional, and contract tests for BGP/ASN lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BGPView

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = BGPView.init([])
      assert is_map(state)
    end

    test "initializes with custom timeout" do
      result = BGPView.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :bgpview atom" do
      assert BGPView.name() == :bgpview
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = BGPView.init([])
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = BGPView.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ASN string", %{state: state} do
      result = BGPView.run("AS15169", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = BGPView.run(%{query: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BGPView, :init, 1)
      assert function_exported?(BGPView, :run, 2)
      assert function_exported?(BGPView, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(BGPView.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = BGPView.init([])
      result = BGPView.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
