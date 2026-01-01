# BRAVO SQUAD: Full Flow Test
Application.ensure_all_started(:sparkline)

IO.puts("\n🔍 BRAVO: Testing full CoreEngine flow\n")

# Test input
input = %{
  content: "Amazing viral content that will definitely go viral!",
  platform: "twitter",
  input_metadata: %{
    "follower_count" => 5000
  }
}

IO.puts("Starting analysis...")

# Since analyze/1 expects the map, let's test it
result = Sparkline.Analysis.CoreEngine.analyze(input)

IO.puts("\n📊 CoreEngine Result:")
IO.puts("Keys: #{inspect(Map.keys(result))}")
IO.puts("platform_decision_gates: #{inspect(result[:platform_decision_gates] != nil)}")

if result[:platform_decision_gates] do
  IO.puts("✅ platform_decision_gates is present!")
  IO.inspect(Map.keys(result[:platform_decision_gates]), label: "Keys")
else
  IO.puts("❌ platform_decision_gates is NIL - This is the bug!")
end
