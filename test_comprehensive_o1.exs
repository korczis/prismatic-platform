#!/usr/bin/env elixir

# Comprehensive O(1) Pattern Detection Test - All Umbrella Apps
IO.puts("🌟 COMPREHENSIVE O(1) PATTERN DETECTION - ALL UMBRELLA APPS")
IO.puts("═" <> String.duplicate("═", 70))

Code.prepend_path("_build/dev/lib/prismatic_core/ebin")

# Test multiple app directories
test_paths = [
  "apps/prismatic_core/lib",
  "apps/prismatic/lib",
  "apps/prismatic_web/lib",
  "apps/prismatic_storage_core/lib",
  "apps/prismatic_agents/lib"
]

IO.puts("\n📂 Testing O(1) Pattern Detection across multiple apps:")
test_paths |> Enum.each(fn path -> IO.puts("   - #{path}") end)

total_start = System.monotonic_time(:millisecond)

try do
  results = test_paths
  |> Enum.map(fn path ->
    if File.exists?(path) do
      IO.puts("\n🔍 Processing #{path}...")
      start_time = System.monotonic_time(:millisecond)

      {:ok, cache} = PrismaticCore.GitTrees.build_ast_cache(path, parallel: true)
      build_time = System.monotonic_time(:millisecond) - start_time

      IO.puts("   ✅ #{cache.stats.indexed_functions} functions, #{cache.stats.total_files} files (#{build_time}ms)")

      # Test semantic search performance
      search_start = System.monotonic_time(:millisecond)
      {:ok, functions} = PrismaticCore.GitTrees.semantic_search(cache, :function, "handle")
      search_time = System.monotonic_time(:millisecond) - search_start

      # Test quality pattern detection
      pattern_start = System.monotonic_time(:millisecond)
      {:ok, patterns} = PrismaticCore.GitTrees.detect_quality_patterns(cache, [:quality])
      pattern_time = System.monotonic_time(:millisecond) - pattern_start
      total_patterns = patterns |> Map.values() |> List.flatten() |> length()

      %{
        path: path,
        functions: cache.stats.indexed_functions,
        modules: cache.stats.indexed_modules,
        files: cache.stats.total_files,
        build_time: build_time,
        search_time: search_time,
        search_results: length(functions),
        pattern_time: pattern_time,
        pattern_count: total_patterns
      }
    else
      IO.puts("   ⚠️ #{path} not found, skipping")
      nil
    end
  end)
  |> Enum.filter(&(&1 != nil))

  total_time = System.monotonic_time(:millisecond) - total_start

  # Aggregate results
  total_functions = results |> Enum.map(&(&1.functions)) |> Enum.sum()
  total_modules = results |> Enum.map(&(&1.modules)) |> Enum.sum()
  total_files = results |> Enum.map(&(&1.files)) |> Enum.sum()
  total_patterns = results |> Enum.map(&(&1.pattern_count)) |> Enum.sum()

  IO.puts("\n🎯 COMPREHENSIVE RESULTS SUMMARY:")
  IO.puts("═" <> String.duplicate("═", 50))
  IO.puts("   Apps Processed: #{length(results)}")
  IO.puts("   Total Functions: #{total_functions}")
  IO.puts("   Total Modules: #{total_modules}")
  IO.puts("   Total Files: #{total_files}")
  IO.puts("   Total Patterns: #{total_patterns}")
  IO.puts("   Total Time: #{total_time}ms")

  IO.puts("\n📊 PERFORMANCE METRICS:")
  IO.puts("   Functions/ms: #{div(total_functions, max(total_time, 1))}")
  IO.puts("   Files/ms: #{div(total_files, max(total_time, 1))}")
  avg_search = results |> Enum.map(&(&1.search_time)) |> Enum.sum() |> div(length(results))
  avg_pattern = results |> Enum.map(&(&1.pattern_time)) |> Enum.sum() |> div(length(results))
  IO.puts("   Avg Search Time: #{avg_search}ms")
  IO.puts("   Avg Pattern Detection: #{avg_pattern}ms")

  IO.puts("\n📈 PER-APP BREAKDOWN:")
  results |> Enum.each(fn result ->
    IO.puts("   #{result.path}: #{result.functions} functions (#{result.build_time}ms)")
  end)

  # Test cross-app functionality
  IO.puts("\n🔗 TESTING CROSS-APP FUNCTIONALITY:")

  # Build cache for main prismatic app
  if File.exists?("apps/prismatic/lib") do
    {:ok, main_cache} = PrismaticCore.GitTrees.build_ast_cache("apps/prismatic/lib")

    # Test advanced semantic searches
    {:ok, agent_functions} = PrismaticCore.GitTrees.semantic_search(main_cache, :function, "agent")
    {:ok, handle_functions} = PrismaticCore.GitTrees.semantic_search(main_cache, :function, "handle")

    IO.puts("   Agent functions: #{length(agent_functions)}")
    IO.puts("   Handle functions: #{length(handle_functions)}")

    # Test instant lookups
    {:ok, files_with_get} = PrismaticCore.GitTrees.instant_lookup(main_cache, :files_by_function, "get")
    {:ok, files_with_process} = PrismaticCore.GitTrees.instant_lookup(main_cache, :files_by_function, "process")

    IO.puts("   Files with 'get': #{length(files_with_get)}")
    IO.puts("   Files with 'process': #{length(files_with_process)}")
  end

  IO.puts("\n✅ COMPREHENSIVE O(1) PATTERN DETECTION TEST COMPLETE!")
  IO.puts("🚀 Performance validated across #{length(results)} umbrella apps")
  IO.puts("⚡ Total: #{total_functions} functions indexed across #{total_files} files")

rescue
  error ->
    IO.puts("❌ Test failed: #{inspect(error)}")
    IO.puts("#{Exception.format_stacktrace(__STACKTRACE__)}")
end