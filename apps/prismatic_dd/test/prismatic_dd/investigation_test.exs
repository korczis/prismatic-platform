defmodule PrismaticDd.InvestigationTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.Investigation
  alias PrismaticOsintCore.Schemas.Finding

  setup do
    ensure_repo_checkout()
    :ok
  end

  defp ensure_repo_checkout do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
  rescue
    RuntimeError -> :unavailable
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

    test "company sources count matches expected" do
      assert length(Investigation.available_sources(:company)) == 11
    end

    test "person sources count matches expected" do
      assert length(Investigation.available_sources(:person)) == 4
    end

    test "company and person sources share some adapters" do
      company = MapSet.new(Investigation.available_sources(:company))
      person = MapSet.new(Investigation.available_sources(:person))
      shared = MapSet.intersection(company, person)
      # ISIR and InfoDeska are shared
      assert MapSet.size(shared) >= 2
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

    test "includes key sources with correct metadata" do
      sources = Investigation.all_sources()

      ares = Enum.find(sources, &(&1.id == "ares"))
      assert ares.name == "ARES"
      assert ares.category == "Business Registry"

      isir = Enum.find(sources, &(&1.id == "isir"))
      assert isir.name == "ISIR"
      assert isir.category == "Insolvency"

      court = Enum.find(sources, &(&1.id == "court_cases"))
      assert court.name == "Court Cases"
      assert court.category == "Legal"
    end

    test "covers multiple categories" do
      sources = Investigation.all_sources()
      categories = sources |> Enum.map(& &1.category) |> Enum.uniq() |> Enum.sort()

      assert "Business Registry" in categories
      assert "Legal" in categories
      assert "Insolvency" in categories
      assert "Contracts" in categories
      assert "Financial" in categories
      assert "Tax" in categories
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

    test "handles findings with multiple categories" do
      {:ok, entity} = PrismaticDd.create_company("Multi Category Corp")

      findings = [
        Finding.new(title: "F1", category: :identity, risk_level: :low, confidence: 0.5),
        Finding.new(title: "F2", category: :technical, risk_level: :medium, confidence: 0.7),
        Finding.new(title: "F3", category: :reputation, risk_level: :high, confidence: 0.9),
        Finding.new(title: "F4", category: :relationships, risk_level: :low, confidence: 0.6)
      ]

      assert :ok = Investigation.store_findings(entity.id, findings)

      {:ok, updated} = PrismaticDd.get_entity(entity.id)
      assert Map.has_key?(updated.analysis, "osint_identity")
      assert Map.has_key?(updated.analysis, "osint_technical")
      assert Map.has_key?(updated.analysis, "osint_reputation")
      assert Map.has_key?(updated.analysis, "osint_relationships")
    end

    test "stores worst risk level per category" do
      {:ok, entity} = PrismaticDd.create_company("Risk Level Corp")

      findings = [
        Finding.new(title: "Low", category: :legal, risk_level: :low, confidence: 0.5),
        Finding.new(title: "Critical", category: :legal, risk_level: :critical, confidence: 0.9),
        Finding.new(title: "Medium", category: :legal, risk_level: :medium, confidence: 0.7)
      ]

      assert :ok = Investigation.store_findings(entity.id, findings)

      {:ok, updated} = PrismaticDd.get_entity(entity.id)
      assert updated.analysis["osint_legal"].results.worst_risk == :critical
    end
  end

  describe "run_for_entity/3" do
    test "returns error for nonexistent entity" do
      assert {:error, :not_found} = Investigation.run_for_entity("nonexistent-id", [])
    end

    test "returns error for nil entity_id" do
      assert {:error, :not_found} = Investigation.run_for_entity(nil, [])
    end
  end

  describe "run_for_case/3" do
    test "returns error for nonexistent case" do
      assert {:error, :not_found} = Investigation.run_for_case("nonexistent-case", [])
    end
  end
end
