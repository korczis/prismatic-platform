defmodule Prismatic.NCLB.PlatformTruthTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.PlatformTruth

  describe "compute_all/0" do
    test "returns a map with all metric categories" do
      result = PlatformTruth.compute_all()

      assert is_map(result)
      assert Map.has_key?(result, :computed_at)
      assert Map.has_key?(result, :apps)
      assert Map.has_key?(result, :agents)
      assert Map.has_key?(result, :commands)
      assert Map.has_key?(result, :source_files)
      assert Map.has_key?(result, :test_files)
      assert Map.has_key?(result, :hooks)
      assert Map.has_key?(result, :mix_tasks)
      assert Map.has_key?(result, :doctrines)
      assert Map.has_key?(result, :dependencies)
      assert Map.has_key?(result, :osint_adapters)
      assert Map.has_key?(result, :glossary_terms)
      assert Map.has_key?(result, :playwright_specs)
      assert Map.has_key?(result, :ci_blocking_pillars)
    end

    test "computed_at is a valid ISO 8601 timestamp" do
      result = PlatformTruth.compute_all()
      assert {:ok, _, _} = DateTime.from_iso8601(result.computed_at)
    end
  end

  describe "compute_apps/0" do
    test "returns positive app count" do
      result = PlatformTruth.compute_apps()
      assert result.count > 100
      assert is_list(result.names)
      assert length(result.names) == result.count
    end

    test "app names are strings" do
      result = PlatformTruth.compute_apps()
      assert Enum.all?(result.names, &is_binary/1)
    end

    test "known apps are present" do
      result = PlatformTruth.compute_apps()
      assert "prismatic" in result.names
      assert "prismatic_web" in result.names
    end
  end

  describe "compute_agents/0" do
    test "returns positive agent count" do
      result = PlatformTruth.compute_agents()
      assert result.count > 1000
    end
  end

  describe "compute_commands/0" do
    test "returns positive command count" do
      result = PlatformTruth.compute_commands()
      assert result.count > 200
    end
  end

  describe "compute_source_files/0" do
    test "returns positive source file count" do
      result = PlatformTruth.compute_source_files()
      assert result.count > 15_000
    end
  end

  describe "compute_test_files/0" do
    test "returns positive test file count" do
      result = PlatformTruth.compute_test_files()
      assert result.count > 5000
    end
  end

  describe "compute_hooks/0" do
    test "returns hook count and names" do
      result = PlatformTruth.compute_hooks()
      assert result.pre_commit_count > 15
      assert is_list(result.names)
      assert length(result.names) == result.pre_commit_count
    end
  end

  describe "compute_mix_tasks/0" do
    test "returns positive mix task file count" do
      result = PlatformTruth.compute_mix_tasks()
      assert result.file_count > 100
    end
  end

  describe "compute_doctrines/0" do
    test "returns doctrine pillars" do
      result = PlatformTruth.compute_doctrines()
      assert result.pillar_count > 10
      assert is_list(result.pillars)
    end
  end

  describe "compute_dependencies/0" do
    test "returns positive dependency count" do
      result = PlatformTruth.compute_dependencies()
      assert result.count > 50
    end
  end

  describe "compute_osint_adapters/0" do
    test "returns positive OSINT adapter count" do
      result = PlatformTruth.compute_osint_adapters()
      assert result.count > 50
    end
  end

  describe "compute_glossary_terms/0" do
    test "returns positive glossary term count" do
      result = PlatformTruth.compute_glossary_terms()
      assert result.count > 100
    end
  end

  describe "compute_playwright_specs/0" do
    test "returns positive playwright spec count" do
      result = PlatformTruth.compute_playwright_specs()
      assert result.count > 20
    end
  end

  describe "compute_ci_blocking_pillars/0" do
    test "returns CI blocking pillars from mix.exs" do
      result = PlatformTruth.compute_ci_blocking_pillars()
      assert result.count > 5
      assert is_list(result.pillars)
      assert length(result.pillars) == result.count
      # Known pillars that should be in CI
      assert "zero" in result.pillars
      assert "seal" in result.pillars
    end
  end

  describe "validate_claim/2" do
    test "returns :ok for correct claim" do
      actual_apps = PlatformTruth.compute_apps().count
      assert {:ok, ^actual_apps} = PlatformTruth.validate_claim("umbrella_apps", actual_apps)
    end

    test "returns :drift for incorrect claim" do
      assert {:drift, info} = PlatformTruth.validate_claim("umbrella_apps", 999)
      assert info.claimed == 999
      assert info.actual > 100
    end

    test "returns :error for unknown claim key" do
      assert {:error, _} = PlatformTruth.validate_claim("nonexistent", 42)
    end

    test "validates osint_adapters claim" do
      actual = PlatformTruth.compute_osint_adapters().count
      assert {:ok, ^actual} = PlatformTruth.validate_claim("osint_adapters", actual)
    end

    test "validates glossary_terms claim" do
      actual = PlatformTruth.compute_glossary_terms().count
      assert {:ok, ^actual} = PlatformTruth.validate_claim("glossary_terms", actual)
    end

    test "validates playwright_specs claim" do
      actual = PlatformTruth.compute_playwright_specs().count
      assert {:ok, ^actual} = PlatformTruth.validate_claim("playwright_specs", actual)
    end

    test "validates ci_blocking_pillars claim" do
      actual = PlatformTruth.compute_ci_blocking_pillars().count
      assert {:ok, ^actual} = PlatformTruth.validate_claim("ci_blocking_pillars", actual)
    end
  end

  describe "validate_all/1" do
    test "categorizes results correctly" do
      actual_apps = PlatformTruth.compute_apps().count

      results =
        PlatformTruth.validate_all(%{
          "umbrella_apps" => actual_apps,
          "aiad_agents" => 0,
          "nonexistent_key" => 42
        })

      assert length(results.passed) == 1
      assert length(results.drifted) == 1
      assert length(results.errors) == 1
    end
  end

  describe "validate_all_claims/0" do
    test "returns proper structure with passed, drifted, errors, sources_checked" do
      results = PlatformTruth.validate_all_claims()

      assert is_list(results.passed)
      assert is_list(results.drifted)
      assert is_list(results.errors)
      assert is_list(results.sources_checked)
      assert "CLAUDE.md" in results.sources_checked
      assert "README.md" in results.sources_checked
      assert "AGENTS.md" in results.sources_checked
    end

    test "each result has required fields" do
      results = PlatformTruth.validate_all_claims()

      for item <- results.passed do
        assert Map.has_key?(item, :status)
        assert Map.has_key?(item, :file)
        assert Map.has_key?(item, :key)
        assert item.status == :passed
      end

      for item <- results.drifted do
        assert Map.has_key?(item, :status)
        assert Map.has_key?(item, :file)
        assert Map.has_key?(item, :key)
        assert Map.has_key?(item, :claimed)
        assert Map.has_key?(item, :actual)
        assert item.status == :drifted
      end
    end

    test "total results cover multiple docs" do
      results = PlatformTruth.validate_all_claims()
      all_items = results.passed ++ results.drifted ++ results.errors
      files = all_items |> Enum.map(& &1.file) |> Enum.uniq()
      # At least CLAUDE.md should produce claims
      assert "CLAUDE.md" in files
    end
  end

  describe "report/0" do
    test "returns a string with key metrics" do
      report = PlatformTruth.report()
      assert is_binary(report)
      assert String.contains?(report, "PLATFORM TRUTH REPORT")
      assert String.contains?(report, "APPS:")
      assert String.contains?(report, "AIAD AGENTS:")
      assert String.contains?(report, "OSINT ADAPTERS:")
      assert String.contains?(report, "GLOSSARY TERMS:")
      assert String.contains?(report, "PLAYWRIGHT SPECS:")
      assert String.contains?(report, "CI BLOCKING:")
    end
  end

  describe "determinism" do
    test "two consecutive calls return same counts" do
      truth1 = PlatformTruth.compute_all()
      truth2 = PlatformTruth.compute_all()

      assert truth1.apps.count == truth2.apps.count
      assert truth1.agents.count == truth2.agents.count
      assert truth1.commands.count == truth2.commands.count
      assert truth1.source_files.count == truth2.source_files.count
      assert truth1.test_files.count == truth2.test_files.count
      assert truth1.osint_adapters.count == truth2.osint_adapters.count
      assert truth1.glossary_terms.count == truth2.glossary_terms.count
      assert truth1.playwright_specs.count == truth2.playwright_specs.count
      assert truth1.ci_blocking_pillars.count == truth2.ci_blocking_pillars.count
    end
  end
end
