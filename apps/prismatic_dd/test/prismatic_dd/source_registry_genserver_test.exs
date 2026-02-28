defmodule PrismaticDd.SourceRegistryGenServerTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.SourceRegistry

  # Tests for the NEW ETS-based GenServer SourceRegistry
  # (not the old static registry)

  # Source configs for manual registration in tests
  # (@after_compile hooks fire at compile time before GenServer is running)
  @test_sources [
    {PrismaticDd.Sources.ForbesCz, PrismaticDd.Sources.ForbesCz.get_source_config()},
    {PrismaticDd.Sources.Parliament, PrismaticDd.Sources.Parliament.get_source_config()},
    {PrismaticDd.Sources.Senate, PrismaticDd.Sources.Senate.get_source_config()},
    {PrismaticDd.Sources.LocalGov, PrismaticDd.Sources.LocalGov.get_source_config()}
  ]

  setup do
    # Ensure SourceRegistry is running
    case GenServer.whereis(SourceRegistry) do
      nil ->
        {:ok, _pid} = SourceRegistry.start_link([])

      _pid ->
        :ok
    end

    # Manually register sources since @after_compile hooks
    # run at compile time before the GenServer starts
    for {module, config} <- @test_sources do
      SourceRegistry.register_source(module, config)
    end

    # Cast is async, give it time to process
    Process.sleep(100)

    :ok
  end

  describe "list_sources/1" do
    test "returns {:ok, list} of registered sources" do
      {:ok, sources} = SourceRegistry.list_sources()
      assert is_list(sources)

      Enum.each(sources, fn {module, config} ->
        assert is_atom(module)
        assert is_map(config)
        assert Map.has_key?(config, :slug)
        assert Map.has_key?(config, :name)
        assert Map.has_key?(config, :group)
      end)
    end

    test "returns sources sorted by name" do
      {:ok, sources} = SourceRegistry.list_sources()

      names = Enum.map(sources, fn {_mod, config} -> config.name end)
      assert names == Enum.sort(names)
    end

    test "filters by group when group option provided" do
      {:ok, forbes_sources} = SourceRegistry.list_sources(group: :forbes)

      Enum.each(forbes_sources, fn {_mod, config} ->
        assert config.group == :forbes
      end)
    end

    test "returns empty list for non-existent group filter" do
      {:ok, sources} = SourceRegistry.list_sources(group: :nonexistent_group_xyz)
      assert sources == []
    end
  end

  describe "get_source/1" do
    test "returns {:ok, {module, config}} for existing slug" do
      {:ok, {module, config}} = SourceRegistry.get_source("forbes-cz")

      assert module == PrismaticDd.Sources.ForbesCz
      assert config.slug == "forbes-cz"
      assert config.name == "Forbes Czech Republic"
      assert config.group == :forbes
      assert config.entity_type == :person
    end

    test "returns {:error, :not_found} for unknown slug" do
      assert {:error, :not_found} = SourceRegistry.get_source("nonexistent-source")
    end

    test "returns correct module for each registered source" do
      sources = [
        {"forbes-cz", PrismaticDd.Sources.ForbesCz},
        {"parliament", PrismaticDd.Sources.Parliament},
        {"senate", PrismaticDd.Sources.Senate},
        {"local-gov", PrismaticDd.Sources.LocalGov}
      ]

      Enum.each(sources, fn {slug, expected_module} ->
        {:ok, {module, _config}} = SourceRegistry.get_source(slug)
        assert module == expected_module, "Expected #{inspect(expected_module)} for slug #{slug}, got #{inspect(module)}"
      end)
    end
  end

  describe "sources_by_group/1" do
    test "returns sources for :forbes group" do
      {:ok, sources} = SourceRegistry.sources_by_group(:forbes)
      assert length(sources) >= 1

      Enum.each(sources, fn {_mod, config} ->
        assert config.group == :forbes
      end)
    end

    test "returns sources for :parliament group" do
      {:ok, sources} = SourceRegistry.sources_by_group(:parliament)
      assert length(sources) >= 1

      {_mod, config} = hd(sources)
      assert config.slug == "parliament"
    end

    test "returns empty list for group with no sources" do
      {:ok, sources} = SourceRegistry.sources_by_group(:nonexistent_abc)
      assert sources == []
    end

    test "returns sources sorted by name" do
      {:ok, sources} = SourceRegistry.sources_by_group(:forbes)
      names = Enum.map(sources, fn {_mod, config} -> config.name end)
      assert names == Enum.sort(names)
    end
  end

  describe "get_groups/0" do
    test "returns list of {group, count} tuples" do
      {:ok, groups} = SourceRegistry.get_groups()
      assert is_list(groups)

      Enum.each(groups, fn {group, count} ->
        assert is_atom(group)
        assert is_integer(count)
        assert count > 0
      end)
    end

    test "includes known groups" do
      {:ok, groups} = SourceRegistry.get_groups()
      group_names = Enum.map(groups, fn {group, _count} -> group end)

      assert :forbes in group_names
      assert :parliament in group_names
      assert :senate in group_names
      assert :local_gov in group_names
    end

    test "returns groups sorted by count descending" do
      {:ok, groups} = SourceRegistry.get_groups()
      counts = Enum.map(groups, fn {_group, count} -> count end)
      assert counts == Enum.sort(counts, :desc)
    end
  end

  describe "get_statistics/0" do
    test "returns statistics map with required keys" do
      {:ok, stats} = SourceRegistry.get_statistics()

      assert Map.has_key?(stats, :total_sources)
      assert Map.has_key?(stats, :total_estimated_entities)
      assert Map.has_key?(stats, :group_distribution)
      assert Map.has_key?(stats, :fallback_stats)
    end

    test "total_sources matches list_sources count" do
      {:ok, stats} = SourceRegistry.get_statistics()
      {:ok, sources} = SourceRegistry.list_sources()

      assert stats.total_sources == length(sources)
    end

    test "group_distribution is a map of group => count" do
      {:ok, stats} = SourceRegistry.get_statistics()
      assert is_map(stats.group_distribution)

      Enum.each(stats.group_distribution, fn {group, count} ->
        assert is_atom(group)
        assert is_integer(count)
        assert count > 0
      end)
    end

    test "fallback_stats has with_fallback and live_only" do
      {:ok, stats} = SourceRegistry.get_statistics()
      assert Map.has_key?(stats.fallback_stats, :with_fallback)
      assert Map.has_key?(stats.fallback_stats, :live_only)
      assert stats.fallback_stats.with_fallback + stats.fallback_stats.live_only == stats.total_sources
    end

    test "total_estimated_entities is positive" do
      {:ok, stats} = SourceRegistry.get_statistics()
      assert stats.total_estimated_entities > 0
    end
  end

  describe "search_sources/1" do
    test "finds sources by name keyword" do
      {:ok, results} = SourceRegistry.search_sources("Forbes")
      assert length(results) >= 1

      forbes_matches = Enum.filter(results, fn {_mod, config} ->
        String.contains?(config.name, "Forbes")
      end)
      assert length(forbes_matches) >= 1
    end

    test "search is case-insensitive" do
      {:ok, results_upper} = SourceRegistry.search_sources("FORBES")
      {:ok, results_lower} = SourceRegistry.search_sources("forbes")

      assert length(results_upper) == length(results_lower)
    end

    test "finds sources by tag" do
      {:ok, results} = SourceRegistry.search_sources("wealth")
      assert length(results) >= 1
    end

    test "finds sources by group name" do
      {:ok, results} = SourceRegistry.search_sources("parliament")
      assert length(results) >= 1
    end

    test "returns empty list for no matches" do
      {:ok, results} = SourceRegistry.search_sources("zzz_nonexistent_xyz_123")
      assert results == []
    end
  end

  describe "register_source/2" do
    test "registers a new source dynamically" do
      # Count before
      {:ok, before} = SourceRegistry.list_sources()
      before_count = length(before)

      # Register a test source
      config = %{
        slug: "test-dynamic-#{System.unique_integer([:positive])}",
        name: "Dynamic Test Source",
        group: :forbes,
        entity_type: :person,
        estimated_count: 10,
        tags: ["test"]
      }

      SourceRegistry.register_source(TestDynamicModule, config)
      # Cast is async, give it time
      Process.sleep(50)

      {:ok, after_list} = SourceRegistry.list_sources()
      assert length(after_list) == before_count + 1
    end
  end

  describe "legacy API" do
    test "sources_for/1 returns list of maps with expected keys" do
      sources = SourceRegistry.sources_for(:person)
      assert is_list(sources)

      if length(sources) > 0 do
        source = hd(sources)
        assert Map.has_key?(source, :module)
        assert Map.has_key?(source, :id)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :category)
        assert Map.has_key?(source, :region)
        assert Map.has_key?(source, :target_types)
      end
    end

    test "find_by_id/1 finds existing source" do
      {:ok, source} = SourceRegistry.find_by_id("forbes-cz")
      assert source.id == "forbes-cz"
      assert source.name == "Forbes Czech Republic"
      assert source.module == PrismaticDd.Sources.ForbesCz
    end

    test "find_by_id/1 returns error for unknown source" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("nonexistent")
    end

    test "source_modules_for/1 returns module list" do
      modules = SourceRegistry.source_modules_for(:person)
      assert is_list(modules)

      Enum.each(modules, fn module ->
        assert is_atom(module)
      end)
    end

    test "ids_to_modules/1 converts valid source IDs to modules" do
      modules = SourceRegistry.ids_to_modules(["forbes-cz", "parliament"])
      assert PrismaticDd.Sources.ForbesCz in modules
      assert PrismaticDd.Sources.Parliament in modules
    end

    test "ids_to_modules/1 filters out unknown IDs" do
      modules = SourceRegistry.ids_to_modules(["forbes-cz", "nonexistent", "parliament"])
      assert length(modules) == 2
    end

    test "sources_grouped_by_category/1 returns grouped map" do
      grouped = SourceRegistry.sources_grouped_by_category(:person)
      assert is_map(grouped)

      Enum.each(grouped, fn {category, sources} ->
        assert is_binary(category)
        assert is_list(sources)
      end)
    end

    test "count_for/1 returns non-negative integer" do
      count = SourceRegistry.count_for(:person)
      assert is_integer(count)
      assert count >= 0
    end

    test "count/0 returns total source count" do
      count = SourceRegistry.count()
      assert is_integer(count)
      assert count >= 4  # At least our 4 registered sources
    end
  end
end
