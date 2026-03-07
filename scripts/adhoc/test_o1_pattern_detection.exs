#!/usr/bin/env elixir
Mix.install([:jason])

# Test script for O(1) Pattern Detection functionality
IO.puts("🧪 Testing O(1 Pattern Detection Infrastructure")
IO.puts("═" <> String.duplicate("═", 50))

# Add the apps/prismatic_core path to the code path
Code.prepend_path("_build/dev/lib/prismatic_core/ebin")

# Test with a small subset of files first
test_path = "apps/prismatic_core/lib/prismatic_core"
limit = 5

IO.puts("\n📂 Building AST cache for #{test_path} (limit: #{limit} files)")

start_time = System.monotonic_time(:millisecond)

try do
  {:ok, cache} = PrismaticCore.GitTrees.build_ast_cache(test_path, limit: limit)

  build_time = System.monotonic_time(:millisecond) - start_time

  IO.puts("✅ AST cache built successfully in #{build_time}ms")
  IO.puts("\n📊 Cache Statistics:")
  IO.puts("   Functions: #{cache.stats.indexed_functions}")
  IO.puts("   Modules: #{cache.stats.indexed_modules}")
  IO.puts("   Files Processed: #{cache.stats.total_files}")
  IO.puts("   Elixir Version: #{cache.stats.elixir_version}")
  IO.puts("   Cache Built At: #{cache.stats.cache_built_at}")

  # Test semantic search
  IO.puts("\n🔍 Testing Semantic Search:")

  # Search for functions
  {:ok, functions} = PrismaticCore.GitTrees.semantic_search(cache, :function, "build")
  IO.puts("   Functions containing 'build': #{length(functions)}")

  # Search for modules
  {:ok, modules} = PrismaticCore.GitTrees.semantic_search(cache, :module, "Git")
  IO.puts("   Modules containing 'Git': #{length(modules)}")

  # Test quality pattern detection
  IO.puts("\n🛡️ Testing Quality Pattern Detection:")

  {:ok, patterns} = PrismaticCore.GitTrees.detect_quality_patterns(cache, [:quality])

  if Map.has_key?(patterns, :missing_spec) do
    IO.puts("   Missing specs: #{length(patterns.missing_spec)}")
  end

  if Map.has_key?(patterns, :missing_doc) do
    IO.puts("   Missing docs: #{length(patterns.missing_doc)}")
  end

  # Test instant lookup
  IO.puts("\n⚡ Testing Instant Lookup:")

  {:ok, file_results} = PrismaticCore.GitTrees.instant_lookup(cache, :files_by_function, "build")
  IO.puts("   Files with 'build' functions: #{length(file_results)}")

  IO.puts("\n✅ All tests passed! O(1) Pattern Detection is functional")
  IO.puts("📈 Performance: #{div(cache.stats.indexed_functions, max(build_time, 1))} functions/ms")

rescue
  error ->
    IO.puts("❌ Test failed: #{inspect(error)}")
    IO.puts("#{Exception.format_stacktrace(__STACKTRACE__)}")
end