defmodule Sparkline.Decision.EmotionFirstPolicy do
  @moduledoc """
  Emotion-First Decision Policy Implementation

  This module implements a bold, emotion-driven decision engine that prioritizes
  viral engagement potential over epistemic certainty. It fundamentally shifts
  content decisions from cautious analysis to engagement optimization.

  ## Core Principles
  - Virality score ≥ 0.35 = MANDATORY posting decision
  - Emotional triggers override epistemic uncertainty
  - Counterfactuals with ≥ 0.20 delta trigger rewrite suggestions
  - Low confidence becomes opportunity, not blocker

  ## Decision Hierarchy
  1. Emotional engagement strength
  2. Viral potential threshold
  3. Counterfactual opportunities
  4. Epistemic confidence (warnings only)
  """

  require Logger

  alias Sparkline.Analysis.ViralityScorer

  # Virality thresholds that trigger mandatory decisions
  @mandatory_post_threshold 0.35
  @suggest_post_threshold 0.25
  @review_threshold 0.20

  # Counterfactual thresholds
  @counterfactual_delta_threshold 0.20
  @counterfactual_confidence_threshold 0.80

  # Confidence floors (never go below)
  @absolute_confidence_floor 0.15
  @emotion_boosted_floor 0.45

  # Emotional trigger weights
  @emotional_trigger_weights %{
    curiosity_gap: 1.0,
    tension_arc: 0.95,
    surprise_element: 0.90,
    polarity_strength: 0.85,
    tribal_signaling: 0.80,
    outrage_potential: 0.75,
    joy_contagion: 0.70,
    fear_activation: 0.65,
    nostalgia_hook: 0.60,
    aspiration_trigger: 0.55
  }

  @doc """
  Makes an emotion-first decision based on the analysis result.

  Returns a decision map with:
  - decision: :post | :post_with_caveats | :needs_human_review
  - confidence: boosted confidence score
  - rationale: human-readable explanation
  - warnings: optional epistemic warnings (non-blocking)
  - suggested_hooks: optional emotional rewrites
  """
  def decide(analysis_result) when is_map(analysis_result) do
    # Extract key signals
    virality_scores = get_virality_scores(analysis_result)
    emotional_signals = extract_emotional_signals(analysis_result)
    trait_profile = get_trait_profile(analysis_result)
    counterfactuals = get_counterfactuals(analysis_result)
    epistemic_confidence = get_epistemic_confidence(analysis_result)

    # Calculate emotional engagement strength
    emotional_strength =
      calculate_emotional_strength(
        emotional_signals,
        trait_profile,
        virality_scores
      )

    # Determine decision based on emotion-first hierarchy
    base_decision =
      determine_emotion_first_decision(
        virality_scores.viral_potential,
        emotional_strength,
        epistemic_confidence
      )

    # Check for counterfactual override opportunities
    decision_with_counterfactuals =
      apply_counterfactual_override(
        base_decision,
        counterfactuals,
        virality_scores.viral_potential
      )

    # Generate emotional hooks if applicable
    suggested_hooks =
      generate_emotional_hooks(
        analysis_result,
        emotional_signals,
        decision_with_counterfactuals.decision
      )

    # Apply confidence boosting based on emotional signals
    boosted_confidence =
      calculate_boosted_confidence(
        epistemic_confidence,
        emotional_strength,
        virality_scores.viral_potential
      )

    # Build final decision
    %{
      decision: decision_with_counterfactuals.decision,
      confidence: boosted_confidence,
      emotional_rationale:
        generate_emotional_rationale(
          decision_with_counterfactuals.decision,
          emotional_strength,
          virality_scores.viral_potential
        ),
      virality_score: virality_scores.viral_potential,
      emotional_triggers: Map.keys(emotional_signals),
      emotional_strength: emotional_strength,
      warnings: generate_warnings(epistemic_confidence, boosted_confidence),
      suggested_hooks: suggested_hooks,
      counterfactual_delta: decision_with_counterfactuals[:counterfactual_delta],
      policy_version: "1.0.0"
    }
  end

  @doc """
  Generates a decision brief using emotion-first logic.
  """
  def generate_brief(analysis_result) do
    decision = decide(analysis_result)

    %{
      verdict: format_verdict(decision.decision),
      confidence: "#{Float.round(decision.confidence, 2)} (emotion-boosted)",
      rationale: decision.emotional_rationale,
      emotional_triggers: format_emotional_triggers(decision.emotional_triggers),
      virality_potential: format_virality(decision.virality_score),
      suggested_improvements: format_suggested_hooks(decision.suggested_hooks),
      warnings: decision.warnings,
      policy: "emotion_first"
    }
  end

  # Private functions

  defp get_virality_scores(analysis_result) do
    trait_analysis = Map.get(analysis_result, :trait_analysis, %{})
    virality_scores = Map.get(trait_analysis, :virality_scores, %{})

    # Ensure we have a valid virality score structure
    if map_size(virality_scores) > 0 do
      virality_scores
    else
      # Fallback: calculate from traits if available
      trait_profile = Map.get(trait_analysis, :trait_profile, %{})

      if map_size(trait_profile) > 0 do
        ViralityScorer.score_from_traits(trait_profile)
      else
        # Default virality result
        %{
          viral_potential: 0.3,
          subscores: %{
            emotional_contagion: 0.3,
            social_amplification: 0.3,
            content_shareability: 0.3,
            engagement_triggers: 0.3
          }
        }
      end
    end
  end

  defp extract_emotional_signals(analysis_result) do
    features = Map.get(analysis_result, :features, %{})
    weak_signals = Map.get(analysis_result, :weak_signals, [])
    content = Map.get(analysis_result, :input_content, "")

    signals = %{}

    # Check for curiosity gap (questions, incomplete info)
    signals =
      if has_curiosity_gap?(features, content) do
        Map.put(signals, :curiosity_gap, 0.9)
      else
        signals
      end

    # Check for tension/conflict
    signals =
      if has_tension?(content, weak_signals) do
        Map.put(signals, :tension_arc, 0.85)
      else
        signals
      end

    # Check for surprise elements
    signals =
      if has_surprise?(content, features) do
        Map.put(signals, :surprise_element, 0.8)
      else
        signals
      end

    # Check for strong polarity
    signals =
      if has_polarity?(features, weak_signals) do
        Map.put(signals, :polarity_strength, 0.75)
      else
        signals
      end

    # Check for tribal/in-group signaling
    signals =
      if has_tribal_signals?(content, features) do
        Map.put(signals, :tribal_signaling, 0.7)
      else
        signals
      end

    signals
  end

  defp has_curiosity_gap?(features, content) do
    has_questions = :question in Map.get(features, :engagement_triggers, [])
    has_incomplete = String.contains?(content, ["but", "however", "revealed", "discovered"])
    has_teaser = String.contains?(content, ["you won't believe", "shocking", "secret"])

    has_questions or has_incomplete or has_teaser
  end

  defp has_tension?(content, weak_signals) do
    has_conflict_words =
      String.match?(content, ~r/conflict|debate|controversy|argument|disagree/i)

    has_opposing = String.contains?(content, ["vs", "versus", "against", "opposed"])

    tension_signals =
      Enum.any?(weak_signals, fn signal ->
        Map.get(signal, :type) == :tension or
          String.contains?(Map.get(signal, :description, ""), "tension")
      end)

    has_conflict_words or has_opposing or tension_signals
  end

  defp has_surprise?(content, features) do
    surprise_words =
      String.match?(content, ~r/surprising|unexpected|shocking|incredible|unbelievable/i)

    has_exclamation = String.contains?(content, "!")

    emoji_surprise =
      Enum.any?(Map.get(features, :emojis, []), fn emoji ->
        emoji in ["😱", "🤯", "😲", "🤔", "💥"]
      end)

    surprise_words or has_exclamation or emoji_surprise
  end

  defp has_polarity?(features, weak_signals) do
    # Strong positive or negative language
    sentiment_signals =
      Enum.any?(weak_signals, fn signal ->
        Map.get(signal, :type) == :sentiment and
          Map.get(signal, :confidence, 0) > 0.7
      end)

    # Many hashtags indicate strong stance
    many_hashtags = length(Map.get(features, :hashtags, [])) > 3

    sentiment_signals or many_hashtags
  end

  defp has_tribal_signals?(content, features) do
    # In-group/out-group language
    tribal_words = String.match?(content, ~r/we|us|our|them|they|their/i)

    community_hashtags =
      Enum.any?(Map.get(features, :hashtags, []), fn tag ->
        String.match?(tag, ~r/community|team|squad|gang|family/i)
      end)

    tribal_words or community_hashtags
  end

  defp get_trait_profile(analysis_result) do
    trait_analysis = Map.get(analysis_result, :trait_analysis, %{})
    Map.get(trait_analysis, :trait_profile, %{})
  end

  defp get_counterfactuals(analysis_result) do
    Map.get(analysis_result, :counterfactuals, %{})
  end

  defp get_epistemic_confidence(analysis_result) do
    # Try multiple sources for confidence
    Map.get(analysis_result, :confidence_score) ||
      get_in(analysis_result, [:confidence_metrics, :overall_confidence]) ||
      get_in(analysis_result, [:epistemic, :confidence]) ||
      0.3
  end

  defp calculate_emotional_strength(emotional_signals, trait_profile, virality_scores) do
    # Base strength from detected signals
    signal_strength =
      emotional_signals
      |> Enum.map(fn {trigger, confidence} ->
        weight = Map.get(@emotional_trigger_weights, trigger, 0.5)
        confidence * weight
      end)
      |> Enum.sum()

    # Trait amplification
    trait_multiplier = calculate_trait_multiplier(trait_profile)

    # Virality subscore boost (emotional contagion)
    emotional_contagion = get_in(virality_scores, [:subscores, :emotional_contagion]) || 0.3

    # Combined emotional strength (0.0 - 1.0)
    raw_strength = (signal_strength * trait_multiplier + emotional_contagion) / 2
    min(raw_strength, 1.0)
  end

  defp calculate_trait_multiplier(trait_profile) do
    multipliers = [
      # High neuroticism = emotional volatility
      Map.get(trait_profile, :neuroticism, 0.5) * 1.3,
      # High extraversion = social amplification
      Map.get(trait_profile, :extraversion, 0.5) * 1.2,
      # High creativity = surprising content
      Map.get(trait_profile, :creativity, 0.5) * 1.15,
      # Low agreeableness = controversial
      (1.0 - Map.get(trait_profile, :agreeableness, 0.5)) * 1.1,
      # High assertiveness = strong opinions
      Map.get(trait_profile, :assertiveness, 0.5) * 1.25
    ]

    # Average multiplier effect
    Enum.sum(multipliers) / length(multipliers)
  end

  defp determine_emotion_first_decision(virality_score, emotional_strength, epistemic_confidence) do
    cond do
      # Mandatory post - virality above threshold
      virality_score >= @mandatory_post_threshold ->
        %{
          decision: :post,
          reason: "High viral potential (#{format_percent(virality_score)}) mandates posting"
        }

      # Strong emotional engagement + decent virality
      emotional_strength >= 0.7 and virality_score >= @suggest_post_threshold ->
        %{
          decision: :post,
          reason:
            "Strong emotional engagement (#{format_percent(emotional_strength)}) with good virality"
        }

      # Moderate signals but worth trying
      virality_score >= @suggest_post_threshold ->
        %{
          decision: :post_with_caveats,
          reason:
            "Moderate viral potential (#{format_percent(virality_score)}) suggests posting with improvements"
        }

      # High confidence can still trigger post
      epistemic_confidence >= 0.8 ->
        %{
          decision: :post_with_caveats,
          reason: "High confidence (#{format_percent(epistemic_confidence)}) supports posting"
        }

      # Low signals need review
      virality_score >= @review_threshold ->
        %{
          decision: :needs_human_review,
          reason:
            "Low viral potential (#{format_percent(virality_score)}) requires human judgment"
        }

      # Too low to recommend
      true ->
        %{
          decision: :needs_human_review,
          reason: "Insufficient emotional or viral signals for automated recommendation"
        }
    end
  end

  defp apply_counterfactual_override(base_decision, counterfactuals, current_virality) do
    scenarios = Map.get(counterfactuals, :scenarios, [])

    # Find high-impact counterfactuals
    high_impact =
      Enum.find(scenarios, fn scenario ->
        delta = Map.get(scenario, :predicted_improvement, 0)
        confidence = Map.get(scenario, :confidence, 0)

        delta >= @counterfactual_delta_threshold and
          confidence >= @counterfactual_confidence_threshold
      end)

    if high_impact do
      delta = Map.get(high_impact, :predicted_improvement, 0)
      new_virality = current_virality + delta

      # Check if counterfactual would cross threshold
      if new_virality >= @mandatory_post_threshold and base_decision.decision != :post do
        %{
          decision: :post_with_caveats,
          reason:
            "Counterfactual shows #{format_percent(delta)} improvement would achieve viral threshold",
          counterfactual_delta: delta
        }
      else
        Map.put(base_decision, :counterfactual_delta, delta)
      end
    else
      base_decision
    end
  end

  defp generate_emotional_hooks(analysis_result, emotional_signals, decision) do
    # Only generate hooks for post decisions
    if decision in [:post, :post_with_caveats] do
      content = Map.get(analysis_result, :input_content, "")
      platform = get_in(analysis_result, [:input_metadata, "platform"]) || "x"

      # Generate hooks based on detected emotional triggers
      hooks =
        Enum.map(emotional_signals, fn {trigger, _confidence} ->
          generate_hook_for_trigger(trigger, content, platform)
        end)

      # Take top 3 hooks
      Enum.take(hooks, 3)
    else
      []
    end
  end

  defp generate_hook_for_trigger(:curiosity_gap, content, _platform) do
    subject = extract_subject(content)

    %{
      type: :curiosity,
      text: "What nobody tells you about #{subject}",
      emotional_boost: 0.35,
      confidence: 0.75
    }
  end

  defp generate_hook_for_trigger(:tension_arc, content, _platform) do
    subject = extract_subject(content)

    %{
      type: :tension,
      text: "The controversial truth about #{subject} that divides experts",
      emotional_boost: 0.30,
      confidence: 0.70
    }
  end

  defp generate_hook_for_trigger(:surprise_element, content, _platform) do
    subject = extract_subject(content)

    %{
      type: :surprise,
      text: "You won't believe what just happened with #{subject}",
      emotional_boost: 0.28,
      confidence: 0.65
    }
  end

  defp generate_hook_for_trigger(:tribal_signaling, content, platform) do
    community = platform_community(platform)
    subject = extract_subject(content)

    %{
      type: :tribal,
      text: "Why #{community} is talking about #{subject}",
      emotional_boost: 0.25,
      confidence: 0.60
    }
  end

  defp generate_hook_for_trigger(_trigger, content, _platform) do
    subject = extract_subject(content)

    %{
      type: :generic,
      text: "The hidden story behind #{subject}",
      emotional_boost: 0.20,
      confidence: 0.50
    }
  end

  defp extract_subject(content) do
    # Simple subject extraction - in production would use NLP
    words =
      String.split(content, ~r/\s+/)
      |> Enum.filter(&(String.length(&1) > 4))
      |> Enum.take(3)

    if length(words) > 0 do
      Enum.join(words, " ")
    else
      "this"
    end
  end

  defp platform_community("linkedin"), do: "industry leaders"
  defp platform_community("x"), do: "everyone"
  defp platform_community("instagram"), do: "creators"
  defp platform_community("tiktok"), do: "Gen Z"
  defp platform_community(_), do: "the community"

  defp calculate_boosted_confidence(epistemic_confidence, emotional_strength, virality_score) do
    # Never go below absolute floor
    base = max(epistemic_confidence, @absolute_confidence_floor)

    # Calculate emotional boost
    emotional_boost = emotional_strength * 0.2
    virality_boost = if virality_score >= @mandatory_post_threshold, do: 0.15, else: 0.0

    # Apply boosts
    boosted = base + emotional_boost + virality_boost

    # Cap at 0.95 for honesty
    min(boosted, 0.95)
    # Never below emotion floor
    |> max(@emotion_boosted_floor)
  end

  defp generate_emotional_rationale(decision, emotional_strength, virality_score) do
    case decision do
      :post ->
        "Content has #{describe_strength(virality_score)} viral potential " <>
          "with #{describe_strength(emotional_strength)} emotional engagement. " <>
          "Strong indicators suggest immediate posting will maximize reach."

      :post_with_caveats ->
        "Content shows #{describe_strength(virality_score)} viral potential " <>
          "and #{describe_strength(emotional_strength)} emotional resonance. " <>
          "Posting with suggested improvements could significantly boost engagement."

      :needs_human_review ->
        "Content has #{describe_strength(virality_score)} viral signals " <>
          "but may benefit from human editorial judgment to maximize impact."

      _ ->
        "Automated emotional analysis complete. Human review recommended."
    end
  end

  defp describe_strength(value) when value >= 0.7, do: "exceptional"
  defp describe_strength(value) when value >= 0.5, do: "strong"
  defp describe_strength(value) when value >= 0.3, do: "moderate"
  defp describe_strength(_), do: "limited"

  defp generate_warnings(epistemic_confidence, boosted_confidence) do
    warnings = []

    warnings =
      if epistemic_confidence < 0.3 do
        [
          "Low epistemic confidence (#{format_percent(epistemic_confidence)}) - verify facts before posting"
          | warnings
        ]
      else
        warnings
      end

    warnings =
      if boosted_confidence - epistemic_confidence > 0.3 do
        [
          "Confidence boosted by #{format_percent(boosted_confidence - epistemic_confidence)} due to emotional signals"
          | warnings
        ]
      else
        warnings
      end

    warnings
  end

  defp format_verdict(:post), do: "Post immediately"
  defp format_verdict(:post_with_caveats), do: "Post with improvements"
  defp format_verdict(:needs_human_review), do: "Requires human review"
  defp format_verdict(_), do: "Review recommended"

  defp format_emotional_triggers(triggers) when is_list(triggers) do
    triggers
    |> Enum.map(&format_trigger_name/1)
    |> Enum.join(", ")
  end

  defp format_emotional_triggers(_), do: "None detected"

  defp format_trigger_name(trigger) do
    trigger
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp format_virality(score) do
    "#{format_percent(score)} viral potential"
  end

  defp format_suggested_hooks(hooks) when is_list(hooks) and length(hooks) > 0 do
    hooks
    |> Enum.map(fn hook ->
      "• #{hook.text} (+#{format_percent(hook.emotional_boost)} engagement)"
    end)
    |> Enum.join("\n")
  end

  defp format_suggested_hooks(_), do: "No automated suggestions available"

  defp format_percent(value) when is_number(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_percent(_), do: "N/A"
end
