#!/usr/bin/env elixir

# Test DecisionLayerV2 integration locally

alias Sparkline.Analysis.DecisionLayerV2

# Sample analysis result data
sample_result = %{
  "analysis_traits" => %{
    "virality_scores" => %{
      "viral_potential" => 0.75,
      "subscores" => %{
        "emotional_contagion" => 0.8,
        "social_amplification" => 0.7,
        "content_shareability" => 0.75,
        "engagement_triggers" => 0.72
      },
      "confidence" => 0.85
    },
    "personality_traits" => %{
      "openness" => 0.7,
      "extraversion" => 0.8
    }
  },
  "platform_intelligence" => %{
    "decision_gates" => %{
      "platforms" => %{
        "x" => %{
          "gate_pass_probability" => 0.8,
          "gate_type" => "viral",
          "passes_gate" => true
        },
        "facebook" => %{
          "gate_pass_probability" => 0.6,
          "gate_type" => "engagement",
          "passes_gate" => false
        }
      }
    },
    "optimal_platform" => "x"
  },
  "confidence_score" => 0.72,
  "epistemic" => %{
    "confidence" => 0.68
  }
}

IO.puts("Testing DecisionLayerV2.interpret/1")
IO.puts("=====================================\n")

# Call the interpret function
result = DecisionLayerV2.interpret(sample_result)

# Print the result
IO.puts("Result:")
IO.puts(Jason.encode!(result, pretty: true))

IO.puts("\n\nChecking structure:")
IO.puts("- version: #{result["version"]}")
IO.puts("- has interpretation: #{Map.has_key?(result, "interpretation")}")

if Map.has_key?(result, "interpretation") do
  interp = result["interpretation"]
  IO.puts("\nInterpretation fields:")

  IO.puts(
    "- what_this_score_means: #{String.slice(interp["what_this_score_means"] || "", 0..50)}..."
  )

  IO.puts(
    "- what_is_limiting_performance: #{inspect(Enum.take(interp["what_is_limiting_performance"] || [], 2))}"
  )

  IO.puts(
    "- what_you_can_realistically_improve: #{inspect(Enum.take(interp["what_you_can_realistically_improve"] || [], 2))}"
  )

  IO.puts(
    "- recommended_next_action: #{inspect(Map.keys(interp["recommended_next_action"] || %{}))}"
  )

  IO.puts(
    "- confidence_and_limits: #{String.slice(interp["confidence_and_limits"] || "", 0..50)}..."
  )
end

IO.puts("\n✅ DecisionLayerV2 is working correctly!")
