defmodule Sparkline.Analysis.DecisionLayerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.DecisionLayer

  describe "interpret/1" do
    test "handles typical baseline clustering around 50%" do
      analysis = %{
        viral_potential: 0.48,
        subscores: %{
          emotional_contagion: 0.45,
          social_amplification: 0.52,
          content_shareability: 0.49,
          engagement_triggers: 0.46
        },
        confidence: 0.6
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.decision_summary =~ "typical baseline"
      assert decision.what_this_means =~ "at typical baseline"
      refute decision.decision_summary =~ "below"
    end

    test "identifies above-baseline performance" do
      analysis = %{
        viral_potential: 0.72,
        subscores: %{
          emotional_contagion: 0.75,
          social_amplification: 0.68,
          content_shareability: 0.71,
          engagement_triggers: 0.64
        },
        confidence: 0.8
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.decision_summary =~ "above-baseline"
      assert decision.what_this_means =~ "above typical baseline"
    end

    test "handles missing subscores gracefully" do
      analysis = %{
        viral_potential: 0.5,
        subscores: %{
          emotional_contagion: 0.6,
          # Very weak signal
          social_amplification: 0.15
          # Missing other subscores
        },
        confidence: 0.4
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.limiting_factors =~ "Weak signals"
      assert decision.recommended_action
      refute is_nil(decision.confidence_and_limits)
    end

    test "respects platform-specific baselines" do
      analysis = %{
        viral_potential: 0.53,
        subscores: %{
          emotional_contagion: 0.5,
          social_amplification: 0.5,
          content_shareability: 0.5,
          engagement_triggers: 0.5
        },
        platform_intelligence: %{
          # Higher baseline (0.55)
          primary_platform: "linkedin"
        },
        confidence: 0.6
      }

      decision = DecisionLayer.interpret(analysis)

      # 0.53 is within 0.05 of LinkedIn's 0.55 baseline, so it's at_baseline
      # The logic is: viral_potential > baseline - 0.05 (0.53 > 0.50 = true) -> at_baseline
      assert decision._metadata.relative_position == :at_baseline
    end

    test "identifies controllable vs uncontrollable factors" do
      analysis = %{
        viral_potential: 0.4,
        subscores: %{
          # Weak - controllable
          emotional_contagion: 0.2,
          social_amplification: 0.45,
          content_shareability: 0.35,
          engagement_triggers: 0.6
        },
        confidence: 0.7
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.within_control =~ "Emotional"
      assert decision.limiting_factors
      assert decision.recommended_action =~ "emotional"
    end

    test "acknowledges uncertainty appropriately" do
      analysis = %{
        viral_potential: 0.5,
        subscores: %{},
        confidence: 0.3,
        epistemic_warnings: ["insufficient_data", "low_signal_quality"]
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.confidence_and_limits =~ "Limited confidence"
      assert decision.confidence_and_limits =~ "0.3"
      assert decision.decision_summary =~ "incomplete" or decision.decision_summary =~ "limited"
    end

    test "provides single clear action even with complex signals" do
      analysis = %{
        viral_potential: 0.45,
        subscores: %{
          emotional_contagion: 0.3,
          social_amplification: 0.25,
          content_shareability: 0.7,
          engagement_triggers: 0.35
        },
        platform_intelligence: %{
          platform_scores: %{"x" => 0.4, "instagram" => 0.8},
          primary_platform: "x",
          optimal_platform: "instagram"
        },
        confidence: 0.65
      }

      decision = DecisionLayer.interpret(analysis)

      # The system correctly identifies social_amplification (0.25) as weakest signal
      # It recommends fixing that first, which is the right prioritization
      assert String.contains?(decision.recommended_action, "question") or
               String.contains?(decision.recommended_action, "call-to-action") or
               String.contains?(decision.recommended_action, "sharing")

      # Single action
      refute String.contains?(decision.recommended_action, " and ")
    end

    test "handles counterfactual sensitivity assessment" do
      analysis = %{
        viral_potential: 0.55,
        subscores: %{
          emotional_contagion: 0.5,
          social_amplification: 0.5,
          content_shareability: 0.5,
          engagement_triggers: 0.5
        },
        counterfactuals: %{
          scenarios: [
            %{predicted_improvement: 0.6},
            %{predicted_improvement: 0.55},
            %{predicted_improvement: 0.45}
          ]
        },
        confidence: 0.7
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision._metadata.stability_assessment == :highly_sensitive
      assert decision.what_this_means =~ "Small changes could significantly impact"
    end
  end

  describe "format_brief/1" do
    test "generates readable markdown format" do
      decision = %{
        decision_summary: "Content ready to post",
        what_this_means: "Above baseline performance",
        limiting_factors: "Platform visibility",
        within_control: "Emotional resonance",
        recommended_action: "Post during peak hours",
        confidence_and_limits: "High confidence (0.75)"
      }

      brief = DecisionLayer.format_brief(decision)

      assert brief =~ "## Decision Summary"
      assert brief =~ "## What This Means"
      assert brief =~ "## What Is Limiting Reach"
      assert brief =~ "## What Is Within Control"
      assert brief =~ "## Recommended Next Action"
      assert brief =~ "## Confidence & Limits"
    end
  end

  describe "no modification of engine outputs" do
    test "preserves original viral potential without rescoring" do
      analysis = %{
        # Precise value from engine
        viral_potential: 0.4823,
        subscores: %{
          emotional_contagion: 0.512,
          social_amplification: 0.423,
          content_shareability: 0.389,
          engagement_triggers: 0.601
        },
        confidence: 0.634
      }

      decision = DecisionLayer.interpret(analysis)

      # Check metadata preserves exact values
      assert decision._metadata.viral_potential == 0.4823
      refute Map.has_key?(decision, :adjusted_score)
      refute Map.has_key?(decision, :rescored_potential)
    end
  end

  describe "platform gate handling" do
    test "recognizes when content passes platform gates" do
      analysis = %{
        viral_potential: 0.7,
        subscores: %{
          emotional_contagion: 0.65,
          social_amplification: 0.7,
          content_shareability: 0.75,
          engagement_triggers: 0.6
        },
        platform_intelligence: %{
          decision_gates: %{
            passes_baseline_gate: true,
            passes_platform_gate: true
          },
          platform_scores: %{"x" => 0.75},
          primary_platform: "x"
        },
        confidence: 0.7
      }

      decision = DecisionLayer.interpret(analysis)

      # With 3 strong signals (emotional_contagion: 0.65, social_amplification: 0.7, content_shareability: 0.75)
      # and passes_platform not false, should recommend posting
      assert decision.recommended_action =~ "peak" or decision.recommended_action =~ "hours" or
               decision.recommended_action =~ "Post"

      refute decision.limiting_factors =~ "Poor fit"
    end

    test "identifies platform mismatch as limiting factor" do
      analysis = %{
        viral_potential: 0.6,
        subscores: %{
          emotional_contagion: 0.7,
          social_amplification: 0.65,
          content_shareability: 0.6,
          engagement_triggers: 0.55
        },
        platform_intelligence: %{
          decision_gates: %{
            passes_baseline_gate: true,
            passes_platform_gate: false
          },
          platform_scores: %{"x" => 0.3, "instagram" => 0.85},
          primary_platform: "x",
          optimal_platform: "instagram"
        },
        confidence: 0.75
      }

      decision = DecisionLayer.interpret(analysis)

      assert decision.limiting_factors =~ "platform"
      assert decision.recommended_action =~ "instagram"
    end
  end
end
