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

  describe "report/0" do
    test "returns a string with key metrics" do
      report = PlatformTruth.report()
      assert is_binary(report)
      assert String.contains?(report, "PLATFORM TRUTH REPORT")
      assert String.contains?(report, "APPS:")
      assert String.contains?(report, "AIAD AGENTS:")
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
    end
  end
end
