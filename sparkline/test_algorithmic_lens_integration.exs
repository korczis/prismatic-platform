# Quick test script to verify algorithmic_lens integration
alias Sparkline.Analysis.{CoreEngine, WeakSignalDetector}

# Create test input
input = %{
  content: "This is a test post about technology and AI. #Tech #AI #Innovation",
  platform: "twitter",
  target_audience: "tech enthusiasts",
  content_goal: "engagement",
  simulation_iterations: 1000,
  deterministic_seed: 42,
  input_metadata: %{
    author_followers: 1000,
    historical_engagement: 0.05
  }
}

# Extract features (simplified version matching what analyzer does)
features = %{
  length: String.length(input.content),
  word_count: length(String.split(input.content)),
  sentences: length(String.split(input.content, ~r/[.!?]/)),
  hashtags: Regex.scan(~r/#\w+/, input.content) |> List.flatten(),
  mentions: Regex.scan(~r/@\w+/, input.content) |> List.flatten(),
  urls: Regex.scan(~r/https?:\/\/[^\s]+/, input.content) |> List.flatten(),
  emojis: [],
  sentiment_indicators: %{positive: 1, negative: 0, neutral: 1},
  engagement_triggers: ["innovation", "technology", "AI"]
}

# Detect weak signals
weak_signals = WeakSignalDetector.detect(input.content, features)

# Run analysis
result = CoreEngine.analyze(input, features, weak_signals)

# Check if algorithmic_lens is present
if Map.has_key?(result, :algorithmic_lens) do
  IO.puts("✅ SUCCESS: algorithmic_lens field is present in analysis output")

  # Check structure
  lens = result.algorithmic_lens

  if Map.has_key?(lens, :summary) && Map.has_key?(lens, :platform_lens) do
    IO.puts("✅ SUCCESS: algorithmic_lens has expected structure (summary and platform_lens)")
    IO.puts("\nAlgorithmic Lens Summary:")
    IO.inspect(lens.summary, pretty: true, limit: :infinity)

    if map_size(lens.platform_lens) > 0 do
      IO.puts("\n✅ SUCCESS: platform_lens contains platform-specific analysis")
      IO.puts("Platforms analyzed: #{inspect(Map.keys(lens.platform_lens))}")
    end
  else
    IO.puts("❌ ERROR: algorithmic_lens missing expected fields")
    IO.puts("Available fields: #{inspect(Map.keys(lens))}")
  end
else
  IO.puts("❌ ERROR: algorithmic_lens field is NOT present in analysis output")
  IO.puts("Available keys: #{inspect(Map.keys(result))}")
end

# Also check that existing fields are still present (backwards compatibility)
essential_fields = [:confidence_score, :platform_gates, :features, :epistemic, :recommendations]
missing_fields = Enum.filter(essential_fields, fn field -> not Map.has_key?(result, field) end)

if Enum.empty?(missing_fields) do
  IO.puts("\n✅ SUCCESS: All essential existing fields preserved")
else
  IO.puts("\n❌ ERROR: Missing essential fields: #{inspect(missing_fields)}")
end

IO.puts("\n📊 Integration Summary:")
IO.puts("- Algorithmic Lens integrated: #{Map.has_key?(result, :algorithmic_lens)}")
IO.puts("- Verdict preserved: #{result[:recommendations][:should_post]}")
IO.puts("- Confidence preserved: #{result[:confidence_score]}")
