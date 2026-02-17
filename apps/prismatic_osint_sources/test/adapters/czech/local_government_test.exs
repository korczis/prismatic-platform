defmodule PrismaticOsintSources.Adapters.Czech.LocalGovernmentTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.LocalGovernment
  alias PrismaticOsintCore.Behaviours.Source

  @moduletag :osint_adapter

  # ============================================================================
  # Source Behaviour Compliance
  # ============================================================================

  describe "Source behaviour implementation" do
    test "module implements the Source behaviour" do
      assert Code.ensure_loaded?(LocalGovernment)

      exports = LocalGovernment.module_info(:exports)
      assert Enum.member?(exports, {:search, 2})
      assert Enum.member?(exports, {:get_details, 2})
      assert Enum.member?(exports, {:health_check, 0})
      assert Enum.member?(exports, {:rate_limit_info, 0})
    end

    test "rate_limit_info/0 returns a RateLimitStatus struct" do
      status = LocalGovernment.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert is_float(status.current_usage)
      assert %DateTime{} = status.reset_at
    end

    test "health_check/0 returns :ok (static data always available)" do
      assert :ok = LocalGovernment.health_check()
    end
  end

  # ============================================================================
  # list_officials/1
  # ============================================================================

  describe "list_officials/1" do
    test "returns {:ok, list} with default options" do
      assert {:ok, officials} = LocalGovernment.list_officials()
      assert is_list(officials)
      assert length(officials) > 0
    end

    test "returns both hejtmani and primatori" do
      assert {:ok, officials} = LocalGovernment.list_officials()
      roles = officials |> Enum.map(& &1.role) |> Enum.uniq() |> Enum.sort()
      assert :hejtman in roles
      assert :primator in roles
    end

    test "filters by role :hejtman" do
      assert {:ok, officials} = LocalGovernment.list_officials(role: :hejtman)
      assert length(officials) > 0

      for official <- officials do
        assert official.role == :hejtman
      end
    end

    test "filters by role :primator" do
      assert {:ok, officials} = LocalGovernment.list_officials(role: :primator)
      assert length(officials) > 0

      for official <- officials do
        assert official.role == :primator
      end
    end

    test "respects the limit option" do
      assert {:ok, officials_3} = LocalGovernment.list_officials(limit: 3)
      assert length(officials_3) == 3
    end

    test "limit of 0 returns all officials" do
      assert {:ok, officials} = LocalGovernment.list_officials(limit: 0)
      assert length(officials) == LocalGovernment.count()
    end

    test "each official has required fields" do
      assert {:ok, officials} = LocalGovernment.list_officials()

      for official <- officials do
        assert Map.has_key?(official, :name)
        assert Map.has_key?(official, :type)
        assert Map.has_key?(official, :role)
        assert Map.has_key?(official, :region)
        assert Map.has_key?(official, :party)
        assert Map.has_key?(official, :term_start)
        assert Map.has_key?(official, :source)
        assert Map.has_key?(official, :group)
        assert Map.has_key?(official, :slug)

        assert is_binary(official.name)
        assert official.type == :person
        assert official.role in [:hejtman, :primator]
        assert is_binary(official.region)
        assert is_binary(official.party)
        assert %Date{} = official.term_start
        assert official.source == :local_government
        assert official.group == :local_gov
        assert is_binary(official.slug)
      end
    end
  end

  # ============================================================================
  # list_hejtmani/1
  # ============================================================================

  describe "list_hejtmani/1" do
    test "returns exactly 13 hejtmani (Czech Republic has 13 regions)" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani()
      assert length(hejtmani) == 13
    end

    test "all entries are hejtmani" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani()

      for h <- hejtmani do
        assert h.role == :hejtman
      end
    end

    test "hejtmani_count/0 returns 13" do
      assert LocalGovernment.hejtmani_count() == 13
    end

    test "each hejtman has a region_code" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani()

      for h <- hejtmani do
        assert Map.has_key?(h, :region_code)
        assert is_binary(h.region_code)
        assert String.starts_with?(h.region_code, "CZ")
      end
    end

    test "all 13 Czech regions are covered" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani()
      regions = Enum.map(hejtmani, & &1.region) |> Enum.sort()

      expected_regions =
        [
          "Jihocesky kraj",
          "Jihomoravsky kraj",
          "Karlovarsky kraj",
          "Kralovehradecky kraj",
          "Kraj Vysocina",
          "Liberecky kraj",
          "Moravskoslezsky kraj",
          "Olomoucky kraj",
          "Pardubicky kraj",
          "Plzensky kraj",
          "Stredocesky kraj",
          "Ustecky kraj",
          "Zlinsky kraj"
        ]
        |> Enum.sort()

      assert regions == expected_regions
    end

    test "respects the limit option" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani(limit: 5)
      assert length(hejtmani) == 5
    end

    test "contains known hejtmani" do
      assert {:ok, hejtmani} = LocalGovernment.list_hejtmani()
      names = Enum.map(hejtmani, & &1.name)

      assert "Martin Kuba" in names
      assert "Jan Grolich" in names
    end
  end

  # ============================================================================
  # list_primatori/1
  # ============================================================================

  describe "list_primatori/1" do
    test "returns a non-empty list of primatori" do
      assert {:ok, primatori} = LocalGovernment.list_primatori()
      assert length(primatori) > 0
    end

    test "primatori_count/0 matches actual list length" do
      assert {:ok, primatori} = LocalGovernment.list_primatori()
      assert LocalGovernment.primatori_count() == length(primatori)
    end

    test "all entries are primatori" do
      assert {:ok, primatori} = LocalGovernment.list_primatori()

      for p <- primatori do
        assert p.role == :primator
      end
    end

    test "each primator has a city field" do
      assert {:ok, primatori} = LocalGovernment.list_primatori()

      for p <- primatori do
        assert Map.has_key?(p, :city)
        assert is_binary(p.city)
        assert String.length(p.city) > 0
      end
    end

    test "includes Prague primator" do
      assert {:ok, primatori} = LocalGovernment.list_primatori()
      cities = Enum.map(primatori, & &1.city)
      assert "Praha" in cities
    end

    test "respects the limit option" do
      assert {:ok, primatori} = LocalGovernment.list_primatori(limit: 3)
      assert length(primatori) == 3
    end
  end

  # ============================================================================
  # count/0 and related
  # ============================================================================

  describe "count functions" do
    test "count/0 equals hejtmani_count + primatori_count" do
      assert LocalGovernment.count() ==
               LocalGovernment.hejtmani_count() + LocalGovernment.primatori_count()
    end

    test "count/0 is positive" do
      assert LocalGovernment.count() > 0
    end
  end

  # ============================================================================
  # search/2 (Source behaviour)
  # ============================================================================

  describe "search/2" do
    test "finds an official by name" do
      assert {:ok, results} = LocalGovernment.search("Kuba")
      assert length(results) > 0

      first = hd(results)
      assert first.source == :czech_local_government
      assert is_binary(first.source_id)
      assert is_binary(first.title)
      assert is_map(first.data)
      assert is_float(first.confidence)
      assert %DateTime{} = first.timestamp
    end

    test "finds officials by city" do
      assert {:ok, results} = LocalGovernment.search("Brno")
      assert length(results) > 0
    end

    test "finds officials by party" do
      assert {:ok, results} = LocalGovernment.search("ODS")
      assert length(results) > 0
    end

    test "returns empty list for unknown query" do
      assert {:ok, []} = LocalGovernment.search("zzzznonexistentzzz")
    end

    test "returns {:error, :empty_query} for empty string" do
      assert {:error, :empty_query} = LocalGovernment.search("")
    end

    test "returns {:error, :empty_query} for whitespace-only string" do
      assert {:error, :empty_query} = LocalGovernment.search("   ")
    end

    test "search result metadata includes role, party, region, city" do
      assert {:ok, [result | _]} = LocalGovernment.search("Kuba")

      assert is_map(result.metadata)
      assert Map.has_key?(result.metadata, :role)
      assert Map.has_key?(result.metadata, :party)
      assert Map.has_key?(result.metadata, :region)
      assert Map.has_key?(result.metadata, :city)
    end

    test "respects limit option" do
      assert {:ok, results} = LocalGovernment.search("a", limit: 2)
      assert length(results) <= 2
    end
  end

  # ============================================================================
  # get_details/2 (Source behaviour)
  # ============================================================================

  describe "get_details/2" do
    test "returns details for a valid slug" do
      assert {:ok, details} = LocalGovernment.get_details("martin-kuba")

      assert details.name == "Martin Kuba"
      assert details.role == :hejtman
      assert is_binary(details.role_description)
      assert details.region == "Jihocesky kraj"
      assert details.party == "ODS"
      assert details.source == :local_government
      assert details.group == :local_gov
      assert details.data_quality == :curated
      assert %DateTime{} = details.fetched_at
    end

    test "returns {:error, :not_found} for unknown slug" do
      assert {:error, :not_found} = LocalGovernment.get_details("nonexistent-slug")
    end

    test "details for a primator include city" do
      assert {:ok, details} = LocalGovernment.get_details("bohuslav-svoboda")

      assert details.role == :primator
      assert details.city == "Praha"
      assert String.contains?(details.role_description, "Primator")
    end

    test "details for a hejtman include region" do
      assert {:ok, details} = LocalGovernment.get_details("martin-kuba")

      assert details.role == :hejtman
      assert String.contains?(details.role_description, "Hejtman")
      assert String.contains?(details.role_description, "Jihocesky kraj")
    end
  end

  # ============================================================================
  # find_by_party/1 and find_by_region/1 and find_by_city/1
  # ============================================================================

  describe "find_by_party/1" do
    test "finds officials by party name" do
      assert {:ok, results} = LocalGovernment.find_by_party("ODS")
      assert length(results) > 0

      for official <- results do
        assert String.upcase(official.party) == "ODS"
      end
    end

    test "returns empty list for non-existent party" do
      assert {:ok, []} = LocalGovernment.find_by_party("NonexistentParty")
    end
  end

  describe "find_by_region/1" do
    test "finds officials by region" do
      assert {:ok, results} = LocalGovernment.find_by_region("Jihomoravsky kraj")
      assert length(results) > 0
    end

    test "returns empty list for non-existent region" do
      assert {:ok, []} = LocalGovernment.find_by_region("Nonexistent Region")
    end
  end

  describe "find_by_city/1" do
    test "finds officials by city" do
      assert {:ok, results} = LocalGovernment.find_by_city("Brno")
      assert length(results) > 0
    end

    test "returns empty list for non-existent city" do
      assert {:ok, []} = LocalGovernment.find_by_city("Nonexistent City")
    end
  end

  # ============================================================================
  # seed_file_path/0
  # ============================================================================

  describe "seed_file_path/0" do
    test "returns a string path" do
      path = LocalGovernment.seed_file_path()
      assert is_binary(path)
      assert String.ends_with?(path, ".json")
    end
  end

  # ============================================================================
  # ETS Cache
  # ============================================================================

  describe "ensure_cache_table/0" do
    test "creates cache table without error" do
      assert :ok = LocalGovernment.ensure_cache_table()
    end

    test "is idempotent" do
      assert :ok = LocalGovernment.ensure_cache_table()
      assert :ok = LocalGovernment.ensure_cache_table()
    end
  end
end
