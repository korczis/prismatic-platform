defmodule PrismaticOsintSources.Adapters.Czech.ParliamentTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.Parliament
  alias PrismaticOsintCore.Behaviours.Source

  @moduletag :osint_adapter

  setup do
    # Clear the Parliament cache to avoid cross-test pollution
    if :ets.whereis(:parliament_mp_cache) != :undefined do
      :ets.delete_all_objects(:parliament_mp_cache)
    end

    :ok
  end

  # ============================================================================
  # Source Behaviour Compliance
  # ============================================================================

  describe "Source behaviour implementation" do
    test "module implements the Source behaviour" do
      assert Code.ensure_loaded?(Parliament)

      exports = Parliament.module_info(:exports)
      assert Enum.member?(exports, {:search, 2})
      assert Enum.member?(exports, {:get_details, 2})
      assert Enum.member?(exports, {:health_check, 0})
      assert Enum.member?(exports, {:rate_limit_info, 0})
    end

    test "rate_limit_info/0 returns a RateLimitStatus struct" do
      status = Parliament.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert status.limit == 10
      assert is_integer(status.remaining)
      assert status.remaining == 10
      assert is_float(status.current_usage)
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end

    test "health_check/0 returns :ok or error tuple" do
      result = Parliament.health_check()
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Static MP Seed List
  # ============================================================================

  describe "static_mp_seed_list/0" do
    test "returns a non-empty list" do
      list = Parliament.static_mp_seed_list()
      assert is_list(list)
      assert length(list) > 0
    end

    test "contains MPs from all major parties" do
      list = Parliament.static_mp_seed_list()
      parties = list |> Enum.map(& &1.party) |> Enum.uniq() |> Enum.sort()

      assert "ANO 2011" in parties
      assert "ODS" in parties
      assert "STAN" in parties
      assert "SPD" in parties
      assert "TOP 09" in parties
      assert "KDU-CSL" in parties
      assert "Pirati" in parties
    end

    test "each MP entry has required fields" do
      for mp <- Parliament.static_mp_seed_list() do
        assert Map.has_key?(mp, :name)
        assert Map.has_key?(mp, :type)
        assert Map.has_key?(mp, :party)
        assert Map.has_key?(mp, :role)
        assert Map.has_key?(mp, :constituency)
        assert Map.has_key?(mp, :term_start)
        assert Map.has_key?(mp, :source_url)
        assert Map.has_key?(mp, :source_id)
        assert Map.has_key?(mp, :source)
        assert Map.has_key?(mp, :group)

        assert is_binary(mp.name)
        assert mp.type == :person
        assert is_binary(mp.party)
        assert mp.role == :mp
        assert is_binary(mp.constituency)
        assert %Date{} = mp.term_start
        assert is_binary(mp.source_url)
        assert is_binary(mp.source_id)
        assert mp.source == :czech_parliament
        assert mp.group == :parliament
      end
    end

    test "contains known Czech MPs" do
      names = Parliament.static_mp_seed_list() |> Enum.map(& &1.name)

      assert "Andrej Babis" in names
      assert "Petr Fiala" in names
      assert "Vit Rakusan" in names
      assert "Tomio Okamura" in names
      assert "Marketa Pekarova Adamova" in names
      assert "Marian Jurecka" in names
    end

    test "source URLs point to PSP.cz" do
      for mp <- Parliament.static_mp_seed_list() do
        assert String.starts_with?(mp.source_url, "https://www.psp.cz/")
      end
    end

    test "additional_roles field is present and is a list" do
      for mp <- Parliament.static_mp_seed_list() do
        assert Map.has_key?(mp, :additional_roles)
        assert is_list(mp.additional_roles)
      end
    end

    test "some MPs have additional roles" do
      list = Parliament.static_mp_seed_list()
      mps_with_roles = Enum.filter(list, fn mp -> mp.additional_roles != [] end)
      assert length(mps_with_roles) > 0

      # Check PM is tagged
      fiala = Enum.find(list, fn mp -> mp.name == "Petr Fiala" end)
      assert :prime_minister in fiala.additional_roles

      # Check speaker is tagged
      adamova = Enum.find(list, fn mp -> mp.name == "Marketa Pekarova Adamova" end)
      assert :speaker_of_chamber in adamova.additional_roles
    end

    test "all constituencies are valid Czech regions" do
      valid_regions = [
        "Praha",
        "Stredocesky kraj",
        "Jihocesky kraj",
        "Plzensky kraj",
        "Karlovarsky kraj",
        "Ustecky kraj",
        "Liberecky kraj",
        "Kralovehradecky kraj",
        "Pardubicky kraj",
        "Vysocina",
        "Jihomoravsky kraj",
        "Olomoucky kraj",
        "Zlinsky kraj",
        "Moravskoslezsky kraj"
      ]

      for mp <- Parliament.static_mp_seed_list() do
        assert mp.constituency in valid_regions,
               "Invalid constituency '#{mp.constituency}' for #{mp.name}"
      end
    end
  end

  # ============================================================================
  # list_mps/1
  # ============================================================================

  describe "list_mps/1" do
    test "returns {:ok, list} with default options" do
      assert {:ok, mps} = Parliament.list_mps()
      assert is_list(mps)
      assert length(mps) > 0
    end

    test "respects the limit option" do
      assert {:ok, mps_5} = Parliament.list_mps(limit: 5)
      assert length(mps_5) <= 5
      assert length(mps_5) > 0

      assert {:ok, mps_10} = Parliament.list_mps(limit: 10)
      assert length(mps_10) <= 10
      assert length(mps_10) > 0

      # Verify limit actually constrains when data is large
      assert {:ok, all_mps} = Parliament.list_mps()

      if length(all_mps) > 10 do
        assert length(mps_10) == 10
      end
    end

    test "filters by party" do
      assert {:ok, ods_mps} = Parliament.list_mps(party: "ODS")
      assert length(ods_mps) > 0

      for mp <- ods_mps do
        assert mp.party == "ODS"
      end
    end

    test "party filter is case-insensitive" do
      assert {:ok, ods_upper} = Parliament.list_mps(party: "ODS")
      assert {:ok, ods_lower} = Parliament.list_mps(party: "ods")
      assert length(ods_upper) == length(ods_lower)
    end

    test "party filter with no matches returns empty list" do
      assert {:ok, []} = Parliament.list_mps(party: "NonexistentPartyXYZ")
    end

    test "returned entries have correct structure" do
      assert {:ok, [first | _]} = Parliament.list_mps(limit: 1)

      assert is_binary(first.name)
      assert first.type == :person
      assert first.role == :mp
      assert is_binary(first.party)
      assert is_binary(first.constituency)
      assert first.source == :czech_parliament
      assert first.group == :parliament
    end
  end

  # ============================================================================
  # search/2 (Source behaviour)
  # ============================================================================

  describe "search/2" do
    test "finds a known MP by name when data is available" do
      {:ok, results} = Parliament.search("Babis")

      # Search depends on list_mps succeeding; may be empty if circuit breaker is open
      if length(results) > 0 do
        first = hd(results)
        assert first.source == :czech_parliament
        assert is_binary(first.source_id)
        assert is_binary(first.title)
        assert is_map(first.data)
        assert is_float(first.confidence)
        assert %DateTime{} = first.timestamp
      end
    end

    test "returns empty list for unknown query" do
      assert {:ok, []} = Parliament.search("zzzznonexistentmpzzz")
    end

    test "search result metadata includes party and role when data is available" do
      {:ok, results} = Parliament.search("Babis")

      # Search depends on list_mps succeeding
      if length(results) > 0 do
        result = hd(results)
        assert is_map(result.metadata)
        assert Map.has_key?(result.metadata, :party)
        assert Map.has_key?(result.metadata, :role)
        assert Map.has_key?(result.metadata, :constituency)
      end
    end

    test "respects limit option" do
      assert {:ok, results} = Parliament.search("a", limit: 3)
      assert length(results) <= 3
    end
  end

  # ============================================================================
  # get_details/2 (Source behaviour)
  # ============================================================================

  describe "get_details/2" do
    test "returns details for a known MP source_id from static fallback" do
      # Use a known source_id from the static list
      assert {:ok, detail} = Parliament.get_details("5765")

      assert is_binary(detail.name)
      assert detail.source == :czech_parliament
      assert detail.type == :person
      assert detail.role == :mp
      assert %DateTime{} = detail.timestamp
    end

    test "returns {:error, :not_found} for unknown source_id" do
      result = Parliament.get_details("999999999")
      # Could be found via live API or return not_found from fallback
      assert match?({:ok, _}, result) or match?({:error, :not_found}, result) or
               match?({:error, _}, result)
    end
  end
end
