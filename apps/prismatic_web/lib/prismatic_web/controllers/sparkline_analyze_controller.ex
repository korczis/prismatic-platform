defmodule PrismaticWeb.SparklineAnalyzeController do
  @moduledoc """
  OpenAPI Controller for Sparkline CORE Testing Interface

  Provides a clean, OpenAPI-documented endpoint for non-developers to manually test
  Sparkline CORE responses via Swagger UI. This is a testing interface focused on
  epistemic validation and determinism verification.

  ## Endpoint

  POST /api/sparkline/v1/analyze - Main analysis endpoint with OpenAPI documentation

  ## Purpose

  - Manual testing of Sparkline CORE outputs
  - Comparison between LITE vs CORE modes
  - Determinism verification
  - Epistemic correctness validation

  ## Architecture

  - Uses canonical Sparkline.Core.Orchestrator.analyze/1 entrypoint
  - Provides structured response with meta, summary, and raw output
  - No business logic - pure passthrough to CORE with formatting
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias PrismaticWeb.Schemas.SparklineAnalyzeApi
  alias Sparkline.Core.Orchestrator

  require Logger

  tags(["Sparkline CORE Testing"])

  operation(:analyze,
    summary: "Analyze content using Sparkline CORE engine",
    description: """
    Analyze content using Sparkline LITE or CORE mode for epistemic and engagement analysis.

    **LITE Mode**: Fast epistemic confidence analysis (~100ms)
    - Content vs model confidence split
    - Truth claims extraction
    - Uncertainty markers identification

    **CORE Mode**: Full system simulation (~8s)
    - All LITE features plus:
    - Monte Carlo engagement distribution
    - Platform algorithmic gates analysis
    - Counterfactual "what if" scenarios
    - Audience resonance modeling

    **Determinism**: Same input produces identical output for testing reliability.

    **Use Cases**:
    - Manual testing by non-developers
    - Epistemic validation
    - Determinism verification
    - LITE vs CORE comparison
    """,
    parameters: [],
    request_body: {"Content analysis request", "application/json", SparklineAnalyzeApi.AnalyzeRequest},
    responses: %{
      200 => {"Analysis completed successfully", "application/json", SparklineAnalyzeApi.AnalyzeResponse},
      400 => {"Invalid request", "application/json", SparklineAnalyzeApi.ErrorResponse},
      422 => {"Validation error", "application/json", SparklineAnalyzeApi.ErrorResponse},
      500 => {"Analysis failed", "application/json", SparklineAnalyzeApi.ErrorResponse}
    }
  )

  def analyze(conn, params) do
    with {:ok, validated_params} <- validate_request(params),
         request = build_core_request(validated_params),
         {:ok, core_result} <- Orchestrator.analyze(request) do
      response = format_response(core_result, validated_params)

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
            message: "Platform must be one of: linkedin, x, instagram, tiktok",
            details: "Use a supported social media platform identifier"
          }
        })

      {:error, :invalid_mode} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_mode",
            message: "Mode must be 'lite' or 'core'",
            details: "LITE for fast epistemic analysis, CORE for full simulation"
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
         {:ok, timing} <- validate_timing(params["timing"]),
         {:ok, mode} <- validate_mode(params["mode"]) do
      {:ok,
       %{
         content: content,
         platform: platform,
         timing: timing,
         mode: mode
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

  defp validate_platform(platform) when platform in ["linkedin", "x", "instagram", "tiktok"] do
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

  defp validate_mode("lite"), do: {:ok, :lite}
  defp validate_mode("core"), do: {:ok, :core}
  # Default to CORE for testing
  defp validate_mode(nil), do: {:ok, :core}
  defp validate_mode(_), do: {:error, :invalid_mode}

  defp timing_to_hour("morning"), do: 9
  defp timing_to_hour("evening"), do: 18
  defp timing_to_hour("now"), do: DateTime.utc_now().hour
  defp timing_to_hour(_), do: 14

  defp build_core_request(%{content: content, platform: platform, timing: hour, mode: mode}) do
    %{
      text: content,
      mode: mode,
      author: "swagger_tester",
      context: %{
        platform: platform,
        current_hour: hour,
        target_audience: "professional",
        content_goal: "engagement",
        iterations: 1000,
        target_archetypes: ["builders", "managers"]
      },
      options: []
    }
  end

  defp format_response(core_result, request_params) do
    %{
      meta: %{
        request_id: core_result.request_id,
        engine_version: "1.0.0",
        mode: Atom.to_string(core_result.mode),
        timestamp: core_result.timestamp,
        processing_time_ms: core_result.orchestration_time_ms
      },
      summary: build_summary(core_result),
      raw: core_result
    }
  end

  defp build_summary(core_result) do
    summary = %{
      confidence: extract_confidence(core_result),
      warnings: extract_warnings(core_result)
    }

    case core_result.mode do
      :lite ->
        Map.merge(summary, %{
          top_scenario: "LITE mode - epistemic analysis only",
          platform_gate: "Not available in LITE mode"
        })

      :core ->
        Map.merge(summary, %{
          top_scenario: extract_top_scenario(core_result),
          platform_gate: extract_platform_gate(core_result)
        })
    end
  end

  defp extract_confidence(%{lite_results: lite_results}) when is_map(lite_results) do
    Map.get(lite_results, :confidence_score, 0.0)
  end

  defp extract_confidence(%{summary: summary}) when is_map(summary) do
    Map.get(summary, :confidence_score, 0.0)
  end

  defp extract_confidence(_), do: 0.0

  defp extract_warnings(core_result) do
    warnings = []

    # Check for epistemic warnings
    warnings =
      case get_in(core_result, [:lite_results, :uncertainty_markers]) do
        markers when is_list(markers) and length(markers) > 0 ->
          warnings ++ ["High uncertainty detected: #{length(markers)} uncertainty markers"]

        _ ->
          warnings
      end

    # Check for low confidence
    confidence = extract_confidence(core_result)

    warnings =
      if confidence < 0.5 do
        warnings ++ ["Low confidence: #{Float.round(confidence, 2)} - results may be unreliable"]
      else
        warnings
      end

    # Check for errors
    warnings =
      case Map.get(core_result, :errors, []) do
        [] -> warnings
        errors -> warnings ++ ["Analysis errors: #{length(errors)} issues encountered"]
      end

    warnings
  end

  defp extract_top_scenario(core_result) do
    case get_in(core_result, [:core_results, :counterfactual, :counterfactual_scenarios]) do
      scenarios when is_list(scenarios) and length(scenarios) > 0 ->
        scenario = List.first(scenarios)
        type = Map.get(scenario, :scenario_type, "unknown")
        improvement = Map.get(scenario, :expected_improvement_pct, 0)
        "#{type}: +#{Float.round(improvement, 1)}% improvement"

      _ ->
        "No counterfactual scenarios available"
    end
  end

  defp extract_platform_gate(core_result) do
    case get_in(core_result, [:core_results, :platform, :gate_analysis]) do
      gate_analysis when is_map(gate_analysis) ->
        gates = Map.keys(gate_analysis)

        passed =
          Enum.count(gates, fn gate ->
            get_in(gate_analysis, [gate, :passed]) == true
          end)

        "#{passed}/#{length(gates)} gates passed"

      _ ->
        "Platform gate analysis unavailable"
    end
  end
end
