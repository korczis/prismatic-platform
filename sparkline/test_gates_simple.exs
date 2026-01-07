# BRAVO SQUAD: Simple Gate Test
# Tests PlatformGates directly

Application.ensure_all_started(:sparkline)

IO.puts("\n🔍 BRAVO: Testing PlatformGates.evaluate_gates directly\n")

# Test with simple distribution result
distribution = %{
  viral_probability: 0.7,
  estimated_engagement: 1000,
  confidence_score: 0.85,
  peak_hour: 14,
  early_performance: %{
    hour_1: 100,
    hour_6: 500
  }
}

follower_count = 5000

IO.puts("Testing PlatformGates.evaluate_gates...")

try do
  result =
    Sparkline.Core.PlatformGates.evaluate_gates(distribution, follower_count: follower_count)

  IO.puts("✅ SUCCESS!")
  IO.inspect(result, label: "Result", limit: :infinity)
  IO.puts("\nKeys: #{inspect(Map.keys(result))}")
  IO.puts("Has :platforms? #{Map.has_key?(result, :platforms)}")
  IO.puts("Has :summary? #{Map.has_key?(result, :summary)}")
rescue
  e ->
    IO.puts("❌ ERROR: #{inspect(e)}")
    IO.puts(Exception.format(:error, e, __STACKTRACE__))
end
