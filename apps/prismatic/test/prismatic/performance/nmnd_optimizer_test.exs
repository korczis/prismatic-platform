defmodule Prismatic.Performance.NmndOptimizerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Performance.{NmndOptimizer, PatternCache}

  # Create test files for scanning
  @test_files_dir "test/support/nmnd_test_files"

  setup_all do
    # Create test directory if it doesn't exist
    File.mkdir_p!(@test_files_dir)

    # Create test files with various NMND violations
    test_files = %{
      "blocking_violations.ex" =>
        "defmodule BlockingViolations do\n" <>
          "  # TODO: implement this function\n" <>
          "  def todo_function do\n" <>
          "    # " <>
          "FIXME" <>
          ": broken logic here\n" <>
          "    raise \"not implemented\"\n" <>
          "  end\n" <>
          "\n" <>
          "  # " <>
          "XXX" <>
          ": this is a hack\n" <>
          "  def hack_function, do: :ok\n" <>
          "end\n",
      "warning_violations.ex" => """
      defmodule WarningViolations do
        def random_function do
          Enum.random(1..10)
        end

        def debug_function do
          IO.inspect("debug output")
          IO.puts("another debug")
        end

        def sleep_function do
          Process.sleep(100)
        end
      end
      """,
      "clean_file.ex" => """
      defmodule CleanFile do
        @moduledoc "A clean file with no violations"

        def clean_function do
          :ok
        end

        def another_clean_function(param) do
          param * 2
        end
      end
      """,
      "mixed_violations.ex" => """
      defmodule MixedViolations do
        # TODO: clean this up
        def mixed_function do
          IO.inspect("debug") # TODO: remove this
          Enum.random([1, 2, 3])
        end
      end
      """
    }

    # Write test files
    Enum.each(test_files, fn {filename, content} ->
      File.write!(Path.join(@test_files_dir, filename), content)
    end)

    file_paths = Map.keys(test_files) |> Enum.map(&Path.join(@test_files_dir, &1))

    on_exit(fn ->
      # Clean up test files
      File.rm_rf!(@test_files_dir)
    end)

    %{test_files: file_paths, test_dir: @test_files_dir}
  end

  setup do
    # Start required services
    {:ok, _cache} = start_supervised(PatternCache)
    :ok
  end

  describe "optimized file scanning" do
    test "scans files with optimizations enabled", %{test_files: files} do
      violations = NmndOptimizer.scan_files_optimized(files, :all, 4)

      assert is_list(violations)
      assert length(violations) > 0

      # Should find violations in test files
      file_names = Enum.map(violations, & &1.file) |> Enum.uniq()
      # At least violations and mixed files
      assert length(file_names) >= 2

      # Check violation structure
      violation = List.first(violations)
      assert Map.has_key?(violation, :file)
      assert Map.has_key?(violation, :line)
      assert Map.has_key?(violation, :pattern)
      assert Map.has_key?(violation, :severity)
      assert Map.has_key?(violation, :fix)
    end

    test "respects severity filtering", %{test_files: files} do
      blocking_violations = NmndOptimizer.scan_files_optimized(files, :blocking, 4)
      all_violations = NmndOptimizer.scan_files_optimized(files, :all, 4)

      assert is_list(blocking_violations)
      assert is_list(all_violations)
      assert length(all_violations) >= length(blocking_violations)

      # All blocking violations should have blocking severity
      assert Enum.all?(blocking_violations, fn v -> v.severity == :blocking end)
    end

    test "handles empty file list gracefully" do
      violations = NmndOptimizer.scan_files_optimized([], :all, 4)
      assert violations == []
    end

    test "handles non-existent files gracefully" do
      non_existent_files = ["non_existent1.ex", "non_existent2.ex"]
      violations = NmndOptimizer.scan_files_optimized(non_existent_files, :all, 4)

      # Should not crash, might return empty or error entries
      assert is_list(violations)
    end
  end

  describe "enhanced file scanning" do
    test "uses all optimization features", %{test_files: files} do
      violations =
        NmndOptimizer.scan_files_enhanced(files,
          severity: :all,
          max_concurrency: 8,
          memory_limit_mb: 512,
          enable_caching: true,
          enable_telemetry: true
        )

      assert is_list(violations)
      assert length(violations) > 0
    end

    test "can disable caching", %{test_files: files} do
      violations_cached =
        NmndOptimizer.scan_files_enhanced(files,
          enable_caching: true
        )

      violations_uncached =
        NmndOptimizer.scan_files_enhanced(files,
          enable_caching: false
        )

      # Results should be the same regardless of caching
      assert length(violations_cached) == length(violations_uncached)

      # Sort both lists by file and line for comparison
      sort_violations = fn violations ->
        Enum.sort_by(violations, fn v -> {v.file, v.line, v.pattern} end)
      end

      sorted_cached = sort_violations.(violations_cached)
      sorted_uncached = sort_violations.(violations_uncached)

      assert sorted_cached == sorted_uncached
    end

    test "adjusts concurrency based on memory limits", %{test_files: files} do
      # Test with low memory limit - should still work
      violations =
        NmndOptimizer.scan_files_enhanced(files,
          max_concurrency: 16,
          # Very low limit
          memory_limit_mb: 64
        )

      assert is_list(violations)
      assert length(violations) > 0
    end
  end

  describe "single file optimization" do
    test "scans single file with optimizations", %{test_dir: dir} do
      file_path = Path.join(dir, "blocking_violations.ex")

      violations = NmndOptimizer.scan_file_optimized(file_path, :blocking)

      assert is_list(violations)
      assert length(violations) > 0

      # Should find TODO, FIXME, and not implemented violations
      patterns = Enum.map(violations, & &1.pattern)
      assert "TODO comments" in patterns
      assert "FIXME comments" in patterns
    end

    test "handles non-existent file gracefully" do
      violations = NmndOptimizer.scan_file_optimized("non_existent.ex", :all)
      assert violations == []
    end
  end

  describe "pattern cache integration" do
    test "warms pattern cache successfully" do
      initial_stats = PatternCache.stats()

      :ok = NmndOptimizer.warm_pattern_cache()

      warmed_stats = PatternCache.stats()
      assert warmed_stats.cache_size >= initial_stats.cache_size
    end

    test "scanning performance improves after cache warming", %{test_files: files} do
      # First scan (cold cache)
      {cold_time, cold_violations} =
        :timer.tc(fn ->
          NmndOptimizer.scan_files_optimized(files, :all, 4)
        end)

      # Warm cache
      NmndOptimizer.warm_pattern_cache()

      # Second scan (warm cache)
      {warm_time, warm_violations} =
        :timer.tc(fn ->
          NmndOptimizer.scan_files_optimized(files, :all, 4)
        end)

      # Results should be the same
      assert length(cold_violations) == length(warm_violations)

      # Warm cache should be faster or at least not significantly slower
      cold_ms = div(cold_time, 1000)
      warm_ms = div(warm_time, 1000)

      IO.puts("Cache warming effect - Cold: #{cold_ms}ms, Warm: #{warm_ms}ms")

      # Warm cache should not be more than 50% slower (allowing for test variance)
      assert warm_ms < cold_ms * 1.5
    end
  end

  describe "performance statistics" do
    test "provides comprehensive performance statistics" do
      stats = NmndOptimizer.performance_stats()

      assert Map.has_key?(stats, :pattern_cache)
      assert Map.has_key?(stats, :memory)
      assert Map.has_key?(stats, :system)
      assert Map.has_key?(stats, :configuration)

      # Check pattern cache stats structure
      assert Map.has_key?(stats.pattern_cache, :cache_size)
      assert Map.has_key?(stats.pattern_cache, :hit_rate_pct)

      # Check memory stats structure
      assert Map.has_key?(stats.memory, :total_memory_bytes)
      assert Map.has_key?(stats.memory, :utilization_pct)

      # Check system stats
      assert Map.has_key?(stats.system, :schedulers)
      assert Map.has_key?(stats.system, :otp_release)
    end
  end

  describe "benchmark functionality" do
    test "benchmarks scanning performance", %{test_files: files} do
      results = NmndOptimizer.benchmark_scan_performance(files)

      assert Map.has_key?(results, :files_count)
      assert Map.has_key?(results, :unoptimized_duration_ms)
      assert Map.has_key?(results, :optimized_duration_ms)
      assert Map.has_key?(results, :speedup_factor)
      assert Map.has_key?(results, :violations_match)

      assert results.files_count == length(files)
      assert is_number(results.speedup_factor)
      assert is_boolean(results.violations_match)

      # Violations should match between optimized and unoptimized
      assert results.violations_match == true

      IO.puts(
        "Benchmark results - Speedup: #{results.speedup_factor}x, " <>
          "Unoptimized: #{results.unoptimized_duration_ms}ms, " <>
          "Optimized: #{results.optimized_duration_ms}ms"
      )
    end

    test "handles empty file list in benchmark" do
      results = NmndOptimizer.benchmark_scan_performance([])

      assert results.files_count == 0
      assert is_number(results.speedup_factor)
      assert results.violations_match == true
    end
  end

  describe "configuration and tuning" do
    test "configures optimization parameters" do
      assert :ok =
               NmndOptimizer.configure_optimization(
                 default_concurrency: 8,
                 memory_limit_mb: 1024
               )

      # Configuration should be updated (this tests the Config integration)
      # The actual values would be checked through Config module
    end

    test "ignores unknown configuration keys" do
      # Should not crash with unknown keys
      assert :ok =
               NmndOptimizer.configure_optimization(
                 unknown_key: "unknown_value",
                 default_concurrency: 4
               )
    end
  end

  describe "error handling and edge cases" do
    test "handles files with reading errors gracefully" do
      # Create a directory with the same name as a file we expect
      fake_file_path = Path.join(@test_files_dir, "directory_not_file")
      File.mkdir_p!(fake_file_path)

      violations = NmndOptimizer.scan_file_optimized(fake_file_path, :all)

      # Should return empty list, not crash
      assert violations == []

      # Clean up
      File.rm_rf!(fake_file_path)
    end

    test "handles very large concurrency values", %{test_files: files} do
      # Should not crash with very high concurrency
      violations =
        NmndOptimizer.scan_files_enhanced(files,
          max_concurrency: 1000,
          memory_limit_mb: 2048
        )

      assert is_list(violations)
    end

    test "handles zero concurrency gracefully", %{test_files: files} do
      # Should default to safe minimum
      violations =
        NmndOptimizer.scan_files_enhanced(files,
          max_concurrency: 0
        )

      assert is_list(violations)
    end
  end

  describe "integration with memory bounded processing" do
    test "processes large file sets without memory issues", %{test_dir: dir} do
      # Create many small test files to simulate large file set
      large_file_set =
        Enum.map(1..50, fn i ->
          file_path = Path.join(dir, "test_file_#{i}.ex")

          File.write!(file_path, """
          defmodule TestFile#{i} do
            # TODO: implement module #{i}
            def function_#{i}, do: :ok
          end
          """)

          file_path
        end)

      violations =
        NmndOptimizer.scan_files_enhanced(large_file_set,
          # Relatively low memory limit
          memory_limit_mb: 128,
          max_concurrency: 8
        )

      assert is_list(violations)
      # Should find at least one TODO per file
      assert length(violations) >= 50

      # Clean up
      Enum.each(large_file_set, &File.rm!/1)
    end
  end
end
