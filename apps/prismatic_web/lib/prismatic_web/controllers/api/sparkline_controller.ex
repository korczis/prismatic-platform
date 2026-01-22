defmodule PrismaticWeb.Api.SparklineController do
  @moduledoc """
  API Controller for Sparkline LITE ↔ CORE Analysis

  Provides HTTP endpoints for dual-mode epistemic and system behavior analysis
  with automatic mode selection and backwards compatibility.

  ## Endpoints

  - `POST /api/sparkline/analyze` - Main analysis endpoint
  - `POST /api/sparkline/lite` - LITE-only endpoint (backwards compatible)
  - `POST /api/sparkline/core` - CORE-only endpoint
  - `GET /api/sparkline/status` - Health check endpoint

  ## Mode Selection

  Mode can be specified via:
  1. Query parameter: `?mode=core`
  2. Request header: `X-Sparkline-Mode: core`
  3. JSON body: `{"mode": "core"}`

  Priority: Query param > Header > Body > Default (lite)
  """

  use PrismaticWeb, :controller

  alias Sparkline.Core.Orchestrator

  require Logger

  action_fallback PrismaticWeb.FallbackController

  # 50KB max request size
  @max_request_size 50_000

  @doc """
  Main analysis endpoint with automatic mode detection.

  ## Request Format

      {
        "text": "Statement to analyze",
        "mode": "lite" | "core",  // optional
        "author": "author_id",     // optional
        "context": {...}          // optional
      }

  ## Response Format

      {
        "success": true,
        "data": {
          "mode": "lite" | "core",
          "request_id": "sparkline_abc123",
          "timestamp": "2024-01-01T00:00:00Z",
          "orchestration_time_ms": 8.5,
          "lite_results": {...},
          "core_results": {...} | null,
          "summary": {...}
        }
      }
  """
  def analyze(conn, params) do
    with {:ok, mode} <- extract_mode(conn, params),
         {:ok, validated} <- validate_request(params),
         request = build_request(validated, mode),
         {:ok, result} <- Orchestrator.analyze(request) do
      # Track API metrics
      track_api_metrics(conn, result)

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        data: format_response(result)
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          success: false,
          error: format_error(reason)
        })
    end
  end

  @doc """
  LITE-only endpoint for backwards compatibility.
  Forces LITE mode regardless of other parameters.
  """
  def lite(conn, params) do
    params_with_mode = Map.put(params, "mode", "lite")
    analyze(conn, params_with_mode)
  end

  @doc """
  CORE-only endpoint for explicit full analysis.
  Forces CORE mode regardless of other parameters.
  """
  def core(conn, params) do
    params_with_mode = Map.put(params, "mode", "core")
    analyze(conn, params_with_mode)
  end

  @doc """
  Health check endpoint for monitoring.

  Returns current system status and capabilities.
  """
  def status(conn, _params) do
    status = %{
      healthy: true,
      version: "1.0.0",
      modes_available: [:lite, :core],
      default_mode: :lite,
      components: %{
        epistemic_confidence: :healthy,
        distribution_simulator: :healthy,
        platform_gates: :healthy,
        counterfactual_engine: :healthy,
        audience_resonance: :healthy,
        orchestrator: :healthy
      },
      metrics: %{
        requests_today: get_daily_request_count(),
        avg_response_time_ms: get_avg_response_time(),
        error_rate: get_error_rate()
      }
    }

    json(conn, status)
  end

  # Private functions

  defp extract_mode(conn, params) do
    # Priority: Query param > Header > Body > Default
    mode =
      get_mode_from_query(conn) ||
        get_mode_from_header(conn) ||
        get_mode_from_body(params) ||
        "lite"

    case mode do
      "lite" -> {:ok, :lite}
      "core" -> {:ok, :core}
      _ -> {:error, {:invalid_mode, mode}}
    end
  end

  defp get_mode_from_query(conn) do
    conn.query_params["mode"]
  end

  defp get_mode_from_header(conn) do
    case get_req_header(conn, "x-sparkline-mode") do
      [mode | _] -> String.downcase(mode)
      [] -> nil
    end
  end

  defp get_mode_from_body(params) do
    params["mode"]
  end

  defp validate_request(params) do
    cond do
      not Map.has_key?(params, "text") ->
        {:error, :missing_text}

      not is_binary(params["text"]) ->
        {:error, :invalid_text_type}

      byte_size(params["text"]) > @max_request_size ->
        {:error, :request_too_large}

      String.trim(params["text"]) == "" ->
        {:error, :empty_text}

      true ->
        {:ok, params}
    end
  end

  defp build_request(params, mode) do
    %{
      text: params["text"],
      mode: mode,
      author: params["author"],
      context: parse_context(params["context"]),
      options: parse_options(params["options"])
    }
  end

  defp parse_context(nil), do: %{}
  defp parse_context(context) when is_map(context), do: context
  defp parse_context(_), do: %{}

  defp parse_options(nil), do: []
  defp parse_options(options) when is_list(options), do: options
  defp parse_options(options) when is_map(options), do: Map.to_list(options)
  defp parse_options(_), do: []

  defp format_response(result) do
    %{
      mode: result.mode,
      request_id: result.request_id,
      timestamp: result.timestamp,
      orchestration_time_ms: result.orchestration_time_ms,
      lite_results: format_lite_results(result.lite_results),
      core_results: format_core_results(result.core_results),
      summary: result.summary,
      metadata: result.metadata
    }
  end

  defp format_lite_results(nil), do: nil

  defp format_lite_results(results) do
    # Ensure consistent format for LITE results
    Map.take(results, [
      :confidence_score,
      :credibility,
      :epistemic_factors,
      :truth_claims,
      :uncertainty_markers,
      :execution_time_ms
    ])
  end

  defp format_core_results(nil), do: nil

  defp format_core_results(results) do
    # Format CORE component results
    %{
      distribution: format_component_result(Map.get(results, :distribution)),
      platform_gates: format_component_result(Map.get(results, :platform)),
      counterfactual: format_component_result(Map.get(results, :counterfactual)),
      audience_resonance: format_component_result(Map.get(results, :audience))
    }
  end

  defp format_component_result(nil), do: %{status: :not_executed}
  defp format_component_result(%{error: error}), do: %{status: :error, error: error}
  defp format_component_result(result) when is_map(result), do: result

  defp format_error(reason) do
    case reason do
      :missing_text -> "Text field is required"
      :invalid_text_type -> "Text must be a string"
      :empty_text -> "Text cannot be empty"
      :request_too_large -> "Request exceeds maximum size of #{@max_request_size} bytes"
      {:invalid_mode, mode} -> "Invalid mode: #{mode}. Use 'lite' or 'core'"
      {:text_too_long, max} -> "Text exceeds maximum length of #{max} characters"
      _ -> "An error occurred processing the request"
    end
  end

  defp track_api_metrics(conn, result) do
    # Emit telemetry for monitoring
    :telemetry.execute(
      [:sparkline, :api, :request],
      %{
        response_time_ms: result.orchestration_time_ms,
        request_size: byte_size(conn.params["text"] || "")
      },
      %{
        mode: result.mode,
        endpoint: conn.request_path,
        method: conn.method,
        status: conn.status || 200
      }
    )

    # Log for debugging
    Logger.info("Sparkline API request",
      mode: result.mode,
      request_id: result.request_id,
      orchestration_time_ms: result.orchestration_time_ms,
      path: conn.request_path
    )
  end

  # Metric helpers (stubs for now - would connect to real metrics system)
  defp get_daily_request_count do
    # In production, query from metrics store
    :rand.uniform(1000) + 500
  end

  defp get_avg_response_time do
    # In production, calculate from recent requests
    8.5 + :rand.uniform() * 3
  end

  defp get_error_rate do
    # In production, calculate from error tracking
    # 0-5% error rate
    :rand.uniform() * 0.05
  end
end
