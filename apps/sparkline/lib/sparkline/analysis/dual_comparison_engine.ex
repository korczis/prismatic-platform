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
    recommendation = generate_recommendation_structured(winner, primary_driver_metric, confidence)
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

    # Extract core metrics plus add reach_score for LinkedIn
    base_metrics = %{
      "analysis.score" => get_stable_metric(result_data, ["analysis", "score"], 0.0),
      "analysis.confidence" => get_stable_metric(result_data, ["analysis", "confidence"], 0.0),
      "analysis_traits.virality_scores.viral_potential" =>
        get_stable_metric(
          result_data,
          ["analysis_traits", "virality_scores", "viral_potential"],
          0.0
        ),
      "analysis_traits.virality_scores.share_score" =>
        get_stable_metric(result_data, ["analysis_traits", "virality_scores", "share_score"], 0.0),
      "analysis_traits.virality_scores.comment_score" =>
        get_stable_metric(
          result_data,
          ["analysis_traits", "virality_scores", "comment_score"],
          0.0
        )
    }

    # Add reach_score if it exists (LinkedIn-specific)
    reach_score =
      get_stable_metric(result_data, ["analysis_traits", "virality_scores", "reach_score"], nil)

    if reach_score do
      Map.put(base_metrics, "analysis_traits.virality_scores.reach_score", reach_score)
    else
      base_metrics
    end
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
  defp safe_percentage_diff(a, b) when abs(b) < 0.0001 and abs(a) < 0.0001, do: 0.0
  defp safe_percentage_diff(_a, b) when abs(b) < 0.0001, do: 100.0
  defp safe_percentage_diff(a, b), do: (a - b) / abs(b) * 100.0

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

  # Feature flag check for comparison tie guard
  defp comparison_tie_guard_enabled? do
    Application.get_env(:sparkline, :comparison_tie_guard, false)
  end

  # Apply inconclusive guard for near-tie situations
  # Returns {winner, adjusted_confidence}
  defp apply_inconclusive_guard(
         comparison_metrics,
         post_a_wins,
         post_b_wins,
         confidence,
         primary_driver_leader,
         primary_driver_diff
       ) do
    # Get analysis.confidence metric difference if available
    analysis_conf_diff =
      case Map.get(comparison_metrics, "analysis.confidence") do
        %{difference: diff} -> abs(diff)
        # Default to high if not available (won't trigger guard)
        _ -> 1.0
      end

    # Check inconclusive triggers (ANY true = inconclusive)
    is_inconclusive =
      cond do
        # Trigger 1: Overall confidence below threshold
        confidence < 0.65 -> true
        # Trigger 2: Analysis confidence difference is tiny
        analysis_conf_diff < 0.05 -> true
        # Trigger 3: Primary driver metric difference is tiny
        primary_driver_diff < 0.05 -> true
        # Otherwise not inconclusive
        true -> false
      end

    if is_inconclusive do
      # Return inconclusive with original confidence
      {"inconclusive", confidence}
    else
      # Not inconclusive, but may need softer messaging for low confidence
      # Use original winner determination
      winner =
        determine_winner_with_context(
          post_a_wins,
          post_b_wins,
          confidence,
          primary_driver_leader,
          primary_driver_diff
        )

      {winner, confidence}
    end
  end

  # Determine winner using stable metrics with ENHANCED confidence calculation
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
          |> Enum.max_by(fn {_path, metric} -> abs(metric.difference_percent) end, fn ->
            {"analysis_traits.virality_scores.viral_potential", %{difference_percent: 0}}
          end)
          |> elem(0)
      end

    # Get primary driver data for enhanced logic
    primary_driver_data = Map.get(comparison_metrics, primary_driver_metric)

    primary_driver_diff =
      if primary_driver_data, do: abs(primary_driver_data.difference), else: 0.0

    primary_driver_leader = if primary_driver_data, do: primary_driver_data.advantage, else: "tie"

    # Calculate ENHANCED confidence with multiple factors
    confidence =
      calculate_enhanced_confidence(
        comparison_metrics,
        post_a_wins,
        post_b_wins,
        total_metrics,
        primary_driver_metric,
        primary_driver_diff,
        primary_driver_leader
      )

    # Apply platform-specific dominant driver logic
    platform_boost = apply_platform_specific_boost(primary_driver_metric, primary_driver_diff)
    confidence_with_boost = min(1.0, confidence + platform_boost)

    # MESSAGING SAFEGUARD: Check for near-tie conditions when feature flag enabled
    # This prevents overconfident messaging in ambiguous cases
    {winner, final_confidence} =
      if comparison_tie_guard_enabled?() do
        apply_inconclusive_guard(
          comparison_metrics,
          post_a_wins,
          post_b_wins,
          confidence_with_boost,
          primary_driver_leader,
          primary_driver_diff
        )
      else
        # Original winner determination logic
        winner =
          determine_winner_with_context(
            post_a_wins,
            post_b_wins,
            confidence_with_boost,
            primary_driver_leader,
            primary_driver_diff
          )

        {winner, confidence_with_boost}
      end

    {winner, primary_driver_metric, final_confidence}
  end

  # Calculate ENHANCED confidence with multiple factors
  defp calculate_enhanced_confidence(
         comparison_metrics,
         post_a_wins,
         post_b_wins,
         total_metrics,
         _primary_driver_metric,
         primary_driver_diff,
         _primary_driver_leader
       ) do
    # 1. Directionality: how consistent are the wins
    directionality =
      if total_metrics > 0 do
        max(post_a_wins, post_b_wins) / total_metrics
      else
        0.0
      end

    # 2. Driver strength: normalized strength of primary driver difference
    # Use absolute difference, normalize to 0-1 range (0.1 = 10% diff = strong signal)
    driver_strength = min(1.0, primary_driver_diff * 10)

    # 3. Reliability: average trait confidence from both posts
    # Extract trait confidences if available
    trait_confidence_a = get_trait_confidence(comparison_metrics, "post_a")
    trait_confidence_b = get_trait_confidence(comparison_metrics, "post_b")
    reliability = (trait_confidence_a + trait_confidence_b) / 2

    # 4. Magnitude score: average difference percentage for non-tie metrics
    non_tie_metrics =
      comparison_metrics
      |> Enum.reject(fn {_path, metric} -> metric.advantage == "tie" end)

    magnitude_score =
      case non_tie_metrics do
        [] ->
          0.0

        _ ->
          avg_diff_percent =
            non_tie_metrics
            |> Enum.map(fn {_path, metric} -> abs(metric.difference_percent) end)
            |> Enum.sum()
            |> Kernel./(length(non_tie_metrics) * 100)

          min(1.0, avg_diff_percent)
      end

    # Weighted combination with emphasis on directionality and driver strength
    # When reliability is high and driver strength is meaningful, boost confidence
    base_confidence =
      0.35 * directionality + 0.25 * driver_strength + 0.2 * magnitude_score + 0.2 * reliability

    # Apply boost when conditions are favorable
    boosted_confidence =
      if reliability > 0.7 and driver_strength > 0.2 do
        # High reliability + meaningful driver difference = confidence boost
        min(1.0, base_confidence * 1.2)
      else
        base_confidence
      end

    # Clamp between 0 and 1
    boosted_confidence
    |> max(0.0)
    |> min(1.0)
  end

  # Extract trait confidence from metrics (helper for reliability calculation)
  defp get_trait_confidence(comparison_metrics, post_key) do
    # Use analysis.confidence as proxy for trait confidence
    # The metrics map has structure: %{"metric_path" => %{post_a: val, post_b: val, ...}}
    case Map.get(comparison_metrics, "analysis.confidence") do
      %{^post_key => value} when is_number(value) ->
        value

      metric_data when is_map(metric_data) ->
        # Handle atom keys using safe conversion (post_key is bounded: "post_a" or "post_b")
        atom_key = String.to_existing_atom(post_key)
        Map.get(metric_data, atom_key, 0.5)

      # Default to medium confidence if not available
      _ ->
        0.5
    end
  end

  # Apply platform-specific dominant driver boost
  defp apply_platform_specific_boost(primary_driver_metric, primary_driver_diff) do
    cond do
      # LinkedIn: share_score and reach_score are dominant
      primary_driver_metric in [
        "analysis_traits.virality_scores.share_score",
        "analysis_traits.virality_scores.reach_score"
      ] and primary_driver_diff >= 0.03 ->
        # 10% confidence boost for dominant LinkedIn metrics
        0.1

      # X/Twitter: share_score (retweet potential) dominates
      primary_driver_metric == "analysis_traits.virality_scores.share_score" and
          primary_driver_diff >= 0.04 ->
        # 8% confidence boost for X dominant metric
        0.08

      # Facebook: comment_score can be dominant
      primary_driver_metric == "analysis_traits.virality_scores.comment_score" and
          primary_driver_diff >= 0.05 ->
        # 6% confidence boost for Facebook dominant metric
        0.06

      # Viral potential is universally important
      primary_driver_metric == "analysis_traits.virality_scores.viral_potential" and
          primary_driver_diff >= 0.025 ->
        # 5% confidence boost for viral potential
        0.05

      true ->
        # No platform boost
        0.0
    end
  end

  # Determine winner with improved contextual logic
  defp determine_winner_with_context(
         post_a_wins,
         post_b_wins,
         confidence,
         primary_driver_leader,
         primary_driver_diff
       ) do
    cond do
      # Low confidence always = inconclusive (but threshold lowered from 0.8)
      confidence < 0.45 ->
        "inconclusive"

      # High confidence with clear winner
      confidence >= 0.65 and post_a_wins > post_b_wins ->
        "post_a"

      confidence >= 0.65 and post_b_wins > post_a_wins ->
        "post_b"

      # Medium confidence but primary driver has meaningful lead
      confidence >= 0.45 and primary_driver_diff >= 0.025 and primary_driver_leader != "tie" ->
        # Primary driver determines winner at medium confidence
        primary_driver_leader

      # Equal wins but one has primary driver advantage
      post_a_wins == post_b_wins and primary_driver_leader != "tie" and confidence >= 0.5 ->
        primary_driver_leader

      # Clear majority wins even at lower confidence
      confidence >= 0.45 and post_a_wins >= post_b_wins * 2 ->
        "post_a"

      confidence >= 0.45 and post_b_wins >= post_a_wins * 2 ->
        "post_b"

      # True tie (very rare - only when exactly equal)
      post_a_wins == post_b_wins and abs(primary_driver_diff) < 0.001 ->
        "tie"

      # Default to inconclusive for ambiguous cases
      true ->
        "inconclusive"
    end
  end

  # Convert confidence to level with updated thresholds
  defp confidence_to_level(confidence) when confidence >= 0.75, do: "high"
  defp confidence_to_level(confidence) when confidence >= 0.45, do: "medium"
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
    # Updated messaging for inconclusive cases
    "Too close to call. Differences in #{metric_name} are within noise margin (#{Float.round(confidence * 100, 1)}% confidence)."
  end

  defp generate_reason_short_stable(winner, primary_driver, confidence) do
    winner_label = if winner == "post_a", do: "Post A", else: "Post B"
    metric_name = format_metric_name(primary_driver)

    # MESSAGING SAFEGUARD: Softer language for low confidence with tie guard
    if comparison_tie_guard_enabled?() and confidence < 0.75 do
      # Much softer language when confidence is not high
      "#{winner_label} has slight edge in #{metric_name} (low confidence: #{Float.round(confidence * 100, 1)}%)"
    else
      # Original confidence-based messaging
      confidence_descriptor = get_confidence_descriptor(confidence)

      case confidence do
        c when c >= 0.75 ->
          "#{winner_label} wins decisively with #{confidence_descriptor} #{metric_name} performance (#{Float.round(c * 100, 1)}% confidence)."

        c when c >= 0.60 ->
          "#{winner_label} shows #{confidence_descriptor} advantage in #{metric_name} (#{Float.round(c * 100, 1)}% confidence)."

        c when c >= 0.45 ->
          "#{winner_label} demonstrates #{confidence_descriptor} #{metric_name} performance (#{Float.round(c * 100, 1)}% confidence)."

        _ ->
          "#{winner_label} has #{confidence_descriptor} edge in #{metric_name} (#{Float.round(confidence * 100, 1)}% confidence)."
      end
    end
  end

  defp get_confidence_phrase(confidence) do
    case confidence do
      c when c >= 0.8 -> "Minimal"
      c when c >= 0.6 -> "Moderate"
      _ -> "Significant"
    end
  end

  # Get confidence descriptor for improved phrasing (based on new bins)
  defp get_confidence_descriptor(confidence) do
    cond do
      confidence >= 0.75 -> "very strong"
      confidence >= 0.60 -> "strong"
      confidence >= 0.45 -> "baseline"
      confidence >= 0.35 -> "limited"
      true -> "weak"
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
        # Significant win and non-trivial value
        value > other_value * 1.1 and value > 0.1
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

    avg_comment_score =
      (metrics_a["analysis_traits.virality_scores.comment_score"] +
         metrics_b["analysis_traits.virality_scores.comment_score"]) / 2

    tradeoffs =
      if avg_confidence < 0.7 do
        ["Both posts show lower confidence levels"] ++ tradeoffs
      else
        tradeoffs
      end

    tradeoffs =
      if avg_comment_score < 0.5 do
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
  defp generate_recommendation_structured(winner, primary_driver, confidence) do
    case winner do
      "tie" ->
        %{
          headline: "Consider A/B testing both posts for optimal performance",
          details: [
            "Both posts show similar potential",
            "Focus on optimizing #{format_metric_name(primary_driver)} for differentiation",
            "Test with different audience segments"
          ]
        }

      "inconclusive" ->
        # MESSAGING SAFEGUARD: Much softer headline for inconclusive cases
        %{
          headline: "No clear winner — choose based on your goals and brand voice",
          details: [
            "Performance differences are within margin of error",
            "Both posts have comparable potential",
            "Consider non-metric factors like brand alignment"
          ]
        }

      winner ->
        winner_label = if winner == "post_a", do: "Post A", else: "Post B"

        # MESSAGING SAFEGUARD: Adjust headline based on confidence when tie guard enabled
        headline =
          if (comparison_tie_guard_enabled?() and confidence) && confidence < 0.75 do
            "#{winner_label} shows slight edge — consider testing both"
          else
            "Deploy #{winner_label} for superior #{format_metric_name(primary_driver)}"
          end

        details =
          if (comparison_tie_guard_enabled?() and confidence) && confidence < 0.75 do
            [
              "Marginal performance advantage detected",
              "#{winner_label} performs slightly better in #{format_metric_name(primary_driver)}",
              "Consider A/B testing to validate results"
            ]
          else
            [
              "Clear performance advantage identified",
              "#{winner_label} shows stronger #{format_metric_name(primary_driver)}",
              "Monitor performance and iterate based on results"
            ]
          end

        %{
          headline: headline,
          details: details
        }
    end
  end

  # Generate summary (LOCKED SCHEMA: object with counts)
  # Summary counters MUST come from metrics map - single source of truth
  defp generate_summary_structured(comparison_metrics) do
    # Count directly from metrics map to ensure consistency
    post_a_wins =
      Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_a" end)

    post_b_wins =
      Enum.count(comparison_metrics, fn {_path, metric} -> metric.advantage == "post_b" end)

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
