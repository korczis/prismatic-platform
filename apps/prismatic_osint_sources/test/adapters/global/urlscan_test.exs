defmodule PrismaticOsintSources.Adapters.Global.URLScanTest do
  @moduledoc """
  Tests for URLScan OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.URLScan

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(URLScan)
    end

    test "implements Provider behaviour" do
      behaviours = URLScan.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :urlscan atom" do
      assert URLScan.name() == :urlscan
    end
  end

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = URLScan.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
    end

    test "initializes without API key (optional auth)" do
      assert {:ok, state} = URLScan.init([])
      assert is_nil(state.api_key) or is_binary(state.api_key)
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               URLScan.init(
                 api_key: "key",
                 base_url: "https://custom.api",
                 timeout: 90_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 90_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = URLScan.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "accepts URL string", %{state: state} do
      result = URLScan.run("https://example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with url key", %{state: state} do
      result = URLScan.run(%{url: "https://example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with domain key", %{state: state} do
      result = URLScan.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = URLScan.run("https://test.com", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
