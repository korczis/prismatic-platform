defmodule Sparkline.Analysis.EpistemicFramework do
  @moduledoc """
  Epistemic framework for evidence aggregation and uncertainty quantification.
  Implements principled reasoning about content quality and viral potential.
  """

  @doc """
  Evaluates content using lite mode epistemic analysis.
  """
  def evaluate_lite(features, weak_signals) do
    evidence = collect_evidence_lite(features, weak_signals)
    uncertainty = calculate_uncertainty(evidence)
    confidence = calculate_confidence(evidence, uncertainty)

    %{
      evidence: evidence,
      uncertainty: uncertainty,
      confidence: confidence,
      signals_strength: rate_signals(weak_signals),
      recommendation: generate_recommendation_lite(confidence, evidence)
    }
  end

  @doc """
  Evaluates content using pro mode with AI insights.
  """
  def evaluate_pro(features, weak_signals, ai_insights) do
    evidence = collect_evidence_pro(features, weak_signals, ai_insights)
    uncertainty = calculate_uncertainty(evidence)
    confidence = calculate_confidence(evidence, uncertainty)
    top_evidence = rank_evidence(evidence)

    %{
      evidence: evidence,
      uncertainty: uncertainty,
      confidence: confidence,
      signals_strength: rate_signals(weak_signals),
      ai_confidence: ai_insights[:confidence] || 0.5,
      combined_confidence: merge_confidence(confidence, ai_insights[:confidence]),
      top_evidence: Enum.take(top_evidence, 3),
      recommendation: generate_recommendation_pro(confidence, evidence, ai_insights)
    }
  end

  # Evidence collection for Lite mode
  defp collect_evidence_lite(features, weak_signals) do
    evidence = []

    # Length-based evidence
    evidence = evidence ++
      case features.length do
        l when l < 50 -> [%{type: :negative, strength: 0.8, reason: "Content too short for engagement"}]
        l when l > 2000 -> [%{type: :negative, strength: 0.6, reason: "Content may be too long"}]
        l when l >= 100 and l <= 500 -> [%{type: :positive, strength: 0.7, reason: "Optimal content length"}]
        _ -> []
      end

    # Hashtag evidence
    evidence = evidence ++
      case length(features.hashtags) do
        0 -> [%{type: :negative, strength: 0.5, reason: "No hashtags for discoverability"}]
        n when n > 10 -> [%{type: :negative, strength: 0.6, reason: "Too many hashtags may appear spammy"}]
        n when n >= 3 and n <= 7 -> [%{type: :positive, strength: 0.8, reason: "Good hashtag balance"}]
        _ -> []
      end

    # Engagement triggers
    evidence = evidence ++
      Enum.map(features.engagement_triggers, fn trigger ->
        %{type: :positive, strength: 0.6, reason: "Contains #{trigger} trigger"}
      end)

    # Weak signals
    evidence = evidence ++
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
      1.0  # Maximum uncertainty with no evidence
    else
      # Calculate based on evidence consistency
      positive_count = Enum.count(evidence, & &1.type == :positive)
      negative_count = Enum.count(evidence, & &1.type == :negative)
      total = positive_count + negative_count

      if total == 0 do
        1.0
      else
        # Higher uncertainty when evidence is contradictory
        contradiction_factor = 1 - abs(positive_count - negative_count) / total
        base_uncertainty = 0.2  # Minimum uncertainty
        base_uncertainty + (contradiction_factor * 0.6)
      end
    end
  end

  # Calculate confidence from evidence and uncertainty
  defp calculate_confidence(evidence, uncertainty) do
    if Enum.empty?(evidence) do
      0.3  # Low confidence with no evidence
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
        raw_confidence = (sum / count + 1) / 2  # Normalize to 0-1
        # Adjust for uncertainty
        raw_confidence * (1 - uncertainty * 0.5)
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
      avg_confidence =
        weak_signals
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(weak_signals))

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
    positive_evidence = Enum.filter(evidence, & &1.type == :positive)
    negative_evidence = Enum.filter(evidence, & &1.type == :negative)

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
end