#!/usr/bin/env mix run

# BRAVO SQUAD: Verification Test for Decision Gates Fix
# Tests that the transformation from DistributionSimulator to PlatformGates works

Application.ensure_all_started(:sparkline)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🔍 BRAVO SQUAD - DECISION GATES FIX VERIFICATION")
IO.puts(String.duplicate("=", 60))

# Test 1: Verify PlatformGates works with proper input
IO.puts("\n1️⃣ Testing PlatformGates with correct format...")

correct_input = %{
  viral_probability: 0.7,
  estimated_engagement: 1000,
  confidence_score: 0.85,
  peak_hour: 14,
  early_performance: %{
    hour_1: 100,
    hour_6: 500
  }
}

try do
  result = Sparkline.Core.PlatformGates.evaluate_gates(correct_input, follower_count: 5000)
  IO.puts("   ✅ PlatformGates works with correct format")
  IO.puts("   Keys: #{inspect(Map.keys(result))}")
  IO.puts("   Has platforms? #{Map.has_key?(result, :platforms)}")
  IO.puts("   Has summary? #{Map.has_key?(result, :summary)}")
rescue
  e -> IO.puts("   ❌ Failed: #{inspect(e)}")
end

# Test 2: Verify DistributionSimulator output format
IO.puts("\n2️⃣ Testing DistributionSimulator output format...")

dist_input = %{
  content: "Test content",
  platform: "twitter",
  confidence_score: 0.8,
  target_audience: "broad",
  content_goal: "engagement"
}

dist_result =
  Sparkline.Core.DistributionSimulator.simulate(
    dist_input.confidence_score,
    dist_input.platform,
    dist_input.target_audience,
    dist_input.content_goal,
    deterministic_seed: 12345
  )

IO.puts("   DistributionSimulator keys: #{inspect(Map.keys(dist_result))}")
IO.puts("   Has viral_probability? #{Map.has_key?(dist_result, :viral_probability)}")
IO.puts("   Has engagement_distribution? #{Map.has_key?(dist_result, :engagement_distribution)}")
IO.puts("   Has early_hours_performance? #{Map.has_key?(dist_result, :early_hours_performance)}")

# Test 3: Test the transformation logic
IO.puts("\n3️⃣ Testing transformation from Distribution to Gates format...")

gates_input = %{
  viral_probability: dist_result.viral_probability,
  estimated_engagement: get_in(dist_result, [:engagement_distribution, :p50]) || 0,
  confidence_score: get_in(dist_result, [:confidence_factors, :base_confidence]) || 0.5,
  peak_hour: get_in(dist_result, [:peak_performance_window, :hour]) || 14,
  early_performance: %{
    hour_1: get_in(dist_result, [:early_hours_performance, :hour_1, :engagement]) || 0,
    hour_6: get_in(dist_result, [:early_hours_performance, :hour_6, :engagement]) || 0
  }
}

IO.puts("   Transformed input: #{inspect(gates_input, limit: :infinity)}")

try do
  gates_result = Sparkline.Core.PlatformGates.evaluate_gates(gates_input, follower_count: 5000)
  IO.puts("   ✅ Transformation successful!")
  IO.puts("   Best platform: #{gates_result.summary.best_platform}")
rescue
  e -> IO.puts("   ❌ Transformation failed: #{inspect(e)}")
end

# Test 4: Full integration test through CoreEngine
IO.puts("\n4️⃣ Testing full integration through CoreEngine...")

# Create test input
input = %{
  content: "Amazing viral content about technology trends!",
  platform: "twitter",
  input_metadata: %{
    "follower_count" => 5000
  }
}

# Extract features and weak signals
features = Sparkline.Analysis.FeatureExtractor.extract(input.content)
weak_signals = Sparkline.Analysis.WeakSignalDetector.detect(input.content, features)

# Run CoreEngine
try do
  result = Sparkline.Analysis.CoreEngine.analyze(input, features, weak_signals)

  IO.puts("   CoreEngine result keys: #{inspect(Map.keys(result))}")
  IO.puts("   Has platform_decision_gates? #{Map.has_key?(result, :platform_decision_gates)}")

  if result[:platform_decision_gates] do
    IO.puts("   ✅ platform_decision_gates is present!")
    IO.puts("   Gates keys: #{inspect(Map.keys(result.platform_decision_gates))}")

    IO.puts(
      "   Best platform: #{get_in(result, [:platform_decision_gates, :summary, :best_platform])}"
    )
  else
    IO.puts("   ❌ platform_decision_gates is NIL")
  end

  # Test Builder
  platform_intelligence =
    Sparkline.PlatformIntelligence.Builder.build(
      result,
      %{"platform" => "twitter"}
    )

  IO.puts("\n   Builder results:")
  IO.puts("   decision_gates_available: #{platform_intelligence["decision_gates_available"]}")
  IO.puts("   platform_gates_mode: #{platform_intelligence["platform_gates_mode"]}")

  if platform_intelligence["decision_gates_available"] do
    IO.puts("\n   🎉 SUCCESS: Decision gates are working!")

    IO.puts(
      "   Best platform: #{platform_intelligence["decision_gates_summary"]["best_platform"]}"
    )
  else
    IO.puts("\n   ⚠️  Decision gates still showing as unavailable")
  end
rescue
  e ->
    IO.puts("   ❌ Error: #{inspect(e)}")
    IO.inspect(__STACKTRACE__, limit: :infinity)
end

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🏁 BRAVO SQUAD FIX VERIFICATION COMPLETE")
IO.puts(String.duplicate("=", 60) <> "\n")
