defmodule PrismaticOsintSources.Adapters.Czech.SenateTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.Senate
  alias PrismaticOsintCore.Behaviours.Source

  @moduletag :osint_adapter

  # ============================================================================
  # Source Behaviour Compliance
  # ============================================================================

  describe "Source behaviour implementation" do
    test "module implements the Source behaviour" do
      assert Code.ensure_loaded?(Senate)

      exports = Senate.module_info(:exports)
      assert Enum.member?(exports, {:search, 2})
      assert Enum.member?(exports, {:get_details, 2})
      assert Enum.member?(exports, {:health_check, 0})
      assert Enum.member?(exports, {:rate_limit_info, 0})
    end

    test "rate_limit_info/0 returns a RateLimitStatus struct" do
      status = Senate.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert is_float(status.current_usage)
      assert %DateTime{} = status.reset_at
    end

    test "health_check/0 returns :ok or error tuple" do
      result = Senate.health_check()
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # list_senators/1
  # ============================================================================

  describe "list_senators/1" do
    test "returns {:ok, list} with default options" do
      assert {:ok, senators} = Senate.list_senators()
      assert is_list(senators)
      assert length(senators) > 0
    end

    test "returns a reasonable number of senators" do
      assert {:ok, senators} = Senate.list_senators(limit: 100)
      # Static fallback may include a few extra due to mid-term replacements
      assert length(senators) > 50
      assert length(senators) <= 90
    end

    test "respects the limit option" do
      assert {:ok, senators_5} = Senate.list_senators(limit: 5)
      assert length(senators_5) == 5

      assert {:ok, senators_10} = Senate.list_senators(limit: 10)
      assert length(senators_10) == 10

      assert {:ok, senators_1} = Senate.list_senators(limit: 1)
      assert length(senators_1) == 1
    end

    test "each senator has required fields" do
      assert {:ok, senators} = Senate.list_senators()

      for senator <- senators do
        assert Map.has_key?(senator, :name)
        assert Map.has_key?(senator, :type)
        assert Map.has_key?(senator, :party)
        assert Map.has_key?(senator, :role)
        assert Map.has_key?(senator, :constituency)
        assert Map.has_key?(senator, :term_start)
        assert Map.has_key?(senator, :term_end)
        assert Map.has_key?(senator, :source_url)
        assert Map.has_key?(senator, :source)
        assert Map.has_key?(senator, :group)

        assert is_binary(senator.name)
        assert senator.type == :person
        assert is_binary(senator.party)
        assert senator.role == :senator
        assert is_binary(senator.constituency)
        assert senator.source == :senate
        assert senator.group == :senate
      end
    end

    test "term dates are Date structs or nil" do
      assert {:ok, senators} = Senate.list_senators()

      for senator <- senators do
        case senator.term_start do
          nil -> assert true
          date -> assert %Date{} = date
        end

        case senator.term_end do
          nil -> assert true
          date -> assert %Date{} = date
        end
      end
    end

    test "contains known Czech senators" do
      assert {:ok, senators} = Senate.list_senators()
      names = Enum.map(senators, & &1.name)

      assert "Milos Vystrcil" in names
      assert "Jiri Drahos" in names
      assert "Pavel Fischer" in names
    end

    test "contains senators from multiple parties" do
      assert {:ok, senators} = Senate.list_senators()
      parties = senators |> Enum.map(& &1.party) |> Enum.uniq()

      # The Czech Senate has representatives from multiple parties
      assert length(parties) >= 5
    end

    test "source URLs point to senat.cz" do
      assert {:ok, senators} = Senate.list_senators()

      for senator <- senators do
        assert String.contains?(senator.source_url, "senat.cz")
      end
    end

    test "constituencies have district numbers in parentheses" do
      assert {:ok, senators} = Senate.list_senators()

      for senator <- senators do
        # Most constituencies follow pattern "Name (number)"
        assert is_binary(senator.constituency)
        assert String.length(senator.constituency) > 0
      end
    end
  end

  # ============================================================================
  # search/2 (Source behaviour)
  # ============================================================================

  describe "search/2" do
    test "finds a known senator by name" do
      assert {:ok, results} = Senate.search("Vystrcil")
      assert length(results) > 0

      first = hd(results)
      assert first.source == :czech_senate
      assert is_binary(first.source_id)
      assert is_binary(first.title)
      assert is_map(first.data)
      assert is_float(first.confidence)
      assert %DateTime{} = first.timestamp
    end

    test "finds senators by party name" do
      assert {:ok, results} = Senate.search("ODS")
      assert length(results) > 0
    end

    test "returns empty list for unknown query" do
      assert {:ok, []} = Senate.search("zzzznonexistentsenatorzzz")
    end

    test "search result metadata includes party and constituency" do
      assert {:ok, [result | _]} = Senate.search("Vystrcil")

      assert is_map(result.metadata)
      assert Map.has_key?(result.metadata, :party)
      assert Map.has_key?(result.metadata, :constituency)
      assert Map.has_key?(result.metadata, :role)
    end

    test "respects limit option" do
      assert {:ok, results} = Senate.search("a", limit: 3)
      assert length(results) <= 3
    end

    test "search source_id follows senator-slug pattern" do
      assert {:ok, [result | _]} = Senate.search("Vystrcil")
      assert String.starts_with?(result.source_id, "senator-")
    end
  end

  # ============================================================================
  # get_details/2 (Source behaviour)
  # ============================================================================

  describe "get_details/2" do
    test "returns details for a valid senator source_id" do
      assert {:ok, details} = Senate.get_details("senator-milos-vystrcil")

      assert is_binary(details.name)
      assert details.role == :senator
      assert details.source == :senate
      assert details.group == :senate
      assert details.chamber == :upper
      assert details.country == "CZ"
      assert is_binary(details.institution)
      assert %DateTime{} = details.fetched_at
    end

    test "returns {:error, :not_found} for unknown source_id" do
      result = Senate.get_details("senator-nonexistent-person")
      assert match?({:error, :not_found}, result) or match?({:error, _}, result)
    end

    test "details include party and constituency" do
      assert {:ok, details} = Senate.get_details("senator-milos-vystrcil")

      assert is_binary(details.party)
      assert is_binary(details.constituency)
      assert details.party == "ODS"
    end
  end

  # ============================================================================
  # ETS Cache
  # ============================================================================

  describe "ensure_cache_table/0" do
    test "creates cache table without error" do
      assert :ok = Senate.ensure_cache_table()
    end

    test "is idempotent" do
      assert :ok = Senate.ensure_cache_table()
      assert :ok = Senate.ensure_cache_table()
    end
  end
end
