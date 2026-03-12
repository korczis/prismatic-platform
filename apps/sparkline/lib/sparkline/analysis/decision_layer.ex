defmodule Sparkline.Analysis.DecisionLayer do
  @moduledoc """
  Decision Layer that transforms Prismatic engine outputs into actionable user guidance.

  This layer sits on top of the viral prediction engine to interpret neutral measurements
  into concrete next-step recommendations without modifying engine outputs.

  ## Core Principles
  - NO modification of engine outputs (they are ground truth)
  - NO rescoring or reweighting of signals
  - NO viral optimization claims
  - Transform signals into decisions, not judgments
  - Respect epistemic integrity while providing practical guidance

  ## Input
  Accepts JSON analysis output containing:
  - viral_potential (often clusters ~50%, not an error)
  - subscores (emotional_contagion, social_amplification, content_shareability, engagement_triggers)
  - platform_intelligence (platform-specific gates and scores)
  - confidence metrics
  - uncertainty indicators
  """

  require Logger

  @doc """
  Interprets analysis results into actionable decision guidance.

  Returns a structured decision with sections:
  - decision_summary: High-level action recommendation
  - what_this_means: Interpretation of the signals
  - limiting_factors: What is constraining reach
  - within_control: What user can influence
  - recommended_action: Single clear next step
  - confidence_and_limits: Explicit uncertainty acknowledgment
  """
  @spec interpret(map()) :: map()
  def interpret(analysis_result) when is_map(analysis_result) do
    # Extract core signals
    viral_potential = get_viral_potential(analysis_result)
    subscores = get_subscores(analysis_result)
    platform_intel = get_platform_intelligence(analysis_result)
    confidence = get_confidence(analysis_result)
    uncertainty = get_uncertainty_indicators(analysis_result)

    # Build decision components
    relative_position = determine_relative_position(viral_potential, platform_intel)
    signal_completeness = analyze_signal_completeness(subscores)
    stability = assess_stability(analysis_result)
    platform_gates = extract_platform_gates(platform_intel)

    # Generate decision sections
    %{
      decision_summary: generate_decision_summary(relative_position, confidence),
      what_this_means: interpret_signals(relative_position, signal_completeness, stability),
      limiting_factors: identify_limiting_factors(subscores, platform_gates, signal_completeness),
      within_control: identify_controllable_factors(subscores, signal_completeness),
      recommended_action: determine_next_action(signal_completeness, platform_gates),
      confidence_and_limits:
        format_confidence_limits(confidence, uncertainty, signal_completeness),
      # Raw data for transparency
      _metadata: %{
        viral_potential: viral_potential,
        relative_position: relative_position,
        signal_completeness: signal_completeness,
        stability_assessment: stability,
        platform_gates: platform_gates
      }
    }
  end

  @doc """
  Generates a formatted text decision brief (for human readability).
  """
  @spec format_brief(map()) :: String.t()
  def format_brief(decision) when is_map(decision) do
    """
    ## Decision Summary
    #{decision.decision_summary}

    ## What This Means
    #{decision.what_this_means}

    ## What Is Limiting Reach
    #{decision.limiting_factors}

    ## What Is Within Control
    #{decision.within_control}

    ## Recommended Next Action
    #{decision.recommended_action}

    ## Confidence & Limits
    #{decision.confidence_and_limits}
    """
  end

  # Private helper functions

  defp get_viral_potential(analysis) do
    # Try multiple paths for viral potential
    # Default neutral if not found
    get_in(analysis, [:viral_potential]) ||
      get_in(analysis, [:analysis_traits, :virality_score]) ||
      get_in(analysis, [:trait_analysis, :virality_scores, :viral_potential]) ||
      0.5
  end

  defp get_subscores(analysis) do
    # Extract subscores from various possible locations
    subscores =
      get_in(analysis, [:subscores]) ||
        get_in(analysis, [:analysis_traits, :virality_scores, :subscores]) ||
        get_in(analysis, [:trait_analysis, :virality_scores, :subscores]) ||
        %{}

    # Ensure all expected keys exist with defaults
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

  defp get_platform_intelligence(analysis) do
    get_in(analysis, [:platform_intelligence]) || %{}
  end

  defp get_confidence(analysis) do
    # Multiple paths for confidence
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
      confidence_score: get_confidence(analysis)
    }
  end

  defp determine_relative_position(viral_potential, platform_intel) do
    # Determine position relative to realistic baseline (~50% is typical)
    baseline = get_platform_baseline(platform_intel)

    cond do
      viral_potential >= baseline + 0.15 -> :well_above_baseline
      viral_potential >= baseline + 0.05 -> :above_baseline
      viral_potential > baseline - 0.05 -> :at_baseline
      viral_potential > baseline - 0.15 -> :below_baseline
      true -> :well_below_baseline
    end
  end

  defp get_platform_baseline(platform_intel) do
    # Platform-specific baselines (realistic clustering points)
    platform = get_in(platform_intel, [:primary_platform]) || "x"

    case platform do
      # Visual platforms slightly lower baseline
      "instagram" -> 0.45
      # Professional content slightly higher baseline
      "linkedin" -> 0.55
      # Twitter clusters around 50%
      "x" -> 0.50
      "twitter" -> 0.50
      # Default baseline
      _ -> 0.50
    end
  end

  defp analyze_signal_completeness(subscores) do
    # Count which signals are present, missing, or weak
    strong_signals = Enum.count(subscores, fn {_, v} -> v > 0.6 end)
    moderate_signals = Enum.count(subscores, fn {_, v} -> v > 0.4 and v <= 0.6 end)
    weak_signals = Enum.count(subscores, fn {_, v} -> v > 0.2 and v <= 0.4 end)
    missing_signals = Enum.count(subscores, fn {_, v} -> v <= 0.2 end)

    %{
      strong: strong_signals,
      moderate: moderate_signals,
      weak: weak_signals,
      missing: missing_signals,
      total: map_size(subscores),
      completeness_ratio: (strong_signals + moderate_signals) / max(map_size(subscores), 1),
      weakest_signal: find_weakest_signal(subscores),
      strongest_signal: find_strongest_signal(subscores)
    }
  end

  defp find_weakest_signal(subscores) do
    case Enum.min_by(subscores, fn {_, v} -> v end, fn -> nil end) do
      {signal, value} -> %{signal: signal, value: value}
      nil -> nil
    end
  end

  defp find_strongest_signal(subscores) do
    case Enum.max_by(subscores, fn {_, v} -> v end, fn -> nil end) do
      {signal, value} -> %{signal: signal, value: value}
      nil -> nil
    end
  end

  defp assess_stability(analysis) do
    # Assess whether predictions are stable or sensitive to small changes
    counterfactuals = get_in(analysis, [:counterfactuals, :scenarios]) || []

    if Enum.empty?(counterfactuals) do
      :unknown_stability
    else
      improvements =
        Enum.map(counterfactuals, fn cf ->
          Map.get(cf, :predicted_improvement, 0)
        end)

      avg_improvement = Enum.sum(improvements) / max(length(improvements), 1)
      max_improvement = Enum.max(improvements, fn -> 0 end)

      cond do
        max_improvement > 0.5 -> :highly_sensitive
        avg_improvement > 0.3 -> :moderately_sensitive
        avg_improvement > 0.1 -> :somewhat_stable
        true -> :highly_stable
      end
    end
  end

  defp extract_platform_gates(platform_intel) do
    decision_gates = get_in(platform_intel, [:decision_gates]) || %{}

    %{
      passes_baseline: Map.get(decision_gates, :passes_baseline_gate, false),
      passes_platform: Map.get(decision_gates, :passes_platform_gate, false),
      platform_fit_score:
        get_in(platform_intel, [:platform_scores, Map.get(platform_intel, :primary_platform)]) ||
          0.5,
      optimal_platform: Map.get(platform_intel, :optimal_platform),
      current_platform: platform_intel[:primary_platform] || "x"
    }
  end

  defp generate_decision_summary(relative_position, confidence) do
    case {relative_position, confidence} do
      {pos, conf} when pos in [:well_above_baseline, :above_baseline] and conf >= 0.6 ->
        "Content shows above-baseline engagement potential. Ready to post with current characteristics."

      {pos, conf} when pos in [:well_above_baseline, :above_baseline] and conf < 0.6 ->
        "Content shows promise but measurement confidence is limited. Consider posting as experiment."

      {:at_baseline, conf} when conf >= 0.6 ->
        "Content performs at typical baseline. Standard engagement expected."

      {:at_baseline, conf} when conf < 0.6 ->
        "Content appears typical but signals are incomplete. Results will vary."

      {pos, _} when pos in [:below_baseline, :well_below_baseline] ->
        "Content signals below typical baseline. Improvements available before posting."

      _ ->
        "Analysis complete. Review factors below for posting decision."
    end
  end

  defp interpret_signals(relative_position, signal_completeness, stability) do
    position_text =
      case relative_position do
        :well_above_baseline -> "significantly above"
        :above_baseline -> "above"
        :at_baseline -> "at"
        :below_baseline -> "below"
        :well_below_baseline -> "significantly below"
      end

    completeness_text =
      case signal_completeness.completeness_ratio do
        r when r >= 0.75 -> "comprehensive signal coverage"
        r when r >= 0.5 -> "moderate signal coverage"
        r when r >= 0.25 -> "limited signal detection"
        _ -> "minimal signal detection"
      end

    stability_text =
      case stability do
        :highly_stable -> "Results are robust to small changes."
        :somewhat_stable -> "Results show moderate stability."
        :moderately_sensitive -> "Results may vary with small content adjustments."
        :highly_sensitive -> "Small changes could significantly impact performance."
        :unknown_stability -> ""
      end

    "Content measures #{position_text} typical baseline with #{completeness_text}. #{stability_text}"
    |> String.trim()
  end

  defp identify_limiting_factors(subscores, platform_gates, signal_completeness) do
    factors = []

    # Check for weak subscores
    weak_subscores = Enum.filter(subscores, fn {_, v} -> v < 0.4 end)

    factors =
      if weak_subscores != [] do
        weak_names = weak_subscores |> Enum.map(fn {k, _} -> format_signal_name(k) end)
        ["Weak signals in: #{Enum.join(weak_names, ", ")}" | factors]
      else
        factors
      end

    # Check platform fit
    factors =
      if platform_gates.platform_fit_score < 0.4 do
        ["Poor fit for #{platform_gates.current_platform} platform characteristics" | factors]
      else
        factors
      end

    # Check signal completeness
    factors =
      if signal_completeness.missing > 2 do
        ["#{signal_completeness.missing} signal categories not detected" | factors]
      else
        factors
      end

    # Default if no specific limitations
    if Enum.empty?(factors) do
      ["Platform algorithm visibility (outside user control)", "Audience timing and context"]
    else
      Enum.take(factors, 3)
    end
    |> Enum.join("\n")
  end

  defp identify_controllable_factors(subscores, signal_completeness) do
    factors = []

    # Identify improvable weak signals
    factors =
      if signal_completeness.weakest_signal do
        signal_name = format_signal_name(signal_completeness.weakest_signal.signal)

        [
          "#{signal_name} (currently at #{Float.round(signal_completeness.weakest_signal.value, 2)})"
          | factors
        ]
      else
        factors
      end

    # Add general controllable factors based on subscores
    factors =
      factors ++
        case identify_primary_improvement_area(subscores) do
          :emotional_contagion -> ["Emotional resonance through authentic expression"]
          :social_amplification -> ["Social proof and conversation starters"]
          :content_shareability -> ["Content structure and narrative flow"]
          :engagement_triggers -> ["Questions and interaction prompts"]
          _ -> ["Content depth and clarity"]
        end

    Enum.take(factors, 3) |> Enum.join("\n")
  end

  defp identify_primary_improvement_area(subscores) do
    # Find the weakest area that's not completely absent
    subscores
    |> Enum.filter(fn {_, v} -> v > 0.1 and v < 0.5 end)
    |> Enum.min_by(fn {_, v} -> v end, fn -> {:general, 0.5} end)
    |> elem(0)
  end

  defp determine_next_action(signal_completeness, platform_gates) do
    cond do
      # Strong signals but wrong platform (with high difference)
      signal_completeness.strong >= 2 and platform_gates.platform_fit_score < 0.5 and
          platform_gates.optimal_platform ->
        "Consider posting on #{platform_gates.optimal_platform} for better fit"

      # Good signals, ready to post (check this before weakest signal checks)
      signal_completeness.strong >= 2 and platform_gates.passes_platform != false ->
        "Post during peak audience hours for maximum reach"

      # Weak emotional signals (highest impact area)
      signal_completeness.weakest_signal &&
          signal_completeness.weakest_signal.signal == :emotional_contagion ->
        "Add personal story or emotional hook to strengthen engagement"

      # Weak social signals
      signal_completeness.weakest_signal &&
          signal_completeness.weakest_signal.signal == :social_amplification ->
        "Include question or call-to-action to encourage sharing"

      # Weak content structure
      signal_completeness.weakest_signal &&
          signal_completeness.weakest_signal.signal == :content_shareability ->
        "Restructure with clear hook and memorable conclusion"

      # Missing engagement triggers
      signal_completeness.weakest_signal &&
          signal_completeness.weakest_signal.signal == :engagement_triggers ->
        "Add interactive element (poll, question, or challenge)"

      # Generally weak signals
      signal_completeness.completeness_ratio < 0.3 ->
        "Expand content with more specific details and examples"

      # Default recommendation
      true ->
        "Test with small audience segment first, then iterate"
    end
  end

  defp format_confidence_limits(confidence, uncertainty, signal_completeness) do
    confidence_level =
      cond do
        confidence >= 0.7 -> "High confidence"
        confidence >= 0.4 -> "Moderate confidence"
        true -> "Limited confidence"
      end

    # Build limitations list
    limits = []

    limits =
      if uncertainty.epistemic_warnings != [] do
        ["Epistemic uncertainty in #{length(uncertainty.epistemic_warnings)} areas" | limits]
      else
        limits
      end

    limits =
      if signal_completeness.missing > 2 do
        ["#{signal_completeness.missing} unmeasured signal categories" | limits]
      else
        limits
      end

    limits =
      if confidence < 0.5 do
        ["Predictions may vary significantly from actual performance" | limits]
      else
        limits
      end

    # Always acknowledge measurement limitations
    limits = ["Engine measures signals, not guarantees" | limits]

    limit_text =
      if Enum.empty?(limits) do
        "Standard measurement uncertainty applies"
      else
        Enum.join(limits, ". ")
      end

    "#{confidence_level} (#{Float.round(confidence, 2)}). #{limit_text}"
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
end
