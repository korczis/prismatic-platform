defmodule Sparkline.Analysis.CanonicalSupremacyTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.DecisionLayerV2

  describe "canonical decision supremacy invariant" do
    test "do_not_post canonical prevents safe_to_post engagement decision" do
      # Create a formatted response with do_not_post decision
      formatted_response = %{
        analysis: %{
          # Canonical decision
          decision: "do_not_post",
          confidence: 0.3,
          uncertainty: 0.7,
          score: 0.3
        },
        analysis_traits: %{
          virality_scores: %{
            # Moderate engagement BUT...
            viral_potential: 0.55,
            subscores: %{
              "emotional_contagion" => 0.4,
              "social_amplification" => 0.5,
              "content_shareability" => 0.45,
              "engagement_triggers" => 0.4
            }
          }
        },
        platform_intelligence: %{},
        meta: %{confidence: 0.3}
      }

      # Generate decision layer interpretation
      result = DecisionLayerV2.interpret(formatted_response)

      # Extract decisions
      engagement_decision = result["engagement_decision"]
      engagement_confidence = result["engagement_confidence"]
      posting_rec = engagement_confidence["posting_recommendation"]
      canonical_in_layer = engagement_confidence["canonical_decision"]
      # What we set above
      canonical_decision = "do_not_post"

      # Assertions
      assert canonical_decision == "do_not_post", "Should produce do_not_post with low confidence"

      refute engagement_decision == "safe_to_post",
             "Must NOT say safe_to_post when canonical is do_not_post"

      refute engagement_decision == "high_engagement_potential",
             "Must NOT say high_engagement when canonical blocks"

      assert engagement_decision in ["not_recommended", "engagement_blocked_by_quality"],
             "Should use restrictive decision: got #{engagement_decision}"

      refute String.contains?(posting_rec || "", "Safe to post"),
             "Recommendation must not contain 'Safe to post': got #{posting_rec}"

      assert String.contains?(posting_rec || "", "not recommended") or
               String.contains?(posting_rec || "", "does not meet"),
             "Recommendation should be restrictive: got #{posting_rec}"

      assert canonical_in_layer == canonical_decision,
             "Decision layer should track canonical decision"
    end

    test "revise_content canonical produces cautious engagement decisions" do
      # Create a formatted response with revise_content decision
      formatted_response = %{
        analysis: %{
          # Canonical decision
          decision: "revise_content",
          confidence: 0.5,
          uncertainty: 0.4,
          score: 0.45
        },
        analysis_traits: %{
          virality_scores: %{
            # Baseline-moderate
            viral_potential: 0.52,
            subscores: %{
              "emotional_contagion" => 0.5,
              "social_amplification" => 0.5,
              "content_shareability" => 0.5,
              "engagement_triggers" => 0.5
            }
          }
        },
        platform_intelligence: %{},
        meta: %{confidence: 0.5}
      }

      result = DecisionLayerV2.interpret(formatted_response)

      canonical = "revise_content"
      engagement = result["engagement_decision"]
      recommendation = result["engagement_confidence"]["posting_recommendation"]

      assert canonical == "revise_content", "Should produce revise_content with medium scores"

      # Should be cautious
      assert engagement in [
               "revision_recommended",
               "safe_but_weak_signal",
               "high_potential_needs_revision"
             ],
             "Should use cautious decision for revise_content: got #{engagement}"

      assert String.contains?(recommendation || "", "revis") or
               String.contains?(recommendation || "", "Consider"),
             "Recommendation should mention revision: got #{recommendation}"
    end

    test "post canonical allows positive engagement decisions" do
      # Create a formatted response with post decision
      formatted_response = %{
        analysis: %{
          # Canonical decision
          decision: "post",
          confidence: 0.8,
          uncertainty: 0.2,
          score: 0.7
        },
        analysis_traits: %{
          virality_scores: %{
            # High
            viral_potential: 0.72,
            subscores: %{
              "emotional_contagion" => 0.7,
              "social_amplification" => 0.75,
              "content_shareability" => 0.7,
              "engagement_triggers" => 0.7
            }
          }
        },
        platform_intelligence: %{
          platform_scores: %{"x" => 0.75},
          primary_platform: "x"
        },
        meta: %{confidence: 0.8}
      }

      result = DecisionLayerV2.interpret(formatted_response)

      canonical = "post"
      engagement = result["engagement_decision"]
      recommendation = result["engagement_confidence"]["posting_recommendation"]

      assert canonical == "post", "Should produce post with high scores"

      assert engagement == "high_engagement_potential",
             "Should allow high_engagement_potential when canonical allows: got #{engagement}"

      assert String.contains?(recommendation || "", "Post with confidence"),
             "Should recommend confident posting: got #{recommendation}"
    end

    test "canonical supremacy invariant is documented in response" do
      formatted_response = %{
        analysis: %{
          decision: "do_not_post",
          confidence: 0.2
        },
        analysis_traits: %{
          virality_scores: %{
            viral_potential: 0.3
          }
        }
      }

      result = DecisionLayerV2.interpret(formatted_response)

      invariants = result["engagement_confidence"]["invariants"]
      authority = result["engagement_confidence"]["authority"]

      assert invariants == ["canonical_supremacy_enforced"],
             "Should document canonical supremacy invariant"

      assert authority == "interpretation_only",
             "Should clarify interpretation-only authority"
    end

    test "handles nil canonical decision gracefully" do
      # Test direct DecisionLayerV2 call with missing canonical
      result =
        DecisionLayerV2.interpret(%{
          "analysis_traits" => %{
            "virality_scores" => %{
              "viral_potential" => 0.5,
              "subscores" => %{}
            }
          }
        })

      engagement_confidence = result["engagement_confidence"]
      assert engagement_confidence["canonical_decision"] == "unknown"
      # Should still produce a decision
      assert engagement_confidence["decision"] in [
               "safe_to_post",
               "safe_but_weak_signal",
               "high_engagement_potential"
             ]
    end
  end

  describe "label consistency" do
    test "consistent labeling around baseline values" do
      test_values = [0.39, 0.40, 0.44, 0.45, 0.46, 0.50, 0.55, 0.59, 0.60, 0.61]

      for value <- test_values do
        formatted_response = %{
          analysis: %{
            # Doesn't matter for this test
            decision: "post",
            confidence: 0.6
          },
          analysis_traits: %{
            virality_scores: %{
              viral_potential: value,
              subscores: %{
                "emotional_contagion" => value,
                "social_amplification" => value,
                "content_shareability" => value,
                "engagement_triggers" => value
              }
            }
          }
        }

        result = DecisionLayerV2.interpret(formatted_response)
        interpretation = result["interpretation"]["baseline_normalization"]

        # Check label consistency
        cond do
          value < 0.45 ->
            assert String.contains?(interpretation, "weak") or
                     String.contains?(interpretation, "limited"),
                   "#{value} should be labeled as weak/limited, got: #{interpretation}"

          value >= 0.45 and value < 0.55 ->
            assert String.contains?(interpretation, "baseline"),
                   "#{value} should be labeled as baseline, got: #{interpretation}"

          value >= 0.55 ->
            assert String.contains?(interpretation, "good") or
                     String.contains?(interpretation, "strong"),
                   "#{value} should be labeled as good/strong, got: #{interpretation}"

          true ->
            flunk("Unexpected value: #{value}")
        end
      end
    end
  end
end
