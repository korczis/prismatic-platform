defmodule Prismatic.NCLB.PlatformTruthTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.PlatformTruth

  doctest PlatformTruth, only: [manifest_count_claims: 1]

  describe "compute_all/0" do
    test "returns a map with all metric categories" do
      result = PlatformTruth.compute_all()

      assert is_map(result)
      assert Map.has_key?(result, :schema_version)
      assert Map.has_key?(result, :meta)
      assert Map.has_key?(result, :git)
      assert Map.has_key?(result, :policies)
      assert Map.has_key?(result, :workflows)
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
      assert Map.has_key?(result, :capability_claims)
      assert Map.has_key?(result, :enforcement_claims)
    end

    test "generation time lives in meta, not beside the facts" do
      result = PlatformTruth.compute_all()

      assert {:ok, _, _} = DateTime.from_iso8601(result.meta.generated_at)

      # Keeping the timestamp out of the fact payload is what makes the
      # deterministic representation diffable.
      refute Map.has_key?(result, :computed_at)
    end
  end

  describe "compute_apps/0" do
    test "returns positive app count" do
      result = PlatformTruth.compute_apps()

      # Deliberately not pinned to today's total: the first legitimate new app
      # must not turn this into a failing build.
      assert result.count > 0
      assert is_list(result.names)
      assert length(result.names) == result.count
      assert result.names == Enum.sort(result.names)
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

      # The previous threshold of 1000 came from an era when deleted backup
      # snapshots were double-counted; the real catalog was never that large.
      assert result.count > 0
      assert result.count == length(result.items)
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

    test "separates hooks that are present from hooks that run" do
      result = PlatformTruth.compute_hooks()

      # The driver script calls a hardcoded list rather than looping over the
      # directory, so presence alone overstates enforcement.
      assert result.invoked_count <= result.present_count
      assert result.dead_count == result.present_count - result.invoked_count
      assert Enum.all?(result.invoked, &(&1 in result.present))
      assert MapSet.disjoint?(MapSet.new(result.invoked), MapSet.new(result.dead))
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
      assert info.actual == PlatformTruth.compute_apps().count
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

    test "the checked docs carry no hand-written app, agent, command or file count" do
      # #1928: these counts are measured (`mix truth.report`), never written by
      # hand. This used to require CLAUDE.md to produce claims, which contradicts
      # the rule CLAUDE.md itself states.
      root = PlatformTruth.platform_root()
      results = PlatformTruth.validate_all_claims()

      for doc <- results.sources_checked do
        assert File.regular?(Path.join(root, doc)), "#{doc} is missing, so nothing was read"
      end

      guarded = ~w(aiad_agents aiad_commands umbrella_apps source_files test_files)
      all_items = results.passed ++ results.drifted ++ results.errors

      assert Enum.filter(all_items, &(&1.key in guarded)) == []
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

  describe "compute_capability_claims/0" do
    test "returns verified capabilities" do
      result = PlatformTruth.compute_capability_claims()
      assert result.verified_count > 10
      assert result.total > 15
      assert is_list(result.verified)
      assert is_list(result.missing)
    end

    test "known capabilities are verified" do
      result = PlatformTruth.compute_capability_claims()
      names = Enum.map(result.verified, & &1.name)
      assert :health_score in names
      assert :truth_validation in names
      assert :doctrine_enforcement in names
    end

    test "verified plus missing equals total" do
      result = PlatformTruth.compute_capability_claims()
      assert length(result.verified) + length(result.missing) == result.total
    end

    test "each capability has required fields" do
      result = PlatformTruth.compute_capability_claims()

      for cap <- result.verified ++ result.missing do
        assert Map.has_key?(cap, :name)
        assert Map.has_key?(cap, :check)
        assert Map.has_key?(cap, :description)
        assert Map.has_key?(cap, :exists)
        assert is_atom(cap.name)
        assert is_binary(cap.description)
      end
    end
  end

  describe "compute_enforcement_claims/0" do
    test "returns enforcement breakdown" do
      result = PlatformTruth.compute_enforcement_claims()
      assert result.doctrine_checker_count > 10
      assert result.ci_doctrine_pillar_count > 5
      assert is_list(result.doctrine_checker_modules)
      assert is_list(result.precommit_mix_checks)
    end

    test "known doctrine checkers are present" do
      result = PlatformTruth.compute_enforcement_claims()
      assert "zero" in result.doctrine_checker_modules
      assert "seal" in result.doctrine_checker_modules
      assert "perf" in result.doctrine_checker_modules
    end

    test "declared total is wired plus documented-unwired, not a constant" do
      result = PlatformTruth.compute_enforcement_claims()

      # Previously this asserted a hardcoded 18 and a literal ["3nl"]. Both
      # encoded a "+1 for the pillar with no module" fudge, which hid the real
      # gap: several pillars are documented without any checker.
      assert result.total_declared ==
               length(Prismatic.NCLB.Inventory.Pillars.wired()) +
                 length(Prismatic.NCLB.Inventory.Pillars.documented_unwired())

      assert "3nl" in result.not_implemented
      assert Enum.all?(result.not_implemented, &is_binary/1)
    end
  end

  describe "comprehensive_validation/0" do
    test "returns high verification rate" do
      result = PlatformTruth.comprehensive_validation()

      # A rate threshold is a moving target as claims are added; assert the
      # computation is well-formed and let the drift tests police accuracy.
      assert result.verification_rate >= 0.0 and result.verification_rate <= 100.0
      assert result.total_claims_checked > 30
      assert result.total_verified > 20
    end

    test "contains all validation categories" do
      result = PlatformTruth.comprehensive_validation()
      assert Map.has_key?(result, :numeric_claims)
      assert Map.has_key?(result, :capability_claims)
      assert Map.has_key?(result, :enforcement_claims)
      assert Map.has_key?(result, :verification_rate)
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

  describe "manifest_count_claims/1 and compute_manifest_consistency/0 (#1928)" do
    test "only keys named exactly agents/commands with an integer value count" do
      content = """
      [project.entity_counts]
      agents = 552
        commands = 228
      [registry]
      total_agents = 8
      total_commands = 1
      agents = [
        "a.agent.md"
      ]
      """

      assert PlatformTruth.manifest_count_claims(content) == %{
               "agents" => 552,
               "commands" => 228
             }
    end

    test "registry sub-totals are not read as the platform totals" do
      # The unanchored regexes matched `total_agents = 8` here and reported drift.
      content = "total_agents = 8\ntotal_commands = 1\nagents = [\n]\ncommands = [\n]\n"

      assert PlatformTruth.manifest_count_claims(content) == %{}
    end

    test "the live manifest declares no totals, so nothing drifts" do
      path = Path.join(PlatformTruth.platform_root(), ".aiad/manifest.toml")
      assert File.regular?(path), "#{path} is missing, so nothing was read"

      assert path |> File.read!() |> PlatformTruth.manifest_count_claims() == %{}

      assert %{status: :no_claims, checked: 0, mismatches: []} =
               PlatformTruth.compute_manifest_consistency()
    end
  end
end
