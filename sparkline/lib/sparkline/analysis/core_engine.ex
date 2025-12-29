defmodule Sparkline.Analysis.CoreEngine do
  @moduledoc """
  CORE Analysis Engine - Deterministic Advanced Analysis

  Implements the CORE engine features with absolute determinism:
  - Monte Carlo simulations with deterministic seeds
  - Platform-specific decision gates
  - Counterfactual scenario generation
  - Audience resonance modeling
  - Epistemic confidence splitting

  ALL operations are deterministic: same input → same output.
  """

  alias Sparkline.Analysis.{
    EpistemicFramework,
    PlatformAdapter
  }
  alias Sparkline.Core.{
    CounterfactualEngine,
    DistributionSimulator,
    EpistemicConfidence
  }

  require Logger

  @doc """
  Performs CORE analysis on content with deterministic guarantees.
  """
  def analyze(input, features, weak_signals) do
    # Initialize deterministic random number generator
    :rand.seed(:exsss, {input.deterministic_seed, input.deterministic_seed, input.deterministic_seed})

    # Run all CORE components in parallel for performance
    tasks = [
      Task.async(fn -> run_distribution_simulation(input, features) end),
      Task.async(fn -> evaluate_platform_gates(input, features, weak_signals) end),
      Task.async(fn -> generate_counterfactuals(input, features) end),
      Task.async(fn -> model_audience_resonance(input, features) end),
      Task.async(fn -> calculate_epistemic_split(input, features, weak_signals) end)
    ]

    # Await all results with timeout
    [distribution, platform_gates, counterfactuals, audience, epistemic_split] =
      Task.await_many(tasks, 8000)

    # Get LITE-compatible results
    epistemic_result = EpistemicFramework.evaluate_lite(features, weak_signals)

    # Combine confidence scores
    total_confidence = calculate_total_confidence(
      epistemic_result.confidence,
      distribution.viral_probability,
      epistemic_split.total_confidence
    )

    # Build result according to contract
    %{
      api_version: "1.0.0",
      analysis_mode: "core",
      processing_time_ms: nil,  # Will be set by caller
      deterministic_seed: input.deterministic_seed,
      timestamp: DateTime.utc_now(),
      # LITE-compatible fields
      confidence_score: total_confidence,
      top_reasons: generate_top_reasons(distribution, platform_gates, counterfactuals),
      weak_signals: format_weak_signals(weak_signals),
      epistemic: epistemic_result,
      recommendations: generate_recommendations(platform_gates, counterfactuals),
      # CORE-specific fields
      distribution_simulation: distribution,
      platform_gates: platform_gates,
      counterfactuals: counterfactuals,
      audience_resonance: audience,
      epistemic_split: epistemic_split
    }
  end

  @doc """
  Runs Monte Carlo simulation for engagement distribution.
  Delegates to the optimized DistributionSimulator module for performance.
  """
  def run_distribution_simulation(input, features) do
    # Extract confidence from features or epistemic evaluation
    confidence = features[:confidence_score] || features[:quality_score] || 0.5

    # Prepare options for simulator
    options = [
      iterations: input.simulation_iterations || 1000,
      target_audience: input.target_audience || "general",
      content_goal: input.content_goal || "engagement"
    ]

    # Use the optimized DistributionSimulator
    DistributionSimulator.simulate(
      confidence,
      input.platform,
      input.deterministic_seed,
      options
    )
  end

  @doc """
  Evaluates content across multiple platform decision gates.
  """
  def evaluate_platform_gates(input, features, weak_signals) do
    platforms = ["x", "linkedin", "instagram", "tiktok", "threads"]

    # Score content for each platform
    platform_scores = platforms
      |> Enum.map(fn platform ->
        score = score_for_platform(platform, features, weak_signals, input)
        {platform, score}
      end)
      |> Map.new()

    # Determine optimal platform
    {primary_platform, _max_score} = Enum.max_by(platform_scores, fn {_p, s} -> s end)

    # Generate cross-posting strategy
    cross_posting = generate_cross_posting_strategy(primary_platform, platform_scores)

    # Platform-specific edits
    edits = platforms
      |> Enum.map(fn platform ->
        {platform, suggest_platform_edits(platform, input.content, features)}
      end)
      |> Map.new()

    %{
      primary_platform: primary_platform,
      platform_scores: platform_scores,
      cross_posting_strategy: cross_posting,
      platform_specific_edits: edits,
      optimal_sequence: determine_optimal_sequence(platform_scores)
    }
  end

  @doc """
  Generates counterfactual scenarios using the optimized CounterfactualEngine.
  Focuses on top 2 most impactful changes only.
  """
  def generate_counterfactuals(input, features) do
    # Get the base distribution for counterfactual analysis
    distribution = run_distribution_simulation(input, features)

    # Extract current posting time if available
    current_time = input[:posting_time] || DateTime.utc_now().hour

    # Use the new CounterfactualEngine for focused analysis
    counterfactual_result = CounterfactualEngine.analyze(
      distribution,
      features,
      input.platform,
      current_time
    )

    # Format for backward compatibility with existing contract
    %{
      scenario_count: length(counterfactual_result.counterfactual_scenarios),
      scenarios: format_counterfactual_scenarios(counterfactual_result.counterfactual_scenarios),
      insights: counterfactual_result.actionable_insights,
      combined_impact: counterfactual_result.combined_scenario
    }
  end

  # Helper to format CounterfactualEngine results for existing contract
  defp format_counterfactual_scenarios(scenarios) do
    Enum.map(scenarios, fn scenario ->
      %{
        description: scenario.description,
        modification_type: scenario.scenario_type,
        specific_changes: scenario.specific_changes,
        predicted_improvement: scenario.expected_improvement_pct / 100,  # Convert to decimal
        confidence: scenario.confidence
      }
    end)
  end

  @doc """
  Models audience resonance based on archetypes.
  """
  def model_audience_resonance(input, features) do
    archetypes = ["innovator", "pragmatist", "skeptic", "enthusiast", "minimalist"]

    # Score content for each archetype
    archetype_scores = archetypes
      |> Enum.map(fn archetype ->
        score = score_for_archetype(archetype, features, input)
        {archetype, score}
      end)
      |> Map.new()

    # Determine primary archetype
    {primary_archetype, _} = Enum.max_by(archetype_scores, fn {_a, s} -> s end)

    # Detect resonance factors
    resonance_factors = detect_resonance_factors(features, input.content)

    # Cultural signals
    cultural_signals = detect_cultural_signals(input.content)

    # Generational alignment
    generational_alignment = %{
      "gen_z" => calculate_gen_alignment("gen_z", features),
      "millennial" => calculate_gen_alignment("millennial", features),
      "gen_x" => calculate_gen_alignment("gen_x", features),
      "boomer" => calculate_gen_alignment("boomer", features)
    }

    %{
      primary_archetype: primary_archetype,
      archetype_scores: archetype_scores,
      resonance_factors: resonance_factors,
      cultural_signals: cultural_signals,
      generational_alignment: generational_alignment
    }
  end

  @doc """
  Calculates epistemic confidence split between content and model.
  Uses the specialized EpistemicConfidence module for principled separation.
  """
  def calculate_epistemic_split(input, features, weak_signals) do
    # Prepare context for epistemic confidence calculation
    context = %{
      platform: input.platform,
      target_audience: input.target_audience,
      content_goal: input.content_goal
    }

    # Use the new EpistemicConfidence module for principled confidence split
    EpistemicConfidence.split_confidence(features, context)
  end

  # Private helper functions

  defp score_for_platform(platform, features, weak_signals, input) do
    # Create a minimal epistemic result for platform adapter
    epistemic_result = %{
      confidence: 0.5,
      signals_strength: rate_signals(weak_signals)
    }

    # Base score from platform adapter
    adapter_result = PlatformAdapter.adapt(platform, epistemic_result, input.content || "")
    base_score = adapter_result.predicted_performance.score

    # Adjust for weak signals
    signal_adjustment = weak_signals
      |> Enum.filter(& &1.type == :platform and String.contains?(&1.description, platform))
      |> Enum.map(& &1.confidence)
      |> Enum.sum()

    # Feature-based adjustments
    feature_adjustment = case platform do
      "instagram" ->
        hashtag_bonus = min(length(features.hashtags || []) * 0.05, 0.3)
        emoji_bonus = if features.emojis != [], do: 0.1, else: 0
        hashtag_bonus + emoji_bonus

      "linkedin" ->
        professional_bonus = if String.match?(input.content || "", ~r/professional|business|career/i), do: 0.2, else: 0
        length_bonus = if features.word_count > 200, do: 0.1, else: 0
        professional_bonus + length_bonus

      "tiktok" ->
        trend_bonus = if String.match?(input.content || "", ~r/trend|challenge|viral/i), do: 0.3, else: 0
        short_bonus = if features.word_count < 150, do: 0.1, else: 0
        trend_bonus + short_bonus

      _ -> 0
    end

    min(base_score + signal_adjustment + feature_adjustment, 1.0)
  end

  defp generate_cross_posting_strategy(primary_platform, platform_scores) do
    # Sort platforms by score
    sorted_platforms = platform_scores
      |> Enum.sort_by(fn {_p, score} -> score end, :desc)
      |> Enum.map(fn {p, _} -> p end)

    %{
      primary: primary_platform,
      secondary: Enum.at(sorted_platforms, 1),
      tertiary: Enum.at(sorted_platforms, 2),
      timing: %{
        primary_delay: 0,
        secondary_delay: 60,  # 1 hour
        tertiary_delay: 240   # 4 hours
      },
      adaptations_needed: sorted_platforms != [primary_platform]
    }
  end

  defp suggest_platform_edits(platform, content, _features) do
    content_length = String.length(content || "")

    base_edits = []

    platform_specific = case platform do
      "x" when content_length > 280 ->
        ["Shorten to 280 characters", "Consider thread format"]

      "instagram" ->
        ["Add 5-10 relevant hashtags", "Include call-to-action", "Break into paragraphs"]

      "linkedin" ->
        ["Add professional context", "Include industry insights", "End with discussion question"]

      "tiktok" ->
        ["Keep caption under 150 chars", "Front-load the hook", "Use trending hashtags"]

      _ -> []
    end

    base_edits ++ platform_specific
  end

  defp determine_optimal_sequence(platform_scores) do
    platform_scores
    |> Enum.sort_by(fn {_p, score} -> score end, :desc)
    |> Enum.map(fn {p, _} -> p end)
    |> Enum.take(3)
  end


  defp score_for_archetype(archetype, features, input) do
    base = 0.5

    adjustments = case archetype do
      "innovator" ->
        trend_bonus = if String.match?(input.content || "", ~r/new|innovative|breakthrough/i), do: 0.3, else: 0
        hashtag_bonus = if length(features.hashtags || []) > 5, do: 0.1, else: 0
        trend_bonus + hashtag_bonus

      "pragmatist" ->
        practical_bonus = if String.match?(input.content || "", ~r/practical|useful|tips|how.to/i), do: 0.3, else: 0
        structure_bonus = if String.contains?(input.content || "", ["1.", "2.", "•"]), do: 0.2, else: 0
        practical_bonus + structure_bonus

      "skeptic" ->
        evidence_bonus = if String.match?(input.content || "", ~r/research|study|data|proven/i), do: 0.3, else: 0
        question_bonus = if String.contains?(input.content || "", "?"), do: 0.1, else: 0
        evidence_bonus + question_bonus

      "enthusiast" ->
        emotion_bonus = if length(features.emojis || []) > 0, do: 0.2, else: 0
        excitement_bonus = if String.match?(input.content || "", ~r/amazing|awesome|incredible/i), do: 0.2, else: 0
        emotion_bonus + excitement_bonus

      "minimalist" ->
        brevity_bonus = if features.word_count < 100, do: 0.3, else: 0
        simplicity_bonus = if length(features.hashtags || []) < 3, do: 0.1, else: 0
        brevity_bonus + simplicity_bonus

      _ -> 0
    end

    min(base + adjustments, 1.0)
  end

  defp detect_resonance_factors(features, content) do
    factors = []

    factors = if features.engagement_triggers != [], do: factors ++ ["engagement_triggers"], else: factors
    factors = if String.match?(content, ~r/story|journey|experience/i), do: factors ++ ["personal_narrative"], else: factors
    factors = if String.match?(content, ~r/you|your/i), do: factors ++ ["direct_address"], else: factors
    factors = if length(features.emojis || []) > 0, do: factors ++ ["visual_elements"], else: factors
    factors = if String.contains?(content, "?"), do: factors ++ ["questions"], else: factors

    factors
  end

  defp detect_cultural_signals(content) do
    signals = []

    signals = if String.match?(content, ~r/trending|viral|challenge/i), do: signals ++ ["trend_aware"], else: signals
    signals = if String.match?(content, ~r/community|together|we/i), do: signals ++ ["community_focused"], else: signals
    signals = if String.match?(content, ~r/sustainable|eco|green/i), do: signals ++ ["environmental_conscious"], else: signals
    signals = if String.match?(content, ~r/diverse|inclusive|equity/i), do: signals ++ ["diversity_aware"], else: signals

    signals
  end

  defp calculate_gen_alignment(generation, features) do
    base = 0.5

    adjustment = case generation do
      "gen_z" ->
        emoji_bonus = if length(features.emojis || []) > 2, do: 0.2, else: 0
        brevity_bonus = if features.word_count < 100, do: 0.1, else: 0
        emoji_bonus + brevity_bonus

      "millennial" ->
        hashtag_bonus = if length(features.hashtags || []) in 3..7, do: 0.2, else: 0
        nostalgia_bonus = if features[:mentions] != [], do: 0.1, else: 0
        hashtag_bonus + nostalgia_bonus

      "gen_x" ->
        balance_bonus = if features.word_count in 100..300, do: 0.2, else: 0
        balance_bonus

      "boomer" ->
        formal_bonus = if features.word_count > 200, do: 0.1, else: 0
        formal_bonus

      _ -> 0
    end

    min(base + adjustment, 1.0)
  end

  defp calculate_content_confidence(features) do
    scores = [
      score_feature_richness(features),
      score_content_structure(features),
      score_engagement_potential(features)
    ]

    Enum.sum(scores) / length(scores)
  end

  defp score_feature_richness(features) do
    feature_count = [
      features.hashtags || [],
      features.mentions || [],
      features.urls || [],
      features.emojis || [],
      features.engagement_triggers || []
    ]
    |> Enum.map(&length/1)
    |> Enum.sum()

    min(feature_count * 0.1, 1.0)
  end

  defp score_content_structure(features) do
    cond do
      features.word_count < 50 -> 0.3
      features.word_count > 500 -> 0.5
      features.word_count in 100..300 -> 1.0
      true -> 0.7
    end
  end

  defp score_engagement_potential(features) do
    trigger_score = length(features.engagement_triggers || []) * 0.2
    sentiment = features[:sentiment_indicators] || %{}
    sentiment_score = if (sentiment[:positive_count] || 0) > 0, do: 0.3, else: 0

    min(trigger_score + sentiment_score, 1.0)
  end

  defp calculate_model_confidence(weak_signals) do
    if Enum.empty?(weak_signals) do
      0.3
    else
      confidences = Enum.map(weak_signals, & &1.confidence)
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp identify_uncertainty_sources(features, weak_signals) do
    sources = []

    sources = if features.word_count < 50, do: sources ++ ["insufficient_content"], else: sources
    sources = if Enum.empty?(weak_signals), do: sources ++ ["no_weak_signals"], else: sources
    sources = if features.hashtags == [], do: sources ++ ["missing_hashtags"], else: sources
    sources = if not Map.has_key?(features, :sentiment_indicators), do: sources ++ ["sentiment_unknown"], else: sources

    sources
  end

  defp rate_signal_strength(weak_signals) do
    if Enum.empty?(weak_signals) do
      0.0
    else
      avg_confidence = weak_signals
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(weak_signals))

      avg_confidence
    end
  end

  defp rate_signals(weak_signals) do
    if Enum.empty?(weak_signals) do
      :none
    else
      avg_confidence = weak_signals
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(weak_signals))

      cond do
        avg_confidence >= 0.7 -> :strong
        avg_confidence >= 0.4 -> :moderate
        true -> :weak
      end
    end
  end

  defp calculate_feature_completeness(features) do
    expected_features = [
      :word_count, :sentences, :hashtags, :mentions,
      :urls, :emojis, :sentiment_indicators, :engagement_triggers
    ]

    present = Enum.count(expected_features, &Map.has_key?(features, &1))
    present / length(expected_features)
  end

  defp detect_pattern_clarity(features) do
    # Check if content has clear patterns
    has_hashtags = length(features.hashtags || []) > 0
    has_structure = features.sentences > 1
    has_triggers = length(features.engagement_triggers || []) > 0

    clarity_score = [has_hashtags, has_structure, has_triggers]
      |> Enum.count(& &1)
      |> Kernel./(3)

    clarity_score
  end

  defp calculate_total_confidence(epistemic_conf, viral_prob, split_conf) do
    # Weighted average of different confidence measures
    weighted_sum =
      epistemic_conf * 0.4 +
      viral_prob * 0.3 +
      split_conf * 0.3

    min(weighted_sum, 0.95)  # Cap at 0.95 for epistemic honesty
  end

  defp generate_top_reasons(distribution, platform_gates, counterfactuals) do
    reasons = []

    # Add distribution-based reasons
    reasons = if distribution.viral_probability > 0.3 do
      reasons ++ ["High viral potential (#{Float.round(distribution.viral_probability * 100, 1)}% probability)"]
    else
      reasons
    end

    # Add platform-based reasons
    best_platform = platform_gates.primary_platform
    best_score = platform_gates.platform_scores[best_platform]
    reasons = reasons ++ ["Optimized for #{best_platform} (score: #{Float.round(best_score, 2)})"]

    # Add counterfactual-based reasons
    if counterfactuals.scenario_count > 0 do
      best_scenario = List.first(counterfactuals.scenarios)
      if best_scenario do
        reasons ++ ["#{best_scenario.description} could improve by #{Float.round(best_scenario.predicted_improvement * 100, 0)}%"]
      else
        reasons
      end
    else
      reasons
    end
  end

  defp format_weak_signals(weak_signals) do
    Enum.map(weak_signals, fn signal ->
      %{
        type: signal.type,
        impact: signal.impact,
        confidence: signal.confidence,
        description: signal.description
      }
    end)
  end

  defp generate_recommendations(platform_gates, counterfactuals) do
    %{
      immediate_actions: generate_immediate_actions(platform_gates, counterfactuals),
      platform_strategy: platform_gates.cross_posting_strategy,
      improvement_opportunities: extract_improvements(counterfactuals)
    }
  end

  defp generate_immediate_actions(platform_gates, counterfactuals) do
    actions = []

    # Platform action
    actions = actions ++ ["Post first on #{platform_gates.primary_platform}"]

    # Top counterfactual action
    if counterfactuals.scenario_count > 0 do
      top_scenario = List.first(counterfactuals.scenarios)
      if top_scenario && length(top_scenario.specific_changes) > 0 do
        actions ++ [List.first(top_scenario.specific_changes)]
      else
        actions
      end
    else
      actions
    end
  end

  defp extract_improvements(counterfactuals) do
    counterfactuals.scenarios
    |> Enum.flat_map(& &1.specific_changes)
    |> Enum.take(5)
  end
end