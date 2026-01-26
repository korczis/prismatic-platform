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

    # Ensure all counterfactual-related fields follow the contract
    base_comparison = %{
      winner: winner,
      confidence: confidence,
      confidence_level: confidence_to_level(confidence),
      primary_driver_metric: primary_driver_metric,
      reason_short: generate_reason_short_stable(winner, primary_driver_metric, confidence),
      metrics: comparison_metrics,
      strengths: strengths,
      tradeoffs: tradeoffs,
      recommendation: recommendation,
      summary: summary
    }

    # Add counterfactual extension data if available
    add_comparison_counterfactuals(base_comparison, metrics_a, metrics_b)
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
  # Signed difference - positive when a > b, negative when b > a
  defp safe_percentage_diff(_a, _b) when abs(_b) < 0.0001 and abs(_a) < 0.0001, do: 0.0
  defp safe_percentage_diff(_a, _b) when abs(_b) < 0.0001, do: 100.0
  defp safe_percentage_diff(a, b), do: ((a - b) / abs(b)) * 100.0

  # Determine advantage for a specific metric comparison
  # Using very small epsilon for tie detection (0.0001 = 0.01%)
  defp determine_advantage(value_a, value_b) do
    tie_epsilon = 0.0001
    difference = value_a - value_b

    cond do
      abs(difference) < tie_epsilon -> "tie"
      difference > 0 -> "post_a"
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

    ties =
      comparison_metrics
      |> Enum.count(fn {_path, metric} -> metric.advantage == "tie" end)

    total_metrics = post_a_wins + post_b_wins + ties

    # Find primary driver (metric with largest absolute difference_percent)
    # Filter out meta-metrics to focus on engagement metrics only
    engagement_metrics =
      comparison_metrics
      |> Enum.reject(fn {path, _} ->
        path in ["analysis.confidence", "analysis.score"]
      end)

    primary_driver_metric =
      case engagement_metrics do
        [] ->
          # Fallback to most stable metric if no engagement metrics
          "analysis_traits.virality_scores.viral_potential"
        metrics ->
          metrics
          |> Enum.max_by(fn {_path, metric} -> abs(metric.difference_percent) end, fn -> {"analysis_traits.virality_scores.viral_potential", %{difference_percent: 0}} end)
          |> elem(0)
      end

    # Calculate confidence using the specified formula:
    # consistency_score = max(post_a_wins, post_b_wins) / total
    # magnitude_score = avg(abs(difference_percent)) for non-tie metrics, capped at 1
    # confidence = 0.7 * consistency_score + 0.3 * magnitude_score
    confidence = calculate_confidence_formula(comparison_metrics, post_a_wins, post_b_wins, total_metrics)

    # Determine winner based on majority wins and confidence threshold
    confidence_threshold = 0.8
    winner = cond do
      confidence < confidence_threshold -> "inconclusive"
      post_a_wins > post_b_wins -> "post_a"
      post_b_wins > post_a_wins -> "post_b"
      true -> "tie"
    end

    {winner, primary_driver_metric, confidence}
  end

  # Calculate deterministic confidence using the specified formula
  defp calculate_confidence_formula(comparison_metrics, post_a_wins, post_b_wins, total_metrics) do
    # Consistency score: how dominant is the winning side
    consistency_score = if total_metrics > 0 do
      Kernel.max(post_a_wins, post_b_wins) / total_metrics
    else
      0.0
    end

    # Magnitude score: average absolute difference percentage for non-tie metrics
    non_tie_metrics =
      comparison_metrics
      |> Enum.reject(fn {_path, metric} -> metric.advantage == "tie" end)

    magnitude_score = if length(non_tie_metrics) > 0 do
      avg_diff_percent =
        non_tie_metrics
        |> Enum.map(fn {_path, metric} -> abs(metric.difference_percent) end)
        |> Enum.sum()
        |> Kernel./(length(non_tie_metrics) * 100)

      # Cap at 1.0
      Kernel.min(1.0, avg_diff_percent)
    else
      0.0
    end

    # Final confidence: weighted combination
    confidence = 0.7 * consistency_score + 0.3 * magnitude_score

    # Clamp between 0 and 1
    confidence
    |> Kernel.max(0.0)
    |> Kernel.min(1.0)
  end

  # Convert confidence to level
  defp confidence_to_level(confidence) when confidence >= 0.8, do: "high"
  defp confidence_to_level(confidence) when confidence >= 0.6, do: "medium"
  defp confidence_to_level(_), do: "low"

  # Generate short reason (max 220 chars per locked schema)
  # Deterministic, no LLM call - based on winner state, primary driver metric, and confidence band
  defp generate_reason_short_stable("tie", primary_driver, confidence) do
    metric_name = format_metric_name(primary_driver)
    confidence_phrase = get_confidence_phrase(confidence)
    "Both posts perform similarly across all metrics. #{confidence_phrase} variance in #{metric_name} but within tie threshold."
  end

  defp generate_reason_short_stable("inconclusive", primary_driver, confidence) do
    metric_name = format_metric_name(primary_driver)
    "Analysis inconclusive due to low confidence (#{Float.round(confidence * 100, 1)}%). Marginal differences observed in #{metric_name}."
  end

  defp generate_reason_short_stable(winner, primary_driver, confidence) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    metric_name = format_metric_name(primary_driver)

    case confidence do
      c when c >= 0.8 ->
        "#{winner_label} wins decisively with superior #{metric_name} performance (#{Float.round(c * 100, 1)}% confidence)."
      c when c >= 0.6 ->
        "#{winner_label} shows advantage in #{metric_name} with moderate confidence (#{Float.round(c * 100, 1)}%)."
      _ ->
        "#{winner_label} has slight edge in #{metric_name}, but low confidence (#{Float.round(confidence * 100, 1)}%)."
    end
  end

  defp get_confidence_phrase(confidence) do
    case confidence do
      c when c >= 0.8 -> "Minimal"
      c when c >= 0.6 -> "Moderate"
      _ -> "Significant"
    end
  end

  # Format metric path into readable name
  defp format_metric_name(metric_path) do
    case metric_path do
      "analysis.score" -> "overall score"
      "analysis.confidence" -> "confidence level"
      "analysis_traits.virality_scores.viral_potential" -> "viral potential"
      "analysis_traits.virality_scores.share_score" -> "share likelihood"
      "analysis_traits.virality_scores.comment_score" -> "comment engagement"
      _ -> String.split(metric_path, ".") |> List.last() |> String.replace("_", " ")
    end
  end

  # Generate strengths using stable metrics (LOCKED SCHEMA: arrays of max 3 strings)
  defp generate_strengths_stable(metrics_a, metrics_b) do
    %{
      post_a: find_stable_strengths(metrics_a, metrics_b),
      post_b: find_stable_strengths(metrics_b, metrics_a)
    }
  end

  defp find_stable_strengths(own_metrics, other_metrics) do
    # Find ALL metrics where we win by >10% (1.1x better)
    wins =
      own_metrics
      |> Enum.filter(fn {metric_path, value} ->
        other_value = Map.get(other_metrics, metric_path, 0.0)
        value > other_value * 1.1 and value > 0.1  # Significant win and non-trivial value
      end)
      |> Enum.sort_by(fn {_, value} -> value end, :desc)
      |> Enum.take(3)
      |> Enum.map(fn {metric_path, _} ->
        generate_strength_message(metric_path)
      end)

    if Enum.empty?(wins) do
      ["Competitive baseline performance"]
    else
      wins
    end
  end

  defp generate_strength_message(metric_path) do
    case metric_path do
      "analysis_traits.virality_scores.viral_potential" ->
        "Superior viral potential score"
      "analysis_traits.virality_scores.share_score" ->
        "Higher share likelihood metric"
      "analysis_traits.virality_scores.comment_score" ->
        "Better comment engagement potential"
      "analysis.score" ->
        "Higher overall analysis score"
      "analysis.confidence" ->
        "Greater analytical confidence"
      _ ->
        # Generic fallback for unknown metrics
        metric_name =
          metric_path
          |> String.split(".")
          |> List.last()
          |> String.replace("_", " ")
          |> String.capitalize()
        "Stronger #{metric_name}"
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
  # Summary counters MUST come from metrics map - single source of truth
  defp generate_summary_structured(comparison_metrics) do
    # Count directly from metrics map to ensure consistency
    post_a_wins = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_a" end)
    post_b_wins = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_b" end)
    ties = Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "tie" end)

    # Total must equal sum of all categories
    total = post_a_wins + post_b_wins + ties

    %{
      total_metrics_compared: total,
      post_a_wins: post_a_wins,
      post_b_wins: post_b_wins,
      ties: ties
    }
  end

  # Add comparison counterfactuals to extensions (contract-compliant)
  defp add_comparison_counterfactuals(comparison, _metrics_a, _metrics_b) do
    # For now, just return the base comparison
    # Future: Generate comparison-specific counterfactuals based on winner
    comparison
  end
end