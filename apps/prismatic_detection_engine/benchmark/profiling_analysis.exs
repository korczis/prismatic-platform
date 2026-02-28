# Performance Profiling Analysis for Universal Detection Engine
# BRAVO Squad Mission - Identify Performance Bottlenecks
#
# This script uses ExProf and memory profiling to identify hotspots
#
# Run with: mix run benchmark/profiling_analysis.exs
#

alias PrismaticDetectionEngine.UniversalDetector

IO.puts("\n")
IO.puts("============================================================")
IO.puts("BRAVO SQUAD - PERFORMANCE PROFILING ANALYSIS")
IO.puts("============================================================")
IO.puts("")

# ===== MEMORY PROFILING =====
IO.puts("Phase 1: Memory Usage Analysis")
IO.puts("-----------------------------------")

test_entity_detection = fn ->
  UniversalDetector.detect_entities(%{
    entity_name: "Test Company",
    identifiers: %{ico: "12345678"},
    domains: [:czech_legal, :eu_institutions, :business_financial, :social_media]
  })
end

test_threat_detection = fn ->
  indicators = for i <- 1..50, do: "192.168.1.#{rem(i, 255)}"

  UniversalDetector.detect_threats(%{
    indicators: indicators,
    behavior_data: %{
      network_activity: [],
      process_behavior: []
    },
    severity_threshold: :low
  })
end

test_quality_validation = fn ->
  dataset =
    for i <- 1..500, into: %{} do
      {:"source_#{i}",
       %{
         name: "Test #{i}",
         email: "test#{i}@example.com",
         age: 20 + rem(i, 50),
         timestamp: DateTime.truncate(DateTime.utc_now(), :second)
       }}
    end

  UniversalDetector.validate_data_quality(dataset)
end

test_pattern_detection = fn ->
  data = Enum.map(1..2000, fn i -> if rem(i, 100) == 0, do: i * 10, else: i end)

  UniversalDetector.detect_anomalies(%{
    data: data,
    anomaly_threshold: 0.8,
    algorithms: [:statistical, :isolation_forest, :clustering]
  })
end

test_competitive_analysis = fn ->
  UniversalDetector.analyze_competitive_landscape(%{
    focus_company: "Test Corp",
    market_context: %{
      industry: "technology",
      geographic_scope: :global,
      time_horizon: :strategic
    },
    analysis_types: [:market_landscape, :innovation_tracking, :strategic_analysis]
  })
end

# Memory profiling function
profile_memory = fn name, func ->
  IO.puts("\nProfiling: #{name}")

  # Force garbage collection before measurement
  :erlang.garbage_collect()
  Process.sleep(100)

  # Get initial memory
  {:memory, initial_memory} = :erlang.process_info(self(), :memory)

  # Run function
  start_time = System.monotonic_time()
  result = func.()
  end_time = System.monotonic_time()

  # Get final memory
  {:memory, final_memory} = :erlang.process_info(self(), :memory)

  # Calculate metrics
  duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)
  memory_used_kb = (final_memory - initial_memory) / 1024

  IO.puts("  Duration: #{duration_ms}ms")
  IO.puts("  Memory Used: #{Float.round(memory_used_kb, 2)} KB")
  IO.puts("  Initial Memory: #{Float.round(initial_memory / 1024, 2)} KB")
  IO.puts("  Final Memory: #{Float.round(final_memory / 1024, 2)} KB")
  IO.puts("  Result Status: #{elem(result, 0)}")

  {duration_ms, memory_used_kb}
end

# Run memory profiling for each vector
entity_metrics = profile_memory.("Vector A: Entity Detection", test_entity_detection)
threat_metrics = profile_memory.("Vector B: Threat Detection", test_threat_detection)
quality_metrics = profile_memory.("Vector C: Quality Validation", test_quality_validation)
pattern_metrics = profile_memory.("Vector D: Pattern Detection", test_pattern_detection)

competitive_metrics =
  profile_memory.("Vector E: Competitive Analysis", test_competitive_analysis)

IO.puts("\n")
IO.puts("============================================================")
IO.puts("PERFORMANCE BASELINE SUMMARY")
IO.puts("============================================================")
IO.puts("")

results = [
  {"Entity Detection", entity_metrics, 50},
  {"Threat Analysis", threat_metrics, 100},
  {"Quality Validation", quality_metrics, 20},
  {"Pattern Detection", pattern_metrics, 200},
  {"Competitive Analysis", competitive_metrics, 500}
]

IO.puts("Vector                    Duration (ms)  Memory (KB)  Target (ms)  Status")
IO.puts("--------------------------------------------------------------------------")

Enum.each(results, fn {name, {duration, memory}, target} ->
  status = if duration <= target, do: "PASS", else: "OPTIMIZE"
  status_symbol = if duration <= target, do: "✓", else: "⚠"

  name_padded = String.pad_trailing(name, 24)
  duration_padded = String.pad_leading("#{duration}", 13)
  memory_padded = String.pad_leading("#{Float.round(memory, 2)}", 11)
  target_padded = String.pad_leading("#{target}", 11)

  IO.puts("#{name_padded} #{duration_padded} #{memory_padded} #{target_padded}  #{status_symbol} #{status}")
end)

IO.puts("")
IO.puts("============================================================")
IO.puts("PROFILING RECOMMENDATIONS")
IO.puts("============================================================")
IO.puts("")

# Calculate optimization priorities
Enum.each(results, fn {name, {duration, _memory}, target} ->
  if duration > target do
    improvement_needed = duration - target
    improvement_pct = Float.round(improvement_needed / duration * 100, 1)

    IO.puts("#{name}:")
    IO.puts("  Current: #{duration}ms | Target: #{target}ms")
    IO.puts("  Needs: #{Float.round(improvement_needed, 2)}ms improvement (#{improvement_pct}% reduction)")
    IO.puts("  Priority: #{if improvement_pct > 80, do: "HIGH", else: if(improvement_pct > 50, do: "MEDIUM", else: "LOW")}")
    IO.puts("")
  end
end)

IO.puts("NEXT STEPS:")
IO.puts("1. Implement ETS caching for repeated queries")
IO.puts("2. Parallelize OSINT source queries using Flow")
IO.puts("3. Optimize ML model loading (lazy loading + caching)")
IO.puts("4. Add database query optimization and indexing")
IO.puts("5. Implement streaming for large datasets")
IO.puts("")
IO.puts("Run Phase 2 optimizations after reviewing these results.")
IO.puts("============================================================")
