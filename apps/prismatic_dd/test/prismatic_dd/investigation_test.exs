defmodule PrismaticDd.InvestigationTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.Investigation
  alias PrismaticOsintCore.Schemas.Finding

  setup do
    # Ensure ETS tables are initialized
    # The Application starts the stores, but in test we may need to ensure they exist
    :ok
  end

  describe "available_sources/1" do
    test "returns company sources for :company type" do
      sources = Investigation.available_sources(:company)
      assert is_list(sources)
      assert length(sources) > 0
      assert PrismaticOsintSources.Adapters.Czech.Ares in sources
      assert PrismaticOsintSources.Adapters.Czech.OrRegistry in sources
      assert PrismaticOsintSources.Adapters.Czech.Isir in sources
      assert PrismaticOsintSources.Adapters.Czech.InfoDeska in sources
      assert PrismaticOsintSources.Adapters.Czech.RegistrSmluv in sources
      assert PrismaticOsintSources.Adapters.Czech.HlidacStatu in sources
    end

    test "returns person sources for :person type" do
      sources = Investigation.available_sources(:person)
      assert is_list(sources)
      assert length(sources) > 0
      assert PrismaticOsintSources.Adapters.Czech.CourtCases in sources
      assert PrismaticOsintSources.Adapters.Czech.Executors in sources
      assert PrismaticOsintSources.Adapters.Czech.Isir in sources
      assert PrismaticOsintSources.Adapters.Czech.InfoDeska in sources
    end

    test "returns empty list for unknown entity types" do
      assert Investigation.available_sources(:domain) == []
      assert Investigation.available_sources(:asset) == []
      assert Investigation.available_sources(:unknown) == []
    end
  end

  describe "all_sources/0" do
    test "returns list of source metadata maps" do
      sources = Investigation.all_sources()
      assert is_list(sources)
      assert length(sources) == 13

      Enum.each(sources, fn source ->
        assert Map.has_key?(source, :module)
        assert Map.has_key?(source, :id)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :category)
        assert is_atom(source.module)
        assert is_binary(source.id)
        assert is_binary(source.name)
        assert is_binary(source.category)
      end)
    end

    test "source IDs are unique" do
      sources = Investigation.all_sources()
      ids = Enum.map(sources, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end

    test "source modules are unique" do
      sources = Investigation.all_sources()
      modules = Enum.map(sources, & &1.module)
      assert length(modules) == length(Enum.uniq(modules))
    end
  end

  describe "store_findings/2" do
    test "stores findings grouped by category on entity" do
      {:ok, entity} = PrismaticDd.create_company("Test Store Corp")

      findings = [
        Finding.new(
          title: "Company Active in ARES",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :registry
        ),
        Finding.new(
          title: "Insolvency Check Clean",
          category: :financial,
          risk_level: :low,
          confidence: 0.90,
          source_type: :registry
        ),
        Finding.new(
          title: "Court Filing Found",
          category: :legal,
          risk_level: :high,
          confidence: 0.80,
          source_type: :court
        )
      ]

      assert :ok = Investigation.store_findings(entity.id, findings)

      # Verify findings were stored
      {:ok, updated_entity} = PrismaticDd.get_entity(entity.id)

      # Should have osint_legal and osint_financial analysis entries
      assert Map.has_key?(updated_entity.analysis, "osint_legal")
      assert Map.has_key?(updated_entity.analysis, "osint_financial")

      legal_analysis = updated_entity.analysis["osint_legal"]
      assert legal_analysis.results.count == 2
      assert legal_analysis.results.worst_risk == :high

      financial_analysis = updated_entity.analysis["osint_financial"]
      assert financial_analysis.results.count == 1
      assert financial_analysis.results.worst_risk == :low
    end

    test "handles empty findings list" do
      {:ok, entity} = PrismaticDd.create_company("Test Empty Corp")
      assert :ok = Investigation.store_findings(entity.id, [])
    end
  end

  describe "run_for_entity/3" do
    test "returns error for nonexistent entity" do
      assert {:error, :not_found} = Investigation.run_for_entity("nonexistent-id", [])
    end
  end

  describe "run_for_case/3" do
    test "returns error for nonexistent case" do
      assert {:error, :not_found} = Investigation.run_for_case("nonexistent-case", [])
    end
  end
end
