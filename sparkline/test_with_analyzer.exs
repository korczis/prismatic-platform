# BRAVO SQUAD: Test with Analyzer (the real entry point)
Application.ensure_all_started(:sparkline)

IO.puts("\n🔍 BRAVO: Testing with Analyzer.analyze/2\n")

# Test input
content = "Amazing viral content that will definitely go viral!"

metadata = %{
  "platform" => "twitter",
  "follower_count" => 5000
}

IO.puts("Starting analysis with Analyzer...")

# Call the real entry point
{:ok, result} = Sparkline.Analysis.Analyzer.analyze(content, metadata)

IO.puts("\n📊 Analyzer Result:")
IO.puts("Keys: #{inspect(Map.keys(result))}")
IO.puts("Has platform_decision_gates? #{Map.has_key?(result, :platform_decision_gates)}")

if result[:platform_decision_gates] do
  IO.puts("✅ platform_decision_gates is present!")
  IO.inspect(Map.keys(result[:platform_decision_gates]), label: "Keys")
  IO.inspect(result[:platform_decision_gates][:summary], label: "Summary", limit: :infinity)
else
  IO.puts("❌ platform_decision_gates is NIL - This is the bug!")
end

# Now test the Builder
platform_intelligence =
  Sparkline.PlatformIntelligence.Builder.build(
    result,
    %{"platform" => "twitter"}
  )

IO.puts("\n🏗️ Builder Result:")
IO.puts("decision_gates_available: #{platform_intelligence["decision_gates_available"]}")
IO.puts("platform_gates_mode: #{platform_intelligence["platform_gates_mode"]}")
