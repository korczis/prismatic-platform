defmodule Sparkline.Analysis.InterpretationTemplates do
  @moduledoc """
  Signal-to-recommendation mapping templates for Decision Layer interpretation.

  Provides concrete, actionable guidance templates based on detected signal patterns,
  maintaining epistemic honesty while delivering practical value.

  ## Design Principles
  - Each template tied to specific measurable signals
  - No promises of virality or guarantees
  - Focus on controllable user actions
  - Acknowledge platform algorithm effects
  - Normalize baseline performance expectations
  """

  @doc """
  Returns interpretation template based on signal pattern.

  Pattern matching order matters - most specific patterns first.
  """
  @spec get_template(map(), map()) :: map()
  def get_template(signal_analysis, measurements) do
    cond do
      # High confidence, above baseline
      match_high_performing?(signal_analysis, measurements) ->
        high_performing_template(signal_analysis, measurements)

      # Baseline performance, normal range
      match_baseline_normal?(signal_analysis, measurements) ->
        baseline_normal_template(signal_analysis, measurements)

      # Below baseline but improvable
      match_improvable_weak?(signal_analysis, measurements) ->
        improvable_weak_template(signal_analysis, measurements)

      # Low signal detection
      match_low_signal_coverage?(signal_analysis, measurements) ->
        low_signal_template(signal_analysis, measurements)

      # Platform mismatch
      match_platform_mismatch?(signal_analysis, measurements) ->
        platform_mismatch_template(signal_analysis, measurements)

      # Missing engagement mechanisms
      match_missing_engagement?(signal_analysis, measurements) ->
        missing_engagement_template(signal_analysis, measurements)

      # Default fallback
      true ->
        default_template(signal_analysis, measurements)
    end
  end

  # Pattern matchers

  defp match_high_performing?(signal_analysis, measurements) do
    signal_analysis.relative_position in [:significantly_above, :above] and
    measurements.confidence >= 0.6 and
    length(signal_analysis.signal_categories.strong) >= 2
  end

  defp match_baseline_normal?(signal_analysis, measurements) do
    signal_analysis.relative_position == :at_baseline and
    measurements.confidence >= 0.5
  end

  defp match_improvable_weak?(signal_analysis, _measurements) do
    signal_analysis.relative_position in [:below, :significantly_below] and
    signal_analysis.improvement_potential in [:high, :moderate] and
    length(signal_analysis.weakest_signals) >= 2
  end

  defp match_low_signal_coverage?(signal_analysis, _measurements) do
    signal_analysis.signal_completeness < 0.3
  end

  defp match_platform_mismatch?(signal_analysis, measurements) do
    signal_analysis.platform_fit < 0.35 and
    Map.has_key?(measurements.platform_scores, measurements.platform)
  end

  defp match_missing_engagement?(signal_analysis, _measurements) do
    :engagement_triggers in signal_analysis.signal_categories.absent or
    :engagement_triggers in signal_analysis.signal_categories.weak
  end

  # Template definitions

  defp high_performing_template(signal_analysis, measurements) do
    %{
      what_this_means: """
      Content demonstrates strong engagement signals, measuring #{round(measurements.viral_potential * 100)}%
      against a #{round(signal_analysis.baseline * 100)}% platform baseline.
      #{length(signal_analysis.signal_categories.strong)} core signals register above 65% strength.
      This places content in the upper performance tier for #{measurements.platform}.
      """,

      limiting_factors: """
      • Platform algorithm distribution (primary factor beyond content quality)
      • Audience timing and contextual reception
      • Competition from concurrent content in feeds
      """,

      improvement_levers: """
      1. Optimize posting time for peak audience activity
      2. Consider thread/carousel format for extended reach
      3. Prepare follow-up content to maintain momentum
      """,

      recommended_action: """
      Publish during peak hours (typically 9-10am or 5-7pm in audience timezone).
      Strong signals indicate above-average engagement potential.
      Monitor first hour performance for follow-up decisions.
      """,

      confidence_and_limits: """
      High confidence in signal detection (#{Float.round(measurements.confidence, 2)}).
      Measurement reflects content characteristics, not platform distribution decisions.
      Actual reach depends on algorithm placement and timing factors.
      """
    }
  end

  defp baseline_normal_template(signal_analysis, measurements) do
    %{
      what_this_means: """
      Content aligns with typical platform performance, measuring #{round(measurements.viral_potential * 100)}%
      at the #{round(signal_analysis.baseline * 100)}% baseline. This represents standard expected engagement
      for #{measurements.platform} content. Most successful posts cluster around this range.
      """,

      limiting_factors: """
      • Standard competition for feed placement
      • Typical audience engagement patterns
      • Platform baseline saturation effects
      """,

      improvement_levers: """
      1. Add specific question or poll for interaction (30% typical uplift)
      2. Include relevant hashtags or mentions (15% reach expansion)
      3. Enhance opening hook for better stop-rate
      """,

      recommended_action: """
      Publish with standard expectations. Content performs at platform norms.
      Consider A/B testing with enhanced version using improvement levers.
      Track performance against your account's baseline metrics.
      """,

      confidence_and_limits: """
      Moderate confidence (#{Float.round(measurements.confidence, 2)}).
      Baseline performance is the statistical norm - neither negative nor concerning.
      Platform algorithms determine final distribution regardless of content quality.
      """
    }
  end

  defp improvable_weak_template(signal_analysis, measurements) do
    weakest = signal_analysis.weakest_signals |> Enum.take(2)
    weakest_names = Enum.map_join(weakest, ", ", & &1.name)

    %{
      what_this_means: """
      Content measures #{round(measurements.viral_potential * 100)}%, below the #{round(signal_analysis.baseline * 100)}%
      platform baseline. Key signals (#{weakest_names}) register as weak,
      indicating specific improvement opportunities before publishing.
      """,

      limiting_factors: """
      • Weak #{weakest_names} signals limiting engagement potential
      • Content structure not optimized for platform patterns
      • Missing key engagement mechanisms
      """,

      improvement_levers: """
      #{format_improvement_actions(weakest)}
      """,

      recommended_action: """
      Revise content focusing on #{List.first(weakest).name} (currently #{round(List.first(weakest).value * 100)}%).
      Expected improvement: #{estimate_improvement_percentage(signal_analysis.improvement_potential)}.
      Test with close network before broad publication.
      """,

      confidence_and_limits: """
      #{confidence_level(measurements.confidence)} (#{Float.round(measurements.confidence, 2)}).
      Improvements based on detected patterns, not guaranteed outcomes.
      Platform context and timing still determine final performance.
      """
    }
  end

  defp low_signal_template(signal_analysis, measurements) do
    %{
      what_this_means: """
      Limited signal detection (#{round(signal_analysis.signal_completeness * 100)}% coverage) prevents
      comprehensive analysis. Content may be too brief, abstract, or outside typical patterns
      for reliable measurement. Score of #{round(measurements.viral_potential * 100)}% has high uncertainty.
      """,

      limiting_factors: """
      • Insufficient content depth for signal extraction
      • Content type outside standard measurement patterns
      • Missing expected platform format markers
      """,

      improvement_levers: """
      1. Expand content with specific examples or details
      2. Add concrete elements (questions, statements, data)
      3. Include standard platform format elements
      """,

      recommended_action: """
      Expand content to enable better signal detection. Current brevity or abstraction
      limits both analysis accuracy and likely engagement. Aim for minimum viable depth
      for #{measurements.platform} (typically 50+ words or clear visual focus).
      """,

      confidence_and_limits: """
      Low confidence (#{Float.round(measurements.confidence, 2)}) due to limited signal detection.
      Predictions highly uncertain. Consider this directional guidance only.
      Real engagement may vary significantly from estimates.
      """
    }
  end

  defp platform_mismatch_template(signal_analysis, measurements) do
    optimal = find_optimal_platform(measurements.platform_scores)

    %{
      what_this_means: """
      Content shows poor fit for #{measurements.platform} (#{round(signal_analysis.platform_fit * 100)}% alignment)
      while measuring #{round(measurements.viral_potential * 100)}% overall.
      Content characteristics better match #{optimal.platform} patterns (#{round(optimal.score * 100)}% fit).
      """,

      limiting_factors: """
      • Format mismatch with #{measurements.platform} expectations
      • Content style optimized for different platform dynamics
      • Audience expectations misalignment
      """,

      improvement_levers: """
      1. Adapt format to #{measurements.platform} conventions
      2. Cross-post to #{optimal.platform} for better fit
      3. Adjust tone and structure for platform norms
      """,

      recommended_action: """
      Consider posting on #{optimal.platform} where content shows #{round(optimal.score * 100)}% fit.
      Alternatively, adapt content style for #{measurements.platform} platform conventions.
      Current mismatch limits potential reach significantly.
      """,

      confidence_and_limits: """
      Moderate confidence in platform fit analysis (#{Float.round(measurements.confidence, 2)}).
      Platform preferences are statistical patterns, not absolute rules.
      Exceptional content can succeed despite platform mismatch.
      """
    }
  end

  defp missing_engagement_template(signal_analysis, measurements) do
    %{
      what_this_means: """
      Content lacks engagement mechanisms, measuring #{round(measurements.viral_potential * 100)}%
      vs #{round(signal_analysis.baseline * 100)}% baseline. No clear prompts for audience
      interaction detected. Passive consumption likely without active engagement.
      """,

      limiting_factors: """
      • No questions, polls, or interaction prompts
      • Closed narrative without discussion space
      • Missing call-to-action or response triggers
      """,

      improvement_levers: """
      1. Add specific question at end (\"What's your experience with...?\")
      2. Include poll or choice mechanism
      3. Create controversy or debate point for discussion
      """,

      recommended_action: """
      Add engagement mechanism before posting. Simple question addition typically
      increases interaction 40-60%. Current format encourages reading without responding.
      Platform algorithms favor content generating responses.
      """,

      confidence_and_limits: """
      #{confidence_level(measurements.confidence)} (#{Float.round(measurements.confidence, 2)}).
      Engagement triggers are measurable but not deterministic.
      Audience mood and context affect response rates unpredictably.
      """
    }
  end

  defp default_template(signal_analysis, measurements) do
    %{
      what_this_means: """
      Content measures #{round(measurements.viral_potential * 100)}% against
      #{round(signal_analysis.baseline * 100)}% platform baseline for #{measurements.platform}.
      Signal pattern shows #{describe_signal_mix(signal_analysis.signal_categories)} distribution.
      Performance likely within normal range with standard variance.
      """,

      limiting_factors: """
      • Platform algorithm distribution decisions
      • Standard content competition in feeds
      • Audience availability and context
      """,

      improvement_levers: """
      1. Enhance weakest signals through targeted edits
      2. Optimize posting time for audience activity
      3. Test different format variations
      """,

      recommended_action: """
      Review signal distribution and enhance weakest areas if time permits.
      Otherwise, publish and monitor performance against your typical metrics.
      Platform context matters more than marginal content optimizations.
      """,

      confidence_and_limits: """
      #{confidence_level(measurements.confidence)} (#{Float.round(measurements.confidence, 2)}).
      Measurements indicate content potential, not guaranteed outcomes.
      Real-world performance depends on numerous external factors.
      """
    }
  end

  # Helper functions

  defp format_improvement_actions(weak_signals) do
    weak_signals
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {signal, idx} ->
      "#{idx}. #{get_improvement_action(signal.signal)} (boost #{signal.name} from #{round(signal.value * 100)}%)"
    end)
  end

  defp get_improvement_action(:emotional_contagion) do
    "Add personal anecdote or emotional hook"
  end

  defp get_improvement_action(:social_amplification) do
    "Include controversial opinion or debate point"
  end

  defp get_improvement_action(:content_shareability) do
    "Create memorable quote or takeaway"
  end

  defp get_improvement_action(:engagement_triggers) do
    "Add question or interactive element"
  end

  defp get_improvement_action(_) do
    "Strengthen with specific examples"
  end

  defp estimate_improvement_percentage(:high), do: "25-35% uplift possible"
  defp estimate_improvement_percentage(:moderate), do: "15-25% uplift possible"
  defp estimate_improvement_percentage(:low), do: "5-15% uplift possible"
  defp estimate_improvement_percentage(_), do: "10-20% uplift possible"

  defp find_optimal_platform(platform_scores) when map_size(platform_scores) == 0 do
    %{platform: "current platform", score: 0.5}
  end

  defp find_optimal_platform(platform_scores) do
    {platform, score} = Enum.max_by(platform_scores, fn {_, s} -> s end)
    %{platform: platform, score: score}
  end

  defp confidence_level(confidence) when confidence >= 0.7, do: "High confidence"
  defp confidence_level(confidence) when confidence >= 0.45, do: "Moderate confidence"
  defp confidence_level(_), do: "Limited confidence"

  defp describe_signal_mix(categories) do
    strong = length(categories.strong)
    moderate = length(categories.moderate)
    weak = length(categories.weak)

    cond do
      strong >= 3 -> "predominantly strong"
      strong >= 1 and moderate >= 2 -> "mixed strong-moderate"
      moderate >= 3 -> "predominantly moderate"
      weak >= 3 -> "predominantly weak"
      true -> "mixed"
    end
  end

  @doc """
  Generates a decision brief using appropriate template.
  """
  @spec generate_brief(map(), map()) :: String.t()
  def generate_brief(signal_analysis, measurements) do
    template = get_template(signal_analysis, measurements)

    """
    # Decision Layer Interpretation

    ## What this score means
    #{String.trim(template.what_this_means)}

    ## What is limiting performance
    #{String.trim(template.limiting_factors)}

    ## What you can realistically improve
    #{String.trim(template.improvement_levers)}

    ## Recommended next action
    #{String.trim(template.recommended_action)}

    ## Confidence & limits
    #{String.trim(template.confidence_and_limits)}
    """
  end
end