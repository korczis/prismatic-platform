defmodule AppAiDriftWeb.AnalyticsController do
  @moduledoc """
  Analytics and trending API controller
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AppAiDriftWeb.Schemas.{AnalyticsApi, Common}

  tags(["Analytics"])

  operation(:trends,
    summary: "Get trend data",
    parameters: [
      system_id: [in: :query, type: :string, description: "System ID", required: true],
      tenant_id: [in: :query, type: :string, description: "Tenant ID", required: true],
      metric: [in: :query, type: :string, description: "Metric to analyze", required: true],
      start_date: [in: :query, type: :string, description: "Start date (ISO8601)"],
      end_date: [in: :query, type: :string, description: "End date (ISO8601)"]
    ],
    responses: [
      ok: {"Trend data", "application/json", AnalyticsApi.TrendData},
      bad_request: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/analytics/trends
  Get trend analysis for specified metric
  """
  def trends(conn, params) do
    # Validate required parameters
    with {:ok, _} <- validate_required_params(params, ["system_id", "tenant_id", "metric"]),
         {:ok, trend_data} <- AppAiDrift.Analytics.Engine.calculate_trends(params) do
      json(conn, trend_data)
    else
      {:error, :missing_params} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "missing_parameters",
            message: "Missing required parameters: system_id, tenant_id, metric"
          }
        })

      {:error, :invalid_date_format} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_date_format",
            message: "Invalid date format. Please use ISO8601 format."
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            code: "analytics_error",
            message: "Failed to calculate trends",
            details: inspect(reason)
          }
        })
    end
  end

  operation(:distribution,
    summary: "Get distribution data",
    parameters: [
      system_id: [in: :query, type: :string, description: "System ID", required: true],
      tenant_id: [in: :query, type: :string, description: "Tenant ID", required: true],
      metric: [in: :query, type: :string, description: "Metric to analyze", required: true]
    ],
    responses: [
      ok: {"Distribution data", "application/json", AnalyticsApi.DistributionData},
      bad_request: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/analytics/distribution
  Get distribution analysis for specified metric
  """
  def distribution(conn, params) do
    # Validate required parameters
    with {:ok, _} <- validate_required_params(params, ["system_id", "tenant_id", "metric"]),
         {:ok, distribution_data} <- AppAiDrift.Analytics.Engine.calculate_distribution(params) do
      json(conn, distribution_data)
    else
      {:error, :missing_params} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "missing_parameters",
            message: "Missing required parameters: system_id, tenant_id, metric"
          }
        })

      {:error, :insufficient_data} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "insufficient_data",
            message: "Not enough data to calculate distribution"
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            code: "analytics_error",
            message: "Failed to calculate distribution",
            details: inspect(reason)
          }
        })
    end
  end

  # Helper function to validate required parameters
  defp validate_required_params(params, required_fields) do
    missing = Enum.reject(required_fields, &Map.has_key?(params, &1))

    if Enum.empty?(missing) do
      {:ok, params}
    else
      {:error, :missing_params}
    end
  end
end
