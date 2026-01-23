defmodule Sparkline.Analysis.DualComparisonEngine do
  @moduledoc """
  Engine for comparing two viral post analyses and generating comparison insights.

  Implements the exact comparison schema required for the dual endpoint:
  - winner: "post_a" | "post_b" | "tie" | "inconclusive"
  - confidence: float (0.0-1.0)
  - confidence_level: "low" | "medium" | "high"
  - primary_driver_metric: string
  - reason_short: string (max 280 chars)
  - metrics: comparison metrics with safe zero-division handling
  - strengths: post_a and post_b strengths
  - tradeoffs: post_a and post_b tradeoffs
  - recommendation: actionable guidance
  - summary: overall comparison summary
  """

  @doc """
  Compare two post analyses and generate comprehensive comparison.

  ## Parameters
  - analysis_a: Full analysis result for post A
  - analysis_b: Full analysis result for post B

  ## Returns
  Comparison object matching the locked schema
  """
  def compare(analysis_a, analysis_b) do
    # Extract metrics from both analyses
    metrics_a = extract_metrics(analysis_a)
    metrics_b = extract_metrics(analysis_b)

    # Calculate comparison metrics with zero-division protection
    comparison_metrics = calculate_comparison_metrics(metrics_a, metrics_b)

    # Determine winner and confidence
    {winner, primary_driver_metric, confidence} = determine_winner(comparison_metrics, metrics_a, metrics_b)

    # Generate insights
    strengths = generate_strengths(metrics_a, metrics_b, winner)
    tradeoffs = generate_tradeoffs(metrics_a, metrics_b, winner)
    recommendation = generate_recommendation(winner, primary_driver_metric, metrics_a, metrics_b)
    summary = generate_summary(winner, primary_driver_metric, confidence)

    %{
      winner: winner,
      confidence: confidence,
      confidence_level: confidence_to_level(confidence),
      primary_driver_metric: primary_driver_metric,
      reason_short: generate_reason_short(winner, primary_driver_metric, comparison_metrics),
      metrics: comparison_metrics,
      strengths: strengths,
      tradeoffs: tradeoffs,
      recommendation: recommendation,
      summary: summary
    }
  end

  # Extract key metrics from analysis result
  defp extract_metrics(analysis) do
    result_data = analysis.result_data || %{}

    %{
      viral_score: get_metric(result_data, "viral_score", 0.0),
      engagement_rate: get_metric(result_data, "engagement_rate", 0.0),
      shareability: get_metric(result_data, "shareability", 0.0),
      emotional_impact: get_metric(result_data, "emotional_impact", 0.0),
      clarity_score: get_metric(result_data, "clarity_score", 0.0),
      hook_strength: get_metric(result_data, "hook_strength", 0.0),
      call_to_action_score: get_metric(result_data, "call_to_action_score", 0.0),
      readability_score: get_metric(result_data, "readability_score", 0.0)
    }
  end

  # Safely get metric value with fallback
  defp get_metric(result_data, key, default) do
    case get_in(result_data, ["metrics", key]) do
      nil -> default
      value when is_number(value) -> value
      _ -> default
    end
  end

  # Calculate comparison metrics with zero-division protection
  defp calculate_comparison_metrics(metrics_a, metrics_b) do
    %{
      viral_score_diff: metrics_a.viral_score - metrics_b.viral_score,
      viral_score_diff_percent: safe_percentage_diff(metrics_a.viral_score, metrics_b.viral_score),
      engagement_rate_diff: metrics_a.engagement_rate - metrics_b.engagement_rate,
      engagement_rate_diff_percent: safe_percentage_diff(metrics_a.engagement_rate, metrics_b.engagement_rate),
      shareability_diff: metrics_a.shareability - metrics_b.shareability,
      shareability_diff_percent: safe_percentage_diff(metrics_a.shareability, metrics_b.shareability),
      emotional_impact_diff: metrics_a.emotional_impact - metrics_b.emotional_impact,
      emotional_impact_diff_percent: safe_percentage_diff(metrics_a.emotional_impact, metrics_b.emotional_impact),
      clarity_score_diff: metrics_a.clarity_score - metrics_b.clarity_score,
      clarity_score_diff_percent: safe_percentage_diff(metrics_a.clarity_score, metrics_b.clarity_score)
    }
  end

  # Safe percentage difference calculation (handles zero division)
  defp safe_percentage_diff(a, b) when b == 0.0 and a == 0.0, do: 0.0
  defp safe_percentage_diff(a, b) when b == 0.0 and a != 0.0, do: 100.0
  defp safe_percentage_diff(a, b) when b != 0.0, do: ((a - b) / b) * 100.0

  # Determine winner based on weighted metrics analysis
  defp determine_winner(comparison_metrics, _metrics_a, _metrics_b) do
    # Weights for different metrics (viral_score is most important)
    weights = %{
      viral_score_diff: 0.35,
      engagement_rate_diff: 0.25,
      shareability_diff: 0.20,
      emotional_impact_diff: 0.15,
      clarity_score_diff: 0.05
    }

    # Calculate weighted score
    weighted_score =
      comparison_metrics.viral_score_diff * weights.viral_score_diff +
      comparison_metrics.engagement_rate_diff * weights.engagement_rate_diff +
      comparison_metrics.shareability_diff * weights.shareability_diff +
      comparison_metrics.emotional_impact_diff * weights.emotional_impact_diff +
      comparison_metrics.clarity_score_diff * weights.clarity_score_diff

    # Find primary driver (metric with largest absolute difference)
    primary_driver = find_primary_driver(comparison_metrics)

    # Determine winner and confidence
    cond do
      abs(weighted_score) < 0.1 -> {"tie", primary_driver, 0.6}
      weighted_score > 0.3 -> {"post_a", primary_driver, 0.9}
      weighted_score > 0.15 -> {"post_a", primary_driver, 0.75}
      weighted_score > 0.0 -> {"post_a", primary_driver, 0.6}
      weighted_score < -0.3 -> {"post_b", primary_driver, 0.9}
      weighted_score < -0.15 -> {"post_b", primary_driver, 0.75}
      weighted_score < 0.0 -> {"post_b", primary_driver, 0.6}
      true -> {"inconclusive", primary_driver, 0.5}
    end
  end

  # Find the metric with the largest absolute difference
  defp find_primary_driver(comparison_metrics) do
    comparison_metrics
    |> Enum.map(fn {key, value} -> {String.replace(to_string(key), "_diff", ""), abs(value)} end)
    |> Enum.max_by(fn {_key, abs_value} -> abs_value end)
    |> elem(0)
  end

  # Convert confidence to level
  defp confidence_to_level(confidence) when confidence >= 0.8, do: "high"
  defp confidence_to_level(confidence) when confidence >= 0.6, do: "medium"
  defp confidence_to_level(_), do: "low"

  # Generate short reason (max 280 chars)
  defp generate_reason_short("tie", primary_driver, _metrics) do
    "Both posts perform similarly across key metrics. Primary differentiator: #{primary_driver}."
  end

  defp generate_reason_short("inconclusive", primary_driver, _metrics) do
    "Insufficient differentiation between posts. Key variance in #{primary_driver}."
  end

  defp generate_reason_short(winner, primary_driver, _comparison_metrics) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    direction = if winner == "post_a", do: "outperforms", else: "underperforms Post A"

    "#{winner_label} #{direction} primarily due to superior #{primary_driver}."
  end

  # Generate strengths analysis
  defp generate_strengths(metrics_a, metrics_b, _winner) do
    %{
      post_a: find_strengths(metrics_a, metrics_b, :post_a),
      post_b: find_strengths(metrics_b, metrics_a, :post_b)
    }
  end

  defp find_strengths(own_metrics, other_metrics, _post) do
    strengths = []

    strengths = if own_metrics.viral_score > other_metrics.viral_score + 0.1 do
      ["Higher viral potential"] ++ strengths
    else
      strengths
    end

    strengths = if own_metrics.engagement_rate > other_metrics.engagement_rate + 0.1 do
      ["Better engagement rate"] ++ strengths
    else
      strengths
    end

    strengths = if own_metrics.clarity_score > other_metrics.clarity_score + 0.1 do
      ["Clearer messaging"] ++ strengths
    else
      strengths
    end

    if length(strengths) == 0, do: ["Competitive baseline performance"], else: strengths
  end

  # Generate tradeoffs analysis
  defp generate_tradeoffs(metrics_a, metrics_b, _winner) do
    %{
      post_a: find_tradeoffs(metrics_a, metrics_b, :post_a),
      post_b: find_tradeoffs(metrics_b, metrics_a, :post_b)
    }
  end

  defp find_tradeoffs(own_metrics, other_metrics, _post) do
    tradeoffs = []

    tradeoffs = if own_metrics.emotional_impact < other_metrics.emotional_impact - 0.1 do
      ["Lower emotional impact"] ++ tradeoffs
    else
      tradeoffs
    end

    tradeoffs = if own_metrics.shareability < other_metrics.shareability - 0.1 do
      ["Reduced shareability"] ++ tradeoffs
    else
      tradeoffs
    end

    if length(tradeoffs) == 0, do: ["No significant weaknesses"], else: tradeoffs
  end

  # Generate actionable recommendation
  defp generate_recommendation("tie", primary_driver, _metrics_a, _metrics_b) do
    "Consider A/B testing both posts. Focus on optimizing #{primary_driver} for differentiation."
  end

  defp generate_recommendation("inconclusive", primary_driver, _metrics_a, _metrics_b) do
    "Insufficient data for clear recommendation. Gather more context on #{primary_driver}."
  end

  defp generate_recommendation(winner, primary_driver, metrics_a, metrics_b) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    loser_metrics = if winner == "post_a", do: metrics_b, else: metrics_a

    weakness = find_main_weakness(loser_metrics)

    "Deploy #{winner_label} for better #{primary_driver}. Consider improving #{weakness} in future iterations."
  end

  defp find_main_weakness(metrics) do
    metrics
    |> Map.to_list()
    |> Enum.min_by(fn {_key, value} -> value end)
    |> elem(0)
    |> to_string()
  end

  # Generate overall summary
  defp generate_summary("tie", primary_driver, confidence) do
    "Both posts show similar performance levels (#{trunc(confidence * 100)}% confidence). Key variance: #{primary_driver}."
  end

  defp generate_summary("inconclusive", _primary_driver, confidence) do
    "Comparison inconclusive due to insufficient differentiation (#{trunc(confidence * 100)}% confidence)."
  end

  defp generate_summary(winner, primary_driver, confidence) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    "#{winner_label} demonstrates superior performance (#{trunc(confidence * 100)}% confidence), primarily driven by #{primary_driver}."
  end
end