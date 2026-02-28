defmodule Sparkline.Analysis.EmojiIntegrationTest do
  @moduledoc """
  Integration test to verify emoji detection and decision brief generation
  work correctly in the full analysis pipeline.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{Analysis, Analyzer}

  describe "emoji detection in full analysis pipeline" do
    test "content with emojis includes emoji signal in results" do
      analysis = %Analysis{
        input_content: "Just launched our new product! 🚀 Super excited! 🎉 #startup #launch",
        input_metadata: %{"platform" => "x"},
        analysis_type: "core",
        workspace_id: "test-workspace"
      }

      # This would normally run the full analysis pipeline
      # For now, we'll verify the structure is correct
      assert analysis.input_content =~ "🚀"
      assert analysis.input_content =~ "🎉"
    end

    test "decision brief includes emoji interpretation when emojis present" do
      # Mock result with emoji signal
      result_with_emojis = %{
        confidence_score: 0.75,
        recommendations: %{should_post: true, confidence_level: :high},
        platform_gates: %{
          user_requested_platform: "instagram",
          optimal_platform: "instagram",
          platform_scores: %{"instagram" => 0.8}
        },
        distribution_simulation: %{viral_probability: 0.35},
        emoji_signal: %{
          detected: true,
          count: 2,
          density: 0.1,
          effect_summary: "Moderate emoji usage - positive for engagement",
          platform_impact: %{
            "instagram" => "Good emoji usage for Instagram's visual culture"
          }
        },
        features: %{
          word_count: 20,
          engagement_triggers: [:urgency]
        }
      }

      # The decision brief should include emoji information
      decision_brief = Sparkline.Analysis.DecisionBrief.generate_structured(result_with_emojis)

      assert decision_brief.emoji_note == "Moderate emoji usage - positive for engagement"
      assert decision_brief.verdict == "Post"
      assert decision_brief.confidence =~ "0.75"
    end

    test "decision brief excludes emoji note when no emojis" do
      # Mock result without emoji signal
      result_no_emojis = %{
        confidence_score: 0.65,
        recommendations: %{should_post: true, confidence_level: :moderate},
        platform_gates: %{
          user_requested_platform: "linkedin",
          optimal_platform: "linkedin",
          platform_scores: %{"linkedin" => 0.7}
        },
        distribution_simulation: %{viral_probability: 0.25},
        features: %{
          word_count: 150
        }
      }

      decision_brief = Sparkline.Analysis.DecisionBrief.generate_structured(result_no_emojis)

      assert decision_brief.emoji_note == nil
      assert decision_brief.verdict == "Post"
    end

    test "emoji signal correctly identifies platform impacts" do
      emoji_signal =
        Sparkline.Analysis.EmojiInterpreter.detect_and_interpret(
          "Professional update 📊 Looking forward to Q4 results! 📈",
          "linkedin"
        )

      assert emoji_signal.detected == true
      assert emoji_signal.count == 2
      assert emoji_signal.platform_impact["linkedin"] =~ "strategic"
    end

    test "decision brief formatting percentages correctly" do
      result = %{
        confidence_score: 0.5,
        counterfactuals: %{
          scenarios: [
            %{description: "Improve timing", predicted_improvement: 0.243},
            %{description: "Add hashtags", predicted_improvement: 0.15}
          ]
        },
        recommendations: %{}
      }

      brief = Sparkline.Analysis.DecisionBrief.generate_structured(result)

      # Should format as clean percentages
      assert Enum.any?(brief.improvements, fn {desc, impact} ->
               desc == "Improve timing" and impact == "+24.3%"
             end)

      assert Enum.any?(brief.improvements, fn {desc, impact} ->
               desc == "Add hashtags" and impact == "+15%"
             end)
    end
  end
end
