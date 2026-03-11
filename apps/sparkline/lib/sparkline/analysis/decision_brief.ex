defmodule Sparkline.Analysis.DecisionBrief do
  @moduledoc """
  Generates human-readable decision briefs from analysis results.
  Provides SHORT, coherent summaries with consistent messaging.
  """

  # Coherence Validation Thresholds - ensures all limitations are justified
  # Minimum weak signals required
  @weak_signal_min_threshold 3
  # Minimum epistemic warnings for uncertainty flag
  @epistemic_warning_threshold 1
  # Below this triggers epistemic uncertainty
  @confidence_uncertainty_threshold 0.4

  @doc """
  Generates a decision brief from a CORE analysis result.
  Returns a formatted string (not JSON) for human readability.
  """
  def generate(analysis_result) when is_map(analysis_result) do
    # Ensure consistency between confidence and recommendations
    validated = ensure_consistency(analysis_result)

    # Build the brief
    build_brief(validated)
  end

  @doc """
  Generates a brief as a structured map (for API responses).
  """
  def generate_structured(analysis_result) when is_map(analysis_result) do
    validated = ensure_consistency(analysis_result)

    %{
      confidence: format_confidence_line(validated),
      verdict: determine_verdict(validated),
      platform: format_platform_section(validated),
      strengths: extract_strengths(validated),
      limitations: extract_limitations(validated),
      improvements: extract_improvements(validated),
      viral_odds: format_viral_odds(validated),
      emoji_note: extract_emoji_note(validated)
    }
  end

  defp build_brief(result) do
    sections = [
      "🧾 Decision Brief",
      "",
      format_confidence_line(result),
      "Verdict: #{determine_verdict(result)}",
      "",
      format_platform_section(result),
      "",
      format_strengths(result),
      "",
      format_limitations(result),
      "",
      format_improvements(result),
      "",
      format_viral_odds(result)
    ]

    # Add emoji note only if present
    emoji_section = format_emoji_note(result)

    if emoji_section do
      sections ++ ["", emoji_section]
    else
      sections
    end
    |> Enum.join("\n")
  end

  defp format_confidence_line(result) do
    score = get_confidence_score(result)
    level = categorize_confidence(score)
    indicator = confidence_indicator(score)

    "Confidence: #{indicator} #{format_score(score)} (#{level})"
  end

  defp determine_verdict(result) do
    score = get_confidence_score(result)
    determine_verdict_from_confidence(score)
  end

  @doc """
  Single source-of-truth for should_post decision based on confidence score.
  Used by both verdict determination and recommendations alignment.
  """
  def determine_verdict_from_confidence(score) when is_number(score) do
    cond do
      score < 0.4 -> "Do not post"
      score < 0.6 -> "Consider improvements before posting"
      score >= 0.6 -> "Post"
      true -> "Review and decide"
    end
  end

  @doc """
  Convert verdict to should_post boolean following required rules.
  """
  def verdict_to_should_post(verdict) do
    case verdict do
      "Post" -> true
      # Rule: user can improve and post
      "Consider improvements before posting" -> true
      verdict when verdict in ["Do not post", "Improve before posting"] -> false
      # Conservative default
      _ -> false
    end
  end

  defp format_platform_section(result) do
    gates = Map.get(result, :platform_gates, %{})
    user_platform = gates[:user_requested_platform] || gates[:primary_platform] || "x"
    optimal_platform = gates[:optimal_platform] || user_platform

    # Normalize platform names for display (threads -> facebook)
    display_platform = normalize_platform_name(user_platform)
    display_optimal = normalize_platform_name(optimal_platform)

    if display_platform == display_optimal do
      "Platform:\n- Selected: #{display_platform}"
    else
      "Platform:\n- Selected: #{display_platform}\n- Model-optimal: #{display_optimal}"
    end
  end

  # Helper to normalize platform names for user-facing output
  defp normalize_platform_name(platform) do
    case String.downcase(to_string(platform)) do
      "threads" -> "facebook"
      other -> other
    end
  end

  defp format_strengths(result) do
    strengths = extract_strengths(result)

    if Enum.empty?(strengths) do
      "What works:\n- Content has been analyzed"
    else
      "What works:\n" <> Enum.map_join(strengths, "\n", fn s -> "- #{s}" end)
    end
  end

  defp extract_strengths(result) do
    strengths = []

    # Check viral probability
    dist = Map.get(result, :distribution_simulation, %{})
    viral_prob = Map.get(dist, :viral_probability, 0)

    strengths =
      if viral_prob > 0.3 do
        ["High viral potential (#{format_percentage(viral_prob)})" | strengths]
      else
        strengths
      end

    # Check platform fit
    gates = Map.get(result, :platform_gates, %{})

    strengths =
      if Map.get(gates, :platform_scores) do
        {best_platform, best_score} =
          Map.get(gates, :platform_scores)
          |> Enum.max_by(fn {_p, s} -> s end, fn -> {"", 0} end)

        if best_score > 0.7 do
          ["Strong fit for #{normalize_platform_name(best_platform)}" | strengths]
        else
          strengths
        end
      else
        strengths
      end

    # Check audience resonance
    audience = Map.get(result, :audience_resonance, %{})

    strengths =
      if Map.get(audience, :primary_archetype) do
        ["Resonates with #{audience[:primary_archetype]} audience" | strengths]
      else
        strengths
      end

    # Check features
    features = Map.get(result, :features, %{})

    strengths =
      if Enum.any?(features[:engagement_triggers] || []) do
        ["Contains engagement triggers" | strengths]
      else
        strengths
      end

    Enum.take(strengths, 3)
  end

  defp format_limitations(result) do
    limitations = extract_limitations(result)

    if Enum.empty?(limitations) do
      "What holds it back:\n- Limited signals detected"
    else
      "What holds it back:\n" <> Enum.map_join(limitations, "\n", fn l -> "- #{l}" end)
    end
  end

  defp extract_limitations(result) do
    limitations = []

    # Low confidence
    score = get_confidence_score(result)

    limitations =
      if score < 0.5 do
        ["Low overall confidence (#{format_score(score)})" | limitations]
      else
        limitations
      end

    # Weak signals - with explicit threshold justification
    weak_signals = result[:weak_signals] || []
    signal_count = Enum.count(weak_signals)

    limitations =
      if signal_count < @weak_signal_min_threshold do
        [
          "Weak signal detection (#{signal_count} signals, need #{@weak_signal_min_threshold})"
          | limitations
        ]
      else
        limitations
      end

    # Platform mismatch
    gates = Map.get(result, :platform_gates, %{})
    user_platform = Map.get(gates, :user_requested_platform)

    limitations =
      if user_platform && Map.get(gates, :platform_scores) do
        user_score = gates[:platform_scores][user_platform] || 0.5

        # Wave 4 fix: Only label as poor if score is below 0.35
        if user_score < 0.35 do
          [
            "Poor platform fit for #{normalize_platform_name(user_platform)} (score #{format_score(user_score)} < 0.35 threshold)"
            | limitations
          ]
        else
          limitations
        end
      else
        limitations
      end

    # Missing features
    features = Map.get(result, :features, %{})

    # Wave 4 fix: Platform-specific content length thresholds
    platform = gates[:user_requested_platform] || gates[:primary_platform] || "x"

    content_threshold =
      case platform do
        # Very lenient for visual platform
        "instagram" -> 40
        # Mild threshold for Twitter
        platform when platform in ["x", "twitter"] -> 20
        # Strict for professional platform
        "linkedin" -> 60
        # Default
        _ -> 50
      end

    limitations =
      if Map.get(features, :word_count) && Map.get(features, :word_count) < content_threshold do
        case platform do
          "instagram" ->
            [
              "Content length below Instagram threshold (#{features[:word_count]} words, need #{content_threshold})"
              | limitations
            ]

          "linkedin" ->
            [
              "Content length below LinkedIn threshold (#{features[:word_count]} words, need #{content_threshold})"
              | limitations
            ]

          _ ->
            [
              "Content length below platform threshold (#{features[:word_count]} words, need #{content_threshold})"
              | limitations
            ]
        end
      else
        limitations
      end

    # Epistemic warnings - with explicit threshold justification
    warnings = result[:epistemic_warnings] || []
    warning_count = Enum.count(warnings)
    confidence_score = get_confidence_score(result)

    limitations =
      if warning_count >= @epistemic_warning_threshold or
           confidence_score < @confidence_uncertainty_threshold do
        cond do
          warning_count > 0 and confidence_score < @confidence_uncertainty_threshold ->
            [
              "Epistemic uncertainty detected (#{warning_count} warnings, confidence #{format_score(confidence_score)} < #{@confidence_uncertainty_threshold})"
              | limitations
            ]

          warning_count > 0 ->
            ["Epistemic uncertainty detected (#{warning_count} warnings detected)" | limitations]

          true ->
            [
              "Epistemic uncertainty detected (confidence #{format_score(confidence_score)} < #{@confidence_uncertainty_threshold})"
              | limitations
            ]
        end
      else
        limitations
      end

    Enum.take(limitations, 3)
  end

  defp format_improvements(result) do
    improvements = extract_improvements(result)

    if Enum.empty?(improvements) do
      "Top improvements:\n1) Enhance content depth\n2) Add engagement elements"
    else
      "Top improvements (highest impact first):\n" <>
        (improvements
         |> Enum.with_index(1)
         |> Enum.map_join("\n", fn {improvement, idx} ->
           "#{idx}) #{improvement.text} (~#{improvement.uplift})"
         end))
    end
  end

  defp extract_improvements(result) do
    counterfactuals = Map.get(result, :counterfactuals, %{})
    scenarios = counterfactuals[:scenarios] || []

    scenarios
    |> Enum.map(fn scenario ->
      desc = scenario[:description] || "Optimize content"
      # Properly format improvement percentage
      improvement = Map.get(scenario, :predicted_improvement, 0)
      impact_str = format_improvement_percentage(improvement)
      %{text: desc, uplift: impact_str}
    end)
    |> Enum.take(3)
  end

  defp format_viral_odds(result) do
    dist = Map.get(result, :distribution_simulation, %{})
    viral_prob = Map.get(dist, :viral_probability, 0.1)

    # Convert to percentage range
    min_pct = max(Float.round(viral_prob * 100 * 0.8, 0), 1)
    max_pct = min(Float.round(viral_prob * 100 * 1.2, 0), 100)

    category =
      cond do
        viral_prob > 0.3 -> "high tail"
        viral_prob > 0.15 -> "moderate"
        true -> "low"
      end

    "Viral odds (baseline):\n~#{format_range(min_pct, max_pct)}% (#{category})"
  end

  defp format_emoji_note(result) do
    emoji_signal = Map.get(result, :emoji_signal)

    if emoji_signal && Map.get(emoji_signal, :detected) do
      "Emoji note:\n#{emoji_signal[:effect_summary]}"
    else
      nil
    end
  end

  defp extract_emoji_note(result) do
    emoji_signal = Map.get(result, :emoji_signal)

    if emoji_signal && Map.get(emoji_signal, :detected) do
      Map.get(emoji_signal, :effect_summary)
    else
      nil
    end
  end

  # Consistency enforcement
  defp ensure_consistency(result) do
    score = get_confidence_score(result)
    recommendations = Map.get(result, :recommendations, %{})

    # Safely extract epistemic data (handle case where it's not a map)
    epistemic =
      case Map.get(result, :epistemic) do
        map when is_map(map) -> map
        _ -> %{}
      end

    epistemic_recommendation = Map.get(epistemic, :recommendation, %{})

    # SINGLE SOURCE-OF-TRUTH: Use verdict-based logic
    verdict = determine_verdict_from_confidence(score)
    confidence_should_post = verdict_to_should_post(verdict)

    # Check for epistemic vs confidence gate conflicts
    epistemic_should_post = Map.get(epistemic_recommendation, :should_post)

    gate_info =
      if epistemic_should_post != nil and epistemic_should_post != confidence_should_post do
        %{
          should_post_reason: "confidence_gate",
          gates: %{
            confidence_gate: %{verdict: verdict, should_post: confidence_should_post},
            epistemic_gate: %{
              should_post: epistemic_should_post,
              confidence: Map.get(epistemic, :confidence)
            }
          }
        }
      else
        %{should_post_reason: "confidence_gate"}
      end

    # Enforce consistency rules based on confidence bands
    updated_recommendations =
      if score < 0.4 do
        recommendations
        |> Map.put(:should_post, confidence_should_post)
        |> Map.put(:confidence_level, :low)
        |> Map.put(:immediate_actions, [
          "Content needs significant improvement before posting",
          "Focus on adding more engaging elements"
        ])
        |> Map.merge(gate_info)
      else
        recommendations
        |> Map.put(:should_post, confidence_should_post)
        |> Map.merge(gate_info)
      end

    Map.put(result, :recommendations, updated_recommendations)
  end

  # Helper functions
  defp get_confidence_score(result) do
    result[:confidence_score] ||
      get_in(result, [:confidence_metrics, :overall_confidence]) ||
      0.3
  end

  defp categorize_confidence(score) do
    cond do
      score >= 0.8 -> "High"
      score >= 0.5 -> "Moderate"
      true -> "Low"
    end
  end

  defp confidence_indicator(score) do
    cond do
      score >= 0.7 -> "🟢"
      score >= 0.4 -> "🟡"
      true -> "🔴"
    end
  end

  defp format_score(score) when is_float(score) do
    Float.round(score, 2) |> to_string()
  end

  defp format_score(score), do: to_string(score)

  defp format_percentage(value) when is_float(value) do
    pct = Float.round(value * 100, 1)
    "#{pct}%"
  end

  defp format_percentage(value), do: "#{value}%"

  defp format_improvement_percentage(value) when is_float(value) do
    # Value is already a decimal (e.g., 0.24 for 24%)
    # Convert to percentage for display
    pct = value * 100
    # Use integer formatting if it's a round number
    if Float.round(pct, 0) == Float.round(pct, 1) do
      "+#{trunc(pct)}%"
    else
      "+#{Float.round(pct, 1)}%"
    end
  end

  defp format_improvement_percentage(_), do: "+?%"

  defp format_range(min, max) do
    "#{min}-#{max}"
  end
end
