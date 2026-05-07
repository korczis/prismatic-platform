defmodule Prismatic.Performance.NmndOptimizationTest do
  @moduledoc """
  Comprehensive performance testing suite for NMND optimization deployment.

  This test suite validates the performance characteristics of the NMND
  optimization system before and after production deployment.

  Test Categories:
  1. Performance benchmarks (standard vs optimized)
  2. Memory usage and bounds verification
  3. Concurrency scaling behavior
  4. Cache efficiency validation
  5. CI/CD integration testing
  6. Stress testing and edge cases
  """

  use ExUnit.Case, async: false

  alias Prismatic.Performance.{MemoryBoundedProcessing, NmndOptimizer, PatternCache}

  require Logger

  @moduletag :performance
  @moduletag timeout: 300_000  # 5 minutes for comprehensive tests

  # Test configuration
  @test_scope "apps/prismatic/test/fixtures/nmnd_test_files"
  @large_test_scope "apps/"
  @benchmark_iterations 5
  @memory_limit_mb 512
  @max_concurrency 8

  setup_all do
    # Create test fixture files if they don't exist
    create_test_fixtures()

    # Warm up the system
    :ok = NmndOptimizer.warm_pattern_cache()

    on_exit(fn ->
      # Cleanup
      PatternCache.clear()
    end)

    :ok
  end

  setup do
    # Reset state between tests
    PatternCache.clear()
    :ok = NmndOptimizer.warm_pattern_cache()

    :ok
  end

  describe "Performance Benchmarks" do
    @tag :benchmark
    test "optimized scanning is significantly faster than standard" do
      files = discover_test_files(@test_scope)

      # Skip test if no files found
      if Enum.empty?(files) do
        Logger.warning("No test files found, creating minimal test set")
        files = create_minimal_test_set()
      end

      # Benchmark standard vs optimized
      results = NmndOptimizer.benchmark_scan_performance(files)

      # Performance assertions
      assert results.speedup_factor >= 5.0,
        "Expected at least 5x speedup, got #{results.speedup_factor}x"

      assert results.optimized_duration_ms < results.unoptimized_duration_ms,
        "Optimized scan should be faster"

      assert results.violations_match == true,
        "Optimized and standard scans should find the same violations"

      # Log performance metrics
      Logger.info("Performance benchmark results: #{inspect(results)}")
    end

    @tag :benchmark
    test "throughput scaling with file count" do
      test_cases = [
        {10, "small"},
        {100, "medium"},
        {500, "large"}
      ]

      for {file_count, size} <- test_cases do
        files = create_test_files(file_count)

        start_time = System.monotonic_time(:millisecond)
        violations = NmndOptimizer.scan_files_enhanced(files,
          severity: :all,
          max_concurrency: @max_concurrency,
          enable_caching: true
        )
        duration = System.monotonic_time(:millisecond) - start_time

        throughput = file_count * 1000 / duration

        # Log throughput for analysis
        Logger.info("#{size} dataset (#{file_count} files): #{throughput} files/sec")

        # Basic performance expectations
        assert throughput > 10.0, "Throughput too low: #{throughput} files/sec"
        assert duration < 30_000, "Scan took too long: #{duration}ms"
        assert is_list(violations), "Should return violations list"
      end
    end

    @tag :benchmark
    test "pattern cache effectiveness" do
      files = discover_test_files(@test_scope)

      # First scan (cold cache)
      PatternCache.clear()
      start_time = System.monotonic_time(:millisecond)
      _violations1 = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        enable_caching: true
      )
      cold_duration = System.monotonic_time(:millisecond) - start_time

      # Second scan (warm cache)
      start_time = System.monotonic_time(:millisecond)
      _violations2 = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        enable_caching: true
      )
      warm_duration = System.monotonic_time(:millisecond) - start_time

      # Cache should improve performance
      cache_speedup = cold_duration / max(warm_duration, 1)

      assert cache_speedup >= 1.2,
        "Cache should provide at least 20% speedup, got #{cache_speedup}x"

      # Check cache statistics
      cache_stats = PatternCache.stats()
      assert cache_stats.cache_hits > 0, "Should have cache hits on warm run"
      assert cache_stats.hit_rate_pct > 50.0, "Hit rate should be reasonable"

      Logger.info("Cache effectiveness: #{cache_speedup}x speedup, #{cache_stats.hit_rate_pct}% hit rate")
    end
  end

  describe "Memory Management" do
    @tag :memory
    test "memory usage stays within bounds" do
      # Create larger test set for memory testing
      files = create_test_files(1000)

      initial_memory = get_memory_usage()

      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        memory_limit_mb: @memory_limit_mb,
        enable_caching: true
      )

      peak_memory = get_memory_usage()
      memory_increase_mb = (peak_memory - initial_memory) / 1024 / 1024

      # Memory usage assertions
      assert memory_increase_mb < @memory_limit_mb,
        "Memory usage exceeded limit: #{memory_increase_mb}MB > #{@memory_limit_mb}MB"

      # Should not cause OOM
      assert is_list(violations), "Should successfully complete scan"

      # Log memory usage
      Logger.info("Memory usage: #{memory_increase_mb}MB increase")
    end

    @tag :memory
    test "memory bounded processing prevents OOM" do
      # Simulate memory pressure
      files = create_test_files(2000)  # Large file set

      # Should complete without crashing even with low memory limit
      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: 4,  # Reduced concurrency for memory test
        memory_limit_mb: 256,  # Low memory limit
        enable_caching: false  # No cache to save memory
      )

      assert is_list(violations), "Should complete scan despite memory constraints"
    end

    @tag :memory
    test "garbage collection pressure monitoring" do
      files = create_test_files(500)

      # Monitor GC stats
      gc_stats_before = :erlang.statistics(:garbage_collection)

      _violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        enable_caching: true
      )

      gc_stats_after = :erlang.statistics(:garbage_collection)

      # Calculate GC pressure
      gc_count_diff = elem(gc_stats_after, 0) - elem(gc_stats_before, 0)

      # Should not trigger excessive GC
      assert gc_count_diff < 50, "Too many GC cycles: #{gc_count_diff}"

      Logger.info("GC cycles during scan: #{gc_count_diff}")
    end
  end

  describe "Concurrency Scaling" do
    @tag :concurrency
    test "adaptive concurrency improves performance" do
      files = create_test_files(200)

      concurrency_levels = [1, 4, 8, 16]
      results = %{}

      for concurrency <- concurrency_levels do
        start_time = System.monotonic_time(:millisecond)

        _violations = NmndOptimizer.scan_files_enhanced(files,
          severity: :all,
          max_concurrency: concurrency,
          enable_caching: true
        )

        duration = System.monotonic_time(:millisecond) - start_time
        throughput = length(files) * 1000 / duration

        results = Map.put(results, concurrency, %{
          duration: duration,
          throughput: throughput
        })

        Logger.info("Concurrency #{concurrency}: #{throughput} files/sec")
      end

      # Performance should generally improve with concurrency up to a point
      single_thread = results[1].throughput
      multi_thread = results[4].throughput

      assert multi_thread > single_thread * 1.5,
        "Multi-threading should improve throughput significantly"
    end

    @tag :concurrency
    test "concurrency respects system limits" do
      files = create_test_files(100)

      # Test with very high concurrency request
      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: 1000,  # Unreasonably high
        enable_caching: true
      )

      # Should complete successfully (system should limit actual concurrency)
      assert is_list(violations), "Should handle excessive concurrency gracefully"
    end
  end

  describe "CI/CD Integration" do
    @tag :integration
    test "CI mode produces expected output format" do
      files = create_test_files(50)

      # Capture Mix.shell output for CI mode
      output = capture_mix_task_output(fn ->
        System.cmd("mix", ["nmnd.optimized", "--ci", "--scope", "test/fixtures"],
                   env: [{"MIX_ENV", "test"}])
      end)

      # Should contain CI environment variables
      assert String.contains?(output, "NMND_VIOLATIONS_TOTAL=")
      assert String.contains?(output, "NMND_VIOLATIONS_BLOCKING=")
      assert String.contains?(output, "NMND_COMPLIANCE_PCT=")
      assert String.contains?(output, "NMND_SCAN_DURATION_MS=")
      assert String.contains?(output, "NMND_THROUGHPUT_FILES_PER_SEC=")
    end

    @tag :integration
    test "performance meets CI timeout requirements" do
      files = discover_test_files(@large_test_scope)

      start_time = System.monotonic_time(:millisecond)

      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: 16,
        enable_caching: true
      )

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within CI timeout (30 seconds)
      assert duration < 30_000,
        "Scan took #{duration}ms, exceeds CI timeout of 30s"

      assert is_list(violations), "Should return violations list"

      Logger.info("CI performance test: #{duration}ms for #{length(files)} files")
    end
  end

  describe "Stress Testing" do
    @tag :stress
    test "handles large codebase scanning" do
      # Test with actual application files
      files = discover_test_files("apps/")

      if length(files) < 100 do
        files = create_test_files(500)  # Fallback for minimal test env
      end

      start_time = System.monotonic_time(:millisecond)

      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: 32,
        memory_limit_mb: 2048,
        enable_caching: true
      )

      duration = System.monotonic_time(:millisecond) - start_time
      throughput = length(files) * 1000 / duration

      # Performance expectations for large codebase
      assert throughput > 50.0, "Throughput too low for large codebase: #{throughput}"
      assert duration < 60_000, "Large scan took too long: #{duration}ms"
      assert is_list(violations), "Should complete large scan successfully"

      Logger.info("Large codebase test: #{length(files)} files, #{throughput} files/sec")
    end

    @tag :stress
    test "repeated scanning stability" do
      files = create_test_files(100)

      # Run multiple iterations
      results = for i <- 1..@benchmark_iterations do
        start_time = System.monotonic_time(:millisecond)

        violations = NmndOptimizer.scan_files_enhanced(files,
          severity: :all,
          max_concurrency: @max_concurrency,
          enable_caching: true
        )

        duration = System.monotonic_time(:millisecond) - start_time

        {i, duration, length(violations)}
      end

      durations = Enum.map(results, fn {_, duration, _} -> duration end)
      violation_counts = Enum.map(results, fn {_, _, count} -> count end)

      # Performance should be stable across iterations
      avg_duration = Enum.sum(durations) / length(durations)
      max_duration = Enum.max(durations)
      min_duration = Enum.min(durations)

      # No more than 50% variance in duration
      variance = (max_duration - min_duration) / avg_duration
      assert variance < 0.5, "Performance too variable: #{variance * 100}%"

      # Violation counts should be consistent
      unique_counts = Enum.uniq(violation_counts)
      assert length(unique_counts) == 1, "Inconsistent violation detection"

      Logger.info("Stability test: avg #{avg_duration}ms, variance #{variance * 100}%")
    end
  end

  describe "Error Handling" do
    @tag :error_handling
    test "handles corrupted files gracefully" do
      # Create test files including some problematic ones
      files = create_test_files_with_issues(50)

      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        enable_caching: true
      )

      # Should complete despite file issues
      assert is_list(violations), "Should handle problematic files gracefully"
    end

    @tag :error_handling
    test "handles timeout scenarios" do
      files = create_test_files(100)

      # Test with very low timeout (should handle gracefully)
      violations = NmndOptimizer.scan_files_enhanced(files,
        severity: :all,
        max_concurrency: @max_concurrency,
        enable_caching: true,
        task_timeout: 1  # 1ms timeout - very low
      )

      # Should handle timeouts gracefully (may return partial results)
      assert is_list(violations), "Should handle timeouts gracefully"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_fixtures do
    fixture_dir = @test_scope
    File.mkdir_p!(fixture_dir)

    # Create various test files with NMND violations
    test_files = [
      {"blocking_violations.ex", """
      defmodule Test.BlockingViolations do
        # TODO: Implement this function
        def test_function do
          raise "not implemented"
        end

        # FIXME: This is a hack
        def another_function do
          # XXX: Remove this
          :ok
        end
      end
      """},

      {"warning_violations.ex", """
      defmodule Test.WarningViolations do
        def random_function do
          Enum.random([1, 2, 3])
        end

        def debug_function do
          IO.inspect("debug output")
          Process.sleep(1000)
        end
      end
      """},

      {"clean_code.ex", """
      defmodule Test.CleanCode do
        @spec add(integer(), integer()) :: integer()
        def add(a, b) when is_integer(a) and is_integer(b) do
          a + b
        end

        @spec multiply(integer(), integer()) :: integer()
        def multiply(a, b) when is_integer(a) and is_integer(b) do
          a * b
        end
      end
      """}
    ]

    for {filename, content} <- test_files do
      File.write!(Path.join(fixture_dir, filename), content)
    end
  end

  defp create_minimal_test_set do
    [
      Path.join(@test_scope, "blocking_violations.ex"),
      Path.join(@test_scope, "warning_violations.ex"),
      Path.join(@test_scope, "clean_code.ex")
    ]
  end

  defp create_test_files(count) when count <= 100 do
    # Use existing fixtures for small counts
    base_files = create_minimal_test_set()
    Stream.cycle(base_files) |> Enum.take(count)
  end

  defp create_test_files(count) do
    # Generate temporary files for larger counts
    temp_dir = System.tmp_dir!()
    test_dir = Path.join(temp_dir, "nmnd_test_#{:rand.uniform(10000)}")
    File.mkdir_p!(test_dir)

    templates = [
      """
      defmodule Test.Generated{i} do
        def function_{i} do
          # Some implementation
          :ok
        end
      end
      """,
      """
      defmodule Test.Violations{i} do
        # TODO: Fix this function
        def todo_function_{i} do
          raise "not implemented"
        end
      end
      """,
      """
      defmodule Test.Clean{i} do
        @spec process(any()) :: :ok
        def process(_data) do
          :ok
        end
      end
      """
    ]

    for i <- 1..count do
      template = Enum.random(templates)
      content = String.replace(template, "{i}", Integer.to_string(i))
      filename = Path.join(test_dir, "test_#{i}.ex")
      File.write!(filename, content)
    end

    Path.wildcard(Path.join(test_dir, "*.ex"))
  end

  defp create_test_files_with_issues(count) do
    temp_dir = System.tmp_dir!()
    test_dir = Path.join(temp_dir, "nmnd_issues_test_#{:rand.uniform(10000)}")
    File.mkdir_p!(test_dir)

    for i <- 1..count do
      content = case rem(i, 10) do
        0 -> "invalid elixir syntax {"  # Syntax error
        1 -> String.duplicate("x", 1_000_000)  # Very large file
        _ -> """
             defmodule Test.Normal#{i} do
               def function_#{i}, do: :ok
             end
             """
      end

      filename = Path.join(test_dir, "test_#{i}.ex")
      File.write!(filename, content)
    end

    Path.wildcard(Path.join(test_dir, "*.ex"))
  end

  defp discover_test_files(scope) do
    if File.exists?(scope) do
      Path.wildcard("#{scope}/**/*.{ex,exs}")
    else
      []
    end
  end

  defp get_memory_usage do
    :erlang.memory(:total)
  end

  defp capture_mix_task_output(fun) do
    ExUnit.CaptureIO.capture_io(:stdout, fun)
  end
end
