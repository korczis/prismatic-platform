defmodule Sparkline.Analysis.ViralityScorer do
  @moduledoc """
  Scores viral potential based on modality expressions from trait profiles.

  Converts PrismaticModalities.Manager output into virality subscores and
  overall viral potential score. Uses the MVP modality registry to map
  modules to scoring categories.
  """

  require Logger

  # Canonical MVP modality registry - maps module to atom
  @mvp_modalities %{
    PrismaticModalities.SocialInteraction.SocialInitiationStyle => :social_initiation,
    PrismaticModalities.SocialInteraction.SocialInfluenceTactics => :influence_tactics,
    PrismaticModalities.SocialInteraction.GroupContributionStyle => :group_contribution,
    PrismaticModalities.SocialInteraction.TrustBuildingApproach => :trust_building,
    PrismaticModalities.TaskAchievement.RecognitionSeeking => :recognition_seeking,
    PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay => :energy_display,
    PrismaticModalities.EmotionalExpression.EmotionalAuthenticity => :emotional_authenticity,
    PrismaticModalities.EmotionalExpression.EmotionalContagionSusceptibility => :emotional_contagion,
    PrismaticModalities.EmotionalExpression.JoyExpressionIntensity => :joy_expression,
    PrismaticModalities.EmotionalExpression.SurpriseReactionPatterns => :surprise_reactions,
    PrismaticModalities.VerbalCommunication.NarrativeConstruction => :storytelling,
    PrismaticModalities.TaskAchievement.SuccessCelebrationStyle => :success_celebration,
    PrismaticModalities.VerbalCommunication.HumorIntegration => :humor,
    PrismaticModalities.VerbalCommunication.QuestionFormulation => :question_formulation,
    PrismaticModalities.CognitiveExpression.AlternativeConsideration => :alternative_consideration,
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

  # Virality category weights for each modality
  @modality_categories %{
    # Emotional Contagion (highest weight for virality)
    emotional_contagion: %{category: :emotional_contagion, weight: 1.0},
    emotional_authenticity: %{category: :emotional_contagion, weight: 0.9},
    joy_expression: %{category: :emotional_contagion, weight: 0.85},
    surprise_reactions: %{category: :emotional_contagion, weight: 0.8},
    energy_display: %{category: :emotional_contagion, weight: 0.75},

    # Social Amplification
    social_initiation: %{category: :social_amplification, weight: 0.9},
    influence_tactics: %{category: :social_amplification, weight: 0.95},
    group_contribution: %{category: :social_amplification, weight: 0.7},
    trust_building: %{category: :social_amplification, weight: 0.65},
    recognition_seeking: %{category: :social_amplification, weight: 0.8},

    # Content Shareability
    storytelling: %{category: :content_shareability, weight: 0.95},
    humor: %{category: :content_shareability, weight: 0.9},
    wisdom_expression: %{category: :content_shareability, weight: 0.75},
    teaching_approach: %{category: :content_shareability, weight: 0.7},
    metaphor_usage: %{category: :content_shareability, weight: 0.8},

    # Engagement Triggers
    question_formulation: %{category: :engagement_triggers, weight: 0.85},
    alternative_consideration: %{category: :engagement_triggers, weight: 0.7},
    problem_reframing: %{category: :engagement_triggers, weight: 0.75},
    competition_engagement: %{category: :engagement_triggers, weight: 0.8},
    creative_risk_taking: %{category: :engagement_triggers, weight: 0.85},

    # Supporting modalities (lower weight)
    confidence_expression: %{category: :supporting, weight: 0.6},
    expertise_demonstration: %{category: :supporting, weight: 0.65},
    risk_assessment: %{category: :supporting, weight: 0.5},
    stress_expression: %{category: :supporting, weight: 0.4},
    resilience_display: %{category: :supporting, weight: 0.55},
    success_celebration: %{category: :supporting, weight: 0.7},
    original_ideas: %{category: :supporting, weight: 0.75}
  }

  @doc """
  Scores viral potential based on modality expressions.

  Takes the output from PrismaticModalities.Manager.from_traits/2 and
  calculates virality subscores and overall viral potential.
  """
  @spec score(map()) :: map()
  def score(modality_expressions) when is_map(modality_expressions) do
    # Convert module keys to atom keys using our registry
    normalized = normalize_modality_expressions(modality_expressions)

    # Calculate subscores for each virality category
    emotional_score = calculate_category_score(normalized, :emotional_contagion)
    social_score = calculate_category_score(normalized, :social_amplification)
    shareability_score = calculate_category_score(normalized, :content_shareability)
    engagement_score = calculate_category_score(normalized, :engagement_triggers)

    # Calculate overall viral potential with adaptive weighting
    {overall_score, weights_used} = calculate_overall_score(%{
      emotional_contagion: emotional_score,
      social_amplification: social_score,
      content_shareability: shareability_score,
      engagement_triggers: engagement_score
    })

    %{
      viral_potential: Float.round(overall_score, 3),
      subscores: %{
        emotional_contagion: Float.round(emotional_score, 3),
        social_amplification: Float.round(social_score, 3),
        content_shareability: Float.round(shareability_score, 3),
        engagement_triggers: Float.round(engagement_score, 3)
      },
      modality_scores: normalized,
      active_modalities: count_active_modalities(normalized),
      dominant_category: find_dominant_category(%{
        emotional_contagion: emotional_score,
        social_amplification: social_score,
        content_shareability: shareability_score,
        engagement_triggers: engagement_score
      }),
      weights_applied: weights_used,
      confidence: calculate_confidence(normalized),
      _version: "1.0.0"
    }
  end

  @doc """
  Generates virality insights based on scores.
  """
  @spec generate_insights(map()) :: list(String.t())
  def generate_insights(virality_result) do
    insights = []

    # Overall potential insight
    insights = insights ++ [overall_insight(virality_result.viral_potential)]

    # Dominant category insight
    insights = insights ++ [category_insight(virality_result.dominant_category)]

    # Weakness insights
    weak_categories = find_weak_categories(virality_result.subscores)
    insights = if length(weak_categories) > 0 do
      insights ++ [weakness_insight(weak_categories)]
    else
      insights
    end

    # Top modalities driving virality
    top_modalities = virality_result.modality_scores
    |> Enum.sort_by(fn {_k, v} -> v end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {k, _v} -> k end)

    insights ++ [modality_insight(top_modalities)]
  end

  # Private functions

  defp normalize_modality_expressions(expressions) do
    expressions
    |> Enum.reduce(%{}, fn
      # Handle atom keys with float values directly (for testing)
      {key, value}, acc when is_atom(key) and is_number(value) ->
        Map.put(acc, key, Float.round(value, 3))

      # Handle module keys with state maps (production from PrismaticModalities.Manager)
      {module, state}, acc when is_atom(module) ->
        case Map.get(@mvp_modalities, module) do
          nil ->
            # Unknown module, log and skip
            Logger.debug("Skipping unknown modality module: #{inspect(module)}")
            acc

          atom_key ->
            # Extract expression_level from state
            expression_level = case state do
              %{expression_level: level} when is_number(level) -> level
              _ -> 0.0
            end

            Map.put(acc, atom_key, Float.round(expression_level, 3))
        end

      # Skip any other formats
      _, acc ->
        acc
    end)
  end

  defp calculate_category_score(modality_scores, category) do
    # Find all modalities in this category
    category_modalities = @modality_categories
    |> Enum.filter(fn {_k, v} -> v.category == category end)

    if Enum.empty?(category_modalities) do
      0.0
    else
      # Calculate weighted average, adjusting for missing modalities
      {weighted_sum, total_weight} = category_modalities
      |> Enum.reduce({0.0, 0.0}, fn {modality_atom, config}, {sum, weight} ->
        score = Map.get(modality_scores, modality_atom, 0.0)
        {sum + score * config.weight, weight + config.weight}
      end)

      if total_weight > 0 do
        weighted_sum / total_weight
      else
        0.0
      end
    end
  end

  defp calculate_overall_score(subscores) do
    # Count non-zero categories
    active_categories = subscores
    |> Enum.filter(fn {_k, v} -> v > 0.1 end)
    |> Enum.count()

    # Adaptive weighting based on which categories are active
    weights = case active_categories do
      4 ->
        # All categories active - balanced weights
        %{
          emotional_contagion: 0.35,
          social_amplification: 0.25,
          content_shareability: 0.25,
          engagement_triggers: 0.15
        }
      3 ->
        # Three categories - adjust weights
        reweight_for_missing(subscores, 3)
      2 ->
        # Two categories - focus on what's available
        reweight_for_missing(subscores, 2)
      1 ->
        # Single category - full weight
        reweight_for_missing(subscores, 1)
      _ ->
        # No active categories
        %{
          emotional_contagion: 0.25,
          social_amplification: 0.25,
          content_shareability: 0.25,
          engagement_triggers: 0.25
        }
    end

    score = subscores
    |> Enum.reduce(0.0, fn {category, value}, acc ->
      weight = Map.get(weights, category, 0.25)
      acc + value * weight
    end)

    {score, weights}
  end

  defp reweight_for_missing(subscores, _active_count) do
    # Identify active categories (score > 0.1)
    active = subscores
    |> Enum.filter(fn {_k, v} -> v > 0.1 end)
    |> Enum.map(fn {k, _v} -> k end)

    # Base weights for active categories
    base_weights = %{
      emotional_contagion: 0.4,
      social_amplification: 0.3,
      content_shareability: 0.2,
      engagement_triggers: 0.1
    }

    # Normalize weights for only active categories
    active_weights = active
    |> Enum.map(fn cat -> {cat, Map.get(base_weights, cat, 0.25)} end)
    |> Map.new()

    total = active_weights |> Map.values() |> Enum.sum()

    if total > 0 do
      active_weights
      |> Enum.map(fn {k, v} -> {k, v / total} end)
      |> Map.new()
      |> then(fn normalized ->
        # Fill in zeros for inactive categories
        Map.merge(
          %{
            emotional_contagion: 0.0,
            social_amplification: 0.0,
            content_shareability: 0.0,
            engagement_triggers: 0.0
          },
          normalized
        )
      end)
    else
      # Fallback to equal weights
      %{
        emotional_contagion: 0.25,
        social_amplification: 0.25,
        content_shareability: 0.25,
        engagement_triggers: 0.25
      }
    end
  end

  defp count_active_modalities(modality_scores) do
    modality_scores
    |> Enum.count(fn {_k, v} -> v > 0.3 end)
  end

  defp find_dominant_category(subscores) do
    subscores
    |> Enum.max_by(fn {_k, v} -> v end)
    |> elem(0)
  end

  defp calculate_confidence(modality_scores) do
    # Confidence based on number and strength of active modalities
    active_count = count_active_modalities(modality_scores)
    avg_strength = if map_size(modality_scores) > 0 do
      Map.values(modality_scores) |> Enum.sum() |> Kernel./(map_size(modality_scores))
    else
      0.0
    end

    # More active modalities = higher confidence
    count_factor = min(active_count / 10, 1.0) * 0.5
    strength_factor = avg_strength * 0.5

    Float.round(count_factor + strength_factor, 3)
  end

  defp find_weak_categories(subscores) do
    subscores
    |> Enum.filter(fn {_k, v} -> v < 0.3 end)
    |> Enum.map(fn {k, _v} -> k end)
  end

  defp overall_insight(score) when score >= 0.7,
    do: "HIGH viral potential - content exhibits strong viral characteristics"
  defp overall_insight(score) when score >= 0.5,
    do: "MODERATE viral potential - content has good shareability factors"
  defp overall_insight(score) when score >= 0.3,
    do: "LOW viral potential - limited viral characteristics present"
  defp overall_insight(_score),
    do: "MINIMAL viral potential - content lacks viral drivers"

  defp category_insight(:emotional_contagion),
    do: "Emotional resonance is the primary viral driver"
  defp category_insight(:social_amplification),
    do: "Social network effects drive shareability"
  defp category_insight(:content_shareability),
    do: "Content structure optimized for sharing"
  defp category_insight(:engagement_triggers),
    do: "Interactive elements encourage engagement"
  defp category_insight(_),
    do: "Balanced viral characteristics across categories"

  defp weakness_insight(categories) do
    category_names = categories
    |> Enum.map(&format_category_name/1)
    |> Enum.join(", ")

    "Improvement opportunities in: #{category_names}"
  end

  defp modality_insight(modalities) when length(modalities) > 0 do
    modality_names = modalities
    |> Enum.map(&format_modality_name/1)
    |> Enum.join(", ")

    "Top viral drivers: #{modality_names}"
  end
  defp modality_insight(_), do: "Limited modality activation detected"

  defp format_category_name(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_modality_name(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
  end
end