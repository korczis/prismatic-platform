#!/usr/bin/env elixir

# Test script to verify Real Gates integration into CoreEngine
# Runs a sample analysis and checks for the presence of platform_decision_gates

IO.puts("\n🔍 Testing Real Gates Integration...\n")

# Import required modules
alias Sparkline.Analysis.CoreEngine

# Helper function to extract basic features (simplified version)
extract_test_features = fn content ->
  %{
    length: String.length(content),
    word_count: length(String.split(content)),
    sentences: length(String.split(content, ~r/[.!?]/)),
    hashtags: Regex.scan(~r/#\w+/, content) |> List.flatten(),
    mentions: Regex.scan(~r/@\w+/, content) |> List.flatten(),
    urls: Regex.scan(~r/https?:\/\/[^\s]+/, content) |> List.flatten(),
    emojis: [],
    text: content,
    sentiment_indicators: %{positive_count: 0, negative_count: 0},
    engagement_triggers: []
  }
end

# Sample content for testing
content = """
Just launched our new AI-powered analytics dashboard! 🚀

Key features:
• Real-time data visualization
• Predictive insights using ML
• Custom alerts and notifications

Early users seeing 3x improvement in decision-making speed.

What analytics challenges are you facing in your org?

#DataAnalytics #AI #BusinessIntelligence #TechInnovation
"""

# Prepare input
input = %{
  content: content,
  platform: "linkedin",
  deterministic_seed: 42,
  simulation_iterations: 100,
  target_audience: "professional",
  content_goal: "engagement",
  input_metadata: %{
    "follower_count" => 5000
  }
}

IO.puts("📝 Test content:")
IO.puts("Platform: #{input.platform}")
IO.puts("Follower count: #{input.input_metadata["follower_count"]}")
IO.puts("Content preview: #{String.slice(content, 0, 100)}...")
IO.puts("")

# Extract features
IO.puts("🔧 Extracting features...")
features = extract_test_features.(content)
IO.puts("✓ Features extracted: #{map_size(features)} features")

# Create mock weak signals
weak_signals = [
  %{
    type: :content,
    confidence: 0.7,
    impact: :positive,
    description: "Professional content with data insights"
  },
  %{
    type: :platform,
    confidence: 0.8,
    impact: :positive,
    description: "LinkedIn-optimized professional format"
  }
]

IO.puts("📡 Using #{length(weak_signals)} test weak signals")

# Run analysis
IO.puts("\n🚀 Running CORE analysis with Real Gates integration...")
result = CoreEngine.analyze(input, features, weak_signals)

# Check for platform_decision_gates
IO.puts("\n📊 Results:")
IO.puts("═══════════════════════════════════════════")

# Check legacy gates
if Map.has_key?(result, :platform_gates) do
  legacy_gates = result.platform_gates
  IO.puts("✓ Legacy platform_gates present")

  if legacy_gates[:platform_scores] do
    IO.puts("  Platform scores (legacy):")

    Enum.each(legacy_gates[:platform_scores], fn {platform, score} ->
      IO.puts("    • #{platform}: #{Float.round(score, 3)}")
    end)
  end
end

IO.puts("")

# Check NEW real gates
if Map.has_key?(result, :platform_decision_gates) do
  real_gates = result.platform_decision_gates

  if real_gates == nil do
    IO.puts("⚠️  platform_decision_gates is nil (might be error in evaluation)")
  else
    IO.puts("✅ REAL platform_decision_gates present!")

    # Display summary
    if real_gates[:summary] do
      summary = real_gates[:summary]
      IO.puts("\n  Summary:")
      IO.puts("    • Best platform: #{summary[:best_platform]}")
      IO.puts("    • Best probability: #{summary[:best_platform_probability]}")
      IO.puts("    • Average gate probability: #{summary[:average_gate_probability]}")
      IO.puts("    • Viral potential detected: #{summary[:viral_potential_detected]}")
      IO.puts("    • Recommended platforms: #{inspect(summary[:recommended_platforms])}")
    end

    # Display platform-specific results
    if real_gates[:platforms] do
      IO.puts("\n  Platform-specific gates:")

      Enum.each(real_gates[:platforms], fn {platform, data} ->
        IO.puts("\n    #{platform}:")
        IO.puts("      • Gate type: #{data[:gate_type]}")
        IO.puts("      • Pass probability: #{data[:gate_pass_probability]}")
        IO.puts("      • Passes gate: #{data[:passes_gate]}")
        IO.puts("      • Expected reach: #{data[:expected_reach_multiplier]}x")

        # Platform-specific details
        case platform do
          :linkedin ->
            IO.puts("      • Engagement rate: #{data[:measured_value]}")
            IO.puts("      • Boost eligible: #{data[:boost_eligible]}")

          :x ->
            IO.puts("      • RT velocity: #{data[:measured_value]}")
            IO.puts("      • Viral likely: #{data[:viral_amplification_likely]}")

          :instagram ->
            IO.puts("      • Early engagement: #{data[:measured_value]}")
            IO.puts("      • Explore eligible: #{data[:explore_eligible]}")

          :tiktok ->
            IO.puts("      • Performance score: #{data[:performance_score]}")
            IO.puts("      • FYP eligible: #{data[:fyp_eligible]}")

          _ ->
            nil
        end
      end)
    end

    # Display metadata
    if real_gates[:metadata] do
      IO.puts("\n  Metadata:")
      IO.puts("    • Processing time: #{real_gates[:metadata][:processing_time_us]} μs")
      IO.puts("    • Model version: #{real_gates[:metadata][:gate_models_version]}")
    end
  end
else
  IO.puts("❌ platform_decision_gates NOT present (integration failed)")
end

IO.puts("\n═══════════════════════════════════════════")

# Check if AlgorithmicLens is using the real gates
if result[:algorithmic_lens] do
  IO.puts("\n🔬 AlgorithmicLens integration:")
  lens = result[:algorithmic_lens]

  if lens[:platform_lens] do
    IO.puts("✓ Platform lens generated")
    IO.puts("  Platforms analyzed: #{lens[:platform_lens] |> Map.keys() |> Enum.join(", ")}")
  end

  if lens[:summary] do
    IO.puts("  Overall reach probability: #{lens[:summary][:overall_reach_probability]}")
  end
end

IO.puts("\n✅ Integration test complete!")
