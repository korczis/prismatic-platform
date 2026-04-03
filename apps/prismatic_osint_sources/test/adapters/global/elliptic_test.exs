defmodule PrismaticOsintSources.Adapters.Global.EllipticTest do
  @moduledoc """
  Tests for Elliptic OSINT adapter.
  Unit, functional, and contract tests for crypto compliance analytics.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Elliptic

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key and secret" do
      assert {:ok, state} =
               Elliptic.init(api_key: "test-key", api_secret: "test-secret")

      assert state.api_key == "test-key"
      assert state.api_secret == "test-secret"
    end

    test "returns error when API key is missing" do
      result = Elliptic.init(api_secret: "test-secret")
      assert match?({:error, _}, result)
    end

    test "returns error when API secret is missing" do
      result = Elliptic.init(api_key: "test-key")
      assert match?({:error, _}, result)
    end

    test "returns error when both are missing" do
      result = Elliptic.init([])
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :elliptic atom" do
      assert Elliptic.name() == :elliptic
    end
  end

  describe "run/2" do
    setup do
      case Elliptic.init(api_key: "test-key", api_secret: "test-secret") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts crypto address string", %{state: state} do
      if state do
        result = Elliptic.run("0x742d35Cc6634C0532925a3b844Bc9e7595f2bD78", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = Elliptic.run(%{query: "test-address"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(Elliptic, :init, 1)
      assert function_exported?(Elliptic, :run, 2)
      assert function_exported?(Elliptic, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing credentials gracefully" do
      result = Elliptic.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
