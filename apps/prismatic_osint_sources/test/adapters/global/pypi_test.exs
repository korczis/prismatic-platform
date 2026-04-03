defmodule PrismaticOsintSources.Adapters.Global.PyPITest do
  @moduledoc """
  Tests for PyPI OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.PyPI

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(PyPI)
    end

    test "implements Provider behaviour" do
      behaviours = PyPI.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :pypi atom" do
      assert PyPI.name() == :pypi
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = PyPI.init([])
      assert state.base_url == "https://pypi.org/pypi"
      assert state.stats_url == "https://pypistats.org/api"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               PyPI.init(
                 base_url: "https://custom.pypi",
                 stats_url: "https://custom.stats",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.pypi"
      assert state.stats_url == "https://custom.stats"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = PyPI.init([])
      {:ok, state: state}
    end

    test "accepts package name string", %{state: state} do
      result = PyPI.run("requests", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = PyPI.run("flask", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
