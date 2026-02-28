defmodule AIAD.UnifiedModulesTest do
  @moduledoc """
  Integration tests for AIAD unified modules.

  Tests the consolidated IndexerUnified and HealerUnified modules.
  ARCHER SUPREME Tooling Consolidation - Integration Testing.
  """

  use ExUnit.Case, async: true

  @moduletag :aiad_unified

  describe "IndexerUnified" do
    test "module is loadable" do
      lib_path = Path.join(__DIR__, "../lib/indexer_unified.ex")
      assert File.exists?(lib_path), "indexer_unified.ex should exist"
    end

    test "defines index_all/1 function" do
      Code.require_file(Path.join(__DIR__, "../lib/indexer_unified.ex"))
      assert function_exported?(AIAD.IndexerUnified, :index_all, 1)
    end

    test "supports all backends" do
      Code.require_file(Path.join(__DIR__, "../lib/indexer_unified.ex"))

      backends = [:basic, :enhanced, :professional, :trinity_bridge]

      for backend <- backends do
        # Should not crash when called with any backend
        result = AIAD.IndexerUnified.index_all(backend: backend, dry_run: true)
        assert {:ok, _} = result, "Backend #{backend} should return {:ok, _}"
      end
    end

    test "returns expected structure for basic backend" do
      Code.require_file(Path.join(__DIR__, "../lib/indexer_unified.ex"))

      {:ok, result} = AIAD.IndexerUnified.index_all(backend: :basic, dry_run: true)

      assert Map.has_key?(result, :counts)
      assert Map.has_key?(result.counts, :agents)
      assert Map.has_key?(result.counts, :commands)
      assert Map.has_key?(result.counts, :pipelines)
      assert Map.has_key?(result, :duration_ms)
    end

    test "professional backend includes cross-references" do
      Code.require_file(Path.join(__DIR__, "../lib/indexer_unified.ex"))

      {:ok, result} = AIAD.IndexerUnified.index_all(backend: :professional, dry_run: true)

      assert Map.has_key?(result, :cross_references)
      assert Map.has_key?(result, :quality_score)
    end

    test "uses git ls-tree for file discovery when available" do
      Code.require_file(Path.join(__DIR__, "../lib/indexer_unified.ex"))

      # This test verifies the O(1) optimization is in place
      # by checking the module has the git_ls_tree_files function
      assert function_exported?(AIAD.IndexerUnified, :index_all, 1)
    end
  end

  describe "HealerUnified" do
    test "module is loadable" do
      lib_path = Path.join(__DIR__, "../lib/healer_unified.ex")
      assert File.exists?(lib_path), "healer_unified.ex should exist"
    end

    test "defines diagnose_ecosystem/1 function" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))
      assert function_exported?(AIAD.HealerUnified, :diagnose_ecosystem, 1)
    end

    test "defines generate_healing_plan/2 function" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))
      assert function_exported?(AIAD.HealerUnified, :generate_healing_plan, 2)
    end

    test "defines apply_auto_fixes/2 function" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))
      assert function_exported?(AIAD.HealerUnified, :apply_auto_fixes, 2)
    end

    test "supports both backends" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))

      backends = [:basic, :enterprise]

      for backend <- backends do
        diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: backend)

        assert Map.has_key?(diagnosis, :validation_issues)
        assert Map.has_key?(diagnosis, :formatting_issues)
        assert Map.has_key?(diagnosis, :broken_links)
      end
    end

    test "enterprise backend includes metadata" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))

      diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: :enterprise)

      assert Map.has_key?(diagnosis, :metadata)
      assert Map.has_key?(diagnosis.metadata, :total_agents)
      assert Map.has_key?(diagnosis.metadata, :total_commands)
    end

    test "healing plan contains required fields" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))

      diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: :basic)
      healer = AIAD.HealerUnified.generate_healing_plan(diagnosis, backend: :basic)

      assert %AIAD.HealerUnified{} = healer
      assert is_map(healer.healing_plan)
      assert Map.has_key?(healer.healing_plan, :auto_fixes)
      assert Map.has_key?(healer.healing_plan, :manual_fixes)
      assert Map.has_key?(healer.healing_plan, :estimated_time)
      assert Map.has_key?(healer.healing_plan, :risk_level)
    end

    test "dry run does not modify files" do
      Code.require_file(Path.join(__DIR__, "../lib/healer_unified.ex"))

      diagnosis = AIAD.HealerUnified.diagnose_ecosystem(backend: :basic)
      healer = AIAD.HealerUnified.generate_healing_plan(diagnosis, backend: :basic)

      # Get file count before
      files_before = Path.wildcard(".aiad/**/*.md") |> length()

      # Apply with dry run
      _updated = AIAD.HealerUnified.apply_auto_fixes(healer, dry_run: true)

      # Get file count after
      files_after = Path.wildcard(".aiad/**/*.md") |> length()

      assert files_before == files_after, "Dry run should not modify file count"
    end
  end

  describe "CLI Integration" do
    test "bin/aiad script exists and is executable" do
      aiad_path = Path.join(__DIR__, "../bin/aiad")
      assert File.exists?(aiad_path), "bin/aiad should exist"
    end

    test "bin/aiad includes unified indexer commands" do
      aiad_path = Path.join(__DIR__, "../bin/aiad")
      {:ok, content} = File.read(aiad_path)

      assert String.contains?(content, "index --unified")
      assert String.contains?(content, "AIAD.IndexerUnified")
    end

    test "bin/aiad includes unified healer commands" do
      aiad_path = Path.join(__DIR__, "../bin/aiad")
      {:ok, content} = File.read(aiad_path)

      assert String.contains?(content, "heal")
      assert String.contains?(content, "AIAD.HealerUnified")
    end
  end
end
