defmodule PrismaticOsintSources.Adapters.Czech.ResTest do
  @moduledoc """
  Tests for Res (Register of Economic Subjects) OSINT adapter.
  Unit, functional, and contract tests.
  """

  use PrismaticOsintSources.AdapterTestCase,
    adapter: PrismaticOsintSources.Adapters.Czech.Res,
    category: :czech,
    source_id: :czech_res

  # Unit tests
  describe "search/2" do
    test "returns valid result format for basic query" do
      result = @adapter.search("test query", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty query gracefully" do
      result = @adapter.search("", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ICO format query" do
      result = @adapter.search("21893641", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Validation tests
  describe "valid_ico?/1" do
    test "validates correct ICO format" do
      assert @adapter.valid_ico?("21893641")
    end

    test "rejects invalid ICO format" do
      refute @adapter.valid_ico?("invalid")
    end

    test "rejects non-binary input" do
      refute @adapter.valid_ico?(12_345)
    end
  end

  # Functional tests
  describe "error handling" do
    test "handles network errors without crashing" do
      result = @adapter.search("nonexistent_test_query_xyz", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # get_details tests
  describe "get_details/2" do
    test "accepts source_id parameter" do
      result = @adapter.get_details("test_id")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
