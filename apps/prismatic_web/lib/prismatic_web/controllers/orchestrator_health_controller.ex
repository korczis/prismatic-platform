defmodule PrismaticWeb.OrchestratorHealthController do
  @moduledoc """
  HTTP endpoints for orchestrator health checks and metrics export.

  Provides Kubernetes-compatible health probes and Prometheus metrics
  for production monitoring and observability.

  ## Endpoints

  ### Health Checks

  - `GET /api/orchestrator/health` - Detailed health report (JSON)
  - `GET /api/orchestrator/health/live` - Kubernetes liveness probe
  - `GET /api/orchestrator/health/ready` - Kubernetes readiness probe

  ### Metrics

  - `GET /api/orchestrator/metrics` - Prometheus metrics (text format)
  - `GET /api/orchestrator/metrics/json` - JSON metrics export

  ## Response Formats

  ### Detailed Health (JSON)

      {
        "status": "healthy",
        "checked_at": "2025-11-26T15:30:00Z",
        "components": [
          {
            "name": "dag_scheduler",
            "status": "healthy",
            "latency_ms": 2,
            "details": {...}
          }
        ],
        "summary": {
          "healthy": 8,
          "degraded": 0,
          "unhealthy": 0,
          "unavailable": 0
        }
      }

  ### Liveness Probe (HTTP Status)

      200 OK - System operational
      503 Service Unavailable - System unhealthy

  ### Readiness Probe (HTTP Status)

      200 OK - All components healthy
      503 Service Unavailable - One or more components degraded

  ### Prometheus Metrics (Text)

      # HELP prismatic_orchestrator_health_status Overall health status
      # TYPE prismatic_orchestrator_health_status gauge
      prismatic_orchestrator_health_status 2
      ...
  """

  use PrismaticWeb, :controller

  alias Prismatic.Orchestrator.{HealthChecker, MetricsExporter}

  require Logger

  @doc """
  Detailed health check endpoint.

  Returns comprehensive health report with all component statuses.

  ## HTTP Response

  - 200 OK - System healthy or degraded
  - 503 Service Unavailable - System unhealthy
  """
  def health(conn, _params) do
    case HealthChecker.check() do
      {:ok, health} ->
        status_code =
          case health.status do
            status when status in [:healthy, :degraded] -> 200
            _ -> 503
          end

        conn
        |> put_status(status_code)
        |> json(%{
          status: to_string(health.status),
          checked_at: DateTime.to_iso8601(health.checked_at),
          components: format_components(health.components),
          summary: health.summary
        })
    end
  end

  @doc """
  Kubernetes liveness probe.

  Indicates if the system is alive and can recover from degraded state.
  Should trigger restart only if system is completely broken.

  ## HTTP Response

  - 200 OK - System alive (healthy or degraded)
  - 503 Service Unavailable - System dead (requires restart)
  """
  def liveness(conn, _params) do
    case HealthChecker.health_probe() do
      {:ok, :pass} ->
        conn
        |> put_status(200)
        |> json(%{status: "pass"})

      {:error, :fail} ->
        conn
        |> put_status(503)
        |> json(%{status: "fail"})
    end
  end

  @doc """
  Kubernetes readiness probe.

  Indicates if the system is ready to receive traffic.
  Should return success only if all components are fully operational.

  ## HTTP Response

  - 200 OK - Ready to receive traffic
  - 503 Service Unavailable - Not ready (degraded or unhealthy)
  """
  def readiness(conn, _params) do
    case HealthChecker.readiness_probe() do
      {:ok, :ready} ->
        conn
        |> put_status(200)
        |> json(%{status: "ready"})

      {:error, :not_ready} ->
        conn
        |> put_status(503)
        |> json(%{status: "not_ready"})
    end
  end

  @doc """
  Prometheus metrics endpoint.

  Returns metrics in Prometheus text format for scraping.

  ## HTTP Response

  - 200 OK - Metrics in Prometheus format
  - Content-Type: text/plain; version=0.0.4; charset=utf-8
  """
  def metrics(conn, _params) do
    metrics_text = MetricsExporter.export_prometheus()

    conn
    |> put_resp_content_type("text/plain; version=0.0.4")
    |> send_resp(200, metrics_text)
  end

  @doc """
  JSON metrics endpoint.

  Returns metrics in JSON format for custom monitoring integrations.

  ## HTTP Response

  - 200 OK - Metrics in JSON format
  """
  def metrics_json(conn, _params) do
    metrics_json = MetricsExporter.export_json()

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, metrics_json)
  end

  # Private Functions

  defp format_components(components) do
    Enum.map(components, fn component ->
      %{
        name: to_string(component.name),
        status: to_string(component.status),
        latency_ms: component.latency_ms,
        details: component.details,
        error: component.error
      }
    end)
  end
end
