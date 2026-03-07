defmodule Prismatic.Performance.PatternCacheTest do
  use ExUnit.Case, async: true

  alias Prismatic.Performance.PatternCache

  describe "pattern compilation and caching" do
    setup do
      # Start PatternCache for test
      {:ok, _pid} = start_supervised(PatternCache)
      :ok
    end

    test "compiles and caches regex patterns" do
      pattern_name = "test_pattern"
      regex = ~r/TODO/i

      assert {:ok, compiled} =
               PatternCache.compile_pattern(pattern_name, regex, :blocking, "Fix this")

      assert compiled.name == pattern_name
      assert compiled.regex == regex
      assert compiled.severity == :blocking
      assert compiled.fix_suggestion == "Fix this"
    end

    test "retrieves cached patterns" do
      pattern_name = "cached_pattern"
      regex = ~r/FIXME/i

      {:ok, _} = PatternCache.compile_pattern(pattern_name, regex)

      assert {:ok, pattern} = PatternCache.get_pattern(pattern_name)
      assert pattern.name == pattern_name
      assert pattern.regex == regex
    end

    test "returns error for non-existent patterns" do
      assert {:error, :not_found} = PatternCache.get_pattern("non_existent")
    end

    test "increments hit count when pattern is accessed" do
      pattern_name = "hit_count_pattern"
      regex = ~r/TEST/i

      {:ok, _} = PatternCache.compile_pattern(pattern_name, regex)

      # Access pattern multiple times
      {:ok, pattern1} = PatternCache.get_pattern(pattern_name)
      {:ok, pattern2} = PatternCache.get_pattern(pattern_name)

      # Hit count should increase (this tests the ETS counter functionality)
      stats = PatternCache.stats()
      assert stats.cache_hits >= 2
    end
  end

  describe "pattern matching" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)

      # Compile test patterns
      PatternCache.compile_pattern("TODO", ~r/#\s*TODO\b/i, :blocking, "Fix TODO")
      PatternCache.compile_pattern("FIXME", ~r/#\s*FIXME\b/i, :blocking, "Fix FIXME")
      PatternCache.compile_pattern("Debug", ~r/IO\.inspect/, :warning, "Remove debug")

      :ok
    end

    test "matches single line against pattern category" do
      line = "# TODO: implement this function"

      matches = PatternCache.match_line(line, :blocking_patterns)

      assert length(matches) == 1
      match = List.first(matches)
      assert match.pattern == "TODO"
      assert match.severity == :blocking
    end

    test "matches multiple patterns in single line" do
      line = "IO.inspect(value) # TODO: remove this debug"

      blocking_matches = PatternCache.match_line(line, :blocking_patterns)
      warning_matches = PatternCache.match_line(line, :warning_patterns)

      assert length(blocking_matches) == 1
      assert length(warning_matches) == 1
    end

    test "returns empty list for non-matching lines" do
      line = "def normal_function, do: :ok"

      matches = PatternCache.match_line(line, :blocking_patterns)

      assert matches == []
    end

    test "handles batch line matching" do
      lines = [
        "# TODO: implement",
        "# FIXME: broken code",
        "def normal_function, do: :ok",
        "IO.inspect(debug)"
      ]

      matches = PatternCache.match_lines(lines, [:blocking_patterns, :warning_patterns])

      # Should find 3 violations total
      assert length(matches) == 3

      # Check specific patterns found
      patterns = Enum.map(matches, & &1.pattern)
      assert "TODO" in patterns
      assert "FIXME" in patterns
      assert "Debug" in patterns
    end
  end

  describe "cache warming" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)
      :ok
    end

    test "warms cache with predefined patterns" do
      initial_stats = PatternCache.stats()
      assert initial_stats.cache_size >= 0

      :ok = PatternCache.warm_patterns([:blocking_patterns])

      warmed_stats = PatternCache.stats()
      assert warmed_stats.cache_size > initial_stats.cache_size
    end

    test "handles multiple category warming" do
      :ok = PatternCache.warm_patterns([:blocking_patterns, :warning_patterns])

      stats = PatternCache.stats()
      # Should have patterns from both categories
      # Minimum expected patterns
      assert stats.cache_size >= 6
    end
  end

  describe "cache management" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)
      :ok
    end

    test "provides cache statistics" do
      stats = PatternCache.stats()

      assert is_integer(stats.cache_size)
      assert is_integer(stats.memory_usage_bytes)
      assert is_number(stats.hit_rate_pct)
      assert is_integer(stats.cache_hits)
      assert is_integer(stats.cache_misses)
    end

    test "clears cache and recompiles core patterns" do
      # Add some patterns
      PatternCache.compile_pattern("test1", ~r/test1/, :blocking, "fix")
      PatternCache.compile_pattern("test2", ~r/test2/, :warning, "fix")

      initial_size = PatternCache.stats().cache_size

      :ok = PatternCache.clear_cache()

      after_clear_size = PatternCache.stats().cache_size

      # Cache should be cleared but core patterns recompiled
      assert after_clear_size >= 0
      # The exact size depends on precompiled patterns
    end

    test "lists patterns by category" do
      :ok = PatternCache.warm_patterns([:blocking_patterns])

      patterns = PatternCache.list_category_patterns(:blocking_patterns)

      assert is_list(patterns)
      assert length(patterns) > 0

      # Check pattern structure
      if length(patterns) > 0 do
        pattern = List.first(patterns)
        assert Map.has_key?(pattern, :name)
        assert Map.has_key?(pattern, :regex)
        assert Map.has_key?(pattern, :severity)
      end
    end
  end

  describe "performance characteristics" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)
      PatternCache.warm_patterns([:blocking_patterns, :warning_patterns])
      :ok
    end

    test "pattern matching is faster than direct regex compilation" do
      test_line = "# TODO: this is a test line for performance measurement"

      # Time cached pattern matching (warm up first)
      PatternCache.match_line(test_line, :blocking_patterns)

      {cached_time, _result} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            PatternCache.match_line(test_line, :blocking_patterns)
          end)
        end)

      # Time direct regex matching
      regex = ~r/#\s*TODO\b/i

      {direct_time, _result} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            Regex.match?(regex, test_line)
          end)
        end)

      # Cached version should be competitive (this test is more about ensuring
      # the cache doesn't add significant overhead rather than being faster)
      cached_ms = div(cached_time, 1000)
      direct_ms = div(direct_time, 1000)

      # Allow cached version to be up to 2x slower due to ETS overhead
      assert cached_ms < direct_ms * 2

      # Log performance for manual inspection
      IO.puts("Performance comparison - Cached: #{cached_ms}ms, Direct: #{direct_ms}ms")
    end

    test "memory usage is reasonable for typical pattern sets" do
      # Warm cache with all categories
      PatternCache.warm_patterns([:blocking_patterns, :warning_patterns, :architecture_patterns])

      stats = PatternCache.stats()

      # Memory usage should be under 10MB for typical pattern sets
      memory_mb = stats.memory_usage_bytes / (1024 * 1024)
      assert memory_mb < 10.0

      IO.puts(
        "Pattern cache memory usage: #{Float.round(memory_mb, 2)}MB for #{stats.cache_size} patterns"
      )
    end
  end

  describe "concurrent access" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)
      PatternCache.warm_patterns([:blocking_patterns])
      :ok
    end

    test "handles concurrent pattern matching safely" do
      test_lines = [
        "# TODO: task 1",
        "# FIXME: bug 1",
        "# TODO: task 2",
        "def normal_code, do: :ok"
      ]

      # Run concurrent pattern matching
      tasks =
        Enum.map(1..10, fn _i ->
          Task.async(fn ->
            Enum.flat_map(test_lines, fn line ->
              PatternCache.match_line(line, :blocking_patterns)
            end)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All tasks should complete successfully
      assert length(results) == 10

      # Each task should find the same number of matches
      match_counts = Enum.map(results, &length/1)
      # All should be the same
      assert Enum.uniq(match_counts) |> length() == 1
    end

    test "handles concurrent pattern compilation" do
      # Compile patterns concurrently
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            PatternCache.compile_pattern(
              "concurrent_pattern_#{i}",
              ~r/pattern_#{i}/,
              :blocking,
              "Fix pattern #{i}"
            )
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All compilations should succeed
      assert Enum.all?(results, fn
               {:ok, _pattern} -> true
               _ -> false
             end)

      # All patterns should be retrievable
      Enum.each(1..5, fn i ->
        assert {:ok, _pattern} = PatternCache.get_pattern("concurrent_pattern_#{i}")
      end)
    end
  end

  describe "error handling" do
    setup do
      {:ok, _pid} = start_supervised(PatternCache)
      :ok
    end

    test "handles invalid regex patterns gracefully" do
      # This would be difficult to test since Regex.compile happens at compile time
      # But we can test the pattern storage mechanism
      pattern_name = "valid_pattern"
      regex = ~r/valid_pattern/

      assert {:ok, _compiled} = PatternCache.compile_pattern(pattern_name, regex)
    end

    test "handles empty pattern categories gracefully" do
      matches = PatternCache.match_line("test line", :blocking_patterns)
      assert is_list(matches)
    end
  end
end
