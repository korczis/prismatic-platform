defmodule Sparkline.Analysis.EpistemicFramework do
  @moduledoc """
  Epistemic framework for evidence aggregation and uncertainty quantification.
  Implements principled reasoning about content quality and viral potential.
  """

  alias Sparkline.Core.PlatformLimits

  @doc """
  Evaluates content using lite mode epistemic analysis.
  """
  def evaluate_lite(features, weak_signals) do
    # Normalize weak_signals to ensure it's always a list
    normalized_signals = normalize_weak_signals(weak_signals)

    evidence = collect_evidence_lite(features, normalized_signals)
    uncertainty = calculate_uncertainty(evidence)
    confidence = calculate_confidence(evidence, uncertainty)

    %{
      evidence: evidence,
      uncertainty: uncertainty,
      confidence: confidence,
      signals_strength: rate_signals(normalized_signals),
      recommendation: generate_recommendation_lite(confidence, evidence)
    }
  end

  @doc """
  Evaluates content using pro mode with AI insights.
  """
  def evaluate_pro(features, weak_signals, ai_insights) do
    # Normalize weak_signals to ensure it's always a list
    normalized_signals = normalize_weak_signals(weak_signals)

    evidence = collect_evidence_pro(features, normalized_signals, ai_insights)
    uncertainty = calculate_uncertainty(evidence)
    confidence = calculate_confidence(evidence, uncertainty)
    top_evidence = rank_evidence(evidence)

    %{
      evidence: evidence,
      uncertainty: uncertainty,
      confidence: confidence,
      signals_strength: rate_signals(normalized_signals),
      ai_confidence: Map.get(ai_insights, :confidence, 0.5),
      combined_confidence: merge_confidence(confidence, Map.get(ai_insights, :confidence)),
      top_evidence: Enum.take(top_evidence, 3),
      recommendation: generate_recommendation_pro(confidence, evidence, ai_insights)
    }
  end

  # Evidence collection for Lite mode
  defp collect_evidence_lite(features, weak_signals) do
    evidence = []

    # Length-based evidence - platform-specific thresholds (Wave 4 calibration)
    evidence =
      evidence ++
        case {features[:platform], Map.get(features, :length, 0)} do
          # Instagram: 80-150 chars is PERFECT for caption + emoji aesthetic
          {"instagram", l} when l >= 80 and l <= 150 ->
            [%{type: :positive, strength: 0.9, reason: "Perfect Instagram caption length"}]

          {"instagram", l} when l >= 50 and l < 80 ->
            [%{type: :positive, strength: 0.7, reason: "Good brief Instagram caption"}]

          {"instagram", l} when l < 40 ->
            [
              %{
                type: :negative,
                strength: 0.3,
                reason: "Very brief, consider adding more context"
              }
            ]

          {"instagram", l} when l > 500 ->
            [
              %{
                type: :negative,
                strength: 0.4,
                reason: "Consider breaking into carousel for better readability"
              }
            ]

          # Twitter/X: Check against centralized limits
          {platform, l} when platform in ["x", "twitter"] ->
            limit = PlatformLimits.get_character_limit(platform)

            if l > limit do
              [
                %{
                  type: :negative,
                  strength: 0.8,
                  reason: "Exceeds #{String.capitalize(platform)} character limit"
                }
              ]
            else
              # Check optimal length
              case PlatformLimits.get_optimal_length(platform) do
                {min, max} when l >= min and l <= max ->
                  [
                    %{
                      type: :positive,
                      strength: 0.9,
                      reason: "Optimal #{String.capitalize(platform)} engagement length"
                    }
                  ]

                {_min, _max} when l < 20 ->
                  [
                    %{
                      type: :negative,
                      strength: 0.5,
                      reason: "Too brief even for #{String.capitalize(platform)}"
                    }
                  ]

                _ ->
                  []
              end
            end

          # LinkedIn: Requires substantial content (100+ chars minimum)
          {"linkedin", l} when l < 100 ->
            [
              %{
                type: :negative,
                strength: 0.9,
                reason: "Too brief for professional platform - needs substance"
              }
            ]

          {"linkedin", l} when l >= 200 and l <= 1000 ->
            [%{type: :positive, strength: 0.8, reason: "Professional content length"}]

          # TikTok: Brief is better (video-first platform)
          {"tiktok", l} when l <= 150 ->
            [%{type: :positive, strength: 0.8, reason: "Perfect brief TikTok caption"}]

          {"tiktok", l} when l > 300 ->
            [
              %{
                type: :negative,
                strength: 0.5,
                reason: "Too long for TikTok - let the video tell the story"
              }
            ]

          # Generic fallback for unknown platforms
          {_, l} when l < 50 ->
            [%{type: :negative, strength: 0.5, reason: "Content may be too brief"}]

          {_, l} when l > 2000 ->
            [%{type: :negative, strength: 0.6, reason: "Content may be too long"}]

          {_, l} when l >= 100 and l <= 500 ->
            [%{type: :positive, strength: 0.7, reason: "Good content length"}]

          _ ->
            []
        end

    # Hashtag evidence - platform-aware (Wave 4 calibration)
    hashtag_count = Enum.count(Map.get(features, :hashtags, []))

    evidence =
      evidence ++
        case {Map.get(features, :platform), hashtag_count} do
          # Instagram: 5-8 hashtags optimal, up to 30 allowed
          {"instagram", 0} ->
            [
              %{
                type: :negative,
                strength: 0.7,
                reason: "Add hashtags for Instagram discoverability"
              }
            ]

          {"instagram", n} when n >= 5 and n <= 8 ->
            [%{type: :positive, strength: 0.9, reason: "Perfect hashtag count for Instagram"}]

          {"instagram", n} when n > 15 ->
            [
              %{
                type: :negative,
                strength: 0.4,
                reason: "Consider reducing hashtags for cleaner aesthetic"
              }
            ]

          # X/Twitter: 1-2 hashtags maximum
          {platform, n} when platform in ["x", "twitter"] and n > 3 ->
            [%{type: :negative, strength: 0.6, reason: "Too many hashtags for X - use 1-2 max"}]

          {platform, n} when platform in ["x", "twitter"] and n == 1 ->
            [%{type: :positive, strength: 0.8, reason: "Perfect hashtag usage for X"}]

          # LinkedIn: 3-5 professional hashtags
          {"linkedin", n} when n >= 3 and n <= 5 ->
            [%{type: :positive, strength: 0.8, reason: "Professional hashtag strategy"}]

          # TikTok: Hashtags important for FYP
          {"tiktok", 0} ->
            [%{type: :negative, strength: 0.8, reason: "Add trending hashtags for TikTok FYP"}]

          {"tiktok", n} when n >= 3 and n <= 5 ->
            [%{type: :positive, strength: 0.9, reason: "Good TikTok hashtag strategy"}]

          # Generic fallback
          {_, 0} ->
            [%{type: :negative, strength: 0.4, reason: "Consider adding hashtags"}]

          {_, n} when n > 10 ->
            [
              %{
                type: :negative,
                strength: 0.5,
                reason: "May appear spammy with too many hashtags"
              }
            ]

          {_, n} when n >= 2 and n <= 5 ->
            [%{type: :positive, strength: 0.7, reason: "Good hashtag balance"}]

          _ ->
            []
        end

    # Engagement triggers
    engagement_triggers = Map.get(features, :engagement_triggers, [])

    evidence =
      evidence ++
        Enum.map(engagement_triggers, fn trigger ->
          %{type: :positive, strength: 0.6, reason: "Contains #{trigger} trigger"}
        end)

    # Emoji evidence - platform-aware (Wave 4 calibration)
    emoji_count = Enum.count(Map.get(features, :emojis, []))

    evidence =
      evidence ++
        case {Map.get(features, :platform), emoji_count} do
          # Instagram/TikTok: Emojis enhance engagement
          {platform, n} when platform in ["instagram", "tiktok"] and n >= 2 and n <= 5 ->
            [%{type: :positive, strength: 0.8, reason: "Perfect emoji usage for visual platform"}]

          {platform, n} when platform in ["instagram", "tiktok"] and n > 10 ->
            [%{type: :negative, strength: 0.3, reason: "May be overdoing emojis"}]

          # LinkedIn: Minimal emojis preferred
          {"linkedin", n} when n > 3 ->
            [
              %{
                type: :negative,
                strength: 0.4,
                reason: "Too many emojis for professional platform"
              }
            ]

          {"linkedin", n} when n == 1 ->
            [%{type: :positive, strength: 0.5, reason: "Subtle emoji usage appropriate"}]

          # X/Twitter: Moderate emoji use OK
          {platform, n} when platform in ["x", "twitter"] and n >= 1 and n <= 3 ->
            [%{type: :positive, strength: 0.6, reason: "Good emoji balance"}]

          _ ->
            []
        end

    # Weak signals
    evidence =
      evidence ++
        Enum.map(weak_signals, fn signal ->
          %{
            type: if(signal.impact == :positive, do: :positive, else: :negative),
            strength: signal.confidence,
            reason: signal.description
          }
        end)

    evidence
  end

  # Evidence collection for Pro mode
  defp collect_evidence_pro(features, weak_signals, ai_insights) do
    lite_evidence = collect_evidence_lite(features, weak_signals)

    ai_evidence =
      (ai_insights[:evidence] || [])
      |> Enum.map(fn e ->
        %{
          type: e.type || :neutral,
          strength: e.confidence || 0.5,
          reason: e.reason || "AI-detected pattern",
          source: :ai
        }
      end)

    # Merge and deduplicate evidence
    (lite_evidence ++ ai_evidence)
    |> Enum.uniq_by(& &1.reason)
  end

  # Calculate uncertainty from evidence
  defp calculate_uncertainty(evidence) do
    if Enum.empty?(evidence) do
      # Maximum uncertainty with no evidence
      1.0
    else
      # Calculate based on evidence consistency
      positive_count = Enum.count(evidence, &(&1.type == :positive))
      negative_count = Enum.count(evidence, &(&1.type == :negative))
      total = positive_count + negative_count

      if total == 0 do
        1.0
      else
        # Higher uncertainty when evidence is contradictory
        contradiction_factor = 1 - abs(positive_count - negative_count) / total
        # Minimum uncertainty
        base_uncertainty = 0.2
        base_uncertainty + contradiction_factor * 0.6
      end
    end
  end

  # Calculate confidence from evidence and uncertainty
  defp calculate_confidence(evidence, uncertainty) do
    if Enum.empty?(evidence) do
      # Low confidence with no evidence
      0.3
    else
      # Weighted average of evidence strength
      {sum, count} =
        evidence
        |> Enum.reduce({0, 0}, fn e, {s, c} ->
          weight = if e.type == :positive, do: e.strength, else: -e.strength
          {s + weight, c + 1}
        end)

      if count == 0 do
        0.3
      else
        # Normalize to 0-1
        raw_confidence = (sum / count + 1) / 2
        # Adjust for uncertainty
        (raw_confidence * (1 - uncertainty * 0.5))
        |> max(0.1)
        |> min(0.95)
      end
    end
  end

  # Rate the strength of weak signals
  defp rate_signals(weak_signals) do
    if Enum.empty?(weak_signals) do
      :none
    else
      signal_count = Enum.count(weak_signals)

      avg_confidence =
        weak_signals
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(signal_count)

      cond do
        avg_confidence >= 0.7 -> :strong
        avg_confidence >= 0.4 -> :moderate
        true -> :weak
      end
    end
  end

  # Rank evidence by importance
  defp rank_evidence(evidence) do
    evidence
    |> Enum.sort_by(& &1.strength, :desc)
    |> Enum.map(& &1.reason)
  end

  # Merge AI and algorithmic confidence
  defp merge_confidence(algo_confidence, nil), do: algo_confidence

  defp merge_confidence(algo_confidence, ai_confidence) do
    # Weighted average with higher weight on AI when available
    (algo_confidence * 0.3 + ai_confidence * 0.7)
    |> max(0.1)
    |> min(0.95)
  end

  # Generate recommendations for Lite mode
  defp generate_recommendation_lite(confidence, evidence) do
    positive_evidence = Enum.filter(evidence, &(&1.type == :positive))
    negative_evidence = Enum.filter(evidence, &(&1.type == :negative))

    %{
      should_post: confidence > 0.6,
      confidence_level: categorize_confidence(confidence),
      improvements: Enum.map(negative_evidence, & &1.reason) |> Enum.take(3),
      strengths: Enum.map(positive_evidence, & &1.reason) |> Enum.take(3)
    }
  end

  # Generate recommendations for Pro mode
  defp generate_recommendation_pro(confidence, evidence, ai_insights) do
    base_rec = generate_recommendation_lite(confidence, evidence)

    Map.merge(base_rec, %{
      ai_suggestions: ai_insights[:suggestions] || [],
      predicted_engagement: ai_insights[:predicted_engagement] || "moderate",
      optimal_posting_time: ai_insights[:optimal_time] || "peak hours"
    })
  end

  defp categorize_confidence(confidence) do
    cond do
      confidence >= 0.8 -> :high
      confidence >= 0.5 -> :moderate
      confidence >= 0.3 -> :low
      true -> :very_low
    end
  end

  # Type normalization helper for robust boundary handling
  defp normalize_weak_signals(nil), do: []
  defp normalize_weak_signals(list) when is_list(list), do: list
  defp normalize_weak_signals(_other), do: []
end
