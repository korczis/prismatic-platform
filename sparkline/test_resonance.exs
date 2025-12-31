alias Sparkline.Core.AudienceResonance

content = "Building a distributed system requires careful consideration of the CAP theorem."

# Quick test
result = AudienceResonance.analyze(content, "linkedin")

IO.puts("\n=== Quick Audience Resonance Test ===")
IO.puts("Primary archetype: #{result.primary_archetype}")
IO.puts("Overall resonance: #{result.overall_resonance_score}")
IO.puts("Processing time: #{result.metadata.processing_time_ms}ms")

# Check if under 50ms
if result.metadata.processing_time_ms < 50 do
  IO.puts("✓ Performance target met (<50ms)")
else
  IO.puts("✗ Performance target exceeded (>50ms)")
end

IO.puts("\nArchetype scores:")

Enum.each(result.archetype_scores, fn {archetype, score} ->
  IO.puts("  #{archetype}: #{Float.round(score, 3)}")
end)
