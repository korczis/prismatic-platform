defmodule Sparkline.Analysis.ResponseFormatter do
  @moduledoc """
  Shared response formatter for CORE analysis results.

  This module provides consistent response formatting for both API key
  and JWT authenticated endpoints, ensuring feature parity.
  """

  alias Sparkline.Analysis.{Decision, InterpretationLayer, InterpretationLLM}
  alias Sparkline.PlatformIntelligence.Builder, as: PlatformIntelligenceBuilder

  require Logger

  @doc """
  Format CORE analysis response with optional LLM interpretation.

  Parameters:
  - analysis_result: The raw analysis result from CORE engine
  - input: The Input struct with request context
  - interpret: Boolean flag to enable LLM interpretation (default: false)
  """
  def format_response(analysis_result, input, interpret \\ false) do
    # Extract key metrics
    confidence = extract_confidence(analysis_result)
    uncertainty = calculate_uncertainty(analysis_result)
    engagement_score = calculate_engagement_score(analysis_result)

    # Make decision
    decision = make_posting_decision(confidence, uncertainty, analysis_result)
    canonical_decision = Decision.normalize_decision(decision)
    decision_label = Decision.decision_label(canonical_decision)

    # Generate interpretation based on flag
    {interpretation, warnings} =
      generate_interpretation_with_warnings(
        canonical_decision,
        confidence,
        input,
        analysis_result,
        interpret
      )

    # Build response structure
    response = %{
      meta: build_meta(input, analysis_result, warnings),
      analysis: %{
        score: engagement_score,
        confidence: confidence,
        uncertainty: uncertainty,
        decision: canonical_decision,
        decision_label: decision_label,
        epistemic_status: get_epistemic_status(analysis_result)
      },
      analysis_traits: extract_analysis_traits(analysis_result),
      interpretation: interpretation,
      platform_intelligence: build_platform_intelligence(analysis_result, input),
      counterfactuals: format_counterfactuals(analysis_result),
      counterfactuals_all: format_all_counterfactuals(analysis_result),
      explanations: build_explanations(analysis_result),
      debug_available: true
    }

    # Add counterfactuals_total to meta
    scenarios = get_in(analysis_result, [:counterfactuals, :scenarios]) || []
    put_in(response, [:meta, :counterfactuals_total], length(scenarios))
  end

  # Private helper functions

  defp extract_confidence(%{confidence_score: c}) when is_number(c), do: c
  defp extract_confidence(%{epistemic: %{confidence: c}}) when is_number(c), do: c
  defp extract_confidence(_), do: 0.0

  defp calculate_uncertainty(result) do
    epistemic_uncertainty = get_in(result, [:epistemic_split, :uncertainty_sources]) || []
    weak_signals = get_in(result, [:weak_signals]) || []

    uncertainty = length(epistemic_uncertainty) * 0.1 + length(weak_signals) * 0.05
    min(Float.round(uncertainty, 2), 1.0)
  end

  defp calculate_engagement_score(result) do
    # Extract epistemic metadata
    epistemic_metadata = Map.get(result, :epistemic_metadata, %{})
    epistemic_status = Map.get(epistemic_metadata, :epistemic_status, :moderate_confidence)

    # Combine scores
    viral_prob = get_in(result, [:distribution_simulation, :viral_probability]) || 0.3
    platform_score = extract_best_platform_score(result)
    epistemic_conf = extract_confidence(result)

    # Apply epistemic limits
    score =
      case epistemic_status do
        :insufficient_signal ->
          min(viral_prob * 0.2 + platform_score * 0.2 + epistemic_conf * 0.1, 0.3)

        :low_confidence ->
          viral_prob * 0.3 + platform_score * 0.3 + epistemic_conf * 0.2

        _ ->
          viral_prob * 0.4 + platform_score * 0.3 + epistemic_conf * 0.3
      end

    Float.round(score, 2)
  end

  defp extract_best_platform_score(result) do
    platform_scores = get_in(result, [:platform_gates, :platform_scores]) || %{}

    if map_size(platform_scores) > 0 do
      {_platform, score} =
        Enum.max_by(platform_scores, fn {_p, s} -> s end, fn -> {"unknown", 0.5} end)

      Float.round(score, 2)
    else
      0.5
    end
  end

  defp make_posting_decision(confidence, uncertainty, result) do
    engagement_score = calculate_engagement_score(result)

    cond do
      confidence >= 0.7 and uncertainty <= 0.3 and engagement_score >= 0.6 -> "post"
      confidence >= 0.5 or (confidence >= 0.4 and uncertainty <= 0.5) -> "revise_content"
      true -> "do_not_post"
    end
  end

  defp get_epistemic_status(result) do
    status = get_in(result, [:epistemic_metadata, :epistemic_status]) || :moderate_confidence

    case status do
      :insufficient_signal -> "insufficient_signal"
      :low_confidence -> "low_confidence"
      :moderate_confidence -> "moderate_confidence"
      :high_confidence -> "high_confidence"
      other when is_binary(other) -> other
      _ -> "moderate_confidence"
    end
  end

  defp generate_interpretation_with_warnings(decision, confidence, input, result, interpret) do
    initial_warnings = collect_warnings(result, input)

    {interpretation, final_warnings} =
      if interpret do
        # Try LLM interpretation
        core_analysis = %{
          decision: decision,
          confidence: confidence,
          score: calculate_engagement_score(result),
          platform_intelligence: build_platform_intelligence(result, input),
          counterfactuals: format_counterfactuals(result),
          diagnostics: %{
            weak_signals: Map.get(result, :weak_signals, []),
            failure_reasons: Map.get(result, :failure_reasons, [])
          }
        }

        case InterpretationLLM.interpret(core_analysis) do
          {:ok, llm_interpretation} ->
            {llm_interpretation, initial_warnings}

          {:error, reason} ->
            Logger.debug("LLM interpretation failed: #{inspect(reason)}, using fallback")

            warning = %{
              code: "interpretation_fallback",
              message: "LLM interpretation unavailable, using template-based fallback",
              details: %{reason: format_llm_error_reason(reason)}
            }

            fallback = generate_template_interpretation(decision, confidence, input)
            {fallback, initial_warnings ++ [warning]}
        end
      else
        # Use template interpretation
        fallback = generate_template_interpretation(decision, confidence, input)
        {fallback, initial_warnings}
      end

    {interpretation, final_warnings}
  end

  defp generate_template_interpretation(decision, confidence, input) do
    decision_atom =
      case decision do
        "post" -> :approve
        "revise_content" -> :review
        "do_not_post" -> :reject
        _ -> :review
      end

    interpretation_input = %{
      decision: decision_atom,
      confidence: confidence,
      platform: String.to_existing_atom(input.platform),
      failure_reasons: []
    }

    InterpretationLayer.interpret(interpretation_input)
  end

  defp format_llm_error_reason(:api_key_missing), do: "API key not configured"
  defp format_llm_error_reason(:timeout), do: "Request timeout"
  defp format_llm_error_reason({:api_error, status}), do: "API error (status #{status})"
  defp format_llm_error_reason(reason) when is_atom(reason), do: to_string(reason)
  defp format_llm_error_reason(_), do: "unknown_error"

  defp build_meta(input, result, warnings) do
    vision_meta = build_vision_metadata(input, result)

    %{
      engine_version: "1.3.0",
      request_id: input.request_id,
      deterministic: true,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      processing_time_ms: Map.get(result, :processing_time_ms, 0),
      deterministic_seed: Map.get(result, :deterministic_seed),
      input_type: fix_input_type(input, vision_meta),
      vision_analyzed: Map.get(vision_meta, :analyzed, false),
      vision: vision_meta,
      warnings: warnings
    }
  end

  defp build_vision_metadata(input, _result) do
    case input.input_type do
      :text ->
        %{
          status: "skipped",
          provider: nil,
          duration_ms: nil,
          confidence: nil
        }

      _ ->
        vision_status = get_in(input.input_metadata, ["vision_status"]) || "skipped"
        vision_duration = get_in(input.input_metadata, ["vision_duration_ms"])
        vision_analyzed = get_in(input.input_metadata, ["vision_analyzed"]) || false

        %{
          status: vision_status,
          provider: if(vision_status == "success", do: "anthropic", else: nil),
          duration_ms: vision_duration,
          confidence: extract_vision_confidence(input),
          analyzed: vision_analyzed
        }
    end
  end

  defp extract_vision_confidence(input) do
    case Map.get(input.input_metadata, "vision_results") do
      nil ->
        nil

      vision_results when is_map(vision_results) ->
        # CRITICAL: Rich confidence objects are FLATTENED to FLOAT for API stability
        # VisionAnalyzer produces: %{final: 0.7, base: 0.8, adjustments: [...], provenance: "..."}
        # API contract requires: simple FLOAT (0.0-1.0) in meta.vision.confidence
        # This extraction ensures rich internal objects never leak to public API
        case Map.get(vision_results, :confidence) do
          %{final: final} when is_number(final) -> final
          conf when is_number(conf) -> conf
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp fix_input_type(input, vision_meta) do
    vision_analyzed = Map.get(vision_meta, :analyzed, false)

    case {input.input_type, vision_analyzed} do
      {:text, _} -> "text"
      {:image, true} -> "image"
      {:image, false} -> "image_degraded"
      {:combined, true} -> "combined"
      {:combined, false} -> "text_with_rejected_image"
      {type, _} -> to_string(type)
    end
  end

  defp collect_warnings(result, input) do
    warnings = []

    # Vision failure warning
    warnings =
      if get_in(input.input_metadata, ["vision_status"]) == "failed" do
        warnings ++
          [
            %{
              code: "vision_failed",
              message: "Vision analysis failed, proceeding with text-only analysis",
              details: %{error: get_in(input.input_metadata, ["vision_error"])}
            }
          ]
      else
        warnings
      end

    # Low confidence warning
    confidence = extract_confidence(result)

    if confidence < 0.5 do
      warnings ++
        [
          %{
            code: "low_confidence",
            message: "Analysis confidence is below threshold",
            details: %{confidence: confidence, threshold: 0.5}
          }
        ]
    else
      warnings
    end
  end

  defp extract_analysis_traits(result) do
    Map.get(result, :trait_analysis)
  end

  defp build_platform_intelligence(result, input) do
    params = %{
      platform: input.platform,
      timing: input.timing
    }

    PlatformIntelligenceBuilder.build(result, params)
  end

  defp format_counterfactuals(result) do
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

    # Format all scenarios with consistent structure
    all_formatted =
      Enum.map(scenarios, fn scenario ->
        %{
          change: scenario[:modification_type] || scenario[:description] || "unknown_change",
          delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
          explanation: generate_counterfactual_explanation(scenario),
          confidence: Map.get(scenario, :confidence, 0.7)
        }
      end)

    # Keep top 3 as primary counterfactuals for backward compatibility
    primary_counterfactuals = Enum.take(all_formatted, 3)

    # Always return primary (top 3) for backward compatibility
    # The build_meta function will handle adding total count
    primary_counterfactuals
  end

  defp format_all_counterfactuals(result) do
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

    # Format all scenarios with consistent structure
    Enum.map(scenarios, fn scenario ->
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
    improvement_pct = Float.round(improvement * 100, 1)

    if length(changes) > 0 do
      "#{List.first(changes)} could improve engagement by #{improvement_pct}%"
    else
      "This modification shows #{improvement_pct}% potential improvement"
    end
  end

  defp build_explanations(result) do
    %{
      why: generate_why_explanations(result),
      assumptions: list_assumptions(result),
      limits: list_epistemic_limits(result)
    }
  end

  defp generate_why_explanations(result) do
    reasons = []

    # Use viral potential from trait_analysis (same source as analysis_traits.virality_scores)
    viral_prob =
      get_in(result, [:trait_analysis, :virality_scores, :viral_potential]) ||
        get_in(result, [:distribution_simulation, :viral_probability]) || 0

    reasons =
      if viral_prob > 0.3 do
        reasons ++ ["Content has #{Float.round(viral_prob * 100, 0)}% viral probability"]
      else
        reasons ++ ["Limited viral potential (#{Float.round(viral_prob * 100, 0)}%)"]
      end

    # Platform optimization
    primary_platform = get_in(result, [:platform_gates, :primary_platform])

    if primary_platform do
      reasons ++ ["Content optimized for #{primary_platform}"]
    else
      reasons
    end
  end

  defp list_assumptions(_result) do
    [
      "Target audience is general",
      "Content goal is engagement",
      "Platform algorithms favor engagement",
      "Historical patterns predict future performance"
    ]
  end

  defp list_epistemic_limits(result) do
    limits = [
      "Cannot predict external events impact",
      "Limited to textual analysis"
    ]

    # Add confidence-based limits
    confidence = extract_confidence(result)

    if confidence < 0.6 do
      limits ++ ["Low confidence limits prediction accuracy"]
    else
      limits
    end
  end
end
