defmodule PrismaticOsintSources.Adapters.Czech.ForbesCzTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.ForbesCz
  alias PrismaticOsintCore.Behaviours.Source

  @moduletag :osint_adapter

  # ============================================================================
  # Source Behaviour Compliance
  # ============================================================================

  describe "Source behaviour implementation" do
    test "module implements the Source behaviour" do
      assert Code.ensure_loaded?(ForbesCz)

      exports = ForbesCz.module_info(:exports)
      assert Enum.member?(exports, {:search, 2})
      assert Enum.member?(exports, {:get_details, 2})
      assert Enum.member?(exports, {:health_check, 0})
      assert Enum.member?(exports, {:rate_limit_info, 0})
    end

    test "rate_limit_info/0 returns a RateLimitStatus struct" do
      status = ForbesCz.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert status.limit == 60
      assert is_integer(status.remaining)
      assert status.remaining == 60
      assert is_float(status.current_usage)
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end

    test "health_check/0 returns :ok or error tuple" do
      result = ForbesCz.health_check()
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Static Fallback Data
  # ============================================================================

  describe "static_rich_list/0" do
    test "returns a non-empty list" do
      list = ForbesCz.static_rich_list()
      assert is_list(list)
      assert length(list) > 0
    end

    test "returns at least 50 entries" do
      list = ForbesCz.static_rich_list()
      assert length(list) >= 50
    end

    test "each entry has required fields" do
      for person <- ForbesCz.static_rich_list() do
        assert Map.has_key?(person, :name)
        assert Map.has_key?(person, :type)
        assert Map.has_key?(person, :rank)
        assert Map.has_key?(person, :wealth_czk)
        assert Map.has_key?(person, :companies)
        assert Map.has_key?(person, :source_url)
        assert Map.has_key?(person, :source)
        assert Map.has_key?(person, :group)

        assert is_binary(person.name)
        assert person.type == :person
        assert is_integer(person.rank)
        assert is_integer(person.wealth_czk)
        assert is_list(person.companies)
        assert is_binary(person.source_url)
        assert person.source == :forbes_cz
        assert person.group == :forbes
      end
    end

    test "ranks are sequential starting from 1" do
      list = ForbesCz.static_rich_list()
      ranks = Enum.map(list, & &1.rank)
      expected = Enum.to_list(1..length(list))
      assert ranks == expected
    end

    test "wealth values are positive integers in descending order" do
      list = ForbesCz.static_rich_list()
      wealth_values = Enum.map(list, & &1.wealth_czk)

      for w <- wealth_values do
        assert w > 0
      end

      # Wealth should be generally descending (by rank)
      first = hd(wealth_values)
      last = List.last(wealth_values)
      assert first > last
    end

    test "all entries have non-empty companies list" do
      for person <- ForbesCz.static_rich_list() do
        assert length(person.companies) > 0

        Enum.each(person.companies, fn company ->
          assert is_binary(company)
          assert String.length(company) > 0
        end)
      end
    end

    test "known Czech billionaires are present in the list" do
      names = ForbesCz.static_rich_list() |> Enum.map(& &1.name)

      assert "Karel Komarek" in names
      assert "Renata Kellnerova" in names
      assert "Daniel Kretinsky" in names
      assert "Andrej Babis" in names
      assert "Petr Kellner" in names
    end

    test "source URLs point to Forbes CZ domain" do
      for person <- ForbesCz.static_rich_list() do
        assert String.starts_with?(person.source_url, "https://forbes.cz/")
      end
    end
  end

  # ============================================================================
  # list_richest/1
  # ============================================================================

  describe "list_richest/1" do
    test "returns {:ok, list} with default options" do
      assert {:ok, list} = ForbesCz.list_richest()
      assert is_list(list)
      assert length(list) > 0
    end

    test "respects the limit option" do
      assert {:ok, list_5} = ForbesCz.list_richest(limit: 5)
      assert length(list_5) == 5

      assert {:ok, list_10} = ForbesCz.list_richest(limit: 10)
      assert length(list_10) == 10

      assert {:ok, list_1} = ForbesCz.list_richest(limit: 1)
      assert length(list_1) == 1
    end

    test "limit larger than dataset returns full dataset" do
      total = length(ForbesCz.static_rich_list())
      assert {:ok, list} = ForbesCz.list_richest(limit: 9999)
      assert length(list) == total
    end

    test "returned entries have correct structure" do
      assert {:ok, [first | _]} = ForbesCz.list_richest(limit: 1)

      assert is_binary(first.name)
      assert first.type == :person
      assert is_integer(first.rank)
      assert first.source == :forbes_cz
      assert first.group == :forbes
    end
  end

  # ============================================================================
  # search/2 (Source behaviour)
  # ============================================================================

  describe "search/2" do
    test "finds a known person by name" do
      assert {:ok, results} = ForbesCz.search("Komarek")
      assert length(results) > 0

      first = hd(results)
      assert first.source == :forbes_cz
      assert is_binary(first.source_id)
      assert is_binary(first.title)
      assert is_map(first.data)
      assert is_float(first.confidence)
      assert %DateTime{} = first.timestamp
    end

    test "finds person by company name" do
      assert {:ok, results} = ForbesCz.search("REDACTED Group")
      assert length(results) > 0
    end

    test "returns empty list for unknown query" do
      assert {:ok, []} = ForbesCz.search("zzzznonexistentpersonzzz")
    end

    test "search is case-insensitive" do
      assert {:ok, results_lower} = ForbesCz.search("babis")
      assert {:ok, results_upper} = ForbesCz.search("BABIS")
      assert length(results_lower) == length(results_upper)
    end

    test "respects limit option" do
      assert {:ok, results} = ForbesCz.search("a", limit: 2)
      assert length(results) <= 2
    end
  end

  # ============================================================================
  # get_details/2 (Source behaviour)
  # ============================================================================

  describe "get_details/2" do
    test "returns details for a valid slug" do
      assert {:ok, details} = ForbesCz.get_details("karel-komarek")

      assert details.source == :forbes_cz
      assert is_binary(details.source_id)
      assert is_binary(details.title)
      assert is_map(details.data)
      assert is_float(details.confidence)
      assert %DateTime{} = details.timestamp
      assert is_map(details.metadata)
      assert Map.has_key?(details.metadata, :rank)
      assert Map.has_key?(details.metadata, :wealth_czk)
    end

    test "returns {:error, :not_found} for unknown slug" do
      assert {:error, :not_found} = ForbesCz.get_details("nonexistent-person-slug")
    end
  end
end
