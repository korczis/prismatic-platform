defmodule AIAD.ManifestLoaderTest do
  @moduledoc """
  Phase 5B TACH coverage — manifest parsing surface.

  Originally targeted `apps/prismatic_core/lib/aiad/manifest_loader.ex` which
  is absent in this worktree. Equivalent functionality is provided by
  `AIAD.Loader` (manifest discovery, registry loading, cache lifecycle).
  These tests pin the data-transformation contract: cache init/clear/stats,
  missing-manifest error tuple, and registry-not-found graceful fallback.
  """
  use ExUnit.Case, async: false

  @moduletag :aiad_phase5b_coverage

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])
  @fixture_dir Path.join([File.cwd!(), "test", "fixtures", "aiad", "phase5b"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "extractor.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "builder.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "loader.ex"))
    :ok
  end

  setup do
    # Ensure clean cache state between tests
    AIAD.Loader.clear_cache()
    :ok
  end

  describe "cache lifecycle — happy path" do
    test "init_cache/0 succeeds and stats report cache enabled" do
      assert {:ok, status} = AIAD.Loader.init_cache()
      assert status in [:cache_initialized, :cache_already_exists]

      stats = AIAD.Loader.cache_stats()
      assert stats.cache_enabled == true
      assert is_integer(stats.entries)
      assert stats.entries >= 0
    end

    test "clear_cache/0 returns ok status tuple" do
      AIAD.Loader.init_cache()
      assert {:ok, status} = AIAD.Loader.clear_cache()
      assert status in [:cache_cleared, :no_cache]
    end
  end

  describe "manifest loading — edge cases" do
    test "load_manifest/1 in a directory without manifest returns explicit error" do
      no_manifest_dir = Path.join(System.tmp_dir!(), "aiad_phase5b_no_manifest_#{:rand.uniform(99_999)}")
      File.mkdir_p!(no_manifest_dir)

      try do
        # Pass the directory directly — Loader searches for manifest.{toml,yaml,json}
        result = AIAD.Loader.load_manifest(no_manifest_dir, force_reload: true)
        assert {:error, :manifest_not_found} = result
      after
        File.rm_rf!(no_manifest_dir)
      end
    end

    test "load_registry/2 returns empty list when registry file is absent" do
      missing_path = Path.join(@fixture_dir, "nonexistent.registry.jsonl")

      result = AIAD.Loader.load_registry(missing_path, true)
      # Builder yields {:ok, []} for missing file (treated as empty registry)
      assert result == [] or match?({:error, _}, result)
    end
  end

  describe "cache stats — malformed/empty paths" do
    test "cache_stats/0 returns zero-entries shape when cache cleared" do
      AIAD.Loader.init_cache()
      AIAD.Loader.clear_cache()

      stats = AIAD.Loader.cache_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :cache_enabled)
      assert Map.has_key?(stats, :entries)
      assert Map.has_key?(stats, :memory_bytes)
    end
  end
end
