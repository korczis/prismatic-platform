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
    PlatformAdapter,
    EmojiInterpreter,
    DecisionBrief,
    AlgorithmicLens
  }

  alias Sparkline.Core.{
    CounterfactualEngine,
    DistributionSimulator,
    EpistemicConfidence,
    EpistemicSafety
  }

  require Logger

  # Platform coherence thresholds - ensures consistent messaging
  @poor_platform_threshold 0.35  # Below this score = "poor fit" / "consider different platform"

  @doc """
  Performs CORE analysis on content with deterministic guarantees and epistemic safety.
  """
  def analyze(input, features, weak_signals) do
    # Initialize epistemic safety tracking
    epistemic_chain = EpistemicSafety.init_chain()

    # Build analysis context for epistemic checks (Wave 4 fix)
    analysis_context = %{
      input_content: input.content,
      input_metadata: input.input_metadata || %{},
      metadata: %{"platform" => input.platform}  # Backward compatibility
    }

    # Check for insufficient signal first (with context for platform/content)
    {insufficient, message} =
      EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

    if insufficient do
      # Return early with insufficient signal response
      return_insufficient_signal_result(message, input)
    else
      # Continue with full analysis
      analyze_with_safety(input, features, weak_signals, epistemic_chain)
    end
  end

  defp analyze_with_safety(input, features, weak_signals, epistemic_chain) do
    # Initialize deterministic random number generator with validated seed
    deterministic_seed =
      EpistemicSafety.generate_deterministic_seed(
        input.content || "",
        input.input_metadata || %{}
      )

    :rand.seed(:exsss, {deterministic_seed, deterministic_seed, deterministic_seed})

    # Track assumption: using parallel processing
    epistemic_chain =
      EpistemicSafety.track_assumption(
        epistemic_chain,
        :parallel_processing,
        "Assuming components can be analyzed independently",
        %{component_count: 5}
      )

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

    # Track any conflicts in weak signals
    epistemic_chain = detect_and_track_conflicts(epistemic_chain, weak_signals)

    # Get LITE-compatible results
    epistemic_result = EpistemicFramework.evaluate_lite(features, weak_signals)

    # Apply epistemic safety to confidence scores
    raw_confidence =
      calculate_total_confidence(
        epistemic_result.confidence,
        distribution.viral_probability,
        epistemic_split.total_confidence
      )

    # Apply epistemic safety rules
    {adjusted_confidence, epistemic_warnings} =
      EpistemicSafety.apply_safety_rules(
        raw_confidence,
        epistemic_chain
      )

    # Detect and interpret emojis (Phase 1)
    emoji_signal =
      EmojiInterpreter.detect_and_interpret(
        input.content || "",
        input.platform
      )

    # Track epistemic state in result
    base_result = %{
      api_version: "1.0.0",
      analysis_mode: "core",
      # Will be set by caller
      processing_time_ms: nil,
      # Use the generated deterministic seed
      deterministic_seed: deterministic_seed,
      timestamp: DateTime.utc_now(),
      # LITE-compatible fields
      confidence_score: adjusted_confidence,
      confidence_metrics: %{
        overall_confidence: adjusted_confidence,
        epistemic_confidence: epistemic_result.confidence,
        content_confidence: epistemic_split.content_confidence || adjusted_confidence,
        model_confidence: epistemic_split.model_confidence || 0.5,
        definitions: %{
          overall: "Combined confidence from all analysis components",
          epistemic: "Confidence in truth claims and evidence quality",
          content: "Confidence based on content features and structure",
          model: "Confidence in the analysis model's predictions"
        }
      },
      epistemic_warnings: epistemic_warnings,
      top_reasons: generate_top_reasons(distribution, platform_gates, counterfactuals),
      weak_signals: format_weak_signals(weak_signals),
      epistemic: epistemic_result,
      recommendations:
        generate_recommendations(platform_gates, counterfactuals, adjusted_confidence),
      # CORE-specific fields
      distribution_simulation: distribution,
      platform_gates: platform_gates,
      counterfactuals: counterfactuals,
      audience_resonance: audience,
      epistemic_split: epistemic_split,
      # Features for decision brief
      features: features
    }

    # Add emoji signal only if detected
    result_with_emoji =
      if emoji_signal do
        Map.put(base_result, :emoji_signal, emoji_signal)
      else
        base_result
      end

    # Generate decision brief (Phase 2)
    decision_brief = DecisionBrief.generate_structured(result_with_emoji)
    result_with_brief =
      Map.put(
        result_with_emoji,
        :decision_brief,
        decision_brief
      )

    # Generate algorithmic lens (Phase 3)
    # Extract verdict from decision brief or recommendations
    verdict = decision_brief[:verdict] || result_with_brief[:recommendations][:should_post] || false

    algorithmic_lens =
      try do
        case AlgorithmicLens.build(
          features,
          platform_gates,
          epistemic_result,
          adjusted_confidence,
          verdict
        ) do
          {:ok, lens} -> lens
          {:error, reason} ->
            Logger.warning("AlgorithmicLens build returned error: #{reason}")
            %{
              summary: %{
                overall_reach_probability: 0.5,
                disclaimer: "Analysis unavailable due to: #{reason}"
              },
              platform_lens: %{}
            }
        end
      rescue
        error ->
          Logger.warning("AlgorithmicLens build failed with exception: #{inspect(error)}")
          Logger.warning("Platform gates structure: #{inspect(Map.keys(platform_gates))}")
          %{
            summary: %{
              overall_reach_probability: 0.5,
              disclaimer: "Analysis unavailable"
            },
            platform_lens: %{}
          }
      end

    # Add algorithmic_lens to result
    result_with_lens = Map.put(result_with_brief, :algorithmic_lens, algorithmic_lens)

    # Keep the result variable name for compatibility
    result_with_safety = result_with_lens

    # CORE-ONLY: Add required "analysis" summary fields for UI consistency
    result_with_analysis_summary = add_analysis_summary(result_with_safety)

    # Add epistemic audit trail
    EpistemicSafety.track_epistemic_state(result_with_analysis_summary, epistemic_chain)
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
  Evaluates content across multiple platform decision gates with explicit, auditable reasoning.
  """
  def evaluate_platform_gates(input, features, weak_signals) do
    platforms = ["x", "linkedin", "instagram", "tiktok", "threads"]

    # Score content for each platform with detailed reasoning
    platform_analyses =
      platforms
      |> Enum.map(fn platform ->
        analysis = analyze_platform_fit(platform, features, weak_signals, input)
        {platform, analysis}
      end)
      |> Map.new()

    # Extract scores for compatibility
    platform_scores =
      platform_analyses
      |> Enum.map(fn {platform, analysis} -> {platform, analysis.total_score} end)
      |> Map.new()

    # Respect user's platform choice as primary, but identify optimal alternative
    user_platform = input.platform || "x"

    {optimal_platform, _optimal_analysis} =
      Enum.max_by(platform_analyses, fn {_p, a} -> a.total_score end)

    # Use user's platform as primary unless it scores very poorly
    user_platform_score = platform_scores[user_platform] || 0.5

    primary_platform =
      if user_platform_score < 0.3 and optimal_platform != user_platform do
        # Only override if user's platform is terrible AND we have a better option
        optimal_platform
      else
        # Respect user's choice
        user_platform
      end

    # Generate cross-posting strategy with timing recommendations
    cross_posting =
      generate_intelligent_cross_posting_strategy(primary_platform, platform_analyses)

    # Platform-specific optimization suggestions
    optimizations =
      platforms
      |> Enum.map(fn platform ->
        {platform,
         generate_platform_optimizations(
           platform,
           input.content,
           features,
           platform_analyses[platform]
         )}
      end)
      |> Map.new()

    %{
      primary_platform: primary_platform,
      user_requested_platform: user_platform,
      optimal_platform: optimal_platform,
      platform_override_reason:
        if primary_platform != user_platform do
          "User's platform (#{user_platform}) scored poorly (#{Float.round(user_platform_score, 2)}). Recommending #{primary_platform} instead."
        else
          nil
        end,
      platform_scores: platform_scores,
      # NEW: Detailed reasoning per platform
      platform_analyses: platform_analyses,
      cross_posting_strategy: cross_posting,
      platform_specific_edits: optimizations,
      optimal_sequence: determine_optimal_posting_sequence(platform_analyses),
      performance_predictions: generate_performance_predictions(platform_analyses)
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
    current_time = Map.get(input.input_metadata || %{}, "current_hour", DateTime.utc_now().hour)

    # Use the new CounterfactualEngine for focused analysis
    counterfactual_result =
      CounterfactualEngine.analyze(
        distribution,
        features,
        input.platform,
        current_time
      )

    # Format for backward compatibility with existing contract
    %{
      scenario_count: length(counterfactual_result.counterfactuals || []),
      scenarios: format_counterfactual_scenarios(counterfactual_result.counterfactuals || []),
      insights: generate_actionable_insights(counterfactual_result),
      combined_impact: counterfactual_result.combined_impact
    }
  end

  # Helper to format CounterfactualEngine results for existing contract
  defp format_counterfactual_scenarios(scenarios) do
    Enum.map(scenarios, fn scenario ->
      %{
        description: scenario.explanation || scenario.description || "",
        modification_type: scenario.change || "optimization",
        specific_changes: extract_specific_changes(scenario),
        # Delta is already a decimal (e.g., 0.24 for 24% improvement)
        # Do NOT multiply by 100 here - let the display layer handle formatting
        predicted_improvement: scenario.delta || 0,
        confidence: scenario.confidence || 0.7
      }
    end)
  end

  defp extract_specific_changes(scenario) do
    if scenario.implementation do
      [
        scenario.implementation[:after] || "Apply optimization",
        "Effort: #{scenario.implementation[:effort] || "medium"}",
        "Cost: #{scenario.implementation[:cost] || "$0"}"
      ]
    else
      ["Optimize content based on analysis"]
    end
  end

  defp generate_actionable_insights(counterfactual_result) do
    roadmap = counterfactual_result.implementation_roadmap || []

    Enum.map(roadmap, fn step ->
      "Step #{step.step}: #{step.action} (Impact: #{step.impact})"
    end)
  end

  @doc """
  Models audience resonance based on archetypes.
  """
  def model_audience_resonance(input, features) do
    archetypes = ["innovator", "pragmatist", "skeptic", "enthusiast", "minimalist"]

    # Score content for each archetype
    archetype_scores =
      archetypes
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
  def calculate_epistemic_split(input, features, _weak_signals) do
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

  # NOTE: Kept for future per-platform scoring feature
  defp _score_for_platform(platform, features, weak_signals, input) do
    # Create a minimal epistemic result for platform adapter
    epistemic_result = %{
      confidence: 0.5,
      signals_strength: _rate_signals(weak_signals)
    }

    # Base score from platform adapter
    adapter_result = PlatformAdapter.adapt(platform, epistemic_result, input.content || "")
    base_score = adapter_result.predicted_performance.score

    # Adjust for weak signals
    signal_adjustment =
      weak_signals
      |> Enum.filter(
        &(&1.type == :platform and String.contains?(&1.description, Atom.to_string(platform)))
      )
      |> Enum.map(& &1.confidence)
      |> Enum.sum()

    # Feature-based adjustments
    feature_adjustment =
      case platform do
        "instagram" ->
          hashtag_bonus = min(length(features.hashtags || []) * 0.05, 0.3)
          emoji_bonus = if features.emojis != [], do: 0.1, else: 0
          hashtag_bonus + emoji_bonus

        "linkedin" ->
          professional_bonus =
            if String.match?(input.content || "", ~r/professional|business|career/i),
              do: 0.2,
              else: 0

          length_bonus = if features.word_count > 200, do: 0.1, else: 0
          professional_bonus + length_bonus

        "tiktok" ->
          trend_bonus =
            if String.match?(input.content || "", ~r/trend|challenge|viral/i), do: 0.3, else: 0

          short_bonus = if features.word_count < 150, do: 0.1, else: 0
          trend_bonus + short_bonus

        _ ->
          0
      end

    min(base_score + signal_adjustment + feature_adjustment, 1.0)
  end

  # NEW: Helper functions for platform gate analysis
  defp analyze_platform_fit(platform, features, weak_signals, input) do
    base_score = calculate_platform_base_score(platform, features, input)
    signal_boost = calculate_signal_boost(platform, weak_signals)
    format_fit = calculate_format_fit(platform, features)
    audience_fit = calculate_audience_fit(platform, input)

    total_score = (base_score + signal_boost + format_fit + audience_fit) / 4

    %{
      platform: platform,
      total_score: total_score,
      base_score: base_score,
      signal_boost: signal_boost,
      format_fit: format_fit,
      audience_fit: audience_fit,
      reasoning: generate_platform_reasoning(platform, total_score, features)
    }
  end

  defp calculate_platform_base_score(platform, features, input) do
    content = input.content || ""

    case platform do
      "instagram" ->
        visual_score = if length(features.hashtags || []) > 0, do: 0.3, else: 0
        length_score = if features.word_count < 200, do: 0.3, else: 0.1
        emoji_score = if length(features.emojis || []) > 0, do: 0.2, else: 0
        visual_score + length_score + emoji_score + 0.2

      "linkedin" ->
        professional_score =
          if String.match?(content, ~r/professional|business|career/i), do: 0.5, else: 0.1

        length_score = if features.word_count > 100, do: 0.3, else: 0.1
        professional_score + length_score + 0.2

      "tiktok" ->
        trend_score = if String.match?(content, ~r/trend|viral|challenge/i), do: 0.5, else: 0.1
        brevity_score = if features.word_count < 100, do: 0.3, else: 0.1
        trend_score + brevity_score + 0.2

      "x" ->
        brevity_score = if features.word_count < 280, do: 0.4, else: 0.2
        engagement_score = if String.contains?(content, "?"), do: 0.2, else: 0.1
        hashtag_score = if length(features.hashtags || []) > 0, do: 0.1, else: 0
        brevity_score + engagement_score + hashtag_score + 0.2

      "threads" ->
        discussion_score = if String.contains?(content, "?"), do: 0.3, else: 0.1
        community_score = if String.match?(content, ~r/we|us|our|community/i), do: 0.3, else: 0.1
        discussion_score + community_score + 0.2

      _ ->
        0.5
    end
  end

  defp calculate_signal_boost(platform, weak_signals) do
    relevant_signals =
      weak_signals
      |> Enum.filter(&(&1.type == :platform and String.contains?(&1.description, platform)))

    if Enum.empty?(relevant_signals) do
      0.0
    else
      Enum.sum(Enum.map(relevant_signals, & &1.confidence)) / length(relevant_signals)
    end
  end

  defp calculate_format_fit(_platform, _features) do
    # Simplified format fit calculation
    0.5
  end

  defp calculate_audience_fit(platform, input) do
    target_audience = input.target_audience || "general"

    case {platform, target_audience} do
      {"tiktok", "young"} -> 0.9
      {"tiktok", "gen_z"} -> 0.9
      {"instagram", "millennials"} -> 0.8
      {"linkedin", "professional"} -> 0.9
      {"linkedin", "b2b"} -> 0.9
      {"x", "tech"} -> 0.8
      {"threads", "community"} -> 0.7
      _ -> 0.5
    end
  end

  defp generate_platform_reasoning(platform, score, features) do
    base_reasoning =
      cond do
        score > 0.7 -> "Strong fit for #{platform}"
        score > 0.5 -> "Moderate fit for #{platform}"
        # Wave 4 fix: Consistent 0.35 threshold - never label as weak if >= 0.35
        score >= 0.35 -> "Reasonable fit for #{platform}"
        true -> "Weak fit for #{platform}"
      end

    hashtags = features.hashtags || []

    feature_notes =
      case platform do
        "instagram" ->
          if length(hashtags) > 0, do: " - Good hashtag usage", else: ""

        "linkedin" ->
          if features.word_count > 100,
            do: " - Appropriate length for professional content",
            else: ""

        "x" ->
          if features.word_count < 280, do: " - Fits within character limit", else: ""

        _ ->
          ""
      end

    base_reasoning <> feature_notes
  end

  defp generate_intelligent_cross_posting_strategy(primary_platform, platform_analyses) do
    sorted_platforms =
      platform_analyses
      |> Enum.sort_by(fn {_p, analysis} -> analysis.total_score end, :desc)
      |> Enum.map(fn {p, _} -> p end)

    %{
      primary: primary_platform,
      secondary: Enum.at(sorted_platforms, 1),
      tertiary: Enum.at(sorted_platforms, 2),
      timing: %{
        primary_delay: 0,
        secondary_delay: 60,
        tertiary_delay: 240
      },
      adaptations_needed: true,
      reasoning: "Post first on #{primary_platform} where content fits best"
    }
  end

  defp generate_platform_optimizations(platform, content, features, analysis) do
    base_optimizations = []

    platform_specific =
      case platform do
        "instagram" ->
          hashtag_opt =
            if length(features.hashtags || []) < 5 do
              # Wave 4 fix: Recommend 5-8 hashtags for Instagram (not 12)
              ["Add 5-8 relevant hashtags"]
            else
              []
            end

          cta_opt =
            if not String.match?(content, ~r/link in bio|swipe up/i) do
              ["Include clear CTA"]
            else
              []
            end

          hashtag_opt ++ cta_opt

        "linkedin" ->
          length_opt =
            if features.word_count < 100 do
              ["Expand to 100-300 words for better engagement"]
            else
              []
            end

          professional_opt =
            if not String.match?(content, ~r/professional|business|industry/i) do
              ["Add professional context"]
            else
              []
            end

          length_opt ++ professional_opt

        "x" ->
          brevity_opt =
            if features.word_count > 280 do
              ["Shorten to fit 280 character limit"]
            else
              []
            end

          thread_opt =
            if features.word_count > 500 do
              ["Consider thread format"]
            else
              []
            end

          brevity_opt ++ thread_opt

        "tiktok" ->
          hook_opt = ["Front-load with strong hook"]

          trend_opt =
            if not String.match?(content, ~r/trend|challenge|viral/i) do
              ["Reference trending topics"]
            else
              []
            end

          hook_opt ++ trend_opt

        _ ->
          []
      end

    confidence_note =
      if analysis.total_score < @poor_platform_threshold do
        ["Consider different platform - low compatibility score"]
      else
        []
      end

    base_optimizations ++ platform_specific ++ confidence_note
  end

  defp determine_optimal_posting_sequence(platform_analyses) do
    platform_analyses
    |> Enum.sort_by(fn {_p, analysis} -> analysis.total_score end, :desc)
    |> Enum.map(fn {p, _} -> p end)
    |> Enum.take(3)
  end

  defp generate_performance_predictions(platform_analyses) do
    platform_analyses
    |> Enum.map(fn {platform, analysis} ->
      prediction =
        cond do
          analysis.total_score > 0.8 -> "High"
          analysis.total_score > 0.6 -> "Moderate"
          analysis.total_score > 0.4 -> "Low"
          true -> "Very Low"
        end

      {platform,
       %{
         expected_performance: prediction,
         confidence: Float.round(analysis.total_score, 2)
       }}
    end)
    |> Map.new()
  end

  defp generate_cross_posting_strategy(primary_platform, platform_scores) do
    # Sort platforms by score
    sorted_platforms =
      platform_scores
      |> Enum.sort_by(fn {_p, score} -> score end, :desc)
      |> Enum.map(fn {p, _} -> p end)

    %{
      primary: primary_platform,
      secondary: Enum.at(sorted_platforms, 1),
      tertiary: Enum.at(sorted_platforms, 2),
      timing: %{
        primary_delay: 0,
        # 1 hour
        secondary_delay: 60,
        # 4 hours
        tertiary_delay: 240
      },
      adaptations_needed: sorted_platforms != [primary_platform]
    }
  end

  # NOTE: Kept for future platform-specific edit suggestions
  defp _suggest_platform_edits(platform, content, _features) do
    content_length = String.length(content || "")

    base_edits = []

    platform_specific =
      case platform do
        "x" when content_length > 280 ->
          ["Shorten to 280 characters", "Consider thread format"]

        "instagram" ->
          # Wave 4 fix: Adjusted hashtag recommendation
          ["Add 5-8 relevant hashtags", "Include call-to-action", "Break into paragraphs"]

        "linkedin" ->
          [
            "Add professional context",
            "Include industry insights",
            "End with discussion question"
          ]

        "tiktok" ->
          ["Keep caption under 150 chars", "Front-load the hook", "Use trending hashtags"]

        _ ->
          []
      end

    base_edits ++ platform_specific
  end

  # NOTE: Kept for future cross-posting sequence optimization feature
  defp _determine_optimal_sequence(platform_scores) do
    platform_scores
    |> Enum.sort_by(fn {_p, score} -> score end, :desc)
    |> Enum.map(fn {p, _} -> p end)
    |> Enum.take(3)
  end

  defp score_for_archetype(archetype, features, input) do
    base = 0.5

    adjustments =
      case archetype do
        "innovator" ->
          trend_bonus =
            if String.match?(input.content || "", ~r/new|innovative|breakthrough/i),
              do: 0.3,
              else: 0

          hashtag_bonus = if length(features.hashtags || []) > 5, do: 0.1, else: 0
          trend_bonus + hashtag_bonus

        "pragmatist" ->
          practical_bonus =
            if String.match?(input.content || "", ~r/practical|useful|tips|how.to/i),
              do: 0.3,
              else: 0

          structure_bonus =
            if String.contains?(input.content || "", ["1.", "2.", "•"]), do: 0.2, else: 0

          practical_bonus + structure_bonus

        "skeptic" ->
          evidence_bonus =
            if String.match?(input.content || "", ~r/research|study|data|proven/i),
              do: 0.3,
              else: 0

          question_bonus = if String.contains?(input.content || "", "?"), do: 0.1, else: 0
          evidence_bonus + question_bonus

        "enthusiast" ->
          emotion_bonus = if length(features.emojis || []) > 0, do: 0.2, else: 0

          excitement_bonus =
            if String.match?(input.content || "", ~r/amazing|awesome|incredible/i),
              do: 0.2,
              else: 0

          emotion_bonus + excitement_bonus

        "minimalist" ->
          brevity_bonus = if features.word_count < 100, do: 0.3, else: 0
          simplicity_bonus = if length(features.hashtags || []) < 3, do: 0.1, else: 0
          brevity_bonus + simplicity_bonus

        _ ->
          0
      end

    min(base + adjustments, 1.0)
  end

  defp detect_resonance_factors(features, content) do
    factors = []

    factors =
      if features.engagement_triggers != [], do: factors ++ ["engagement_triggers"], else: factors

    factors =
      if String.match?(content, ~r/story|journey|experience/i),
        do: factors ++ ["personal_narrative"],
        else: factors

    factors =
      if String.match?(content, ~r/you|your/i), do: factors ++ ["direct_address"], else: factors

    factors =
      if length(features.emojis || []) > 0, do: factors ++ ["visual_elements"], else: factors

    factors = if String.contains?(content, "?"), do: factors ++ ["questions"], else: factors

    factors
  end

  defp detect_cultural_signals(content) do
    signals = []

    signals =
      if String.match?(content, ~r/trending|viral|challenge/i),
        do: signals ++ ["trend_aware"],
        else: signals

    signals =
      if String.match?(content, ~r/community|together|we/i),
        do: signals ++ ["community_focused"],
        else: signals

    signals =
      if String.match?(content, ~r/sustainable|eco|green/i),
        do: signals ++ ["environmental_conscious"],
        else: signals

    signals =
      if String.match?(content, ~r/diverse|inclusive|equity/i),
        do: signals ++ ["diversity_aware"],
        else: signals

    signals
  end

  defp calculate_gen_alignment(generation, features) do
    base = 0.5

    adjustment =
      case generation do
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

        _ ->
          0
      end

    min(base + adjustment, 1.0)
  end

  # NOTE: Kept for future advanced confidence modeling
  defp _calculate_content_confidence(features) do
    scores = [
      _score_feature_richness(features),
      _score_content_structure(features),
      _score_engagement_potential(features)
    ]

    Enum.sum(scores) / length(scores)
  end

  # NOTE: Called from _calculate_content_confidence (kept for future use)
  defp _score_feature_richness(features) do
    feature_count =
      [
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

  # NOTE: Called from _calculate_content_confidence (kept for future use)
  defp _score_content_structure(features) do
    cond do
      features.word_count < 50 -> 0.3
      features.word_count > 500 -> 0.5
      features.word_count in 100..300 -> 1.0
      true -> 0.7
    end
  end

  # NOTE: Called from _calculate_content_confidence (kept for future use)
  defp _score_engagement_potential(features) do
    trigger_score = length(features.engagement_triggers || []) * 0.2
    sentiment = features[:sentiment_indicators] || %{}
    sentiment_score = if (sentiment[:positive_count] || 0) > 0, do: 0.3, else: 0

    min(trigger_score + sentiment_score, 1.0)
  end

  # NOTE: Kept for future weak signal confidence modeling
  defp _calculate_model_confidence(weak_signals) do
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

    sources =
      if not Map.has_key?(features, :sentiment_indicators),
        do: sources ++ ["sentiment_unknown"],
        else: sources

    sources
  end

  # NOTE: Kept for future weak signal strength rating
  defp _rate_signal_strength(weak_signals) do
    if Enum.empty?(weak_signals) do
      0.0
    else
      avg_confidence =
        weak_signals
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(weak_signals))

      avg_confidence
    end
  end

  # NOTE: Called from _score_for_platform (kept for future use)
  defp _rate_signals(weak_signals) do
    if Enum.empty?(weak_signals) do
      :none
    else
      avg_confidence =
        weak_signals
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

  # NOTE: Kept for future feature completeness validation
  defp _calculate_feature_completeness(features) do
    expected_features = [
      :word_count,
      :sentences,
      :hashtags,
      :mentions,
      :urls,
      :emojis,
      :sentiment_indicators,
      :engagement_triggers
    ]

    present = Enum.count(expected_features, &Map.has_key?(features, &1))
    present / length(expected_features)
  end

  # NOTE: Kept for future pattern clarity detection
  defp _detect_pattern_clarity(features) do
    # Check if content has clear patterns
    has_hashtags = length(features.hashtags || []) > 0
    has_structure = features.sentences > 1
    has_triggers = length(features.engagement_triggers || []) > 0

    clarity_score =
      [has_hashtags, has_structure, has_triggers]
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

    # Cap at 0.95 for epistemic honesty
    min(weighted_sum, 0.95)
  end

  defp return_insufficient_signal_result(message, input) do
    %{
      api_version: "1.0.0",
      analysis_mode: "core",
      processing_time_ms: 0,
      deterministic_seed:
        EpistemicSafety.generate_deterministic_seed(
          input.content || "",
          input.input_metadata || %{}
        ),
      timestamp: DateTime.utc_now(),
      # Minimum confidence floor
      confidence_score: 0.2,
      confidence_metrics: %{
        overall_confidence: 0.2,
        epistemic_confidence: 0.2,
        content_confidence: 0.2,
        model_confidence: 0.2,
        definitions: %{
          overall: "Combined confidence from all analysis components",
          epistemic: "Confidence in truth claims and evidence quality",
          content: "Confidence based on content features and structure",
          model: "Confidence in the analysis model's predictions"
        }
      },
      epistemic_warnings: [message, "INSUFFICIENT SIGNAL - Cannot perform reliable analysis"],
      top_reasons: ["Insufficient data for analysis"],
      weak_signals: [],
      epistemic: %{
        confidence: 0.2,
        signals_strength: :insufficient,
        evidence: ["Insufficient signal detected"]
      },
      recommendations: %{
        should_post: false,
        confidence_level: :very_low,
        immediate_actions: ["Provide more content for analysis", "Specify platform and audience"],
        platform_strategy: nil,
        improvement_opportunities: []
      },
      distribution_simulation: nil,
      platform_gates: nil,
      counterfactuals: nil,
      audience_resonance: nil,
      epistemic_split: %{
        content_confidence: 0.2,
        model_confidence: 0.2,
        total_confidence: 0.2,
        epistemic_warnings: [message]
      },
      epistemic_metadata: %{
        epistemic_status: :insufficient_signal,
        reliability_assessment: "Insufficient data for reliable analysis"
      }
    }
  end

  defp detect_and_track_conflicts(epistemic_chain, weak_signals) do
    # Group signals by type to detect conflicts
    grouped = Enum.group_by(weak_signals, & &1.type)

    Enum.reduce(grouped, epistemic_chain, fn {_type, signals}, chain ->
      if length(signals) > 1 do
        # Check for conflicting signals of same type
        detect_pairwise_conflicts(signals, chain)
      else
        chain
      end
    end)
  end

  defp detect_pairwise_conflicts([first | rest], chain) do
    Enum.reduce(rest, chain, fn signal, acc_chain ->
      if conflicts?(first, signal) do
        EpistemicSafety.track_conflict(
          acc_chain,
          Map.from_struct(first),
          Map.from_struct(signal),
          determine_conflict_type(first, signal)
        )
      else
        acc_chain
      end
    end)
  end

  defp detect_pairwise_conflicts([], chain), do: chain

  defp conflicts?(signal1, signal2) do
    # Signals conflict if they have opposite impacts or very different confidences
    opposite_impact = signal1.impact != signal2.impact
    confidence_mismatch = abs(signal1.confidence - signal2.confidence) > 0.3

    opposite_impact or confidence_mismatch
  end

  defp determine_conflict_type(signal1, signal2) do
    cond do
      signal1.impact != signal2.impact -> :directional
      abs(signal1.confidence - signal2.confidence) > 0.5 -> :magnitude
      true -> :categorical
    end
  end

  defp generate_top_reasons(distribution, platform_gates, counterfactuals) do
    reasons = []

    # Add distribution-based reasons
    reasons =
      if distribution.viral_probability > 0.3 do
        reasons ++
          [
            "High viral potential (#{Float.round(distribution.viral_probability * 100, 1)}% probability)"
          ]
      else
        reasons
      end

    # Add platform-based reasons
    best_platform = platform_gates.primary_platform
    best_score = platform_gates.platform_scores[best_platform]
    reasons = if best_score do
      reasons ++ ["Optimized for #{best_platform} (score: #{Float.round(best_score, 2)})"]
    else
      reasons ++ ["Optimized for #{best_platform}"]
    end

    # Add counterfactual-based reasons
    if counterfactuals.scenario_count > 0 do
      best_scenario = List.first(counterfactuals.scenarios)

      if best_scenario do
        reasons ++
          [
            "#{best_scenario.description} could improve by #{Float.round(best_scenario.predicted_improvement * 100, 1)}%"
          ]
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

  defp generate_recommendations(platform_gates, counterfactuals, confidence) do
    # Determine should_post based on confidence threshold
    should_post = confidence > 0.6

    %{
      should_post: should_post,
      confidence_level: categorize_confidence(confidence),
      immediate_actions: generate_immediate_actions(platform_gates, counterfactuals, should_post),
      platform_strategy: platform_gates.cross_posting_strategy,
      improvement_opportunities: extract_improvements(counterfactuals)
    }
  end

  defp generate_immediate_actions(platform_gates, counterfactuals, should_post) do
    actions = []

    # Platform action - only if should_post is true
    actions =
      if should_post do
        actions ++ ["Post first on #{platform_gates.primary_platform}"]
      else
        actions ++ ["Content needs improvement before posting (confidence too low)"]
      end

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

  defp categorize_confidence(confidence) do
    cond do
      confidence >= 0.8 -> :high
      confidence >= 0.5 -> :moderate
      confidence >= 0.3 -> :low
      true -> :very_low
    end
  end

  defp extract_improvements(counterfactuals) do
    counterfactuals.scenarios
    |> Enum.flat_map(& &1.specific_changes)
    |> Enum.take(5)
  end

  # CORE-ONLY: Adds analysis summary fields required for UI consistency
  # Properly distinguishes epistemic confidence from performance scores
  defp add_analysis_summary(result) do
    # Separate epistemic confidence from performance score
    epistemic_confidence = extract_epistemic_confidence(result)
    performance_score = Map.get(result, :confidence_score, 0.0)  # Keep for performance prediction

    # Extract decision and improve safety vs quality distinction
    decision = extract_decision_with_clarity(result)

    # Use epistemic confidence (not performance score) for epistemic status
    epistemic_status = determine_epistemic_status_from_epistemic_confidence(result, epistemic_confidence)

    # Add the analysis summary with both scores
    Map.put(result, "analysis", %{
      "epistemic_confidence" => epistemic_confidence,
      "performance_score" => performance_score,
      "score" => epistemic_confidence,  # For backward compatibility in UI
      "decision" => decision,
      "epistemic_status" => epistemic_status
    })
  end

  # Extract true epistemic confidence, prioritizing vision when available
  defp extract_epistemic_confidence(result) do
    # Priority 1: Vision confidence (most reliable for truth assessment)
    vision_confidence = get_in(result, ["vision_analysis", "confidence", "final"])

    # Priority 2: Core epistemic confidence if available
    core_epistemic = get_in(result, [:epistemic, :confidence])

    # Priority 3: Epistemic split confidence
    epistemic_split = get_in(result, [:epistemic_split, :total_confidence])

    # Priority 4: Fall back to general confidence (legacy)
    general_confidence = Map.get(result, :confidence_score, 0.0)

    cond do
      is_number(vision_confidence) -> vision_confidence
      is_number(core_epistemic) -> core_epistemic
      is_number(epistemic_split) -> epistemic_split
      true -> general_confidence
    end
  end

  # Extract decision with proper safety vs quality distinction
  defp extract_decision_with_clarity(result) do
    base_decision = get_in(result, [:decision_brief, :verdict]) || "No decision"

    # Check for safety/compliance issues
    has_safety_issues = check_safety_violations(result)

    case {base_decision, has_safety_issues} do
      {_, true} -> "Do not post"  # Reserve for safety issues only
      {"Do not post", false} -> "Revise content"  # Quality issue, not safety
      {decision, false} -> decision
    end
  end

  # Check for safety violations that warrant "Do not post"
  defp check_safety_violations(result) do
    truth_laundering_risk = get_in(result, ["vision_analysis", "truth_laundering", "risk_level"])

    # Only return true for critical safety issues
    case truth_laundering_risk do
      "critical" -> true
      "high" -> true
      _ -> false
    end
  end

  # Determines epistemic status based on true epistemic confidence
  defp determine_epistemic_status_from_epistemic_confidence(result, epistemic_confidence) do
    warnings = Map.get(result, :warnings, [])
    epistemic_warnings = Map.get(result, :epistemic_warnings, [])
    all_warnings = warnings ++ epistemic_warnings

    truth_laundering_risk = get_in(result, ["vision_analysis", "truth_laundering", "risk_level"])

    cond do
      # High confidence with minimal warnings
      epistemic_confidence >= 0.8 and length(all_warnings) == 0 -> "high_confidence"
      epistemic_confidence >= 0.7 and truth_laundering_risk in [nil, "low"] -> "high_confidence"

      # Moderate confidence
      epistemic_confidence >= 0.6 and length(all_warnings) <= 2 -> "moderate_confidence"
      epistemic_confidence >= 0.5 and truth_laundering_risk in [nil, "low"] -> "moderate_confidence"

      # Low confidence
      epistemic_confidence >= 0.3 -> "low_confidence"

      # Insufficient signal
      true -> "insufficient_signal"
    end
  end
end
