defmodule Sparkline.Analysis.DecisionBriefTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.DecisionBrief

  describe "generate_structured/1" do
    test "generates brief with low confidence" do
      result = %{
        confidence_score: 0.35,
        recommendations: %{should_post: false, confidence_level: :low},
        platform_gates: %{
          user_requested_platform: "x",
          optimal_platform: "instagram",
          platform_scores: %{"x" => 0.4, "instagram" => 0.7}
        },
        distribution_simulation: %{viral_probability: 0.1},
        counterfactuals: %{
          scenarios: [
            %{description: "Add hashtags", predicted_improvement: 0.24}
          ]
        }
      }

      brief = DecisionBrief.generate_structured(result)

      # 0.35 confidence means "Do not post"
      assert brief.verdict == "Do not post"
      assert brief.confidence =~ "0.35"
      assert brief.confidence =~ "Low"
      assert length(brief.improvements) > 0
    end

    test "generates brief with high confidence" do
      result = %{
        confidence_score: 0.82,
        recommendations: %{should_post: true, confidence_level: :high},
        platform_gates: %{
          user_requested_platform: "instagram",
          optimal_platform: "instagram",
          platform_scores: %{"instagram" => 0.85}
        },
        distribution_simulation: %{viral_probability: 0.45},
        audience_resonance: %{primary_archetype: "enthusiast"},
        features: %{engagement_triggers: [:question, :call_to_action]}
      }

      brief = DecisionBrief.generate_structured(result)

      assert brief.verdict == "Post"
      assert brief.confidence =~ "0.82"
      assert brief.confidence =~ "High"
      # Check that we have strengths
      assert length(brief.strengths) > 0
      # Check that one of the specific strengths is present
      assert "Strong fit for instagram" in brief.strengths or
               "Contains engagement triggers" in brief.strengths or
               "High viral potential (45.0%)" in brief.strengths
    end

    test "includes emoji note when emojis detected" do
      result = %{
        confidence_score: 0.6,
        emoji_signal: %{
          detected: true,
          count: 3,
          density: 0.15,
          effect_summary: "High emoji density - strong emotional signaling"
        },
        recommendations: %{should_post: true}
      }

      brief = DecisionBrief.generate_structured(result)

      assert brief.emoji_note == "High emoji density - strong emotional signaling"
    end

    test "excludes emoji note when no emojis" do
      result = %{
        confidence_score: 0.6,
        recommendations: %{should_post: true}
      }

      brief = DecisionBrief.generate_structured(result)

      assert brief.emoji_note == nil
    end

    test "handles platform mismatch correctly" do
      result = %{
        confidence_score: 0.5,
        platform_gates: %{
          user_requested_platform: "linkedin",
          optimal_platform: "x",
          platform_scores: %{"linkedin" => 0.3, "x" => 0.8}
        },
        recommendations: %{}
      }

      brief = DecisionBrief.generate_structured(result)

      assert brief.platform =~ "linkedin"
      assert brief.platform =~ "x"
    end

    test "only shows 'Poor fit' when platform score is below 0.35" do
      # Test that scores >= 0.35 do NOT generate "Poor fit" limitation
      result_moderate = %{
        confidence_score: 0.5,
        platform_gates: %{
          user_requested_platform: "x",
          platform_scores: %{"x" => 0.42}
        },
        recommendations: %{}
      }

      brief_moderate = DecisionBrief.generate_structured(result_moderate)

      # Should NOT contain "Poor fit for x" when score is 0.42
      refute Enum.any?(brief_moderate.limitations || [], fn limitation ->
               limitation =~ "Poor fit for x"
             end)

      # Test that scores < 0.35 DO generate "Poor fit" limitation
      result_poor = %{
        confidence_score: 0.5,
        platform_gates: %{
          user_requested_platform: "linkedin",
          platform_scores: %{"linkedin" => 0.3}
        },
        recommendations: %{}
      }

      brief_poor = DecisionBrief.generate_structured(result_poor)

      # SHOULD contain "Poor platform fit" when score is 0.3
      assert Enum.any?(brief_poor.limitations || [], fn limitation ->
               limitation =~ "Poor platform fit" and limitation =~ "linkedin"
             end)
    end

    test "formats improvements with percentages" do
      result = %{
        confidence_score: 0.5,
        counterfactuals: %{
          scenarios: [
            %{description: "Optimize timing", predicted_improvement: 0.15},
            %{description: "Add visuals", predicted_improvement: 0.32}
          ]
        },
        recommendations: %{}
      }

      brief = DecisionBrief.generate_structured(result)

      assert length(brief.improvements) == 2

      assert Enum.any?(brief.improvements, fn improvement ->
               improvement.text == "Optimize timing" and improvement.uplift == "+15%"
             end)

      assert Enum.any?(brief.improvements, fn improvement ->
               improvement.text == "Add visuals" and improvement.uplift == "+32%"
             end)
    end

    test "ensures consistency with low confidence" do
      # Even if recommendations say should_post: true, low confidence overrides
      result = %{
        confidence_score: 0.25,
        recommendations: %{should_post: true, confidence_level: :high}
      }

      brief = DecisionBrief.generate_structured(result)

      assert brief.verdict == "Do not post"
    end

    test "confidence band calibration: 0.65 confidence must NOT be 'Do not post'" do
      # CRITICAL TEST for confidence band alignment
      # This ensures that ≥ 0.6 confidence maps to "green/acceptable" verdicts
      result = %{
        confidence_score: 0.65,
        recommendations: %{should_post: true, confidence_level: :moderate},
        platform_gates: %{
          user_requested_platform: "x",
          platform_scores: %{"x" => 0.65}
        }
      }

      brief = DecisionBrief.generate_structured(result)

      # MUST NOT be "Do not post" - should be "Post" or other acceptable verdict
      refute brief.verdict == "Do not post"

      # Should be either "Post" (the expected outcome) or possibly "Review and decide"
      assert brief.verdict in [
               "Post",
               "Review and decide",
               "Consider improvements before posting"
             ]

      # For 0.65 confidence with should_post: true, we expect "Post"
      assert brief.verdict == "Post"
    end
  end

  describe "generate/1" do
    test "generates text brief format" do
      result = %{
        confidence_score: 0.65,
        platform_gates: %{
          user_requested_platform: "x",
          optimal_platform: "x"
        },
        distribution_simulation: %{viral_probability: 0.25},
        recommendations: %{should_post: true}
      }

      brief = DecisionBrief.generate(result)

      assert brief =~ "🧾 Decision Brief"
      assert brief =~ "Confidence:"
      assert brief =~ "Verdict:"
      assert brief =~ "Platform:"
      assert brief =~ "What works:"
      assert brief =~ "What holds it back:"
      assert brief =~ "Top improvements"
      assert brief =~ "Viral odds"
    end

    test "includes emoji note in text brief when present" do
      result = %{
        confidence_score: 0.5,
        emoji_signal: %{
          detected: true,
          effect_summary: "Moderate emoji usage"
        },
        recommendations: %{}
      }

      brief = DecisionBrief.generate(result)

      assert brief =~ "Emoji note:"
      assert brief =~ "Moderate emoji usage"
    end
  end
end
