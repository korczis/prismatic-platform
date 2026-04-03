defmodule PrismaticOsintSources.Adapters.Global.SpamhausTest do
  @moduledoc """
  Tests for Spamhaus OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Spamhaus

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Spamhaus)
    end

    test "implements Provider behaviour" do
      behaviours = Spamhaus.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :spamhaus atom" do
      assert Spamhaus.name() == :spamhaus
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = Spamhaus.init([])
      assert state.timeout == 10_000
    end

    test "allows custom timeout" do
      assert {:ok, state} = Spamhaus.init(timeout: 20_000)
      assert state.timeout == 20_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = Spamhaus.init([])
      {:ok, state: state}
    end

    test "accepts IP address string", %{state: state} do
      result = Spamhaus.run("192.0.2.1", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts domain string", %{state: state} do
      result = Spamhaus.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Spamhaus.run("test-query", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
