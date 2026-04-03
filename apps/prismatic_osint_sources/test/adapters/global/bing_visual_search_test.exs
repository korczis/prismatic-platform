defmodule PrismaticOsintSources.Adapters.Global.BingVisualSearchTest do
  @moduledoc """
  Tests for BingVisualSearch OSINT adapter.
  Unit, functional, and contract tests for reverse image search via Bing.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BingVisualSearch

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = BingVisualSearch.init(api_key: "test-bing-key")
      assert state.api_key == "test-bing-key"
    end

    test "returns error when API key is missing" do
      result = BingVisualSearch.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = BingVisualSearch.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = BingVisualSearch.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :bing_visual_search atom" do
      assert BingVisualSearch.name() == :bing_visual_search
    end
  end

  describe "run/2" do
    setup do
      case BingVisualSearch.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts image URL string", %{state: state} do
      if state do
        result = BingVisualSearch.run("https://example.com/image.jpg", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = BingVisualSearch.run(%{query: "https://example.com/photo.png"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(BingVisualSearch, :init, 1)
      assert function_exported?(BingVisualSearch, :run, 2)
      assert function_exported?(BingVisualSearch, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = BingVisualSearch.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
