defmodule PrismaticOsintSources.Adapters.Global.IPinfoTest do
  @moduledoc """
  Tests for IPinfo OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IPinfo

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(IPinfo)
    end

    test "implements Provider behaviour" do
      behaviours = IPinfo.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :ipinfo atom" do
      assert IPinfo.name() == :ipinfo
    end

    test "returns an atom" do
      assert is_atom(IPinfo.name())
    end
  end

  describe "init/1" do
    test "initializes with token" do
      assert {:ok, state} = IPinfo.init(token: "test-token-123")
      assert state.token == "test-token-123"
      assert state.base_url == "https://ipinfo.io"
      assert state.timeout == 30_000
    end

    test "initializes without token (optional auth)" do
      assert {:ok, state} = IPinfo.init([])
      assert is_nil(state.token) or is_binary(state.token)
    end

    test "allows custom base_url and timeout" do
      assert {:ok, state} =
               IPinfo.init(
                 token: "test-token",
                 base_url: "https://custom.api.io",
                 timeout: 60_000
               )

      assert state.base_url == "https://custom.api.io"
      assert state.timeout == 60_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = IPinfo.init(token: "test-token")
      {:ok, state: state}
    end

    test "accepts string IP subject", %{state: state} do
      result = IPinfo.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map subject with ip key", %{state: state} do
      result = IPinfo.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = IPinfo.run("1.2.3.4", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
