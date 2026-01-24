defmodule Sparkline.Analysis.DualComparisonEngine do
  @moduledoc """
  Engine for comparing two viral post analyses and generating comparison insights.

  FIXED: Uses ONLY stable metrics from actual analysis results.

  Implements the exact LOCKED comparison schema:
  - winner: "post_a" | "post_b" | "tie" | "inconclusive"
  - confidence: float (0.0-1.0)
  - confidence_level: "low" | "medium" | "high"
  - primary_driver_metric: string (STABLE metric path)
  - reason_short: string (max 220 chars)
  - metrics: structured ComparisonMetric objects with stable paths
  - strengths: post_a/post_b arrays (max 3 each)
  - tradeoffs: array of strings (max 3)
  - recommendation: object with headline + details array
  - summary: object with counts
  """

  @doc """
  Compare two post analyses using ONLY stable metric paths from actual analysis results.

  ## Parameters
  - analysis_a: Full analysis result for post A
  - analysis_b: Full analysis result for post B

  ## Returns
  Comparison object matching the LOCKED schema exactly
  """
  def compare(analysis_a, analysis_b) do
    # Extract ONLY stable metrics from actual analysis results
    metrics_a = extract_stable_metrics(analysis_a)
    metrics_b = extract_stable_metrics(analysis_b)

    # Calculate comparison metrics using stable paths
    comparison_metrics = calculate_stable_comparison_metrics(metrics_a, metrics_b)

    # Determine winner with proper confidence thresholds
    {winner, primary_driver_metric, confidence} = determine_winner_stable(comparison_metrics)

    # Generate insights using stable data
    strengths = generate_strengths_stable(metrics_a, metrics_b)
    tradeoffs = generate_tradeoffs_stable(metrics_a, metrics_b)
    recommendation = generate_recommendation_structured(winner, primary_driver_metric)
    summary = generate_summary_structured(comparison_metrics)

    %{
      winner: winner,
      confidence: confidence,
      confidence_level: confidence_to_level(confidence),
      primary_driver_metric: primary_driver_metric,
      reason_short: generate_reason_short_stable(winner, primary_driver_metric),
      metrics: comparison_metrics,
      strengths: strengths,
      tradeoffs: tradeoffs,
      recommendation: recommendation,
      summary: summary
    }
  end

  # Extract ONLY stable metrics that actually exist in analysis results
  defp extract_stable_metrics(analysis) do
    result_data = analysis.result_data || %{}

    %{
      "analysis.score" => get_stable_metric(result_data, ["analysis", "score"], 0.0),
      "analysis.confidence" => get_stable_metric(result_data, ["analysis", "confidence"], 0.0),
      "analysis_traits.virality_scores.viral_potential" =>
        get_stable_metric(result_data, ["analysis_traits", "virality_scores", "viral_potential"], 0.0),
      "analysis_traits.virality_scores.share_score" =>
        get_stable_metric(result_data, ["analysis_traits", "virality_scores", "share_score"], 0.0),
      "analysis_traits.virality_scores.comment_score" =>
        get_stable_metric(result_data, ["analysis_traits", "virality_scores", "comment_score"], 0.0)
    }
  end

  # Safely get metric value using stable path traversal
  defp get_stable_metric(result_data, path, default) do
    case get_in(result_data, path) do
      nil -> default
      value when is_number(value) -> value
      _ -> default
    end
  end

  # Calculate comparison metrics using STABLE paths matching locked schema
  defp calculate_stable_comparison_metrics(metrics_a, metrics_b) do
    Enum.reduce(metrics_a, %{}, fn {metric_path, value_a}, acc ->
      value_b = Map.get(metrics_b, metric_path, 0.0)

      metric_comparison = %{
        post_a: value_a,
        post_b: value_b,
        difference: value_a - value_b,
        difference_percent: safe_percentage_diff(value_a, value_b),
        advantage: determine_advantage(value_a, value_b)
      }

      Map.put(acc, metric_path, metric_comparison)
    end)
  end

  # Safe percentage difference calculation (handles zero division)
  defp safe_percentage_diff(a, b) when b == 0.0 and a == 0.0, do: 0.0
  defp safe_percentage_diff(a, b) when b == 0.0 and a != 0.0, do: 100.0
  defp safe_percentage_diff(a, b) when b != 0.0, do: ((a - b) / b) * 100.0

  # Determine advantage for a specific metric comparison
  defp determine_advantage(value_a, value_b) do
    cond do
      abs(value_a - value_b) < 0.05 -> "tie"
      value_a > value_b -> "post_a"
      true -> "post_b"
    end
  end

  # Determine winner using stable metrics with EXACT locked schema logic
  defp determine_winner_stable(comparison_metrics) do
    # Count wins for each post (only count non-ties)
    post_a_wins =
      comparison_metrics
      |> Enum.count(fn {_path, metric} -> metric.advantage == "post_a" end)

    post_b_wins =
      comparison_metrics
      |> Enum.count(fn {_path, metric} -> metric.advantage == "post_b" end)

    _ties =
      comparison_metrics
      |> Enum.count(fn {_path, metric} -> metric.advantage == "tie" end)

    # Find primary driver (metric with largest absolute difference_percent)
    primary_driver_metric =
      comparison_metrics
      |> Enum.max_by(fn {_path, metric} -> abs(metric.difference_percent) end)
      |> elem(0)

    # Calculate confidence based on strength of differences
    max_difference_percent =
      comparison_metrics
      |> Enum.map(fn {_path, metric} -> abs(metric.difference_percent) end)
      |> Enum.max()

    confidence = calculate_confidence(max_difference_percent)

    # Determine winner based on majority wins and confidence threshold
    winner = cond do
      confidence < 0.8 -> "inconclusive"
      post_a_wins > post_b_wins -> "post_a"
      post_b_wins > post_a_wins -> "post_b"
      true -> "tie"
    end

    {winner, primary_driver_metric, confidence}
  end

  # Calculate deterministic confidence based on maximum difference percentage
  defp calculate_confidence(max_diff_percent) do
    cond do
      max_diff_percent >= 30.0 -> 0.95
      max_diff_percent >= 20.0 -> 0.85
      max_diff_percent >= 10.0 -> 0.75
      max_diff_percent >= 5.0 -> 0.65
      true -> 0.50
    end
  end

  # Convert confidence to level
  defp confidence_to_level(confidence) when confidence >= 0.8, do: "high"
  defp confidence_to_level(confidence) when confidence >= 0.6, do: "medium"
  defp confidence_to_level(_), do: "low"

  # Generate short reason (max 220 chars per locked schema)
  defp generate_reason_short_stable("tie", primary_driver) do
    "Both posts perform similarly across key metrics. Primary differentiator: #{primary_driver}."
  end

  defp generate_reason_short_stable("inconclusive", primary_driver) do
    "Insufficient differentiation between posts. Key variance: #{primary_driver}."
  end

  defp generate_reason_short_stable(winner, primary_driver) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    "#{winner_label} demonstrates superior performance, primarily driven by #{primary_driver}."
  end

  # Generate strengths using stable metrics (LOCKED SCHEMA: arrays of max 3 strings)
  defp generate_strengths_stable(metrics_a, metrics_b) do
    %{
      post_a: find_stable_strengths(metrics_a, metrics_b),
      post_b: find_stable_strengths(metrics_b, metrics_a)
    }
  end

  defp find_stable_strengths(own_metrics, other_metrics) do
    strengths = []

    # Check analysis.score
    strengths = if own_metrics["analysis.score"] > other_metrics["analysis.score"] + 0.1 do
      ["Higher overall analysis score"] ++ strengths
    else
      strengths
    end

    # Check viral potential
    strengths = if own_metrics["analysis_traits.virality_scores.viral_potential"] >
                    other_metrics["analysis_traits.virality_scores.viral_potential"] + 0.1 do
      ["Superior viral potential"] ++ strengths
    else
      strengths
    end

    # Check share score
    strengths = if own_metrics["analysis_traits.virality_scores.share_score"] >
                    other_metrics["analysis_traits.virality_scores.share_score"] + 0.1 do
      ["Better share likelihood"] ++ strengths
    else
      strengths
    end

    # Limit to max 3 and provide fallback
    strengths
    |> Enum.take(3)
    |> case do
      [] -> ["Competitive baseline performance"]
      list -> list
    end
  end

  # Generate tradeoffs (LOCKED SCHEMA: array of max 3 strings)
  defp generate_tradeoffs_stable(metrics_a, metrics_b) do
    tradeoffs = []

    # Find areas where both could improve
    avg_confidence = (metrics_a["analysis.confidence"] + metrics_b["analysis.confidence"]) / 2
    avg_comment_score = (metrics_a["analysis_traits.virality_scores.comment_score"] +
                        metrics_b["analysis_traits.virality_scores.comment_score"]) / 2

    tradeoffs = if avg_confidence < 0.7 do
      ["Both posts show lower confidence levels"] ++ tradeoffs
    else
      tradeoffs
    end

    tradeoffs = if avg_comment_score < 0.5 do
      ["Comment engagement could be improved for both"] ++ tradeoffs
    else
      tradeoffs
    end

    # Provide fallback and limit to max 3
    case tradeoffs do
      [] -> ["No significant weaknesses identified"]
      list -> Enum.take(list, 3)
    end
  end

  # Generate recommendation (LOCKED SCHEMA: object with headline + details array)
  defp generate_recommendation_structured(winner, primary_driver) do
    case winner do
      "tie" ->
        %{
          headline: "Consider A/B testing both posts for optimal performance",
          details: [
            "Both posts show similar potential",
            "Focus on optimizing #{primary_driver} for differentiation",
            "Test with different audience segments"
          ]
        }

      "inconclusive" ->
        %{
          headline: "Gather additional data for clearer comparison",
          details: [
            "Current analysis shows insufficient differentiation",
            "Consider providing more context for #{primary_driver}",
            "Re-analyze with additional metadata"
          ]
        }

      winner ->
        winner_label = if winner == "post_a", do: "Post A", else: "Post B"
        %{
          headline: "Deploy #{winner_label} for superior #{primary_driver}",
          details: [
            "Clear performance advantage identified",
            "#{winner_label} shows stronger #{primary_driver}",
            "Monitor performance and iterate based on results"
          ]
        }
    end
  end

  # Generate summary (LOCKED SCHEMA: object with counts)
  defp generate_summary_structured(comparison_metrics) do
    post_a_wins = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_a" end)
    post_b_wins = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_b" end)
    ties = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "tie" end)

    %{
      total_metrics_compared: Enum.count(comparison_metrics),
      post_a_wins: post_a_wins,
      post_b_wins: post_b_wins,
      ties: ties
    }
  end
end