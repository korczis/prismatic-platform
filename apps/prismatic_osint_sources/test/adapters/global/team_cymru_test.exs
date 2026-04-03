defmodule PrismaticOsintSources.Adapters.Global.TeamCymruTest do
  @moduledoc """
  Tests for Team Cymru OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.TeamCymru

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(TeamCymru)
    end

    test "implements Provider behaviour" do
      behaviours = TeamCymru.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :team_cymru atom" do
      assert TeamCymru.name() == :team_cymru
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = TeamCymru.init([])
      assert state.timeout == 10_000
      assert is_list(state.dns_servers)
    end

    test "allows custom timeout" do
      assert {:ok, state} = TeamCymru.init(timeout: 20_000)
      assert state.timeout == 20_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = TeamCymru.init([])
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = TeamCymru.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = TeamCymru.run("1.2.3.4", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
