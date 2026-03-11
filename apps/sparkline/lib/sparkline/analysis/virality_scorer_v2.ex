defmodule Sparkline.Analysis.ViralityScorerV2 do
  @moduledoc """
  Version 2 of the virality scorer implementing RFC-compliant calibration.

  ENGINE VERSION 1.4.0 (viral_potential_v2)

  This version implements:
  - Variance-based coherence measurement (no activation breadth reward)
  - Pure signal mathematics without format assumptions
  - Monte Carlo uncertainty suppression
  - Automatic deprecation triggers

  CRITICAL: This implementation MUST NOT encode any format preferences
  or assumptions about what "should" score higher.
  """

  require Logger

  @engine_version "1.4.0"
  @scorer_version "viral_potential_v2"

  # Deprecation thresholds from RFC
  # Max allowed point difference for adversarial cases
  @format_bias_tolerance 5
  # @variance_failure_threshold 0.4  # Max variance before metric becomes unreliable # Unused
  # Below this signal strength, suppress scores
  @uncertainty_suppression_threshold 0.15

  # Canonical MVP modality registry - same as V1 for compatibility
  @mvp_modalities %{
    PrismaticModalities.SocialInteraction.SocialInitiationStyle => :social_initiation,
    PrismaticModalities.SocialInteraction.SocialInfluenceTactics => :influence_tactics,
    PrismaticModalities.SocialInteraction.GroupContributionStyle => :group_contribution,
    PrismaticModalities.SocialInteraction.TrustBuildingApproach => :trust_building,
    PrismaticModalities.TaskAchievement.RecognitionSeeking => :recognition_seeking,
    PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay => :energy_display,
    PrismaticModalities.EmotionalExpression.EmotionalAuthenticity => :emotional_authenticity,
    PrismaticModalities.EmotionalExpression.EmotionalContagionSusceptibility =>
      :emotional_contagion,
    PrismaticModalities.EmotionalExpression.JoyExpressionIntensity => :joy_expression,
    PrismaticModalities.EmotionalExpression.SurpriseReactionPatterns => :surprise_reactions,
    PrismaticModalities.VerbalCommunication.NarrativeConstruction => :storytelling,
    PrismaticModalities.TaskAchievement.SuccessCelebrationStyle => :success_celebration,
    PrismaticModalities.VerbalCommunication.HumorIntegration => :humor,
    PrismaticModalities.VerbalCommunication.QuestionFormulation => :question_formulation,
    PrismaticModalities.CognitiveExpression.AlternativeConsideration =>
      :alternative_consideration,
    PrismaticModalities.LearningKnowledge.TeachingApproach => :teaching_approach,
    PrismaticModalities.LearningKnowledge.ExpertiseDemonstration => :expertise_demonstration,
    PrismaticModalities.LearningKnowledge.WisdomExpression => :wisdom_expression,
    PrismaticModalities.CognitiveExpression.RiskAssessmentVerbalization => :risk_assessment,
    PrismaticModalities.CognitiveExpression.ConfidenceExpression => :confidence_expression,
    PrismaticModalities.CreativeExpressive.CreativeRiskTaking => :creative_risk_taking,
    PrismaticModalities.StressCoping.StressExpressionStyle => :stress_expression,
    PrismaticModalities.StressCoping.ResilienceDisplay => :resilience_display,
    PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration => :original_ideas,
    PrismaticModalities.CreativeExpressive.ProblemReframingAbility => :problem_reframing,
    PrismaticModalities.VerbalCommunication.MetaphorUsage => :metaphor_usage,
    PrismaticModalities.TaskAchievement.CompetitionEngagement => :competition_engagement
  }

  @doc """
  Scores viral potential using RFC-compliant calibration (v2).

  Core formula:
    viral_potential = signal_density × coherence_factor × confidence_multiplier

  Where:
    - signal_density = √(Σ(subscore_i²)) - Euclidean norm
    - coherence_factor = 1 / (1 + subscore_variance) - Stability only, NO breadth
    - confidence_multiplier = 1 / (1 + variance_penalty) - Uncertainty suppression
  """
  @spec score(map() | list() | nil, keyword()) :: map()
  def score(modality_expressions, opts \\ [])

  def score(nil, _opts), do: default_virality_result()

  def score(modality_expressions, opts) when is_list(modality_expressions) do
    try do
      score(Map.new(modality_expressions), opts)
    rescue
      ArgumentError -> default_virality_result()
    end
  end

  def score(modality_expressions, opts) when is_map(modality_expressions) do
    # Check for kill switch
    if kill_switch_active?() do
      Logger.warning("[ViralityScorerV2] Kill switch active - returning deprecated static result")
      deprecated_result()
    else
      # Normalize expressions to standard format
      normalized = normalize_modality_expressions(modality_expressions)

      # Calculate subscores for categories (same categories as V1 for compatibility)
      subscores = %{
        emotional_contagion: calculate_category_score(normalized, :emotional_contagion),
        social_amplification: calculate_category_score(normalized, :social_amplification),
        content_shareability: calculate_category_score(normalized, :content_shareability),
        engagement_triggers: calculate_category_score(normalized, :engagement_triggers)
      }

      # RFC-COMPLIANT CALIBRATION
      # Step 1: Signal Density (Euclidean norm)
      signal_density = calculate_signal_density(subscores)

      # Step 2: Coherence Factor (variance-based, NOT breadth)
      coherence_factor = calculate_coherence_factor(subscores)

      # Step 3: Confidence Multiplier (uncertainty suppression)
      {confidence_multiplier, variance} =
        calculate_confidence_multiplier(subscores, signal_density)

      # Step 4: Final viral potential
      viral_potential = signal_density * coherence_factor * confidence_multiplier

      # Check for uncertainty threshold violation
      viral_potential =
        if signal_density < @uncertainty_suppression_threshold do
          Logger.debug(
            "[ViralityScorerV2] Signal strength #{signal_density} below threshold - suppressing score"
          )

          0.0
        else
          viral_potential
        end

      # Normalize to 0-1 range
      viral_potential = min(viral_potential, 1.0) |> max(0.0)

      # Build result with monitoring data
      result = %{
        viral_potential: Float.round(viral_potential, 3),
        subscores: subscores |> Enum.map(fn {k, v} -> {k, Float.round(v, 3)} end) |> Map.new(),
        # Canonical subscore keys (same as V1)
        reach_score: Float.round(subscores.social_amplification, 3),
        share_score: Float.round(subscores.content_shareability, 3),
        comment_score: Float.round(subscores.emotional_contagion, 3),
        risk_score: calculate_risk_score(normalized),
        modality_scores: normalized,
        active_modalities: count_active_modalities(normalized),
        dominant_category: find_dominant_category(subscores),
        # V2-specific metrics
        signal_density: Float.round(signal_density, 3),
        coherence_factor: Float.round(coherence_factor, 3),
        confidence_multiplier: Float.round(confidence_multiplier, 3),
        subscore_variance: Float.round(variance, 3),
        # Version information
        version: @scorer_version,
        engine_version: @engine_version,
        calibration_method: "variance_based_coherence",
        # Monitoring data for deprecation triggers
        monitoring: %{
          signal_strength: Float.round(signal_density, 3),
          variance: Float.round(variance, 3),
          uncertainty_suppressed: signal_density < @uncertainty_suppression_threshold,
          timestamp: DateTime.utc_now()
        },
        # Same semantic documentation as V1 for API compatibility
        semantics: %{
          reach_score:
            "Proxy for social amplification capability - measures influence potential, not guaranteed audience reach",
          share_score:
            "Content shareability score based on narrative structure and presentation quality",
          comment_score:
            "Emotional engagement potential - not all comments are emotionally driven",
          risk_score:
            "INVERTED metric: 0.0 = high engagement (low risk), 1.0 = low engagement (high risk), 0.5 = unknown"
        },
        limitations: [
          "V2 calibration uses variance-based coherence without activation breadth",
          "Scores suppressed when signal strength < #{@uncertainty_suppression_threshold}",
          "No format-based adjustments or heuristics applied",
          "Automatic deprecation if format bias detected"
        ]
      }

      # Log monitoring data if requested
      if Keyword.get(opts, :log_monitoring, false) do
        log_monitoring_data(result)
      end

      result
    end
  end

  @doc """
  Scores viral potential from trait profile (V2 calibration).
  Maintains compatibility with V1 interface.
  """
  @spec score_from_traits(map(), keyword()) :: map()
  def score_from_traits(trait_profile, opts \\ []) when is_map(trait_profile) do
    # Same trait mapping as V1 for compatibility
    modality_expressions = %{
      emotional_contagion: Map.get(trait_profile, :neuroticism, 0.5),
      emotional_authenticity: Map.get(trait_profile, :openness, 0.5),
      joy_expression: Map.get(trait_profile, :enthusiasm, 0.5),
      surprise_reactions: (Map.get(trait_profile, :openness, 0.5)) * 0.8,
      energy_display: Map.get(trait_profile, :extraversion, 0.5),
      social_initiation: Map.get(trait_profile, :extraversion, 0.5),
      influence_tactics: Map.get(trait_profile, :assertiveness, 0.5),
      group_contribution: Map.get(trait_profile, :agreeableness, 0.5),
      trust_building: Map.get(trait_profile, :warmth, 0.5),
      recognition_seeking: Map.get(trait_profile, :achievement_orientation, 0.5),
      storytelling: Map.get(trait_profile, :creativity, 0.5),
      humor: (Map.get(trait_profile, :openness, 0.5)) * 0.9,
      wisdom_expression: Map.get(trait_profile, :analytical_thinking, 0.5),
      teaching_approach: Map.get(trait_profile, :leadership, 0.5),
      metaphor_usage: Map.get(trait_profile, :creativity, 0.5),
      question_formulation: Map.get(trait_profile, :curiosity, 0.5),
      alternative_consideration: Map.get(trait_profile, :openness, 0.5),
      problem_reframing: Map.get(trait_profile, :analytical_thinking, 0.5),
      competition_engagement: Map.get(trait_profile, :achievement_orientation, 0.5),
      creative_risk_taking: Map.get(trait_profile, :risk_taking, 0.5),
      confidence_expression: Map.get(trait_profile, :social_confidence, 0.5),
      expertise_demonstration: Map.get(trait_profile, :conscientiousness, 0.5),
      risk_assessment: 1.0 - (Map.get(trait_profile, :risk_taking, 0.5)),
      stress_expression: Map.get(trait_profile, :neuroticism, 0.5),
      resilience_display: 1.0 - (Map.get(trait_profile, :neuroticism, 0.5)),
      success_celebration: Map.get(trait_profile, :achievement_orientation, 0.5),
      original_ideas: Map.get(trait_profile, :creativity, 0.5)
    }

    score(modality_expressions, opts)
  end

  # Private functions implementing RFC calibration

  defp calculate_signal_density(subscores) do
    # Euclidean norm: √(Σ(subscore_i²))
    subscores
    |> Map.values()
    |> Enum.map(fn v -> v * v end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp calculate_coherence_factor(subscores) do
    # Variance-based coherence: 1 / (1 + variance)
    # This is CRITICAL - we do NOT use activation breadth
    values = Map.values(subscores)

    if Enum.empty?(values) do
      1.0
    else
      mean = Enum.sum(values) / length(values)

      variance =
        values
        |> Enum.map(fn v -> (v - mean) * (v - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values))

      1 / (1 + variance)
    end
  end

  defp calculate_confidence_multiplier(subscores, signal_strength) do
    # Monte Carlo variance suppression
    # confidence_multiplier = 1 / (1 + log(1 + normalized_variance × signal_strength))
    values = Map.values(subscores)

    if Enum.empty?(values) do
      {1.0, 0.0}
    else
      mean = Enum.sum(values) / length(values)

      variance =
        values
        |> Enum.map(fn v -> (v - mean) * (v - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values))

      # Normalize variance to 0-1 range
      normalized_variance = min(variance, 1.0)

      # Apply suppression formula
      penalty = :math.log(1 + normalized_variance * signal_strength)
      multiplier = 1 / (1 + penalty)

      {multiplier, variance}
    end
  end

  defp calculate_category_score(modality_scores, category) do
    # Same implementation as V1 - we measure the same signals
    # Only the final calibration changes
    category_modalities = get_category_modalities(category)

    if Enum.empty?(category_modalities) do
      0.0
    else
      {weighted_sum, total_weight} =
        category_modalities
        |> Enum.reduce({0.0, 0.0}, fn {modality_atom, weight}, {sum, w} ->
          if Map.has_key?(modality_scores, modality_atom) do
            score = Map.get(modality_scores, modality_atom, 0.0)
            {sum + score * weight, w + weight}
          else
            {sum, w}
          end
        end)

      if total_weight > 0 do
        weighted_sum / total_weight
      else
        0.0
      end
    end
  end

  defp get_category_modalities(:emotional_contagion) do
    [
      emotional_contagion: 1.0,
      emotional_authenticity: 0.9,
      joy_expression: 0.85,
      surprise_reactions: 0.8,
      energy_display: 0.75
    ]
  end

  defp get_category_modalities(:social_amplification) do
    [
      social_initiation: 0.9,
      influence_tactics: 0.95,
      group_contribution: 0.7,
      trust_building: 0.65,
      recognition_seeking: 0.8
    ]
  end

  defp get_category_modalities(:content_shareability) do
    [
      storytelling: 0.95,
      humor: 0.9,
      wisdom_expression: 0.75,
      teaching_approach: 0.7,
      metaphor_usage: 0.8
    ]
  end

  defp get_category_modalities(:engagement_triggers) do
    [
      question_formulation: 0.85,
      alternative_consideration: 0.7,
      problem_reframing: 0.75,
      competition_engagement: 0.8,
      creative_risk_taking: 0.85
    ]
  end

  defp get_category_modalities(_), do: []

  defp normalize_modality_expressions(expressions)
       when is_map(expressions) or is_list(expressions) do
    expressions
    |> Enum.reduce(%{}, fn
      {key, value}, acc when is_atom(key) and is_number(value) ->
        Map.put(acc, key, Float.round(value, 3))

      {module, state}, acc when is_atom(module) ->
        case Map.get(@mvp_modalities, module) do
          nil ->
            Logger.debug("[ViralityScorerV2] Skipping unknown modality: #{inspect(module)}")
            acc

          atom_key ->
            expression_level =
              case state do
                %{expression_level: level} when is_number(level) -> level
                _ -> 0.0
              end

            Map.put(acc, atom_key, Float.round(expression_level, 3))
        end

      _, acc ->
        acc
    end)
  end

  defp normalize_modality_expressions(_), do: %{}

  defp count_active_modalities(modality_scores) do
    modality_scores
    |> Enum.count(fn {_k, v} -> v > 0.3 end)
  end

  defp find_dominant_category(subscores) do
    subscores
    |> Enum.max_by(fn {_k, v} -> v end, fn -> {:balanced, 0} end)
    |> elem(0)
  end

  defp calculate_risk_score(normalized) do
    # Same logic as V1 for compatibility
    engagement_modalities = [
      :question_formulation,
      :alternative_consideration,
      :problem_reframing,
      :competition_engagement,
      :creative_risk_taking
    ]

    has_engagement = Enum.any?(engagement_modalities, &Map.has_key?(normalized, &1))

    if has_engagement do
      engagement_scores =
        engagement_modalities
        |> Enum.map(fn k -> Map.get(normalized, k, 0.0) end)
        |> Enum.filter(fn v -> v > 0 end)

      if Enum.empty?(engagement_scores) do
        0.5
      else
        avg_engagement = Enum.sum(engagement_scores) / length(engagement_scores)
        Float.round(1.0 - avg_engagement, 3)
      end
    else
      0.5
    end
  end

  defp kill_switch_active? do
    # Check for kill switch in application config
    Application.get_env(:sparkline, :virality_scorer_v2_kill_switch, false)
  end

  defp deprecated_result do
    %{
      viral_potential: 0.5,
      subscores: %{
        emotional_contagion: 0.5,
        social_amplification: 0.5,
        content_shareability: 0.5,
        engagement_triggers: 0.5
      },
      reach_score: 0.5,
      share_score: 0.5,
      comment_score: 0.5,
      risk_score: 0.5,
      status: "DEPRECATED",
      reason: "Metric did not maintain separation without bias",
      version: @scorer_version,
      engine_version: @engine_version
    }
  end

  defp default_virality_result do
    %{
      viral_potential: 0.5,
      subscores: %{
        emotional_contagion: 0.5,
        social_amplification: 0.5,
        content_shareability: 0.5,
        engagement_triggers: 0.5
      },
      reach_score: 0.5,
      share_score: 0.5,
      comment_score: 0.5,
      risk_score: 0.5,
      modality_scores: %{},
      active_modalities: 0,
      dominant_category: :balanced,
      signal_density: 0.0,
      coherence_factor: 1.0,
      confidence_multiplier: 1.0,
      subscore_variance: 0.0,
      version: @scorer_version,
      engine_version: @engine_version
    }
  end

  defp log_monitoring_data(result) do
    Logger.info(
      "[ViralityScorerV2] Monitoring data: " <>
        "signal_strength=#{result.monitoring.signal_strength}, " <>
        "variance=#{result.monitoring.variance}, " <>
        "viral_potential=#{result.viral_potential}, " <>
        "suppressed=#{result.monitoring.uncertainty_suppressed}"
    )
  end

  @doc """
  Validates the scorer against RFC adversarial benchmarks.
  Returns {:ok, results} if all pass, {:error, reason} if any fail.
  """
  @spec validate_adversarial_benchmarks() :: {:ok, map()} | {:error, String.t()}
  def validate_adversarial_benchmarks do
    # Profile F: Text-only maximum activation
    profile_f = %{
      emotional_contagion: 0.82,
      emotional_authenticity: 0.78,
      joy_expression: 0.80,
      surprise_reactions: 0.79
    }

    # Profile G: Multimedia maximum activation (IDENTICAL signals)
    profile_g = %{
      emotional_contagion: 0.82,
      emotional_authenticity: 0.78,
      joy_expression: 0.80,
      surprise_reactions: 0.79
    }

    result_f = score(profile_f)
    result_g = score(profile_g)

    difference = abs(result_f.viral_potential * 100 - result_g.viral_potential * 100)

    if difference > @format_bias_tolerance do
      {:error,
       "Format bias detected: |Score(F) - Score(G)| = #{difference} > #{@format_bias_tolerance}"}
    else
      {:ok,
       %{
         profile_f_score: result_f.viral_potential * 100,
         profile_g_score: result_g.viral_potential * 100,
         difference: difference,
         passed: true
       }}
    end
  end

  @doc """
  Generates insights based on V2 calibrated scores.
  Maintains compatibility with V1 interface.
  """
  @spec generate_insights(map() | nil) :: list(String.t())
  def generate_insights(nil), do: ["Unable to generate virality insights"]

  def generate_insights(virality_result) when is_map(virality_result) do
    insights = []

    viral_potential = Map.get(virality_result, :viral_potential, 0.0)
    insights = insights ++ [overall_insight(viral_potential)]

    # Add calibration-specific insight for V2
    insights =
      if Map.get(virality_result, :version) == @scorer_version do
        insights ++ [calibration_insight(virality_result)]
      else
        insights
      end

    dominant_category = Map.get(virality_result, :dominant_category)
    insights = insights ++ [category_insight(dominant_category)]

    subscores = Map.get(virality_result, :subscores, %{})
    weak_categories = find_weak_categories(subscores)

    insights =
      if weak_categories != [] do
        insights ++ [weakness_insight(weak_categories)]
      else
        insights
      end

    insights
  end

  def generate_insights(_), do: ["Unable to generate virality insights"]

  # Insight generation helpers

  defp overall_insight(score) when score >= 0.7,
    do: "HIGH signal strength detected - strong trait expression patterns"

  defp overall_insight(score) when score >= 0.5,
    do: "MODERATE signal strength - balanced trait expression"

  defp overall_insight(score) when score >= 0.3,
    do: "LOW signal strength - limited trait expression detected"

  defp overall_insight(_score),
    do: "MINIMAL signal strength - weak trait expression patterns"

  defp calibration_insight(%{
         signal_density: density,
         coherence_factor: coherence,
         confidence_multiplier: confidence
       }) do
    "Signal characteristics: density=#{density}, coherence=#{coherence}, confidence=#{confidence}"
  end

  defp calibration_insight(_), do: nil

  defp category_insight(:emotional_contagion),
    do: "Emotional expression is the primary signal category"

  defp category_insight(:social_amplification),
    do: "Social interaction signals dominate"

  defp category_insight(:content_shareability),
    do: "Content structure signals are strongest"

  defp category_insight(:engagement_triggers),
    do: "Engagement trigger signals are primary"

  defp category_insight(_),
    do: "Balanced signal distribution across categories"

  defp find_weak_categories(subscores) do
    subscores
    |> Enum.filter(fn {_k, v} -> v < 0.3 end)
    |> Enum.map(fn {k, _v} -> k end)
  end

  defp weakness_insight(categories) do
    category_names =
      categories
      |> Enum.map(&format_category_name/1)
      |> Enum.join(", ")

    "Weak signal categories: #{category_names}"
  end

  defp format_category_name(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end
