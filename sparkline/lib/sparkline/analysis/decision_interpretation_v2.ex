defmodule Sparkline.Analysis.DecisionInterpretationV2 do
  @moduledoc """
  Enhanced Decision Layer Interpretation Framework (Wave 4)

  Transforms neutral Prismatic engine outputs into calm, confident user guidance
  while maintaining strict epistemic integrity.

  ## Core Principles
  - Neutral measurements are ground truth (never reinterpreted)
  - ~50% viral potential is NORMAL baseline performance
  - Focus on controllable factors tied to weak signals
  - Clear communication of uncertainty and limits
  - No marketing language or viral promises

  ## Architecture
  1. Signal Analysis: Extract and categorize engine signals
  2. Baseline Normalization: Contextualize scores against realistic baselines
  3. Limitation Mapping: Identify concrete factors from signals only
  4. Action Generation: Create specific recommendations from weak signals
  5. Uncertainty Framing: Explicit communication of analysis boundaries
  """

  require Logger

  # Realistic baseline configurations per platform
  @platform_baselines %{
    "x" => 0.50,
    "twitter" => 0.50,
    "instagram" => 0.45,
    "linkedin" => 0.55,
    "facebook" => 0.48,
    "threads" => 0.48,
    "tiktok" => 0.42,
    "youtube" => 0.52
  }

  # Signal strength thresholds
  @signal_strong 0.65
  @signal_moderate 0.45
  @signal_weak 0.25

  # Confidence communication thresholds
  @confidence_high 0.70
  @confidence_moderate 0.45
  # @confidence_low 0.30 # Unused for now

  @doc """
  Interprets analysis results into enhanced decision guidance.

  Returns structured decision following mandatory output structure:
  - What this score means (plain explanation without judgment)
  - What is limiting performance (concrete factors only)
  - What you can realistically improve (1-3 specific levers)
  - Recommended next action (one specific recommendation)
  - Confidence & limits (explicit uncertainty)
  """
  @spec interpret(map()) :: map()
  def interpret(analysis_result) when is_map(analysis_result) do
    # Extract core measurements
    measurements = extract_measurements(analysis_result)

    # Analyze signals and patterns
    signal_analysis = analyze_signals(measurements)

    # Generate interpretation components
    %{
      what_this_means: generate_score_interpretation(measurements, signal_analysis),
      limiting_factors: identify_limiting_factors(signal_analysis, measurements),
      improvement_levers: identify_improvement_levers(signal_analysis, measurements),
      recommended_action: determine_recommended_action(signal_analysis, measurements),
      confidence_and_limits: format_uncertainty_statement(measurements, signal_analysis),

      # Metadata for transparency
      _raw_measurements: measurements,
      _signal_analysis: signal_analysis,
      _interpretation_version: "2.0.0"
    }
  end

  @doc """
  Formats interpretation as user-facing text following mandatory structure.
  """
  @spec format_interpretation(map()) :: String.t()
  def format_interpretation(interpretation) do
    """
    # Decision Layer Interpretation

    ## What this score means
    #{interpretation.what_this_means}

    ## What is limiting performance
    #{interpretation.limiting_factors}

    ## What you can realistically improve
    #{interpretation.improvement_levers}

    ## Recommended next action
    #{interpretation.recommended_action}

    ## Confidence & limits
    #{interpretation.confidence_and_limits}
    """
  end

  # Private: Extract and normalize measurements

  defp extract_measurements(analysis) do
    %{
      viral_potential: get_viral_potential(analysis),
      subscores: get_subscores(analysis),
      platform: get_platform(analysis),
      platform_scores: get_platform_scores(analysis),
      confidence: get_confidence_score(analysis),
      uncertainty_indicators: get_uncertainty_indicators(analysis),
      counterfactuals: get_counterfactuals(analysis),
      features: get_content_features(analysis),
      gates: get_platform_gates(analysis)
    }
  end

  defp get_viral_potential(analysis) do
    get_in(analysis, [:viral_potential]) ||
      get_in(analysis, [:analysis_traits, :virality_score]) ||
      get_in(analysis, [:trait_analysis, :virality_scores, :viral_potential]) ||
      0.5
  end

  defp get_subscores(analysis) do
    subscores =
      get_in(analysis, [:subscores]) ||
        get_in(analysis, [:analysis_traits, :virality_scores, :subscores]) ||
        get_in(analysis, [:trait_analysis, :virality_scores, :subscores]) ||
        %{}

    # Ensure all core signals exist
    Map.merge(
      %{
        emotional_contagion: 0.5,
        social_amplification: 0.5,
        content_shareability: 0.5,
        engagement_triggers: 0.5
      },
      subscores
    )
  end

  defp get_platform(analysis) do
    get_in(analysis, [:platform_intelligence, :primary_platform]) ||
      get_in(analysis, [:platform_gates, :user_requested_platform]) ||
      get_in(analysis, [:platform]) ||
      "x"
  end

  defp get_platform_scores(analysis) do
    get_in(analysis, [:platform_intelligence, :platform_scores]) ||
      get_in(analysis, [:platform_gates, :platform_scores]) ||
      %{}
  end

  defp get_confidence_score(analysis) do
    get_in(analysis, [:confidence]) ||
      get_in(analysis, [:confidence_score]) ||
      get_in(analysis, [:confidence_metrics, :overall_confidence]) ||
      0.5
  end

  defp get_uncertainty_indicators(analysis) do
    %{
      epistemic_warnings: get_in(analysis, [:epistemic_warnings]) || [],
      weak_signals: get_in(analysis, [:weak_signals]) || [],
      missing_data: get_in(analysis, [:missing_data]) || [],
      signal_quality: get_in(analysis, [:signal_quality]) || %{}
    }
  end

  defp get_counterfactuals(analysis) do
    get_in(analysis, [:counterfactuals, :scenarios]) || []
  end

  defp get_content_features(analysis) do
    get_in(analysis, [:features]) || %{}
  end

  defp get_platform_gates(analysis) do
    get_in(analysis, [:platform_gates]) || %{}
  end

  # Private: Signal analysis

  defp analyze_signals(measurements) do
    subscores = measurements.subscores

    # Categorize signals by strength
    signal_categories = categorize_signal_strengths(subscores)

    # Determine position relative to baseline
    baseline = @platform_baselines[measurements.platform] || 0.50
    relative_position = determine_relative_position(measurements.viral_potential, baseline)

    # Assess improvement potential
    improvement_potential = assess_improvement_potential(measurements.counterfactuals)

    # Calculate signal completeness
    signal_completeness = calculate_signal_completeness(subscores)

    %{
      baseline: baseline,
      relative_position: relative_position,
      signal_categories: signal_categories,
      weakest_signals: find_weakest_signals(subscores, 3),
      strongest_signals: find_strongest_signals(subscores, 2),
      improvement_potential: improvement_potential,
      signal_completeness: signal_completeness,
      platform_fit: measurements.platform_scores[measurements.platform] || 0.5
    }
  end

  defp categorize_signal_strengths(subscores) do
    Enum.reduce(subscores, %{strong: [], moderate: [], weak: [], absent: []}, fn {signal, value},
                                                                                 acc ->
      cond do
        value >= @signal_strong ->
          %{acc | strong: [signal | acc.strong]}

        value >= @signal_moderate ->
          %{acc | moderate: [signal | acc.moderate]}

        value >= @signal_weak ->
          %{acc | weak: [signal | acc.weak]}

        true ->
          %{acc | absent: [signal | acc.absent]}
      end
    end)
    |> Map.new(fn {k, v} -> {k, Enum.reverse(v)} end)
  end

  defp determine_relative_position(viral_potential, baseline) do
    diff = viral_potential - baseline

    cond do
      diff > 0.15 -> :significantly_above
      diff > 0.05 -> :above
      diff > -0.05 -> :at_baseline
      diff > -0.15 -> :below
      true -> :significantly_below
    end
  end

  defp assess_improvement_potential(counterfactuals) do
    if Enum.empty?(counterfactuals) do
      :unknown
    else
      max_improvement =
        counterfactuals
        |> Enum.map(&(&1[:predicted_improvement] || 0))
        |> Enum.max(fn -> 0 end)

      cond do
        max_improvement > 0.30 -> :high
        max_improvement > 0.15 -> :moderate
        max_improvement > 0.05 -> :low
        true -> :minimal
      end
    end
  end

  defp calculate_signal_completeness(subscores) do
    total_signals = map_size(subscores)
    detected_signals = Enum.count(subscores, fn {_, v} -> v > @signal_weak end)

    detected_signals / max(total_signals, 1)
  end

  defp find_weakest_signals(subscores, count) do
    subscores
    # Exclude completely absent
    |> Enum.filter(fn {_, v} -> v > 0.1 end)
    |> Enum.sort_by(fn {_, v} -> v end)
    |> Enum.take(count)
    |> Enum.map(fn {signal, value} ->
      %{signal: signal, value: value, name: format_signal_name(signal)}
    end)
  end

  defp find_strongest_signals(subscores, count) do
    subscores
    |> Enum.sort_by(fn {_, v} -> v end, :desc)
    |> Enum.take(count)
    |> Enum.map(fn {signal, value} ->
      %{signal: signal, value: value, name: format_signal_name(signal)}
    end)
  end

  # Private: Interpretation generation

  defp generate_score_interpretation(measurements, signal_analysis) do
    baseline_pct = round(signal_analysis.baseline * 100)
    viral_pct = round(measurements.viral_potential * 100)

    position_text =
      case signal_analysis.relative_position do
        :significantly_above ->
          "This content measures at #{viral_pct}%, significantly above the #{baseline_pct}% baseline for #{measurements.platform}. This indicates stronger than typical engagement potential."

        :above ->
          "This content measures at #{viral_pct}%, above the #{baseline_pct}% baseline for #{measurements.platform}. Performance is likely to exceed typical content."

        :at_baseline ->
          "This content measures at #{viral_pct}%, which aligns with the #{baseline_pct}% baseline for #{measurements.platform}. This represents normal, expected performance."

        :below ->
          "This content measures at #{viral_pct}%, below the #{baseline_pct}% baseline for #{measurements.platform}. Performance may lag typical content."

        :significantly_below ->
          "This content measures at #{viral_pct}%, significantly below the #{baseline_pct}% baseline for #{measurements.platform}. Engagement is likely to be limited."
      end

    completeness_note =
      if signal_analysis.signal_completeness < 0.5 do
        " Note: Only #{round(signal_analysis.signal_completeness * 100)}% of signals were successfully detected, which may affect accuracy."
      else
        ""
      end

    position_text <> completeness_note
  end

  defp identify_limiting_factors(signal_analysis, measurements) do
    factors = []

    # Check weak/absent signals
    weak_signals =
      signal_analysis.signal_categories.weak ++ signal_analysis.signal_categories.absent

    factors =
      if length(weak_signals) > 0 do
        weak_names =
          weak_signals
          |> Enum.take(3)
          |> Enum.map(&format_signal_name/1)
          |> Enum.join(", ")

        ["Weak or missing signals: #{weak_names}" | factors]
      else
        factors
      end

    # Check platform fit (only if significantly poor)
    factors =
      if signal_analysis.platform_fit < 0.35 do
        [
          "Platform algorithm alignment (#{round(signal_analysis.platform_fit * 100)}% fit for #{measurements.platform})"
          | factors
        ]
      else
        factors
      end

    # Check signal detection completeness
    factors =
      if signal_analysis.signal_completeness < 0.3 do
        [
          "Limited signal detection (#{round(signal_analysis.signal_completeness * 100)}% coverage)"
          | factors
        ]
      else
        factors
      end

    # Always acknowledge platform gates exist
    factors = ["Platform visibility algorithms (outside direct control)" | factors]

    factors
    |> Enum.take(3)
    |> Enum.map_join("\n", fn f -> "• #{f}" end)
  end

  defp identify_improvement_levers(signal_analysis, _measurements) do
    _levers = []

    # Focus on weakest signals that can be improved
    weakest = signal_analysis.weakest_signals

    levers =
      weakest
      |> Enum.take(3)
      |> Enum.map(fn weak_signal ->
        improvement = signal_to_improvement(weak_signal.signal, weak_signal.value)
        "#{improvement} (#{weak_signal.name} at #{round(weak_signal.value * 100)}%)"
      end)

    # Format as numbered list
    if Enum.empty?(levers) do
      "1. Content depth and detail\n2. Engagement mechanisms\n3. Platform-specific optimization"
    else
      levers
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {lever, idx} -> "#{idx}. #{lever}" end)
    end
  end

  defp signal_to_improvement(:emotional_contagion, _value) do
    "Add personal story or emotional hook"
  end

  defp signal_to_improvement(:social_amplification, _value) do
    "Include question or discussion prompt"
  end

  defp signal_to_improvement(:content_shareability, _value) do
    "Restructure with clear hook and takeaway"
  end

  defp signal_to_improvement(:engagement_triggers, _value) do
    "Add interactive elements (poll/question)"
  end

  defp signal_to_improvement(_signal, _value) do
    "Enhance signal strength through specific examples"
  end

  defp determine_recommended_action(signal_analysis, measurements) do
    cond do
      # Strong performance, ready to post
      signal_analysis.relative_position in [:significantly_above, :above] and
          measurements.confidence >= @confidence_moderate ->
        "Publish during peak audience hours. Content shows above-baseline potential with #{round(measurements.viral_potential * 100)}% score."

      # At baseline with good confidence
      signal_analysis.relative_position == :at_baseline and
          measurements.confidence >= @confidence_moderate ->
        "Publish with standard expectations. Content aligns with platform baseline performance."

      # Below baseline but improvable
      signal_analysis.relative_position in [:below, :significantly_below] and
          signal_analysis.improvement_potential in [:high, :moderate] ->
        "Revise focusing on weakest signals before publishing. Improvements could increase score by #{estimate_improvement(signal_analysis.improvement_potential)}."

      # Low confidence, needs testing
      measurements.confidence < @confidence_moderate ->
        "Test with small audience segment first. Limited signal detection (#{round(measurements.confidence * 100)}% confidence) suggests gathering real engagement data."

      # Default: iterate
      true ->
        "Review limiting factors and iterate. Current score #{round(measurements.viral_potential * 100)}% vs #{round(signal_analysis.baseline * 100)}% baseline."
    end
  end

  defp estimate_improvement(:high), do: "20-30%"
  defp estimate_improvement(:moderate), do: "10-20%"
  defp estimate_improvement(:low), do: "5-10%"
  defp estimate_improvement(_), do: "5-15%"

  defp format_uncertainty_statement(measurements, signal_analysis) do
    confidence_level =
      case measurements.confidence do
        c when c >= @confidence_high -> "High confidence"
        c when c >= @confidence_moderate -> "Moderate confidence"
        _ -> "Limited confidence"
      end

    # Build limitation statements
    limits = []

    # Epistemic warnings
    epistemic_count = length(measurements.uncertainty_indicators.epistemic_warnings)

    limits =
      if epistemic_count > 0 do
        ["#{epistemic_count} epistemic uncertainties identified" | limits]
      else
        limits
      end

    # Signal completeness
    limits =
      if signal_analysis.signal_completeness < 0.5 do
        ["Only #{round(signal_analysis.signal_completeness * 100)}% of signals detected" | limits]
      else
        limits
      end

    # Confidence threshold
    limits =
      if measurements.confidence < @confidence_moderate do
        ["Predictions have significant uncertainty margins" | limits]
      else
        limits
      end

    # Always include grounding statement
    limits = ["Engine measures signals, not guaranteed outcomes" | limits]

    # Format final statement
    limit_text = Enum.join(limits, ". ")

    "#{confidence_level} (#{Float.round(measurements.confidence, 2)}). #{limit_text}."
  end

  defp format_signal_name(signal) when is_atom(signal) do
    signal
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_signal_name(signal), do: to_string(signal)

  @doc """
  Generates a concise action-oriented summary.
  """
  @spec generate_action_summary(map()) :: String.t()
  def generate_action_summary(interpretation) do
    """
    ACTION: #{interpretation.recommended_action}

    KEY FACTORS: #{String.slice(interpretation.limiting_factors, 0, 100)}...

    CONFIDENCE: #{String.slice(interpretation.confidence_and_limits, 0, 50)}
    """
  end

  @doc """
  Validates interpretation adheres to epistemic principles.
  """
  @spec validate_interpretation(map()) :: {:ok, map()} | {:error, list()}
  def validate_interpretation(interpretation) do
    violations = []

    # Check for probability reinterpretation
    violations =
      if String.contains?(interpretation.what_this_means, ["likely", "probably", "chance"]) do
        ["Reinterpreted scores as probabilities" | violations]
      else
        violations
      end

    # Check for marketing language
    forbidden_terms = ["viral", "guarantee", "will go", "explosive", "massive"]
    text = Enum.join(Map.values(interpretation), " ")

    found_forbidden = Enum.filter(forbidden_terms, &String.contains?(String.downcase(text), &1))

    violations =
      if length(found_forbidden) > 0 do
        ["Contains marketing terms: #{Enum.join(found_forbidden, ", ")}" | violations]
      else
        violations
      end

    # Check for explicit uncertainty
    violations =
      if not String.contains?(interpretation.confidence_and_limits, [
           "limit",
           "uncertain",
           "measure"
         ]) do
        ["Missing explicit uncertainty communication" | violations]
      else
        violations
      end

    if Enum.empty?(violations) do
      {:ok, interpretation}
    else
      {:error, violations}
    end
  end
end
