defmodule Prismatic.AdrTest do
  use ExUnit.Case, async: true
  doctest Prismatic.ADR

  alias Prismatic.ADR

  describe "list_adrs/1" do
    test "returns a list (may be empty if no ADRs exist)" do
      result = ADR.list_adrs()
      assert is_list(result)
    end

    test "accepts filter options without error" do
      result = ADR.list_adrs(status: :accepted, limit: 5)
      assert is_list(result)
    end
  end

  describe "next_adr_number/0" do
    test "returns a positive integer" do
      number = ADR.next_adr_number()
      assert is_integer(number)
      assert number >= 1
    end
  end

  describe "get_adr/1" do
    test "returns nil for non-existent ID" do
      assert is_nil(ADR.get_adr(Ecto.UUID.generate()))
    end
  end

  describe "get_adr_by_number/1" do
    test "returns nil for non-existent number" do
      assert is_nil(ADR.get_adr_by_number(999_999))
    end
  end

  describe "get_adr_statistics/0" do
    test "returns map with expected keys" do
      stats = ADR.get_adr_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :total)
      assert Map.has_key?(stats, :by_status)
      assert Map.has_key?(stats, :by_category)
      assert Map.has_key?(stats, :by_impact)
      assert Map.has_key?(stats, :completeness_avg)
    end
  end

  describe "search_adrs/2" do
    test "returns a list for any query" do
      result = ADR.search_adrs("nonexistent_search_term_xyz")
      assert is_list(result)
      assert result == []
    end
  end
end
