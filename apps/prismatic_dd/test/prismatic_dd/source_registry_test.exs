defmodule PrismaticDd.SourceRegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.SourceRegistry

  # Known source IDs for deterministic assertions
  @all_known_ids [
    "ares",
    "or_registry",
    "isir",
    "infodeska",
    "registr_smluv",
    "hlidac_statu",
    "rzp",
    "cnb",
    "dph",
    "cedr",
    "verejne_zakazky",
    "court_cases",
    "executors"
  ]

  @company_only_ids [
    "ares",
    "or_registry",
    "registr_smluv",
    "hlidac_statu",
    "rzp",
    "cnb",
    "dph",
    "cedr",
    "verejne_zakazky"
  ]

  @person_only_ids ["executors"]

  @both_person_and_company_ids ["isir", "infodeska", "court_cases"]

  @known_categories [
    "Business Registry",
    "Insolvency",
    "Court Bulletins",
    "Contracts",
    "Government Watch",
    "Trade Register",
    "Financial",
    "Tax",
    "Subsidies",
    "Public Procurement",
    "Legal"
  ]

  # ---------------------------------------------------------------------------
  # all_sources/0
  # ---------------------------------------------------------------------------
  describe "all_sources/0" do
    test "returns a non-empty list" do
      sources = SourceRegistry.all_sources()
      assert is_list(sources)
      assert length(sources) > 0
    end

    test "returns exactly 13 registered sources" do
      assert length(SourceRegistry.all_sources()) == 13
    end

    test "each source has all required fields with correct types" do
      for source <- SourceRegistry.all_sources() do
        assert is_atom(source.module), "module must be an atom, got: #{inspect(source.module)}"
        assert is_binary(source.id), "id must be a string, got: #{inspect(source.id)}"
        assert is_binary(source.name), "name must be a string, got: #{inspect(source.name)}"
        assert is_binary(source.category), "category must be a string, got: #{inspect(source.category)}"
        assert is_atom(source.region), "region must be an atom, got: #{inspect(source.region)}"
        assert is_list(source.target_types), "target_types must be a list, got: #{inspect(source.target_types)}"
        assert length(source.target_types) > 0, "target_types must not be empty for #{source.id}"
        assert is_binary(source.description), "description must be a string, got: #{inspect(source.description)}"
      end
    end

    test "all sources have exactly 7 keys" do
      expected_keys = MapSet.new([:module, :id, :name, :category, :region, :target_types, :description])

      for source <- SourceRegistry.all_sources() do
        actual_keys = source |> Map.keys() |> MapSet.new()
        assert actual_keys == expected_keys, "Source #{source.id} has unexpected keys: #{inspect(MapSet.difference(actual_keys, expected_keys))}"
      end
    end

    test "all source IDs are unique" do
      ids = Enum.map(SourceRegistry.all_sources(), & &1.id)
      assert ids == Enum.uniq(ids), "Duplicate IDs found: #{inspect(ids -- Enum.uniq(ids))}"
    end

    test "all source modules are unique" do
      modules = Enum.map(SourceRegistry.all_sources(), & &1.module)
      assert modules == Enum.uniq(modules), "Duplicate modules found"
    end

    test "all source names are unique" do
      names = Enum.map(SourceRegistry.all_sources(), & &1.name)
      assert names == Enum.uniq(names), "Duplicate names found"
    end

    test "all sources are in the czech region" do
      for source <- SourceRegistry.all_sources() do
        assert source.region == :czech, "Expected :czech region for #{source.id}, got #{source.region}"
      end
    end

    test "all target_types contain only known atoms" do
      known_types = MapSet.new([:company, :person])

      for source <- SourceRegistry.all_sources() do
        for t <- source.target_types do
          assert MapSet.member?(known_types, t),
            "Unknown target type #{inspect(t)} in source #{source.id}"
        end
      end
    end

    test "all source descriptions are non-empty strings" do
      for source <- SourceRegistry.all_sources() do
        assert String.length(source.description) > 0,
          "Description must not be empty for #{source.id}"
      end
    end

    test "all source IDs are lowercase snake_case" do
      for source <- SourceRegistry.all_sources() do
        assert source.id =~ ~r/^[a-z][a-z0-9_]*$/,
          "Source ID #{inspect(source.id)} is not lowercase snake_case"
      end
    end

    test "contains all expected source IDs" do
      actual_ids = SourceRegistry.all_sources() |> Enum.map(& &1.id) |> Enum.sort()
      expected_ids = Enum.sort(@all_known_ids)
      assert actual_ids == expected_ids
    end

    test "returns the same list on repeated calls (deterministic)" do
      first = SourceRegistry.all_sources()
      second = SourceRegistry.all_sources()
      assert first == second
    end
  end

  # ---------------------------------------------------------------------------
  # sources_for/1
  # ---------------------------------------------------------------------------
  describe "sources_for/1" do
    test "returns sources for :company target type" do
      sources = SourceRegistry.sources_for(:company)
      assert is_list(sources)
      assert length(sources) > 0
    end

    test "all returned company sources include :company in target_types" do
      for source <- SourceRegistry.sources_for(:company) do
        assert :company in source.target_types,
          "Source #{source.id} returned for :company but does not list :company in target_types"
      end
    end

    test "returns sources for :person target type" do
      sources = SourceRegistry.sources_for(:person)
      assert is_list(sources)
      assert length(sources) > 0
    end

    test "all returned person sources include :person in target_types" do
      for source <- SourceRegistry.sources_for(:person) do
        assert :person in source.target_types,
          "Source #{source.id} returned for :person but does not list :person in target_types"
      end
    end

    test "returns exactly 12 sources for :company" do
      # 9 company-only + 3 both (isir, infodeska, court_cases)
      assert length(SourceRegistry.sources_for(:company)) == 12
    end

    test "returns exactly 4 sources for :person" do
      # 1 person-only (executors) + 3 both (isir, infodeska, court_cases)
      assert length(SourceRegistry.sources_for(:person)) == 4
    end

    test "company sources include all company-only IDs" do
      company_ids = SourceRegistry.sources_for(:company) |> Enum.map(& &1.id) |> MapSet.new()

      for id <- @company_only_ids do
        assert MapSet.member?(company_ids, id), "Expected #{id} in company sources"
      end
    end

    test "person sources include all person-only IDs" do
      person_ids = SourceRegistry.sources_for(:person) |> Enum.map(& &1.id) |> MapSet.new()

      for id <- @person_only_ids do
        assert MapSet.member?(person_ids, id), "Expected #{id} in person sources"
      end
    end

    test "shared sources appear in both :company and :person results" do
      company_ids = SourceRegistry.sources_for(:company) |> Enum.map(& &1.id) |> MapSet.new()
      person_ids = SourceRegistry.sources_for(:person) |> Enum.map(& &1.id) |> MapSet.new()

      for id <- @both_person_and_company_ids do
        assert MapSet.member?(company_ids, id), "Expected #{id} in company sources"
        assert MapSet.member?(person_ids, id), "Expected #{id} in person sources"
      end
    end

    test "returns empty list for unknown target type" do
      assert SourceRegistry.sources_for(:bitcoin) == []
      assert SourceRegistry.sources_for(:domain) == []
      assert SourceRegistry.sources_for(:ip_address) == []
    end

    test "returns empty list for nil-like atoms" do
      assert SourceRegistry.sources_for(:unknown) == []
    end

    test "person-only sources do not appear in company results" do
      company_ids = SourceRegistry.sources_for(:company) |> Enum.map(& &1.id) |> MapSet.new()

      for id <- @person_only_ids do
        refute MapSet.member?(company_ids, id), "#{id} should not be in company sources"
      end
    end

    test "company-only sources do not appear in person results" do
      person_ids = SourceRegistry.sources_for(:person) |> Enum.map(& &1.id) |> MapSet.new()

      for id <- @company_only_ids do
        refute MapSet.member?(person_ids, id), "#{id} should not be in person sources"
      end
    end

    test "union of company and person sources covers all sources" do
      company_ids = SourceRegistry.sources_for(:company) |> Enum.map(& &1.id) |> MapSet.new()
      person_ids = SourceRegistry.sources_for(:person) |> Enum.map(& &1.id) |> MapSet.new()
      all_ids = SourceRegistry.all_sources() |> Enum.map(& &1.id) |> MapSet.new()

      union = MapSet.union(company_ids, person_ids)
      assert union == all_ids, "Some sources not covered by company+person: #{inspect(MapSet.difference(all_ids, union))}"
    end

    test "returned entries are valid source_entry maps" do
      for source <- SourceRegistry.sources_for(:company) do
        assert Map.has_key?(source, :module)
        assert Map.has_key?(source, :id)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :category)
        assert Map.has_key?(source, :region)
        assert Map.has_key?(source, :target_types)
        assert Map.has_key?(source, :description)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # source_modules_for/1
  # ---------------------------------------------------------------------------
  describe "source_modules_for/1" do
    test "returns module atoms for :company" do
      modules = SourceRegistry.source_modules_for(:company)
      assert is_list(modules)
      assert length(modules) > 0
      assert Enum.all?(modules, &is_atom/1)
    end

    test "returns module atoms for :person" do
      modules = SourceRegistry.source_modules_for(:person)
      assert is_list(modules)
      assert length(modules) > 0
      assert Enum.all?(modules, &is_atom/1)
    end

    test "module count matches sources_for count for :company" do
      assert length(SourceRegistry.source_modules_for(:company)) ==
               length(SourceRegistry.sources_for(:company))
    end

    test "module count matches sources_for count for :person" do
      assert length(SourceRegistry.source_modules_for(:person)) ==
               length(SourceRegistry.sources_for(:person))
    end

    test "returns empty list for unknown target type" do
      assert SourceRegistry.source_modules_for(:bitcoin) == []
    end

    test "contains specific known modules for :company" do
      modules = SourceRegistry.source_modules_for(:company)
      assert PrismaticOsintSources.Adapters.Czech.Ares in modules
      assert PrismaticOsintSources.Adapters.Czech.OrRegistry in modules
      assert PrismaticOsintSources.Adapters.Czech.Cnb in modules
    end

    test "contains specific known modules for :person" do
      modules = SourceRegistry.source_modules_for(:person)
      assert PrismaticOsintSources.Adapters.Czech.Executors in modules
      assert PrismaticOsintSources.Adapters.Czech.Isir in modules
      assert PrismaticOsintSources.Adapters.Czech.CourtCases in modules
    end

    test "modules correspond exactly to sources_for entries" do
      sources = SourceRegistry.sources_for(:company)
      expected_modules = Enum.map(sources, & &1.module)
      actual_modules = SourceRegistry.source_modules_for(:company)
      assert actual_modules == expected_modules
    end

    test "all returned modules are unique" do
      modules = SourceRegistry.source_modules_for(:company)
      assert modules == Enum.uniq(modules)
    end
  end

  # ---------------------------------------------------------------------------
  # sources_grouped_by_category/1
  # ---------------------------------------------------------------------------
  describe "sources_grouped_by_category/1" do
    test "returns a map grouped by category string keys" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)
      assert is_map(grouped)
      assert map_size(grouped) > 0

      for {category, sources} <- grouped do
        assert is_binary(category)
        assert is_list(sources)
        assert length(sources) > 0
      end
    end

    test "all sources in each group belong to that category" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)

      for {category, sources} <- grouped do
        for source <- sources do
          assert source.category == category,
            "Source #{source.id} has category #{source.category} but is grouped under #{category}"
        end
      end
    end

    test "all sources in groups include the target type" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)

      for {_category, sources} <- grouped do
        for source <- sources do
          assert :company in source.target_types
        end
      end
    end

    test "total source count matches sources_for count for :company" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)
      total = grouped |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
      assert total == length(SourceRegistry.sources_for(:company))
    end

    test "total source count matches sources_for count for :person" do
      grouped = SourceRegistry.sources_grouped_by_category(:person)
      total = grouped |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
      assert total == length(SourceRegistry.sources_for(:person))
    end

    test "Business Registry category contains ares and or_registry for :company" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)
      biz_ids = grouped["Business Registry"] |> Enum.map(& &1.id)
      assert "ares" in biz_ids
      assert "or_registry" in biz_ids
    end

    test "Legal category exists for :person" do
      grouped = SourceRegistry.sources_grouped_by_category(:person)
      assert Map.has_key?(grouped, "Legal")
      legal_ids = grouped["Legal"] |> Enum.map(& &1.id)
      assert "court_cases" in legal_ids
      assert "executors" in legal_ids
    end

    test "returns empty map for unknown target type" do
      assert SourceRegistry.sources_grouped_by_category(:bitcoin) == %{}
    end

    test "company grouping has more categories than person grouping" do
      company_categories = SourceRegistry.sources_grouped_by_category(:company) |> map_size()
      person_categories = SourceRegistry.sources_grouped_by_category(:person) |> map_size()
      assert company_categories > person_categories
    end

    test "all categories from company grouping are known categories" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)
      known = MapSet.new(@known_categories)

      for category <- Map.keys(grouped) do
        assert MapSet.member?(known, category),
          "Unknown category #{inspect(category)} in company grouping"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # find_by_id/1
  # ---------------------------------------------------------------------------
  describe "find_by_id/1" do
    test "finds the ARES source by id" do
      assert {:ok, source} = SourceRegistry.find_by_id("ares")
      assert source.id == "ares"
      assert source.name == "ARES"
      assert source.module == PrismaticOsintSources.Adapters.Czech.Ares
      assert source.region == :czech
      assert source.category == "Business Registry"
      assert :company in source.target_types
    end

    test "finds the ISIR source by id" do
      assert {:ok, source} = SourceRegistry.find_by_id("isir")
      assert source.id == "isir"
      assert source.name == "ISIR"
      assert source.module == PrismaticOsintSources.Adapters.Czech.Isir
      assert source.category == "Insolvency"
      assert :company in source.target_types
      assert :person in source.target_types
    end

    test "finds the executors source by id" do
      assert {:ok, source} = SourceRegistry.find_by_id("executors")
      assert source.id == "executors"
      assert source.name == "Executors"
      assert :person in source.target_types
      refute :company in source.target_types
    end

    test "finds every known source by id" do
      for id <- @all_known_ids do
        assert {:ok, source} = SourceRegistry.find_by_id(id),
          "Expected to find source with id #{inspect(id)}"

        assert source.id == id
      end
    end

    test "returns {:error, :not_found} for unknown id" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("nonexistent")
    end

    test "returns {:error, :not_found} for empty string" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("")
    end

    test "returns {:error, :not_found} for partial id match" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("are")
      assert {:error, :not_found} = SourceRegistry.find_by_id("ares_extra")
    end

    test "id lookup is case-sensitive" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("ARES")
      assert {:error, :not_found} = SourceRegistry.find_by_id("Ares")
    end

    test "found source matches corresponding entry in all_sources" do
      {:ok, found} = SourceRegistry.find_by_id("cnb")
      all = SourceRegistry.all_sources()
      match = Enum.find(all, fn s -> s.id == "cnb" end)
      assert found == match
    end
  end

  # ---------------------------------------------------------------------------
  # ids_to_modules/1
  # ---------------------------------------------------------------------------
  describe "ids_to_modules/1" do
    test "converts valid IDs to their corresponding modules" do
      modules = SourceRegistry.ids_to_modules(["ares", "isir"])
      assert length(modules) == 2
      assert PrismaticOsintSources.Adapters.Czech.Ares in modules
      assert PrismaticOsintSources.Adapters.Czech.Isir in modules
    end

    test "preserves order of input IDs" do
      modules = SourceRegistry.ids_to_modules(["isir", "ares", "cnb"])
      assert modules == [
        PrismaticOsintSources.Adapters.Czech.Isir,
        PrismaticOsintSources.Adapters.Czech.Ares,
        PrismaticOsintSources.Adapters.Czech.Cnb
      ]
    end

    test "silently filters out unknown IDs" do
      modules = SourceRegistry.ids_to_modules(["ares", "nonexistent", "isir"])
      assert length(modules) == 2
      assert PrismaticOsintSources.Adapters.Czech.Ares in modules
      assert PrismaticOsintSources.Adapters.Czech.Isir in modules
    end

    test "returns empty list when all IDs are unknown" do
      assert SourceRegistry.ids_to_modules(["unknown_a", "unknown_b"]) == []
    end

    test "returns empty list for empty input" do
      assert SourceRegistry.ids_to_modules([]) == []
    end

    test "handles single valid ID" do
      modules = SourceRegistry.ids_to_modules(["ares"])
      assert modules == [PrismaticOsintSources.Adapters.Czech.Ares]
    end

    test "handles single invalid ID" do
      assert SourceRegistry.ids_to_modules(["nonexistent"]) == []
    end

    test "converts all known IDs successfully" do
      modules = SourceRegistry.ids_to_modules(@all_known_ids)
      assert length(modules) == length(@all_known_ids)
      assert Enum.all?(modules, &is_atom/1)
    end

    test "duplicate IDs produce duplicate modules" do
      modules = SourceRegistry.ids_to_modules(["ares", "ares"])
      assert length(modules) == 2
      assert modules == [
        PrismaticOsintSources.Adapters.Czech.Ares,
        PrismaticOsintSources.Adapters.Czech.Ares
      ]
    end

    test "returned modules match find_by_id results" do
      ids = ["ares", "cnb", "executors"]
      modules = SourceRegistry.ids_to_modules(ids)

      expected =
        Enum.map(ids, fn id ->
          {:ok, source} = SourceRegistry.find_by_id(id)
          source.module
        end)

      assert modules == expected
    end
  end

  # ---------------------------------------------------------------------------
  # count/0
  # ---------------------------------------------------------------------------
  describe "count/0" do
    test "returns 13 (total number of registered sources)" do
      assert SourceRegistry.count() == 13
    end

    test "matches length of all_sources" do
      assert SourceRegistry.count() == length(SourceRegistry.all_sources())
    end

    test "returns a positive integer" do
      count = SourceRegistry.count()
      assert is_integer(count)
      assert count > 0
    end
  end

  # ---------------------------------------------------------------------------
  # count_for/1
  # ---------------------------------------------------------------------------
  describe "count_for/1" do
    test "returns 12 for :company" do
      assert SourceRegistry.count_for(:company) == 12
    end

    test "returns 4 for :person" do
      assert SourceRegistry.count_for(:person) == 4
    end

    test "returns 0 for unknown target type" do
      assert SourceRegistry.count_for(:bitcoin) == 0
      assert SourceRegistry.count_for(:domain) == 0
    end

    test "matches length of sources_for for :company" do
      assert SourceRegistry.count_for(:company) == length(SourceRegistry.sources_for(:company))
    end

    test "matches length of sources_for for :person" do
      assert SourceRegistry.count_for(:person) == length(SourceRegistry.sources_for(:person))
    end

    test "company count + person-only count equals total when accounting for shared sources" do
      company_count = SourceRegistry.count_for(:company)
      person_only_count = length(@person_only_ids)
      shared_count = length(@both_person_and_company_ids)

      # Total = company_only + person_only + shared
      assert SourceRegistry.count() == company_count + person_only_count - shared_count + shared_count
      assert SourceRegistry.count() == company_count + person_only_count
    end

    test "returns non-negative integer" do
      count = SourceRegistry.count_for(:company)
      assert is_integer(count)
      assert count >= 0
    end
  end

  # ---------------------------------------------------------------------------
  # Cross-function consistency
  # ---------------------------------------------------------------------------
  describe "cross-function consistency" do
    test "every source in all_sources is findable by id" do
      for source <- SourceRegistry.all_sources() do
        assert {:ok, found} = SourceRegistry.find_by_id(source.id)
        assert found == source
      end
    end

    test "ids_to_modules of all IDs matches extracting modules from all_sources" do
      all_ids = Enum.map(SourceRegistry.all_sources(), & &1.id)
      all_modules = Enum.map(SourceRegistry.all_sources(), & &1.module)

      assert SourceRegistry.ids_to_modules(all_ids) == all_modules
    end

    test "source_modules_for matches ids_to_modules with filtered IDs" do
      company_ids = SourceRegistry.sources_for(:company) |> Enum.map(& &1.id)
      assert SourceRegistry.source_modules_for(:company) == SourceRegistry.ids_to_modules(company_ids)
    end

    test "grouped sources flatten to same set as sources_for" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)

      flat_ids =
        grouped
        |> Map.values()
        |> List.flatten()
        |> Enum.map(& &1.id)
        |> Enum.sort()

      direct_ids =
        SourceRegistry.sources_for(:company)
        |> Enum.map(& &1.id)
        |> Enum.sort()

      assert flat_ids == direct_ids
    end

    test "count equals length of ids_to_modules when given all known IDs" do
      all_ids = Enum.map(SourceRegistry.all_sources(), & &1.id)
      assert SourceRegistry.count() == length(SourceRegistry.ids_to_modules(all_ids))
    end
  end

  # ---------------------------------------------------------------------------
  # Specific source entry validation
  # ---------------------------------------------------------------------------
  describe "specific source entries" do
    test "ARES source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("ares")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Ares
      assert s.name == "ARES"
      assert s.category == "Business Registry"
      assert s.region == :czech
      assert s.target_types == [:company]
      assert s.description =~ "Czech business registry"
    end

    test "Obchodni Rejstrik source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("or_registry")
      assert s.module == PrismaticOsintSources.Adapters.Czech.OrRegistry
      assert s.name == "Obchodni Rejstrik"
      assert s.category == "Business Registry"
      assert s.region == :czech
      assert s.target_types == [:company]
      assert s.description =~ "commercial register"
    end

    test "ISIR source supports both company and person" do
      {:ok, s} = SourceRegistry.find_by_id("isir")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Isir
      assert s.name == "ISIR"
      assert s.category == "Insolvency"
      assert :company in s.target_types
      assert :person in s.target_types
    end

    test "InfoDeska source supports both company and person" do
      {:ok, s} = SourceRegistry.find_by_id("infodeska")
      assert s.module == PrismaticOsintSources.Adapters.Czech.InfoDeska
      assert s.name == "InfoDeska"
      assert s.category == "Court Bulletins"
      assert :company in s.target_types
      assert :person in s.target_types
    end

    test "Registr Smluv source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("registr_smluv")
      assert s.module == PrismaticOsintSources.Adapters.Czech.RegistrSmluv
      assert s.name == "Registr Smluv"
      assert s.category == "Contracts"
      assert s.target_types == [:company]
    end

    test "Hlidac Statu source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("hlidac_statu")
      assert s.module == PrismaticOsintSources.Adapters.Czech.HlidacStatu
      assert s.name == "Hlidac Statu"
      assert s.category == "Government Watch"
      assert s.target_types == [:company]
    end

    test "RZP source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("rzp")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Rzp
      assert s.name == "RZP"
      assert s.category == "Trade Register"
      assert s.target_types == [:company]
    end

    test "CNB source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("cnb")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Cnb
      assert s.name == "CNB"
      assert s.category == "Financial"
      assert s.target_types == [:company]
    end

    test "DPH source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("dph")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Dph
      assert s.name == "DPH Registry"
      assert s.category == "Tax"
      assert s.target_types == [:company]
    end

    test "CEDR source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("cedr")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Cedr
      assert s.name == "CEDR"
      assert s.category == "Subsidies"
      assert s.target_types == [:company]
    end

    test "Verejne Zakazky source has correct metadata" do
      {:ok, s} = SourceRegistry.find_by_id("verejne_zakazky")
      assert s.module == PrismaticOsintSources.Adapters.Czech.VerejneZakazky
      assert s.name == "Verejne Zakazky"
      assert s.category == "Public Procurement"
      assert s.target_types == [:company]
    end

    test "Court Cases source supports both company and person" do
      {:ok, s} = SourceRegistry.find_by_id("court_cases")
      assert s.module == PrismaticOsintSources.Adapters.Czech.CourtCases
      assert s.name == "Court Cases"
      assert s.category == "Legal"
      assert :person in s.target_types
      assert :company in s.target_types
    end

    test "Executors source is person-only" do
      {:ok, s} = SourceRegistry.find_by_id("executors")
      assert s.module == PrismaticOsintSources.Adapters.Czech.Executors
      assert s.name == "Executors"
      assert s.category == "Legal"
      assert s.target_types == [:person]
      refute :company in s.target_types
    end
  end
end
