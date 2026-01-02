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

  alias Sparkline.PlatformIntelligence.Builder, as: PlatformIntelligenceBuilder

  alias Sparkline.Analysis.{Analysis, Analyzer, Decision}
  # Used in OpenApiSpex operation specs
  # credo:disable-for-next-line Credo.Check.Warning.UnusedAliases
  alias SparklineWeb.Schemas.SparklineAnalyzeApi

  # Mark alias as used for OpenApiSpex references
  @doc false
  def __used_openapi_schemas__, do: [SparklineAnalyzeApi]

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
      {"Content analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineAnalyzeRequest"}},
    responses: %{
      200 =>
        {"Analysis completed successfully", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineAnalyzeResponse"}},
      400 => {"Invalid request", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}},
      422 => {"Validation error", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}},
      500 => {"Analysis failed", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}}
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

    # Get canonical decision value
    decision = make_posting_decision(confidence, uncertainty, analysis_result)

    # Normalize through Decision module for consistency (should be passthrough since we're already canonical)
    canonical_decision = Decision.normalize_decision(decision)

    # Get human-readable label
    decision_label = Decision.decision_label(canonical_decision)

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
        decision: canonical_decision,
        decision_label: decision_label,
        epistemic_status: get_epistemic_status(analysis_result)
      },
      analysis_traits: extract_analysis_traits(analysis_result),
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
        "post"

      # Weak post: moderate confidence or higher uncertainty
      confidence >= 0.5 or (confidence >= 0.4 and uncertainty <= 0.5) ->
        "revise_content"

      # Do not post: low confidence or high uncertainty
      true ->
        "do_not_post"
    end
  end

  # Delegate to shared platform intelligence builder
  # This ensures consistency between API and Dev Console
  defp build_platform_intelligence(analysis_result, request_params) do
    PlatformIntelligenceBuilder.build(analysis_result, request_params)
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

  defp extract_analysis_traits(analysis_result) do
    # Extract trait analysis from the result
    trait_data = Map.get(analysis_result, :trait_analysis) || Map.get(analysis_result, :trait_profile)

    if trait_data && is_map(trait_data) do
      # Get virality score if available
      virality_score = get_in(trait_data, [:virality_score]) ||
                      get_in(trait_data, [:viral_potential]) ||
                      get_in(analysis_result, [:trait_virality_score])

      # Build trait categories from raw trait scores
      personality_traits = extract_personality_traits(trait_data)
      communication_traits = extract_communication_traits(trait_data)
      cognitive_traits = extract_cognitive_traits(trait_data)
      social_traits = extract_social_traits(trait_data)

      %{
        virality_score: normalize_score(virality_score),
        personality_traits: personality_traits,
        communication_traits: communication_traits,
        cognitive_traits: cognitive_traits,
        social_traits: social_traits,
        dominant_traits: extract_dominant_traits(trait_data),
        trait_confidence: calculate_trait_confidence(trait_data)
      }
    else
      # Return null for backward compatibility if no trait data
      nil
    end
  end

  defp extract_personality_traits(trait_data) do
    %{
      openness: normalize_score(Map.get(trait_data, :openness)),
      conscientiousness: normalize_score(Map.get(trait_data, :conscientiousness)),
      extraversion: normalize_score(Map.get(trait_data, :extraversion)),
      agreeableness: normalize_score(Map.get(trait_data, :agreeableness)),
      neuroticism: normalize_score(Map.get(trait_data, :neuroticism))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_communication_traits(trait_data) do
    %{
      assertiveness: normalize_score(Map.get(trait_data, :assertiveness)),
      enthusiasm: normalize_score(Map.get(trait_data, :enthusiasm)),
      warmth: normalize_score(Map.get(trait_data, :warmth))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_cognitive_traits(trait_data) do
    %{
      analytical_thinking: normalize_score(Map.get(trait_data, :analytical_thinking)),
      creativity: normalize_score(Map.get(trait_data, :creativity)),
      curiosity: normalize_score(Map.get(trait_data, :curiosity))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_social_traits(trait_data) do
    %{
      social_confidence: normalize_score(Map.get(trait_data, :social_confidence)),
      empathy: normalize_score(Map.get(trait_data, :empathy)),
      leadership: normalize_score(Map.get(trait_data, :leadership))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_dominant_traits(trait_data) do
    # Extract the top 3 traits with highest scores
    trait_data
    |> Map.to_list()
    |> Enum.filter(fn {k, v} ->
      is_atom(k) and not String.starts_with?(to_string(k), "_") and is_number(v)
    end)
    |> Enum.sort_by(fn {_k, v} -> v end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {k, v} ->
      %{
        trait: to_string(k),
        score: Float.round(v, 2),
        category: categorize_trait(k)
      }
    end)
  end

  defp categorize_trait(trait) when is_atom(trait) do
    trait_str = to_string(trait)

    cond do
      trait_str in ["openness", "conscientiousness", "extraversion", "agreeableness", "neuroticism"] ->
        "personality"
      trait_str in ["assertiveness", "enthusiasm", "warmth"] ->
        "communication"
      trait_str in ["analytical_thinking", "creativity", "curiosity"] ->
        "cognitive"
      trait_str in ["social_confidence", "empathy", "leadership"] ->
        "social"
      trait_str in ["achievement_orientation", "persistence", "risk_taking"] ->
        "task"
      true ->
        "other"
    end
  end

  defp calculate_trait_confidence(trait_data) do
    # Calculate confidence based on trait score consistency
    values = trait_data
    |> Map.values()
    |> Enum.filter(&is_number/1)

    if length(values) > 0 do
      mean = Enum.sum(values) / length(values)
      variance = Enum.reduce(values, 0, fn v, acc ->
        acc + :math.pow(v - mean, 2)
      end) / length(values)

      # Lower variance = higher confidence (more consistent traits)
      # Max variance is ~0.25 (when values are 0 and 1), normalize to 0-1 scale
      confidence = 1.0 - min(variance * 4, 1.0)
      Float.round(confidence, 2)
    else
      0.5
    end
  end

  defp normalize_score(nil), do: nil
  defp normalize_score(score) when is_number(score), do: Float.round(score, 2)
  defp normalize_score(_), do: nil

  # Removed unused helper functions (extract_warnings, extract_top_scenario, extract_platform_gate)
  # as they are replaced by the new product-grade response formatters

  defp generate_request_id do
    "sparkline_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
