defmodule Sparkline.Decision.EmotionFirstPolicyTest do
  use ExUnit.Case, async: true

  alias Sparkline.Decision.EmotionFirstPolicy

  describe "decide/1" do
    test "mandates posting when virality score >= 0.35" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.36,
          # Low confidence
          confidence: 0.2,
          emotional_signals: []
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :post
      assert decision.virality_score == 0.36
      assert String.contains?(decision.emotional_rationale, "viral potential")
      # Boosted from 0.2
      assert decision.confidence >= 0.45
    end

    test "suggests post with caveats when virality between 0.25 and 0.35" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.28,
          confidence: 0.4,
          emotional_signals: [:curiosity_gap]
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :post_with_caveats
      assert decision.virality_score == 0.28
      assert :curiosity_gap in decision.emotional_triggers
    end

    test "requires human review when virality < 0.25 and low confidence" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.18,
          confidence: 0.3,
          emotional_signals: []
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :needs_human_review
      assert String.contains?(decision.emotional_rationale, "human")
    end

    test "posts with high emotional strength even with moderate virality" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.26,
          confidence: 0.4,
          emotional_signals: [:curiosity_gap, :tension_arc, :surprise_element],
          # High emotional volatility
          trait_neuroticism: 0.8,
          # High creativity
          trait_creativity: 0.9
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision in [:post, :post_with_caveats]
      assert decision.emotional_strength >= 0.7
      assert length(decision.emotional_triggers) >= 3
    end

    test "applies counterfactual override when delta >= 0.20" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.22,
          confidence: 0.5,
          counterfactual_delta: 0.25,
          counterfactual_confidence: 0.85
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      # 0.22 + 0.25 = 0.47, crosses mandatory threshold
      assert decision.decision == :post_with_caveats
      assert decision.counterfactual_delta == 0.25
      assert String.contains?(decision.emotional_rationale, "improvement")
    end

    test "generates emotional hooks for post decisions" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.38,
          confidence: 0.6,
          emotional_signals: [:curiosity_gap, :tension_arc],
          content: "artificial intelligence breakthrough"
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :post
      assert length(decision.suggested_hooks) > 0

      first_hook = List.first(decision.suggested_hooks)
      assert first_hook.type in [:curiosity, :tension]
      assert String.contains?(first_hook.text, "artificial intelligence")
      assert first_hook.emotional_boost > 0.2
    end

    test "never drops confidence below absolute floor (0.15)" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.1,
          # Very low
          confidence: 0.05,
          emotional_signals: []
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.confidence >= 0.15
    end

    test "boosts confidence to emotion floor (0.45) with emotional signals" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.3,
          confidence: 0.25,
          emotional_signals: [:surprise_element]
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.confidence >= 0.45
    end

    test "adds warnings for low epistemic confidence" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.4,
          confidence: 0.25,
          emotional_signals: [:curiosity_gap]
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :post
      assert length(decision.warnings) > 0
      assert Enum.any?(decision.warnings, &String.contains?(&1, "epistemic"))
    end

    test "respects high epistemic confidence even with low virality" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.22,
          confidence: 0.85,
          emotional_signals: []
        )

      decision = EmotionFirstPolicy.decide(analysis_result)

      assert decision.decision == :post_with_caveats
      assert String.contains?(decision.emotional_rationale, "confidence")
    end
  end

  describe "generate_brief/1" do
    test "generates emotion-first brief with all components" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.42,
          confidence: 0.3,
          emotional_signals: [:curiosity_gap, :tension_arc],
          content: "tech controversy debate"
        )

      brief = EmotionFirstPolicy.generate_brief(analysis_result)

      assert brief.verdict == "Post immediately"
      assert brief.policy == "emotion_first"
      assert String.contains?(brief.confidence, "emotion-boosted")
      assert String.contains?(brief.emotional_triggers, "Curiosity gap")
      assert String.contains?(brief.virality_potential, "42")
      assert is_list(brief.warnings)
    end

    test "includes suggested improvements in brief" do
      analysis_result =
        build_analysis_result(
          virality_score: 0.28,
          confidence: 0.5,
          emotional_signals: [:surprise_element],
          content: "research findings"
        )

      brief = EmotionFirstPolicy.generate_brief(analysis_result)

      assert brief.verdict == "Post with improvements"
      assert String.contains?(brief.suggested_improvements, "engagement")
    end
  end

  # Test helpers

  defp build_analysis_result(opts) do
    virality_score = Keyword.get(opts, :virality_score, 0.3)
    confidence = Keyword.get(opts, :confidence, 0.5)
    emotional_signals = Keyword.get(opts, :emotional_signals, [])
    content = Keyword.get(opts, :content, "test content")
    counterfactual_delta = Keyword.get(opts, :counterfactual_delta, 0.1)
    counterfactual_confidence = Keyword.get(opts, :counterfactual_confidence, 0.5)

    # Build features based on emotional signals
    features = build_features_from_signals(emotional_signals, content)

    # Build trait profile
    trait_profile = %{
      neuroticism: Keyword.get(opts, :trait_neuroticism, 0.5),
      extraversion: Keyword.get(opts, :trait_extraversion, 0.5),
      creativity: Keyword.get(opts, :trait_creativity, 0.5),
      agreeableness: Keyword.get(opts, :trait_agreeableness, 0.5),
      assertiveness: Keyword.get(opts, :trait_assertiveness, 0.5)
    }

    # Build counterfactuals if significant delta
    counterfactuals =
      if counterfactual_delta >= 0.2 do
        %{
          scenarios: [
            %{
              predicted_improvement: counterfactual_delta,
              confidence: counterfactual_confidence,
              description: "Optimize emotional hooks"
            }
          ]
        }
      else
        %{scenarios: []}
      end

    %{
      confidence_score: confidence,
      input_content: content,
      features: features,
      trait_analysis: %{
        trait_profile: trait_profile,
        virality_scores: %{
          viral_potential: virality_score,
          subscores: %{
            emotional_contagion: virality_score * 0.9,
            social_amplification: virality_score * 0.8,
            content_shareability: virality_score * 0.7,
            engagement_triggers: virality_score * 0.6
          }
        }
      },
      counterfactuals: counterfactuals,
      weak_signals: build_weak_signals(emotional_signals),
      input_metadata: %{
        "platform" => "x"
      }
    }
  end

  defp build_features_from_signals(emotional_signals, content) do
    features = %{
      word_count: length(String.split(content, ~r/\s+/)),
      hashtags: [],
      emojis: []
    }

    # Add engagement triggers for curiosity
    features =
      if :curiosity_gap in emotional_signals do
        Map.put(features, :engagement_triggers, [:question])
      else
        features
      end

    # Add emojis for surprise
    features =
      if :surprise_element in emotional_signals do
        Map.put(features, :emojis, ["😱", "🤯"])
      else
        features
      end

    features
  end

  defp build_weak_signals(emotional_signals) do
    signals = []

    signals =
      if :tension_arc in emotional_signals do
        [%{type: :tension, confidence: 0.8, description: "Conflict detected"} | signals]
      else
        signals
      end

    signals =
      if :polarity_strength in emotional_signals do
        [%{type: :sentiment, confidence: 0.75, description: "Strong sentiment"} | signals]
      else
        signals
      end

    signals
  end
end
