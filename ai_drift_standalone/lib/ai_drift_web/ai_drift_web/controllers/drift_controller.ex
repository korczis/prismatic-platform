defmodule AiDriftWeb.DriftController do
  @moduledoc """
  Drift detection API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{DriftApi, Common}
  alias AiDrift.Detection.DriftDetector
  alias AiDrift.Storage.{EventStore, DriftDetectionStore, BaselineStore}

  tags(["Drift Detection"])

  operation(:analyze,
    summary: "Analyze drift",
    request_body: {"Drift analysis request", "application/json", DriftApi.DriftAnalysisRequest},
    responses: [
      ok: {"Drift analysis response", "application/json", DriftApi.DriftAnalysisResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  POST /api/v1/drift/analyze
  Analyze drift for given system
  """
  def analyze(conn, params) do
    with {:ok, validated_params} <- validate_analyze_params(params),
         {:ok, events} <- fetch_events_for_analysis(validated_params),
         {:ok, _baseline} <- ensure_baseline(validated_params),
         {:ok, detection_result} <- perform_drift_detection(events, validated_params) do
      # Format response according to OpenAPI spec
      response = %{
        detection: %{
          id: Map.get(detection_result, :detection_id, Ecto.UUID.generate()),
          system_id: validated_params.system_id,
          tenant_id: validated_params.tenant_id,
          detected: detection_result.drift_detected,
          magnitude: detection_result.confidence,
          confidence: detection_result.confidence,
          algorithm: to_string(detection_result.drift_type),
          detected_at: DateTime.to_iso8601(detection_result.timestamp),
          details: detection_result.details
        },
        recommendations: generate_recommendations(detection_result)
      }

      json(conn, response)
    else
      {:error, :no_baseline} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "No baseline available for system. Please establish a baseline first."})

      {:error, :insufficient_data} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "Insufficient data for drift analysis. Minimum 100 events required."})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  defp validate_analyze_params(params) do
    required_fields = ["system_id", "tenant_id"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      {:ok,
       %{
         system_id: params["system_id"],
         tenant_id: params["tenant_id"],
         algorithm: params["algorithm"] || "auto",
         start_time: parse_time(params["start_time"]),
         end_time: parse_time(params["end_time"]) || DateTime.utc_now(),
         min_confidence: Map.get(params, "min_confidence", 0.0)
       }}
    else
      {:error, :missing_required_fields}
    end
  end

  defp fetch_events_for_analysis(%{
         tenant_id: tenant_id,
         start_time: start_time,
         end_time: end_time
       }) do
    # Default to last 24 hours if no start_time specified
    actual_start = start_time || DateTime.add(end_time, -24 * 3600, :second)

    case EventStore.get_events(tenant_id, actual_start, end_time, limit: 1000) do
      {:ok, events} when length(events) >= 100 ->
        {:ok, events}

      {:ok, _events} ->
        {:error, :insufficient_data}

      error ->
        error
    end
  end

  defp ensure_baseline(%{system_id: system_id, tenant_id: tenant_id}) do
    # Check if active baseline exists for this specific system
    case BaselineStore.get_active_baseline(tenant_id, system_id) do
      {:ok, nil} ->
        {:error, :no_baseline}

      {:ok, baseline} ->
        {:ok, baseline}

      error ->
        error
    end
  end

  defp perform_drift_detection(events, %{system_id: system_id, tenant_id: tenant_id}) do
    DriftDetector.detect(events, system_id, tenant_id)
  end

  defp generate_recommendations(detection_result) do
    cond do
      not detection_result.drift_detected ->
        ["Continue monitoring", "No immediate action required"]

      detection_result.confidence >= 0.9 ->
        [
          "Critical drift detected - immediate investigation required",
          "Review recent system changes",
          "Consider rolling back to previous baseline",
          "Alert stakeholders"
        ]

      detection_result.confidence >= 0.7 ->
        [
          "Significant drift detected - investigation recommended",
          "Compare with historical patterns",
          "Monitor closely for continued drift",
          "Prepare mitigation strategy"
        ]

      detection_result.confidence >= 0.5 ->
        [
          "Moderate drift detected - enhanced monitoring advised",
          "Review feature distributions",
          "Check for data quality issues"
        ]

      true ->
        [
          "Minor drift detected - continue monitoring",
          "Document for trend analysis"
        ]
    end
  end

  defp parse_time(nil), do: nil

  defp parse_time(time_string) when is_binary(time_string) do
    case DateTime.from_iso8601(time_string) do
      {:ok, datetime, _offset} -> datetime
      _ -> nil
    end
  end

  defp parse_time(datetime), do: datetime

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: to_string(reason)
  defp format_error({:database_error, msg}), do: "Database error: #{msg}"
  defp format_error(_reason), do: "An unexpected error occurred"

  operation(:index,
    summary: "List drift detections",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      detected: [in: :query, type: :boolean, description: "Filter by detection status"]
    ],
    responses: [
      ok:
        {"Drift detections", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             detections: %OpenApiSpex.Schema{type: :array, items: DriftApi.DriftDetection}
           }
         }}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/drift/detections
  List drift detection history
  """
  def index(conn, params) do
    # Extract tenant_id from auth context or params
    # For now, using from params - should come from auth middleware in production
    tenant_id = params["tenant_id"] || get_tenant_from_auth(conn)

    if tenant_id do
      # Build filter options from query params
      opts = build_filter_options(params)

      case DriftDetectionStore.get_detections(tenant_id, opts) do
        {:ok, detections} ->
          # Format detections for API response
          formatted_detections = Enum.map(detections, &format_detection/1)
          json(conn, %{detections: formatted_detections})

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{error: format_error(reason)})
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{error: "tenant_id is required"})
    end
  end

  defp get_tenant_from_auth(conn) do
    # In production, extract from JWT or session
    # For now, check header or return nil
    case get_req_header(conn, "x-tenant-id") do
      [tenant_id | _] -> tenant_id
      _ -> nil
    end
  end

  defp build_filter_options(params) do
    opts = []

    opts = if params["system_id"], do: [{:system_id, params["system_id"]} | opts], else: opts

    opts =
      case params["detected"] do
        "true" -> [{:drift_detected, true} | opts]
        "false" -> [{:drift_detected, false} | opts]
        _ -> opts
      end

    opts = if params["severity"], do: [{:severity, params["severity"]} | opts], else: opts

    opts =
      case parse_time(params["start_time"]) do
        nil -> opts
        time -> [{:start_time, time} | opts]
      end

    opts =
      case parse_time(params["end_time"]) do
        nil -> opts
        time -> [{:end_time, time} | opts]
      end

    opts =
      case Integer.parse(params["limit"] || "100") do
        {limit, _} when limit > 0 and limit <= 1000 -> [{:limit, limit} | opts]
        _ -> [{:limit, 100} | opts]
      end

    opts =
      case Integer.parse(params["offset"] || "0") do
        {offset, _} when offset >= 0 -> [{:offset, offset} | opts]
        _ -> opts
      end

    opts
  end

  defp format_detection(detection) do
    %{
      id: detection.id,
      system_id: detection.system_id,
      tenant_id: detection.tenant_id,
      detected: detection.drift_type != "none",
      drift_type: detection.drift_type,
      confidence: detection.confidence,
      severity: detection.severity,
      detected_at: DateTime.to_iso8601(detection.detected_at),
      metrics: detection.metrics,
      acknowledged: detection.acknowledged,
      acknowledged_by: detection.acknowledged_by,
      acknowledged_at: format_datetime(detection.acknowledged_at)
    }
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(datetime), do: DateTime.to_iso8601(datetime)

  @doc """
  POST /api/v1/drift/detect
  Stateless drift detection (for batch analysis - tier scripts)
  """
  def detect(conn, params) do
    # Validate required fields for stateless detection
    with {:ok, validated_params} <- validate_stateless_params(params),
         {:ok, detection_result} <- perform_stateless_detection(validated_params) do

      # Format response to match tier script expectations
      response = %{
        drift_detected: detection_result.drift_detected,
        combined_p: detection_result.combined_p,
        weighted_confidence: detection_result.weighted_confidence,
        votes_ratio: detection_result.votes_ratio,
        trinity: %{
          level: if(detection_result.drift_detected, do: :critical, else: :none)
        }
      }

      json(conn, response)
    else
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  defp validate_stateless_params(params) do
    required_fields = ["baseline_values", "current_values"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      baseline_values = params["baseline_values"]
      current_values = params["current_values"]

      # Hard validation: abort if any field is null/empty
      cond do
        is_nil(baseline_values) or baseline_values == [] ->
          {:error, "baseline_values cannot be null or empty"}

        is_nil(current_values) or current_values == [] ->
          {:error, "current_values cannot be null or empty"}

        not is_list(baseline_values) ->
          {:error, "baseline_values must be an array"}

        not is_list(current_values) ->
          {:error, "current_values must be an array"}

        true ->
          {:ok, %{
            baseline_values: baseline_values,
            current_values: current_values,
            config: params["config"] || %{},
            metadata: params["metadata"] || %{}
          }}
      end
    else
      {:error, :missing_required_fields}
    end
  end

  defp perform_stateless_detection(%{baseline_values: baseline, current_values: current}) do
    # Statistical comparison using t-test approximation
    # Compares means and variances to detect distribution drift

    baseline_mean = Enum.sum(baseline) / length(baseline)
    current_mean = Enum.sum(current) / length(current)

    # Simple t-test approximation
    baseline_var = calculate_variance(baseline, baseline_mean)
    current_var = calculate_variance(current, current_mean)

    pooled_std = :math.sqrt((baseline_var + current_var) / 2)
    t_stat = abs(baseline_mean - current_mean) / (pooled_std / :math.sqrt(length(baseline)))

    # Rough p-value approximation (should use proper t-distribution)
    p_value = max(0.001, 2 * (1 - :math.exp(-0.717 * t_stat - 0.416 * t_stat * t_stat)))
    p_value = min(1.0, p_value)

    drift_detected = p_value < 0.05
    confidence = 1.0 - p_value

    {:ok, %{
      drift_detected: drift_detected,
      combined_p: p_value,
      weighted_confidence: confidence,
      votes_ratio: if(drift_detected, do: 1.0, else: 0.0)
    }}
  end

  defp calculate_variance(values, mean) do
    sum_squares = values
                  |> Enum.map(fn x -> (x - mean) * (x - mean) end)
                  |> Enum.sum()

    sum_squares / (length(values) - 1)
  end
end
