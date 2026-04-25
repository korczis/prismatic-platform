# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.MonitoringController do
  @moduledoc """
  REST API controller for continuous monitoring operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  POST /api/perimeter/monitoring/start

  Starts continuous monitoring for an organization's attack surface.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "check_interval": 60,
    "alert_threshold": "medium",
    "webhook_url": "https://hooks.example.com/perimeter",
    "email_alerts": ["admin@example.com"],
    "tenant_id": "tenant-123"
  }
  ```
  """
  def start_monitoring(conn, %{"domain" => domain} = params) do
    opts = build_monitoring_opts(params)

    case PrismaticPerimeter.start_monitoring(domain, opts) do
      {:ok, monitor_id} ->
        json(conn, %{
          success: true,
          domain: domain,
          monitor_id: monitor_id,
          options: opts,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Failed to start monitoring for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Failed to start monitoring",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  def start_monitoring(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameter: domain"
    })
  end

  @doc """
  DELETE /api/perimeter/monitoring/:monitor_id

  Stops monitoring for the given monitor ID.
  """
  def stop_monitoring(conn, %{"monitor_id" => monitor_id}) do
    case PrismaticPerimeter.stop_monitoring(monitor_id) do
      :ok ->
        json(conn, %{
          success: true,
          monitor_id: monitor_id,
          message: "Monitoring stopped successfully",
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Failed to stop monitoring #{monitor_id}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Failed to stop monitoring",
          reason: inspect(reason),
          monitor_id: monitor_id
        })
    end
  end

  @doc """
  GET /api/perimeter/monitoring/:monitor_id

  Gets monitoring status for the given monitor ID.
  """
  def get_monitoring_status(conn, %{"monitor_id" => monitor_id}) do
    case PrismaticPerimeter.get_monitoring_status(monitor_id) do
      {:ok, status} ->
        json(conn, %{
          success: true,
          monitor_id: monitor_id,
          status: status,
          timestamp: DateTime.utc_now()
        })

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          success: false,
          error: "Monitor not found",
          monitor_id: monitor_id
        })

      {:error, reason} ->
        Logger.error("Failed to get monitoring status for #{monitor_id}: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          success: false,
          error: "Failed to get monitoring status",
          reason: inspect(reason),
          monitor_id: monitor_id
        })
    end
  end

  # Private helper functions

  defp build_monitoring_opts(params) do
    [
      check_interval: params["check_interval"],
      alert_threshold: parse_alert_threshold(params["alert_threshold"]),
      webhook_url: params["webhook_url"],
      email_alerts: params["email_alerts"],
      tenant_id: params["tenant_id"]
    ]
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
  end

  defp parse_alert_threshold("minimal"), do: :minimal
  defp parse_alert_threshold("low"), do: :low
  defp parse_alert_threshold("medium"), do: :medium
  defp parse_alert_threshold("high"), do: :high
  defp parse_alert_threshold("critical"), do: :critical
  defp parse_alert_threshold(_), do: :medium
end
