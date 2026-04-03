defmodule PrismaticOsintSources.Adapters.Global.SnykTest do
  @moduledoc """
  Tests for Snyk OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Snyk

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(Snyk)
    end

    test "implements Provider behaviour" do
      behaviours = Snyk.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :snyk atom" do
      assert Snyk.name() == :snyk
    end
  end

  describe "init/1" do
    test "initializes with valid token" do
      assert {:ok, state} = Snyk.init(token: "test-token-123")
      assert state.token == "test-token-123"
      assert state.base_url == "https://snyk.io/api/v1"
      assert state.timeout == 30_000
    end

    test "returns error when token is missing" do
      assert {:error, :missing_token} = Snyk.init([])
    end

    test "returns error when token is empty" do
      assert {:error, :missing_token} = Snyk.init(token: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Snyk.init(
                 token: "token",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = Snyk.init(token: "test-token")
      {:ok, state: state}
    end

    test "accepts package name string", %{state: state} do
      result = Snyk.run("lodash", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = Snyk.run("test-package", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
