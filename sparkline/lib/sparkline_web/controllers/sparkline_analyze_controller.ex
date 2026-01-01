defmodule SparklineWeb.SparklineAnalyzeController do
  @moduledoc """
  OpenAPI Controller for Sparkline CORE Analysis Engine

  Provides a production-ready, OpenAPI-documented endpoint for Sparkline CORE analysis.
  This is the primary API interface for strategic content analysis with full epistemic
  validation, engagement prediction, and platform-specific optimization.

  ## Endpoint

  POST /api/sparkline/v1/analyze - Production analysis endpoint

  ## Purpose

  - Strategic content analysis for paying customers
  - Full epistemic and engagement analysis
  - Monte Carlo distribution simulation (~8s)
  - Platform-specific optimization recommendations
  - Counterfactual scenario generation

  ## Architecture

  - ALWAYS uses Sparkline.Analysis.Analyzer.analyze_core/1
  - No mode switching - CORE is the only public mode
  - Provides structured response optimized for decision-making
  - LITE exists internally only as a baseline validator
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.Analysis.{Analysis, Analyzer}
  alias SparklineWeb.Schemas.SparklineAnalyzeApi

  require Logger

  tags(["Sparkline CORE Analysis"])

  operation(:analyze,
    summary: "Analyze content using Sparkline CORE engine",
    description: """
    Production-ready content analysis using Sparkline CORE engine for strategic insights
    and engagement optimization.

    **CORE Engine Features**:
    - Full epistemic confidence analysis with safety checks
    - Monte Carlo distribution simulation (1000+ iterations)
    - Platform-specific algorithmic gates analysis
    - Counterfactual scenario generation with impact scoring
    - Audience resonance modeling across multiple archetypes
    - Truth claims extraction with confidence scoring
    - Uncertainty detection and conflict resolution

    **Processing**: ~8 seconds for full CORE analysis with Monte Carlo simulation

    **Determinism**: Seeded randomness ensures reproducible results for testing

    **No Mode Switching**: This endpoint ALWAYS uses CORE. There are no mode parameters
    or fallback options. LITE mode exists only internally as a baseline validator.

    **Use Cases**:
    - Production content optimization for paying customers
    - Strategic posting decisions based on epistemic confidence
    - Platform-specific content adaptation
    - A/B testing scenarios with counterfactual analysis
    """,
    parameters: [],
    request_body:
      {"Content analysis request", "application/json", SparklineAnalyzeApi.AnalyzeRequest},
    responses: %{
      200 =>
        {"Analysis completed successfully", "application/json",
         SparklineAnalyzeApi.AnalyzeResponse},
      400 => {"Invalid request", "application/json", SparklineAnalyzeApi.ErrorResponse},
      422 => {"Validation error", "application/json", SparklineAnalyzeApi.ErrorResponse},
      500 => {"Analysis failed", "application/json", SparklineAnalyzeApi.ErrorResponse}
    }
  )

  def analyze(conn, params) do
    with {:ok, validated_params} <- validate_request(params),
         analysis <- build_analysis(validated_params),
         {:ok, result} <- execute_analysis(analysis) do
      response = format_response(result, validated_params)

      conn
      |> put_status(:ok)
      |> json(response)
    else
      {:error, :invalid_content} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_content",
            message: "Content field is required and must be a non-empty string",
            details: "Provide content text between 1 and 10,000 characters"
          }
        })

      {:error, :invalid_platform} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_platform",
            message: "Platform must be one of: linkedin, x, instagram, tiktok, threads",
            details: "Use a supported social media platform identifier"
          }
        })

      {:error, reason} ->
        Logger.error("Sparkline CORE analysis failed", error: reason)

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            code: "analysis_failed",
            message: "Analysis engine encountered an error",
            details: "Check request format and try again"
          }
        })
    end
  end

  # Private helper functions

  defp validate_request(params) do
    with {:ok, content} <- validate_content(params["content"]),
         {:ok, platform} <- validate_platform(params["platform"]),
         {:ok, timing} <- validate_timing(params["timing"]) do
      {:ok,
       %{
         content: content,
         platform: platform,
         timing: timing
       }}
    end
  end

  defp validate_content(content) when is_binary(content) do
    trimmed = String.trim(content)

    cond do
      trimmed == "" -> {:error, :invalid_content}
      String.length(trimmed) > 10_000 -> {:error, :invalid_content}
      true -> {:ok, trimmed}
    end
  end

  defp validate_content(_), do: {:error, :invalid_content}

  defp validate_platform(platform)
       when platform in ["linkedin", "x", "instagram", "tiktok", "threads"] do
    {:ok, platform}
  end

  # Default platform
  defp validate_platform(nil), do: {:ok, "x"}
  defp validate_platform(_), do: {:error, :invalid_platform}

  defp validate_timing(timing) when timing in ["now", "morning", "evening"] do
    {:ok, timing_to_hour(timing)}
  end

  # Default to 2pm
  defp validate_timing(nil), do: {:ok, 14}
  # Fallback to default
  defp validate_timing(_), do: {:ok, 14}

  defp timing_to_hour("morning"), do: 9
  defp timing_to_hour("evening"), do: 18
  defp timing_to_hour("now"), do: DateTime.utc_now().hour
  defp timing_to_hour(_), do: 14

  defp build_analysis(%{content: content, platform: platform, timing: hour}) do
    # Create a minimal Analysis struct for the Analyzer
    %Analysis{
      input_content: content,
      input_type: "text",
      # Always use CORE mode
      analysis_type: "core",
      input_metadata: %{
        "platform" => platform,
        "current_hour" => hour,
        "target_audience" => "professional",
        "content_goal" => "engagement",
        "simulation_iterations" => 1000,
        "target_archetypes" => ["builders", "managers"]
      },
      # No workspace for API testing
      workspace_id: nil
    }
  end

  defp execute_analysis(analysis) do
    # Track processing time
    start_time = System.monotonic_time(:millisecond)

    # Check for test mock data (only in test environment)
    result = if Mix.env() == :test and Application.get_env(:sparkline, :test_mock_analysis) do
      mock_result = Application.get_env(:sparkline, :test_mock_analysis)
      {:ok, mock_result}
    else
      # Always execute CORE analysis
      Analyzer.analyze_core(analysis)
    end

    # Add processing time to result
    case result do
      {:ok, analysis_result} ->
        processing_time = System.monotonic_time(:millisecond) - start_time
        {:ok, Map.put(analysis_result, :processing_time_ms, processing_time)}

      error ->
        error
    end
  end

  defp format_response(analysis_result, request_params) do
    request_id = generate_request_id()

    # Extract key metrics for decision logic with epistemic safety
    confidence = extract_confidence(analysis_result)
    uncertainty = calculate_uncertainty(analysis_result)
    engagement_score = calculate_engagement_score_with_limits(analysis_result)

    %{
      meta: %{
        # Updated for enhanced contract
        engine_version: "1.1.0",
        request_id: request_id,
        # CORE is deterministic with seeded Monte Carlo
        deterministic: true,
        timestamp: DateTime.utc_now(),
        processing_time_ms: Map.get(analysis_result, :processing_time_ms, 0),
        deterministic_seed: Map.get(analysis_result, :deterministic_seed)
      },
      analysis: %{
        score: engagement_score,
        confidence: confidence,
        uncertainty: uncertainty,
        decision: make_posting_decision(confidence, uncertainty, analysis_result),
        epistemic_status: get_epistemic_status(analysis_result)
      },
      platform_intelligence: build_platform_intelligence(analysis_result, request_params),
      counterfactuals: format_counterfactuals(analysis_result),
      explanations: %{
        why: generate_why_explanations(analysis_result),
        assumptions: list_assumptions(analysis_result),
        limits: list_epistemic_limits(analysis_result)
      },
      # Remove raw output for production - available via debug endpoint
      debug_available: true
    }
  end

  # Removed unused build_summary function as we now use the new format_response

  # New helper functions for product-grade response

  defp calculate_engagement_score_with_limits(analysis_result) do
    # Extract epistemic metadata for safety checks
    epistemic_metadata = Map.get(analysis_result, :epistemic_metadata, %{})
    epistemic_status = Map.get(epistemic_metadata, :epistemic_status, :moderate_confidence)

    # Combine viral probability, platform scores, and epistemic confidence
    viral_prob = get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0.3
    platform_score = extract_best_platform_score(analysis_result)
    epistemic_conf = extract_confidence(analysis_result)

    # Apply epistemic limits to score calculation
    score =
      case epistemic_status do
        :insufficient_signal ->
          # Severely limit score when insufficient signal
          min(viral_prob * 0.2 + platform_score * 0.2 + epistemic_conf * 0.1, 0.3)

        :low_confidence ->
          # Moderate limits on low confidence
          viral_prob * 0.3 + platform_score * 0.3 + epistemic_conf * 0.2

        _ ->
          # Normal weighted average for moderate/high confidence
          viral_prob * 0.4 + platform_score * 0.3 + epistemic_conf * 0.3
      end

    Float.round(score, 2)
  end

  defp calculate_uncertainty(analysis_result) do
    # Extract from epistemic split or calculate from weak signals
    epistemic_uncertainty =
      get_in(analysis_result, [:epistemic_split, :uncertainty_sources]) || []

    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    # Base uncertainty on count of uncertainty sources and weak signals
    uncertainty = length(epistemic_uncertainty) * 0.1 + length(weak_signals) * 0.05
    min(Float.round(uncertainty, 2), 1.0)
  end

  defp make_posting_decision(confidence, uncertainty, analysis_result) do
    engagement_score = calculate_engagement_score_with_limits(analysis_result)

    cond do
      # Strong post: high confidence, low uncertainty, good engagement
      confidence >= 0.7 and uncertainty <= 0.3 and engagement_score >= 0.6 ->
        "strong_post"

      # Weak post: moderate confidence or higher uncertainty
      confidence >= 0.5 or (confidence >= 0.4 and uncertainty <= 0.5) ->
        "weak_post"

      # Do not post: low confidence or high uncertainty
      true ->
        "do_not_post"
    end
  end

  defp build_platform_intelligence(analysis_result, request_params) do
    platform = request_params[:platform] || "x"
    platform_gates = Map.get(analysis_result, :platform_gates, %{})

    # Extract real Platform Decision Gates data
    # Structure from PlatformGates.evaluate_gates/2 includes:
    # - platforms: per-platform gate evaluations
    # - summary: best platform, averages, viral detection, recommendations
    # - metadata: version, processing time, etc.
    real_gates = Map.get(platform_gates, :platforms, %{})
    gate_summary = Map.get(platform_gates, :summary, %{})

    %{
      platform: platform,
      rules_applied: extract_platform_rules(platform, analysis_result),
      # Legacy field (FAKE threshold-based gates) - kept for backward compatibility
      gates_passed: extract_passed_gates(platform_gates),
      optimal_platform: get_in(platform_gates, [:primary_platform]) || platform,
      platform_scores: get_in(platform_gates, [:platform_scores]) || %{},
      cross_posting_strategy: get_in(platform_gates, [:cross_posting_strategy]) || %{},
      platform_specific_edits: get_in(platform_gates, [:platform_specific_edits, platform]) || [],

      # NEW: Real Platform Decision Gates data
      # These are the actual gates evaluated by PlatformGates.evaluate_gates/2
      decision_gates: normalize_platform_ids(real_gates),

      # NEW: Summary of gate evaluation results
      decision_gates_summary: %{
        best_platform: normalize_platform_id(gate_summary[:best_platform]),
        best_platform_probability: gate_summary[:best_platform_probability],
        average_gate_probability: gate_summary[:average_gate_probability],
        viral_potential_detected: gate_summary[:viral_potential_detected],
        recommended_platforms: Enum.map(
          gate_summary[:recommended_platforms] || [],
          &normalize_platform_id/1
        )
      }
    }
  end

  # Helper to normalize platform IDs from atoms to strings for JSON consistency
  defp normalize_platform_ids(platforms_map) when is_map(platforms_map) do
    platforms_map
    |> Enum.map(fn {platform, data} ->
      {normalize_platform_id(platform), data}
    end)
    |> Enum.into(%{})
  end
  defp normalize_platform_ids(_), do: %{}

  defp normalize_platform_id(nil), do: nil
  defp normalize_platform_id(platform) when is_atom(platform), do: to_string(platform)
  defp normalize_platform_id(platform) when is_binary(platform), do: platform
  defp normalize_platform_id(_), do: nil

  defp extract_platform_rules(platform, _analysis_result) do
    # Platform-specific rules that were applied
    case platform do
      "linkedin" ->
        ["professional_tone_check", "industry_relevance", "thought_leadership_potential"]

      "x" ->
        ["character_limit_280", "thread_potential", "hashtag_optimization", "retweet_worthiness"]

      "instagram" ->
        ["visual_appeal_check", "hashtag_density", "caption_engagement", "story_potential"]

      "tiktok" ->
        ["trend_alignment", "hook_strength", "audio_trend_match", "gen_z_appeal"]

      _ ->
        ["general_engagement_check"]
    end
  end

  defp extract_passed_gates(nil), do: []

  defp extract_passed_gates(platform_gates) do
    platform_scores = Map.get(platform_gates, :platform_scores, %{})

    platform_scores
    |> Enum.filter(fn {_platform, score} -> score >= 0.5 end)
    |> Enum.map(fn {platform, score} ->
      "#{platform}_gate (#{Float.round(score, 2)})"
    end)
  end

  defp format_counterfactuals(analysis_result) do
    scenarios = get_in(analysis_result, [:counterfactuals, :scenarios]) || []

    scenarios
    # Limit to top 3 most impactful
    |> Enum.take(3)
    |> Enum.map(fn scenario ->
      %{
        change: scenario[:modification_type] || scenario[:description] || "unknown_change",
        delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
        explanation: generate_counterfactual_explanation(scenario),
        confidence: Map.get(scenario, :confidence, 0.7)
      }
    end)
  end

  defp generate_counterfactual_explanation(scenario) do
    changes = Map.get(scenario, :specific_changes, [])
    improvement = Map.get(scenario, :predicted_improvement, 0)

    # predicted_improvement is already a decimal (e.g., 0.24 for 24%)
    # Format it properly as a percentage
    improvement_pct = Float.round(improvement * 100, 1)

    if length(changes) > 0 do
      "#{List.first(changes)} could improve engagement by #{improvement_pct}%"
    else
      "This modification shows #{improvement_pct}% potential improvement"
    end
  end

  defp generate_why_explanations(analysis_result) do
    reasons = []

    # Viral probability explanation
    viral_prob = get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0

    reasons =
      if viral_prob > 0.3 do
        reasons ++
          [
            "Content has #{Float.round(viral_prob * 100, 0)}% viral probability based on Monte Carlo simulation"
          ]
      else
        reasons ++ ["Limited viral potential detected (#{Float.round(viral_prob * 100, 0)}%)"]
      end

    # Platform optimization explanation
    primary_platform = get_in(analysis_result, [:platform_gates, :primary_platform])

    reasons =
      if primary_platform do
        reasons ++
          ["Content optimized for #{primary_platform} based on platform-specific signals"]
      else
        reasons
      end

    # Audience resonance explanation
    primary_archetype = get_in(analysis_result, [:audience_resonance, :primary_archetype])

    reasons =
      if primary_archetype do
        reasons ++ ["Strong resonance with #{primary_archetype} audience archetype"]
      else
        reasons
      end

    # Top weak signals
    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    reasons =
      if length(weak_signals) > 0 do
        top_signal = List.first(weak_signals)

        reasons ++
          ["Weak signal detected: #{Map.get(top_signal, :description, "uncertainty marker")}"]
      else
        reasons
      end

    # Top reasons from analysis
    top_reasons = Map.get(analysis_result, :top_reasons, [])
    reasons ++ Enum.take(top_reasons, 2)
  end

  defp list_assumptions(analysis_result) do
    [
      "Target audience is #{get_in(analysis_result, [:input_metadata, "target_audience"]) || "general"}",
      "Content goal is #{get_in(analysis_result, [:input_metadata, "content_goal"]) || "engagement"}",
      "Analysis uses deterministic seed #{Map.get(analysis_result, :deterministic_seed, "unknown")}",
      "Platform algorithms favor engagement over reach",
      "Historical patterns predict future performance"
    ]
  end

  defp list_epistemic_limits(analysis_result) do
    limits = [
      "Cannot predict external events impact",
      "Limited to textual analysis (no visual/video assessment)"
    ]

    # Add uncertainty-based limits
    uncertainty_sources = get_in(analysis_result, [:epistemic_split, :uncertainty_sources]) || []

    limits =
      if "insufficient_content" in uncertainty_sources do
        limits ++ ["Content too brief for comprehensive analysis"]
      else
        limits
      end

    # Add weak signal limits
    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    limits =
      if length(weak_signals) > 5 do
        limits ++ ["High uncertainty: #{length(weak_signals)} weak signals detected"]
      else
        limits
      end

    # Add confidence-based limits
    confidence = extract_confidence(analysis_result)

    if confidence < 0.6 do
      limits ++ ["Low confidence (#{Float.round(confidence, 2)}) limits prediction accuracy"]
    else
      limits
    end
  end

  defp extract_best_platform_score(analysis_result) do
    platform_scores = get_in(analysis_result, [:platform_gates, :platform_scores]) || %{}

    if map_size(platform_scores) > 0 do
      {_platform, score} =
        Enum.max_by(platform_scores, fn {_p, s} -> s end, fn -> {"unknown", 0.5} end)

      Float.round(score, 2)
    else
      0.5
    end
  end

  defp extract_confidence(%{confidence_score: confidence}) when is_number(confidence) do
    confidence
  end

  defp extract_confidence(%{epistemic: %{confidence: confidence}}) when is_number(confidence) do
    confidence
  end

  defp extract_confidence(_), do: 0.0

  defp get_epistemic_status(analysis_result) do
    status =
      get_in(analysis_result, [:epistemic_metadata, :epistemic_status]) || :moderate_confidence

    # Convert atom to string for API response
    case status do
      :insufficient_signal -> "insufficient_signal"
      :low_confidence -> "low_confidence"
      :moderate_confidence -> "moderate_confidence"
      :high_confidence -> "high_confidence"
      other when is_binary(other) -> other
      _ -> "moderate_confidence"
    end
  end

  # Removed unused helper functions (extract_warnings, extract_top_scenario, extract_platform_gate)
  # as they are replaced by the new product-grade response formatters

  defp generate_request_id do
    "sparkline_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
