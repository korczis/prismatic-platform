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
    EmojiInterpreter,
    DecisionBrief,
    AlgorithmicLens
  }

  alias Sparkline.Analysis.{TraitProfileBuilder, ViralityScorer}

  alias Sparkline.Core.{
    CounterfactualEngine,
    DistributionSimulator,
    EpistemicConfidence,
    EpistemicSafety,
    PlatformGates,
    PlatformLimits
  }

  require Logger

  # Platform coherence thresholds - ensures consistent messaging
  # Below this score = "poor fit" / "consider different platform"
  @poor_platform_threshold 0.35

  @doc """
  Performs CORE analysis on content with deterministic guarantees and epistemic safety.
  """
  def analyze(input, features, weak_signals) do
    # Initialize epistemic safety tracking
    epistemic_chain = EpistemicSafety.init_chain()

    # Safely extract input fields with defaults
    content = Map.get(input, :content, "")
    platform = PlatformLimits.normalize_platform(Map.get(input, :platform, "x"))
    input_metadata = Map.get(input, :input_metadata, %{})

    # Build analysis context for epistemic checks (Wave 4 fix)
    analysis_context = %{
      input_content: content,
      input_metadata: input_metadata,
      # Backward compatibility
      metadata: %{"platform" => platform}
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
    # Safely extract input fields with defaults
    content = Map.get(input, :content, "")
    input_metadata = Map.get(input, :input_metadata, %{})

    # Initialize deterministic random number generator with validated seed
    deterministic_seed =
      EpistemicSafety.generate_deterministic_seed(
        content,
        input_metadata
      )

    :rand.seed(:exsss, {deterministic_seed, deterministic_seed, deterministic_seed})

    # Create normalized input map with all required fields
    normalized_input =
      Map.merge(
        %{
          content: content,
          platform: PlatformLimits.normalize_platform(Map.get(input, :platform, "x")),
          input_metadata: input_metadata,
          deterministic_seed: deterministic_seed,
          target_audience: Map.get(input, :target_audience, "general"),
          content_goal: Map.get(input, :content_goal, "engagement"),
          simulation_iterations: Map.get(input, :simulation_iterations, 1000)
        },
        input
      )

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
      Task.async(fn -> run_distribution_simulation(normalized_input, features) end),
      Task.async(fn -> evaluate_platform_gates(normalized_input, features, weak_signals) end),
      Task.async(fn -> generate_counterfactuals(normalized_input, features) end),
      Task.async(fn -> model_audience_resonance(normalized_input, features) end),
      Task.async(fn -> calculate_epistemic_split(normalized_input, features, weak_signals) end),
      Task.async(fn -> run_trait_analysis(features, weak_signals, input_metadata) end)
    ]

    # Await all results with timeout
    [distribution, platform_gates, counterfactuals, audience, epistemic_split, trait_analysis] =
      Task.await_many(tasks, 8000)

    # REAL GATES INTEGRATION: Evaluate platform decision gates using simulation results
    # Safe evaluation with error handling for backward compatibility
    real_platform_gates =
      try do
        # Extract follower count from metadata, default to 1000
        # FIX: Access struct fields directly instead of using get_in
        metadata = Map.get(input, :input_metadata, %{})
        follower_count = Map.get(metadata, "follower_count", 1000)

        # BRAVO FIX: Transform distribution result to match PlatformGates expected format
        # DistributionSimulator returns different field names than what PlatformGates expects
        gates_input = %{
          viral_probability: distribution.viral_probability,
          estimated_engagement: get_in(distribution, [:engagement_distribution, :p50]) || 0,
          confidence_score: get_in(distribution, [:confidence_factors, :base_confidence]) || 0.5,
          peak_hour: get_in(distribution, [:peak_performance_window, :hour]) || 14,
          early_performance: %{
            hour_1: get_in(distribution, [:early_hours_performance, :hour_1, :engagement]) || 0,
            hour_6: get_in(distribution, [:early_hours_performance, :hour_6, :engagement]) || 0
          }
        }

        # Call PlatformGates with properly formatted input
        gates_result =
          PlatformGates.evaluate_gates(
            gates_input,
            follower_count: follower_count
          )

        gates_result
      rescue
        error ->
          Logger.warning(
            "PlatformGates.evaluate_gates failed: #{inspect(error)}. Using nil for backward compatibility."
          )

          nil
      end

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
        normalized_input.content,
        normalized_input.platform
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
      # LEGACY (preserved for backward compatibility)
      platform_gates: platform_gates,
      # NEW REAL gates from PlatformGates module
      platform_decision_gates: real_platform_gates,
      counterfactuals: counterfactuals,
      audience_resonance: audience,
      epistemic_split: epistemic_split,
      # Trait-based virality analysis
      trait_analysis: trait_analysis,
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
    verdict =
      decision_brief[:verdict] || result_with_brief[:recommendations][:should_post] || false

    # DUAL STRUCTURE: Use real_platform_gates if available, fall back to legacy
    gates_for_lens =
      if real_platform_gates != nil do
        # Transform real gates to match expected structure for AlgorithmicLens
        # The real gates have platforms.{x/linkedin/etc} with gate_pass_probability
        platform_scores =
          real_platform_gates
          |> Map.get(:platforms, %{})
          |> Enum.map(fn {platform, data} ->
            # Use gate_pass_probability as the score
            {Atom.to_string(platform), Map.get(data, :gate_pass_probability, 0.0)}
          end)
          |> Map.new()

        # Build structure matching legacy format
        %{
          platform_scores: platform_scores,
          primary_platform: get_in(real_platform_gates, [:summary, :best_platform]) || "x",
          optimal_platform: get_in(real_platform_gates, [:summary, :best_platform]) || "x"
        }
      else
        # Fall back to legacy gates
        platform_gates
      end

    algorithmic_lens =
      try do
        case AlgorithmicLens.build(
               features,
               gates_for_lens,
               epistemic_result,
               adjusted_confidence,
               verdict
             ) do
          {:ok, lens} ->
            lens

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
    confidence = features[:confidence_score] || Map.get(features, :quality_score, 0.5)

    # Safely access input fields with defaults
    platform = Map.get(input, :platform, "x")
    simulation_iterations = Map.get(input, :simulation_iterations, 1000)
    target_audience = Map.get(input, :target_audience, "general")
    content_goal = Map.get(input, :content_goal, "engagement")
    deterministic_seed = Map.get(input, :deterministic_seed, nil)

    # Prepare options for simulator
    options = [
      iterations: simulation_iterations,
      target_audience: target_audience,
      content_goal: content_goal
    ]

    # Use the optimized DistributionSimulator
    DistributionSimulator.simulate(
      confidence,
      platform,
      deterministic_seed,
      options
    )
  end

  @doc """
  Evaluates content across multiple platform decision gates with explicit, auditable reasoning.
  """
  def evaluate_platform_gates(input, features, weak_signals) do
    platforms = ["x", "linkedin", "instagram", "tiktok", "facebook"]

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
      scenario_count: Enum.count(counterfactual_result.counterfactuals || []),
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

  @doc """
  Runs trait-based virality analysis using PrismaticModalities integration.
  Returns nil gracefully if PrismaticModalities is not available.
  """
  def run_trait_analysis(features, weak_signals, metadata \\ %{}) do
    try do
      # Check for vision traits from metadata
      vision_traits = Map.get(metadata, "vision_traits", %{})

      # Normalize text content for trait analysis
      text_content = normalize_text_for_traits(metadata)

      # Add normalized content to features for trait analysis
      normalized_features = Map.put(features, :content, text_content)

      # Ensure weak_signals is a list before passing to TraitProfileBuilder
      normalized_weak_signals = normalize_weak_signals_list(weak_signals)

      # Build trait profile from content features
      base_trait_profile = TraitProfileBuilder.build(normalized_features, normalized_weak_signals)

      # Merge vision traits if available
      trait_profile =
        if map_size(vision_traits) > 0 do
          merge_vision_traits(base_trait_profile, vision_traits, features)
        else
          base_trait_profile
        end

      # Check if PrismaticModalities.Manager is available (using apply to avoid compile warning)
      if Code.ensure_loaded?(PrismaticModalities.Manager) do
        # Get modality expressions from trait profile (dynamic call to avoid undefined module warning)
        modality_expressions = apply(PrismaticModalities.Manager, :from_traits, [trait_profile])

        # Score viral potential
        virality_scores = ViralityScorer.score(modality_expressions)

        # Generate insights
        insights = ViralityScorer.generate_insights(virality_scores)

        %{
          trait_profile: trait_profile,
          virality_scores: virality_scores,
          insights: insights,
          status: :complete
        }
      else
        # PrismaticModalities not available - use direct trait-to-virality scoring
        Logger.debug("PrismaticModalities not available, using direct trait-to-virality scoring")

        # Score viral potential directly from trait profile
        virality_scores = ViralityScorer.score_from_traits(trait_profile)

        # Generate insights
        insights = ViralityScorer.generate_insights(virality_scores)

        %{
          trait_profile: trait_profile,
          virality_scores: virality_scores,
          insights: insights,
          status: :complete,
          method: :direct_trait_scoring
        }
      end
    rescue
      error ->
        Logger.warning("Trait analysis failed: #{inspect(error)}")

        %{
          trait_profile: %{},
          virality_scores: nil,
          insights: ["Trait analysis temporarily unavailable"],
          status: :failed,
          error: Exception.message(error)
        }
    end
  end

  # Private helper functions

  # Normalize text content for trait analysis to ensure it's always a binary
  defp normalize_text_for_traits(nil), do: ""
  defp normalize_text_for_traits(metadata) when is_binary(metadata), do: metadata

  defp normalize_text_for_traits(metadata) when is_map(metadata) do
    # Try common text field names in order of preference
    cond do
      is_binary(Map.get(metadata, "text")) -> Map.get(metadata, "text")
      is_binary(Map.get(metadata, "content")) -> Map.get(metadata, "content")
      is_binary(Map.get(metadata, "extracted_text")) -> Map.get(metadata, "extracted_text")
      is_binary(Map.get(metadata, "scene_description")) -> Map.get(metadata, "scene_description")
      is_binary(Map.get(metadata, "vision_caption")) -> Map.get(metadata, "vision_caption")
      true -> ""
    end
  end

  defp normalize_text_for_traits(iodata) when is_list(iodata) do
    # Handle iodata (list of binaries or integers)
    try do
      IO.iodata_to_binary(iodata)
    rescue
      _ -> ""
    end
  end

  defp normalize_text_for_traits(_), do: ""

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
        visual_score = if Enum.any?(Map.get(features, :hashtags, [])), do: 0.3, else: 0
        length_score = if Map.get(features, :word_count, 0) < 200, do: 0.3, else: 0.1
        emoji_score = if Enum.any?(Map.get(features, :emojis, [])), do: 0.2, else: 0
        visual_score + length_score + emoji_score + 0.2

      "linkedin" ->
        professional_score =
          if String.match?(content, ~r/professional|business|career/i), do: 0.5, else: 0.1

        length_score = if Map.get(features, :word_count, 0) > 100, do: 0.3, else: 0.1
        professional_score + length_score + 0.2

      "tiktok" ->
        trend_score = if String.match?(content, ~r/trend|viral|challenge/i), do: 0.5, else: 0.1
        brevity_score = if Map.get(features, :word_count, 0) < 100, do: 0.3, else: 0.1
        trend_score + brevity_score + 0.2

      "x" ->
        brevity_score = if Map.get(features, :word_count, 0) < 280, do: 0.4, else: 0.2
        engagement_score = if String.contains?(content, "?"), do: 0.2, else: 0.1
        hashtag_score = if Enum.any?(Map.get(features, :hashtags, [])), do: 0.1, else: 0
        brevity_score + engagement_score + hashtag_score + 0.2

      # Note: "threads" is canonicalized to "facebook" in Input.from_params/2
      # This case is kept for backward compatibility but should not be reached
      "threads" ->
        # Delegate to facebook logic
        discussion_score = if String.contains?(content, "?"), do: 0.3, else: 0.1
        community_score = if String.match?(content, ~r/we|us|our|community/i), do: 0.3, else: 0.1
        discussion_score + community_score + 0.2

      "facebook" ->
        # Facebook scoring (also used for threads after canonicalization)
        discussion_score = if String.contains?(content, "?"), do: 0.3, else: 0.1
        community_score = if String.match?(content, ~r/we|us|our|community/i), do: 0.3, else: 0.1
        discussion_score + community_score + 0.2

      _ ->
        0.5
    end
  end

  defp calculate_signal_boost(platform, weak_signals) do
    # Ensure weak_signals is always a list
    normalized_signals = normalize_weak_signals_list(weak_signals)

    relevant_signals =
      normalized_signals
      |> Enum.filter(&(&1.type == :platform and String.contains?(&1.description, platform)))

    if Enum.empty?(relevant_signals) do
      0.0
    else
      signal_count = Enum.count(relevant_signals)
      Enum.sum(Enum.map(relevant_signals, & &1.confidence)) / signal_count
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
      # threads canonicalized to facebook
      {"facebook", "community"} -> 0.7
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

    hashtags = Map.get(features, :hashtags, [])

    feature_notes =
      case platform do
        "instagram" ->
          if Enum.any?(hashtags), do: " - Good hashtag usage", else: ""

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

    # Canonicalize platform name for user-facing text (threads -> facebook)
    display_platform =
      Sparkline.Core.PlatformLimits.normalize_platform(to_string(primary_platform))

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
      reasoning: "Post first on #{display_platform} where content fits best"
    }
  end

  defp generate_platform_optimizations(platform, content, features, analysis) do
    base_optimizations = []

    platform_specific =
      case platform do
        "instagram" ->
          hashtag_opt =
            if Enum.count(features.hashtags || []) < 5 do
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

  defp score_for_archetype(archetype, features, input) do
    base = 0.5

    adjustments =
      case archetype do
        "innovator" ->
          trend_bonus =
            if String.match?(input.content || "", ~r/new|innovative|breakthrough/i),
              do: 0.3,
              else: 0

          hashtag_bonus = if Enum.count(features.hashtags || []) > 5, do: 0.1, else: 0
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
          emotion_bonus = if Enum.any?(features.emojis || []), do: 0.2, else: 0

          excitement_bonus =
            if String.match?(input.content || "", ~r/amazing|awesome|incredible/i),
              do: 0.2,
              else: 0

          emotion_bonus + excitement_bonus

        "minimalist" ->
          brevity_bonus = if features.word_count < 100, do: 0.3, else: 0
          simplicity_bonus = if Enum.count(features.hashtags || []) < 3, do: 0.1, else: 0
          brevity_bonus + simplicity_bonus

        _ ->
          0
      end

    min(base + adjustments, 1.0)
  end

  defp detect_resonance_factors(features, content) do
    factors = []

    factors =
      if Map.get(features, :engagement_triggers, []) != [],
        do: factors ++ ["engagement_triggers"],
        else: factors

    factors =
      if String.match?(content, ~r/story|journey|experience/i),
        do: factors ++ ["personal_narrative"],
        else: factors

    factors =
      if String.match?(content, ~r/you|your/i), do: factors ++ ["direct_address"], else: factors

    factors =
      if Enum.any?(features.emojis || []), do: factors ++ ["visual_elements"], else: factors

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
          emoji_bonus = if Enum.count(features.emojis || []) > 2, do: 0.2, else: 0
          brevity_bonus = if features.word_count < 100, do: 0.1, else: 0
          emoji_bonus + brevity_bonus

        "millennial" ->
          hashtag_bonus = if Enum.count(features.hashtags || []) in 3..7, do: 0.2, else: 0
          nostalgia_bonus = if Map.get(features, :mentions) != [], do: 0.1, else: 0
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
          Map.get(input, :content, ""),
          Map.get(input, :input_metadata, %{})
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
      },
      # Include trait_analysis for consistent API structure
      trait_analysis: %{
        trait_profile: %{},
        virality_scores: nil,
        insights: ["Insufficient data for trait analysis"],
        status: :failed,
        error: "Insufficient signal"
      }
    }
  end

  defp detect_and_track_conflicts(epistemic_chain, weak_signals) do
    # Ensure weak_signals is always a list
    normalized_signals = normalize_weak_signals_list(weak_signals)
    # Group signals by type to detect conflicts
    grouped = Enum.group_by(normalized_signals, & &1.type)

    Enum.reduce(grouped, epistemic_chain, fn {_type, signals}, chain ->
      if Enum.count(signals) > 1 do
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

    reasons =
      if best_score do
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
    # Ensure weak_signals is always a list
    normalized_signals = normalize_weak_signals_list(weak_signals)

    Enum.map(normalized_signals, fn signal ->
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

      if top_scenario && Enum.any?(top_scenario.specific_changes) do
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
    # Keep for performance prediction
    performance_score = Map.get(result, :confidence_score, 0.0)

    # Extract decision and improve safety vs quality distinction
    decision = extract_decision_with_clarity(result)

    # Use epistemic confidence (not performance score) for epistemic status
    epistemic_status =
      determine_epistemic_status_from_epistemic_confidence(result, epistemic_confidence)

    # Add the analysis summary with both scores
    Map.put(result, "analysis", %{
      "epistemic_confidence" => epistemic_confidence,
      "performance_score" => performance_score,
      # For backward compatibility in UI
      "score" => epistemic_confidence,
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
      # Reserve for safety issues only
      {_, true} -> "Do not post"
      # Quality issue, not safety
      {"Do not post", false} -> "Revise content"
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

    warning_count = Enum.count(all_warnings)

    cond do
      # High confidence with minimal warnings
      epistemic_confidence >= 0.8 and warning_count == 0 ->
        "high_confidence"

      epistemic_confidence >= 0.7 and truth_laundering_risk in [nil, "low"] ->
        "high_confidence"

      # Moderate confidence
      epistemic_confidence >= 0.6 and warning_count <= 2 ->
        "moderate_confidence"

      epistemic_confidence >= 0.5 and truth_laundering_risk in [nil, "low"] ->
        "moderate_confidence"

      # Low confidence
      epistemic_confidence >= 0.3 ->
        "low_confidence"

      # Insufficient signal
      true ->
        "insufficient_signal"
    end
  end

  defp merge_vision_traits(base_profile, vision_traits, features) do
    # Extract visual elements from vision analysis
    # Defensive: ensure visual_elements is always a list
    visual_elements =
      case Map.get(vision_traits, "visual_elements", []) do
        elements when is_list(elements) -> elements
        # Fallback to empty list if not a list
        _ -> []
      end

    detected_text = Map.get(vision_traits, "detected_text", "")
    # CRITICAL: Extract FINAL confidence value from rich confidence object for API compliance
    # VisionAnalyzer produces rich objects: %{final: 0.7, base: 0.8, adjustments: [...], provenance: "..."}
    # API contract requires: trait_profile._vision_confidence must be simple FLOAT (0.0-1.0)
    # This extraction prevents "object returned instead of number" regressions
    vision_confidence_raw =
      case Map.get(vision_traits, "confidence", 0.5) do
        %{"final" => final} when is_number(final) -> final
        %{final: final} when is_number(final) -> final
        conf when is_number(conf) -> conf
        _ -> 0.5
      end

    vision_confidence = normalize_numeric(vision_confidence_raw)
    algorithmic_signals = Map.get(vision_traits, "algorithmic_signals", %{})

    # Derive traits from visual elements
    vision_derived_traits = %{
      # Visual creativity and aesthetic sense
      creativity: calculate_visual_creativity(visual_elements, algorithmic_signals),
      openness: calculate_visual_openness(visual_elements, algorithmic_signals),

      # Emotional expression from visual content
      enthusiasm: calculate_visual_enthusiasm(visual_elements, detected_text),
      warmth: calculate_visual_warmth(visual_elements, algorithmic_signals),

      # Social signals from visual content
      social_confidence: calculate_visual_social_confidence(visual_elements, algorithmic_signals),

      # Professional/achievement orientation
      conscientiousness: calculate_visual_conscientiousness(visual_elements, detected_text)
    }

    # Weight-based merging: text analysis gets 60%, vision gets 40% for combined mode
    # For image-only mode, vision gets 100%
    text_weight =
      if Map.get(features, :word_count) && Map.get(features, :word_count) > 10, do: 0.6, else: 0.0

    vision_weight = 1.0 - text_weight

    merged_profile =
      base_profile
      |> Map.merge(vision_derived_traits, fn _key, base_val, vision_val ->
        # CRITICAL FIX: Normalize values to floats before arithmetic operations
        # This prevents "bad argument in arithmetic expression" errors
        normalized_base = normalize_numeric(base_val, 0.5)
        normalized_vision = normalize_numeric(vision_val, 0.5)

        # Safe arithmetic operations with guaranteed float types
        base_weighted = normalized_base * text_weight
        vision_weighted = normalized_vision * vision_weight * vision_confidence

        Float.round(base_weighted + vision_weighted, 3)
      end)

    # Add vision-specific metadata
    # Use raw confidence to match meta.vision.confidence.final (not normalized)
    Map.put(merged_profile, :_vision_analyzed, true)
    |> Map.put(:_vision_confidence, vision_confidence_raw)
    |> Map.put(:_merge_weights, %{text: text_weight, vision: vision_weight})
  end

  defp calculate_visual_creativity(visual_elements, algorithmic_signals) do
    # High creativity: unique composition, artistic elements, unusual perspectives
    visual_complexity = normalize_numeric(Map.get(algorithmic_signals, :visual_complexity, 0))
    color_diversity = normalize_numeric(Map.get(algorithmic_signals, :color_diversity, 0))

    creativity_indicators = [
      Enum.any?(visual_elements, &String.contains?(&1, "artistic")),
      Enum.any?(visual_elements, &String.contains?(&1, "unique")),
      visual_complexity > 0.7,
      color_diversity > 0.6
    ]

    indicator_count = Enum.count(creativity_indicators)
    score = Enum.count(creativity_indicators, & &1) / indicator_count
    # Base 0.3, can go up to 1.0
    Float.round(0.3 + score * 0.7, 3)
  end

  defp calculate_visual_openness(visual_elements, algorithmic_signals) do
    # Openness: diverse subjects, exploration themes, novelty
    scene_diversity = normalize_numeric(Map.get(algorithmic_signals, :scene_diversity, 0))

    openness_indicators = [
      # Many different elements
      Enum.count(visual_elements) > 3,
      scene_diversity > 0.5,
      Enum.any?(visual_elements, &String.contains?(&1, "nature")),
      Enum.any?(visual_elements, &String.contains?(&1, "travel"))
    ]

    indicator_count = Enum.count(openness_indicators)
    score = Enum.count(openness_indicators, & &1) / indicator_count
    Float.round(0.4 + score * 0.6, 3)
  end

  defp calculate_visual_enthusiasm(visual_elements, detected_text) do
    # Enthusiasm: bright colors, energetic composition, excited text
    enthusiasm_indicators = [
      Enum.any?(visual_elements, &String.contains?(&1, "bright")),
      Enum.any?(visual_elements, &String.contains?(&1, "vibrant")),
      String.contains?(detected_text, "!"),
      Enum.any?(visual_elements, &String.contains?(&1, "celebration"))
    ]

    indicator_count = Enum.count(enthusiasm_indicators)
    score = Enum.count(enthusiasm_indicators, & &1) / indicator_count
    Float.round(0.3 + score * 0.7, 3)
  end

  defp calculate_visual_warmth(visual_elements, algorithmic_signals) do
    # Warmth: people, smiles, warm colors, friendly scenes
    warm_colors = normalize_numeric(Map.get(algorithmic_signals, :warm_colors, 0))

    warmth_indicators = [
      Enum.any?(visual_elements, &String.contains?(&1, "people")),
      Enum.any?(visual_elements, &String.contains?(&1, "smile")),
      warm_colors > 0.5,
      Enum.any?(visual_elements, &String.contains?(&1, "family"))
    ]

    indicator_count = Enum.count(warmth_indicators)
    score = Enum.count(warmth_indicators, & &1) / indicator_count
    Float.round(0.4 + score * 0.6, 3)
  end

  defp calculate_visual_social_confidence(visual_elements, algorithmic_signals) do
    # Social confidence: selfies, group photos, public settings
    face_prominence = normalize_numeric(Map.get(algorithmic_signals, :face_prominence, 0))

    confidence_indicators = [
      Enum.any?(visual_elements, &String.contains?(&1, "selfie")),
      Enum.any?(visual_elements, &String.contains?(&1, "portrait")),
      face_prominence > 0.5,
      Enum.any?(visual_elements, &String.contains?(&1, "crowd"))
    ]

    indicator_count = Enum.count(confidence_indicators)
    score = Enum.count(confidence_indicators, & &1) / indicator_count
    Float.round(0.35 + score * 0.65, 3)
  end

  defp calculate_visual_conscientiousness(visual_elements, detected_text) do
    # Conscientiousness: organized, professional, achievement-oriented
    conscientiousness_indicators = [
      Enum.any?(visual_elements, &String.contains?(&1, "professional")),
      Enum.any?(visual_elements, &String.contains?(&1, "organized")),
      String.match?(detected_text, ~r/achievement|success|goal/i),
      Enum.any?(visual_elements, &String.contains?(&1, "chart"))
    ]

    indicator_count = Enum.count(conscientiousness_indicators)
    score = Enum.count(conscientiousness_indicators, & &1) / indicator_count
    Float.round(0.4 + score * 0.6, 3)
  end

  # Type normalization helpers for robust boundary handling
  defp normalize_weak_signals_list(nil), do: []
  defp normalize_weak_signals_list(list) when is_list(list), do: list

  defp normalize_weak_signals_list(other) do
    Logger.warning("weak_signals normalization: expected list, got #{inspect(other)}")
    []
  end

  # CRITICAL FIX: Add numeric normalization helpers
  # Ensures all numeric values are converted to floats before arithmetic operations
  # This prevents "bad argument in arithmetic expression" errors

  # Normalizes a value to a float, with a default fallback.
  # Handles all common numeric types including:
  # - nil -> default
  # - String numbers -> float
  # - Decimal -> float
  # - Integer/Float -> float
  # - Any other type -> default
  defp normalize_numeric(value, default \\ 0.0)

  # Already a float - pass through
  defp normalize_numeric(value, _default) when is_float(value), do: value

  # Integer to float
  defp normalize_numeric(value, _default) when is_integer(value), do: Float.round(value / 1, 3)

  # Nil case
  defp normalize_numeric(nil, default), do: normalize_numeric(default, 0.0)

  # String that could be a number
  defp normalize_numeric(value, default) when is_binary(value) do
    case Float.parse(value) do
      {float_val, ""} -> Float.round(float_val, 3)
      _ -> normalize_numeric(default, 0.0)
    end
  end

  # Decimal (if using Decimal library)
  defp normalize_numeric(%Decimal{} = decimal, _default) do
    try do
      decimal
      |> Decimal.to_float()
      |> Float.round(3)
    rescue
      _ -> 0.0
    end
  end

  # Atom case (shouldn't happen but be safe)
  defp normalize_numeric(value, default) when is_atom(value) do
    case value do
      :infinity -> 1.0
      :neg_infinity -> 0.0
      :nan -> 0.0
      _ -> normalize_numeric(default, 0.0)
    end
  end

  # Any other type - use default
  defp normalize_numeric(_value, default) do
    normalize_numeric(default, 0.0)
  end
end
