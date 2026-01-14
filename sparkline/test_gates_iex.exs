# BRAVO SQUAD: Decision Gates IEx Test
# Run with: mix run test_gates_iex.exs

IO.puts("\n🔍 BRAVO SQUAD IEx TEST - Decision Gates Investigation\n")

# Ensure application is started
Application.ensure_all_started(:logger)
Application.ensure_all_started(:sparkline)

# Test input - CoreEngine expects a map with content, platform, and input_metadata keys
input = %{
  content: "Testing decision gates runtime behavior with amazing viral potential content",
  platform: "twitter",
  input_metadata: %{
    "follower_count" => 5000
  }
}

IO.puts("📝 Test Input:")
IO.inspect(input, limit: :infinity)

IO.puts("\n🚀 Executing analysis...")

# Run the analysis - pass the whole map
result = Sparkline.Analysis.CoreEngine.analyze(input)

IO.puts("\n📊 Result Keys:")
IO.inspect(Map.keys(result))

IO.puts("\n🎯 platform_decision_gates present?: #{Map.has_key?(result, :platform_decision_gates)}")
IO.puts("🏛️ platform_gates present?: #{Map.has_key?(result, :platform_gates)}")

# Build the platform intelligence
platform_intelligence =
  Sparkline.PlatformIntelligence.Builder.build(
    result,
    %{"platform" => "twitter"}
  )

IO.puts("\n✅ FINAL RESULTS:")
IO.puts("decision_gates_available: #{platform_intelligence["decision_gates_available"]}")
IO.puts("platform_gates_mode: #{platform_intelligence["platform_gates_mode"]}")

if platform_intelligence["decision_gates_available"] do
  IO.puts("\n🎉 SUCCESS: Decision gates are available!")
  IO.inspect(platform_intelligence["decision_gates_summary"], label: "Summary")
else
  IO.puts("\n❌ ISSUE: Decision gates showing as unavailable")
  IO.puts("This is the bug we need to fix!")
end
