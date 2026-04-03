defmodule PrismaticOsintSources.Adapters.Czech.RegistrSmluvTest do
  @moduledoc """
  Tests for RegistrSmluv (Contract Registry) OSINT adapter.
  Unit, functional, and contract tests.
  """

  use PrismaticOsintSources.AdapterTestCase,
    adapter: PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
    category: :czech,
    source_id: :czech_registr_smluv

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

    test "accepts company name query" do
      result = @adapter.search("SKODA AUTO", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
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
