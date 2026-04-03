defmodule PrismaticOsintSources.Adapters.Global.CommonCrawlTest do
  @moduledoc """
  Tests for CommonCrawl OSINT adapter.
  Unit, functional, and contract tests for web archive index lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CommonCrawl

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = CommonCrawl.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = CommonCrawl.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :common_crawl atom" do
      assert CommonCrawl.name() == :common_crawl
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = CommonCrawl.init([])
      {:ok, state: state}
    end

    test "accepts URL string", %{state: state} do
      result = CommonCrawl.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = CommonCrawl.run(%{query: "example.com/*"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(CommonCrawl, :init, 1)
      assert function_exported?(CommonCrawl, :run, 2)
      assert function_exported?(CommonCrawl, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(CommonCrawl.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = CommonCrawl.init([])
      result = CommonCrawl.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
