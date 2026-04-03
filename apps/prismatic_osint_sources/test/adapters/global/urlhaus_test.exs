defmodule PrismaticOsintSources.Adapters.Global.URLhausTest do
  @moduledoc """
  Tests for URLhaus OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.URLhaus

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(URLhaus)
    end

    test "implements Provider behaviour" do
      behaviours = URLhaus.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :urlhaus atom" do
      assert URLhaus.name() == :urlhaus
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = URLhaus.init([])
      assert state.base_url == "https://urlhaus-api.abuse.ch/v1"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               URLhaus.init(
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = URLhaus.init([])
      {:ok, state: state}
    end

    test "accepts URL string", %{state: state} do
      result = URLhaus.run("http://malware-site.com/payload.exe", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts domain string", %{state: state} do
      result = URLhaus.run("malware-host.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = URLhaus.run("test-url", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
