# Test script to reproduce decision layer contradictions
# Run: mix run test_decision_contradiction_mix.exs

defmodule DecisionContradictionTest do
  alias Sparkline.Analysis.{ResponseFormatter, DecisionLayerV2}
  alias Sparkline.Input
  require Logger

  def test_contradictions do
    IO.puts("\n=== TESTING FOR DECISION CONTRADICTIONS ===\n")

    # Test cases that should trigger contradictions
    test_cases = [
      %{
        content: "This is low quality spam content. Buy now! Click here!",
        platform: "x",
        expected_decision: "do_not_post"
      },
      %{
        content: "Just woke up.",
        platform: "linkedin",
        expected_decision: "do_not_post"
      },
      %{
        content: "Check out this great article about productivity tips",
        platform: "x",
        expected_decision: "revise_content"  # Medium quality
      }
    ]

    Enum.each(test_cases, fn test_case ->
      IO.puts("Testing: #{String.slice(test_case.content, 0, 50)}...")

      # Create input struct
      input = %Input{
        content: test_case.content,
        platform: test_case.platform,
        request_id: "test_#{:rand.uniform(10000)}",
        input_type: :text
      }

      # Simulate analysis result with low scores to trigger restrictive decisions
      analysis_result = %{
        confidence_score: 0.3,  # Low confidence -> likely "do_not_post"
        epistemic: %{confidence: 0.3},
        distribution_simulation: %{viral_probability: 0.2},  # Low viral
        platform_gates: %{
          platform_scores: %{"x" => 0.3, "linkedin" => 0.25},
          primary_platform: test_case.platform
        },
        trait_analysis: %{
          virality_scores: %{
            viral_potential: 0.25,  # Low potential
            subscores: %{
              "emotional_contagion" => 0.2,
              "social_amplification" => 0.3,
              "content_shareability" => 0.25,
              "engagement_triggers" => 0.2
            }
          }
        }
      }

      # Format response (this creates canonical decision)
      response = ResponseFormatter.format_response(
        analysis_result,
        input,
        false,
        enable_decision_layer: true  # Force decision layer
      )

      # Extract decisions
      canonical_decision = get_in(response, [:analysis, :decision])
      engagement_decision = get_in(response, [:extensions, :decision_layer, "engagement_decision"])
      posting_rec = get_in(response, [:extensions, :decision_layer, "engagement_confidence", "posting_recommendation"])
      explanation = get_in(response, [:extensions, :decision_layer, "engagement_confidence", "explanation"])

      IO.puts("  Canonical decision: #{canonical_decision}")
      IO.puts("  Engagement decision: #{engagement_decision}")
      IO.puts("  Posting recommendation: #{posting_rec}")

      # Check for contradictions
      contradiction? = canonical_decision in ["do_not_post", "revise_content"] and
                      engagement_decision in ["safe_to_post", "high_engagement_potential"]

      if contradiction? do
        IO.puts("  ❌ CONTRADICTION DETECTED!")
        IO.puts("     Canonical: '#{canonical_decision}' vs Decision Layer: '#{engagement_decision}'")
        IO.puts("     Explanation: #{explanation}")
      else
        IO.puts("  ✅ No contradiction")
      end

      # Check recommendation text
      if canonical_decision in ["do_not_post", "revise_content"] and
         posting_rec && String.contains?(posting_rec, "Safe to post") do
        IO.puts("  ⚠️  WARNING: Recommendation says 'Safe to post' when canonical is '#{canonical_decision}'")
      end

      IO.puts("")
    end)

    # Now test with higher scores that might produce "post" canonical but weak decision_layer
    IO.puts("\n=== TESTING REVERSE CONTRADICTIONS ===\n")

    high_score_case = %{
      content: "Amazing breakthrough in AI technology! This changes everything we know about machine learning.",
      platform: "x"
    }

    input = %Input{
      content: high_score_case.content,
      platform: high_score_case.platform,
      request_id: "test_high",
      input_type: :text
    }

    # High scores for "post" decision
    analysis_result = %{
      confidence_score: 0.75,  # High confidence
      distribution_simulation: %{viral_probability: 0.65},
      platform_gates: %{
        platform_scores: %{"x" => 0.7},
        primary_platform: "x"
      },
      trait_analysis: %{
        virality_scores: %{
          viral_potential: 0.68,  # High but with weak subscores
          subscores: %{
            "emotional_contagion" => 0.3,  # Weak
            "social_amplification" => 0.3,  # Weak
            "content_shareability" => 0.4,
            "engagement_triggers" => 0.3   # Weak
          }
        }
      }
    }

    response = ResponseFormatter.format_response(
      analysis_result,
      input,
      false,
      enable_decision_layer: true
    )

    canonical = get_in(response, [:analysis, :decision])
    engagement = get_in(response, [:extensions, :decision_layer, "engagement_decision"])

    IO.puts("High score test:")
    IO.puts("  Canonical: #{canonical}")
    IO.puts("  Engagement: #{engagement}")

    if canonical == "post" && engagement == "safe_but_weak_signal" do
      IO.puts("  ⚠️  Reverse issue: Canonical says 'post' but decision_layer says 'weak_signal'")
    end
  end
end

DecisionContradictionTest.test_contradictions()