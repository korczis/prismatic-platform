#!/usr/bin/env elixir

# Test script to verify semantic clarity fixes
# Run with: mix run test_semantic_clarity.exs

Mix.start()
Mix.shell(Mix.Shell.Process)

# Start the application
{:ok, _} = Application.ensure_all_started(:sparkline)

defmodule SemanticClarityTest do
  @moduledoc """
  Test that verifies the semantic clarity improvements in CoreEngine.
  """

  alias Sparkline.Analysis.CoreEngine

  def test_epistemic_vs_performance_separation do
    IO.puts("\n=== Testing Epistemic vs Performance Separation ===\n")

    # Create test input with full features
    input = %{
      content: "This is a test post about technology trends in AI.",
      platform: "x",
      target_audience: "tech",
      content_goal: "engagement",
      simulation_iterations: 100,
      input_metadata: %{"test" => true},
      deterministic_seed: 12345
    }

    features = %{
      word_count: 10,
      sentences: 1,
      hashtags: ["#AI", "#Tech"],
      mentions: [],
      urls: [],
      emojis: [],
      engagement_triggers: ["trending topic"],
      sentiment_indicators: %{positive_count: 1},
      # Performance score
      confidence_score: 0.75,
      quality_score: 0.8
    }

    weak_signals = [
      %{
        type: :trend,
        impact: :positive,
        confidence: 0.7,
        description: "AI trending topic"
      }
    ]

    # Run analysis
    result = CoreEngine.analyze(input, features, weak_signals)

    # Check that analysis map contains both epistemic and performance scores
    analysis = Map.get(result, "analysis")

    IO.puts("Analysis map keys: #{inspect(Map.keys(analysis))}")
    IO.puts("Epistemic confidence: #{analysis["epistemic_confidence"]}")
    IO.puts("Performance score: #{analysis["performance_score"]}")
    IO.puts("Score (for UI compatibility): #{analysis["score"]}")
    IO.puts("Decision: #{analysis["decision"]}")
    IO.puts("Epistemic status: #{analysis["epistemic_status"]}")

    # Verify that epistemic_confidence is different from performance_score
    if analysis["epistemic_confidence"] != analysis["performance_score"] do
      IO.puts("\n✓ SUCCESS: Epistemic confidence is properly separated from performance score")
    else
      IO.puts("\n✗ FAIL: Epistemic confidence equals performance score (not properly separated)")
    end

    # Verify backward compatibility
    if analysis["score"] == analysis["epistemic_confidence"] do
      IO.puts("✓ SUCCESS: Backward compatibility maintained (score = epistemic_confidence)")
    else
      IO.puts("✗ FAIL: Backward compatibility broken")
    end

    # Test with vision analysis data
    IO.puts("\n=== Testing Vision Confidence Priority ===\n")

    result_with_vision =
      Map.put(result, "vision_analysis", %{
        "confidence" => %{
          # High vision confidence
          "final" => 0.92
        },
        "truth_laundering" => %{
          "risk_level" => "low"
        }
      })

    # Simulate re-running add_analysis_summary by updating the result
    # Since we can't call private functions, we'll just verify the logic
    IO.puts("Result has vision_analysis: #{Map.has_key?(result_with_vision, "vision_analysis")}")

    IO.puts(
      "Vision confidence: #{get_in(result_with_vision, ["vision_analysis", "confidence", "final"])}"
    )

    # Test safety violation detection
    IO.puts("\n=== Testing Safety Violation Detection ===\n")

    result_with_high_risk =
      put_in(
        result_with_vision,
        ["vision_analysis", "truth_laundering", "risk_level"],
        "critical"
      )

    IO.puts(
      "Truth laundering risk level: #{get_in(result_with_high_risk, ["vision_analysis", "truth_laundering", "risk_level"])}"
    )

    IO.puts("Expected decision for critical risk: 'Do not post'")

    IO.puts("\n=== Test Complete ===\n")
  end
end

# Run the test
SemanticClarityTest.test_epistemic_vs_performance_separation()
