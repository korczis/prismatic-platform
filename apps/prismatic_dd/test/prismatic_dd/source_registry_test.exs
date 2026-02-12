defmodule PrismaticDd.SourceRegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.SourceRegistry

  describe "all_sources/0" do
    test "returns non-empty list of sources" do
      sources = SourceRegistry.all_sources()
      assert is_list(sources)
      assert length(sources) > 0
    end

    test "each source has required fields" do
      for source <- SourceRegistry.all_sources() do
        assert is_atom(source.module)
        assert is_binary(source.id)
        assert is_binary(source.name)
        assert is_binary(source.category)
        assert is_atom(source.region)
        assert is_list(source.target_types)
        assert is_binary(source.description)
      end
    end
  end

  describe "sources_for/1" do
    test "returns sources for company type" do
      sources = SourceRegistry.sources_for(:company)
      assert length(sources) > 0
      assert Enum.all?(sources, fn s -> :company in s.target_types end)
    end

    test "returns sources for person type" do
      sources = SourceRegistry.sources_for(:person)
      assert length(sources) > 0
      assert Enum.all?(sources, fn s -> :person in s.target_types end)
    end

    test "returns empty list for unsupported type" do
      assert SourceRegistry.sources_for(:bitcoin) == []
    end
  end

  describe "source_modules_for/1" do
    test "returns module atoms for company" do
      modules = SourceRegistry.source_modules_for(:company)
      assert is_list(modules)
      assert length(modules) > 0
      assert Enum.all?(modules, &is_atom/1)
    end
  end

  describe "sources_grouped_by_category/1" do
    test "returns map grouped by category" do
      grouped = SourceRegistry.sources_grouped_by_category(:company)
      assert is_map(grouped)
      assert map_size(grouped) > 0

      for {category, sources} <- grouped do
        assert is_binary(category)
        assert is_list(sources)
        assert length(sources) > 0
      end
    end
  end

  describe "find_by_id/1" do
    test "finds existing source" do
      assert {:ok, source} = SourceRegistry.find_by_id("ares")
      assert source.name == "ARES"
    end

    test "returns error for unknown source" do
      assert {:error, :not_found} = SourceRegistry.find_by_id("nonexistent")
    end
  end

  describe "ids_to_modules/1" do
    test "converts valid IDs to modules" do
      modules = SourceRegistry.ids_to_modules(["ares", "isir"])
      assert length(modules) == 2
      assert Enum.all?(modules, &is_atom/1)
    end

    test "filters out unknown IDs" do
      modules = SourceRegistry.ids_to_modules(["ares", "nonexistent"])
      assert length(modules) == 1
    end

    test "handles empty list" do
      assert SourceRegistry.ids_to_modules([]) == []
    end
  end

  describe "count/0 and count_for/1" do
    test "count returns positive number" do
      assert SourceRegistry.count() > 0
    end

    test "count_for company is positive" do
      assert SourceRegistry.count_for(:company) > 0
    end

    test "count_for matches sources_for length" do
      assert SourceRegistry.count_for(:company) == length(SourceRegistry.sources_for(:company))
    end
  end
end
