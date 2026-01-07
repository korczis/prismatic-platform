#!/usr/bin/env elixir

# Test script to verify ViralityScorer contract stability
# Run with: elixir test_virality_scorer_contract.exs

IO.puts("\n=== VIRALITY SCORER CONTRACT VERIFICATION ===\n")

# Test 1: Module key conversion (production format)
IO.puts("TEST 1: Module key conversion from PrismaticModalities.Manager output")

module_input = %{
  PrismaticModalities.SocialInteraction.SocialInitiationStyle => %{
    expression_level: 0.8,
    valence: "positive"
  },
  PrismaticModalities.EmotionalExpression.EmotionalContagion => %{
    expression_level: 0.9
  },
  # Unknown module to test filtering
  SomeUnknownModule => %{expression_level: 0.5}
}

result = Sparkline.Analysis.ViralityScorer.score(module_input)
IO.puts("Input with module keys: #{inspect(module_input, pretty: true)}")
IO.puts("\nModality scores (converted): #{inspect(result.modality_scores, pretty: true)}")

IO.puts(
  "Unknown module filtered: #{not Map.has_key?(result.modality_scores, :SomeUnknownModule)}"
)

# Test 2: Atom key input (test format)
IO.puts("\n---\nTEST 2: Direct atom key input (test format)")

atom_input = %{
  emotional_contagion: 0.9,
  social_initiation: 0.7,
  storytelling: 0.8,
  humor: 0.6
}

result2 = Sparkline.Analysis.ViralityScorer.score(atom_input)
IO.puts("Input with atom keys: #{inspect(atom_input, pretty: true)}")
IO.puts("\nResult structure:")
IO.puts("- viral_potential: #{result2.viral_potential}")
IO.puts("- subscores: #{inspect(result2.subscores, pretty: true)}")
IO.puts("- active_modalities: #{result2.active_modalities}")
IO.puts("- dominant_category: #{result2.dominant_category}")
IO.puts("- confidence: #{result2.confidence}")

# Test 3: Empty input handling
IO.puts("\n---\nTEST 3: Empty input handling")
empty_result = Sparkline.Analysis.ViralityScorer.score(%{})
IO.puts("Empty input result:")
IO.puts("- viral_potential: #{empty_result.viral_potential}")
IO.puts("- All subscores zero: #{Enum.all?(Map.values(empty_result.subscores), &(&1 == 0.0))}")
IO.puts("- confidence: #{empty_result.confidence}")

# Test 4: Subscore names verification
IO.puts("\n---\nTEST 4: Subscore names verification")
IO.puts("Expected subscore keys:")
IO.puts("- emotional_contagion ✓")
IO.puts("- social_amplification ✓")
IO.puts("- content_shareability ✓")
IO.puts("- engagement_triggers ✓")
IO.puts("\nActual subscore keys: #{inspect(Map.keys(result2.subscores))}")

correct_keys =
  Map.keys(result2.subscores) == [
    :content_shareability,
    :emotional_contagion,
    :engagement_triggers,
    :social_amplification
  ]

IO.puts("Keys match expected: #{correct_keys}")

# Test 5: Scoring algorithm behavior
IO.puts("\n---\nTEST 5: Scoring algorithm edge cases")

# Single category only
single_cat = %{emotional_contagion: 0.8}
single_result = Sparkline.Analysis.ViralityScorer.score(single_cat)
IO.puts("Single category input:")
IO.puts("- Input: #{inspect(single_cat)}")
IO.puts("- Viral potential: #{single_result.viral_potential}")
IO.puts("- Emotional subscore: #{single_result.subscores.emotional_contagion}")
IO.puts("- Weight applied to emotional: #{single_result.weights_applied.emotional_contagion}")
IO.puts("- Reweighting occurred: #{single_result.weights_applied.emotional_contagion == 1.0}")

# Test 6: Coverage behavior
IO.puts("\n---\nTEST 6: Coverage/confidence relationship")
low_coverage = %{humor: 0.2}

high_coverage = %{
  humor: 0.8,
  storytelling: 0.7,
  emotional_contagion: 0.9,
  social_initiation: 0.6,
  influence_tactics: 0.7
}

low_result = Sparkline.Analysis.ViralityScorer.score(low_coverage)
high_result = Sparkline.Analysis.ViralityScorer.score(high_coverage)

IO.puts("Low coverage (1 modality):")
IO.puts("- Confidence: #{low_result.confidence}")
IO.puts("- Active modalities: #{low_result.active_modalities}")

IO.puts("\nHigh coverage (5 modalities):")
IO.puts("- Confidence: #{high_result.confidence}")
IO.puts("- Active modalities: #{high_result.active_modalities}")

IO.puts(
  "- Higher confidence with more modalities: #{high_result.confidence > low_result.confidence}"
)

# Test 7: Clamp verification
IO.puts("\n---\nTEST 7: Score clamping (0.0-1.0 bounds)")

test_cases = [
  %{emotional_contagion: 1.0, humor: 1.0, storytelling: 1.0},
  %{emotional_contagion: 0.0},
  %{}
]

for input <- test_cases do
  result = Sparkline.Analysis.ViralityScorer.score(input)
  in_bounds = result.viral_potential >= 0.0 and result.viral_potential <= 1.0

  IO.puts(
    "Input: #{inspect(input, limit: 3)} → viral_potential: #{result.viral_potential} (in bounds: #{in_bounds})"
  )
end

IO.puts("\n=== CONTRACT VERIFICATION COMPLETE ===\n")
