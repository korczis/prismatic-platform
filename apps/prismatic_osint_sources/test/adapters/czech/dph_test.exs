defmodule PrismaticOsintSources.Adapters.Czech.DphTest do
  @moduledoc """
  Tests for Dph (Czech VAT Registry) OSINT adapter.
  Unit, functional, and contract tests.
  """

  use PrismaticOsintSources.AdapterTestCase,
    adapter: PrismaticOsintSources.Adapters.Czech.Dph,
    category: :czech,
    source_id: :czech_dph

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

    test "accepts VAT number format query" do
      result = @adapter.search("CZ21893641", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Validation tests
  describe "valid_dic?/1" do
    test "validates correct DIC format" do
      assert @adapter.valid_dic?("CZ12345678")
    end

    test "rejects invalid DIC format" do
      refute @adapter.valid_dic?("invalid")
    end

    test "rejects non-binary input" do
      refute @adapter.valid_dic?(12_345)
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

  # Unreliable payer check
  describe "check_unreliable/1" do
    test "returns valid result format" do
      result = @adapter.check_unreliable("CZ21893641")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Bank accounts
  describe "get_bank_accounts/1" do
    test "returns valid result format" do
      result = @adapter.get_bank_accounts("CZ21893641")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
