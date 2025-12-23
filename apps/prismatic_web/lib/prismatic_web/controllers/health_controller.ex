defmodule PrismaticWeb.HealthController do
  @moduledoc """
  Health check endpoint controller for Prismatic Platform.

  Provides comprehensive health monitoring for all platform components with
  degradation-aware status reporting. Designed for automated health checks,
  load balancers, and operational monitoring.

  ## Endpoints

  - GET /health.json - JSON health status (this controller)
  - GET /health - LiveView dashboard (see HealthLive)

  ## Security

  Does not expose sensitive configuration like connection strings or credentials.
  Only reports component status, latency metrics, and sanitized error messages.
  """

  use PrismaticWeb, :controller

  @doc """
  Legacy health check endpoint (maintains backward compatibility).

  Redirects to standardized health check format.
  """
  @spec health(term(), term()) :: term()
  def health(conn, params) do
    index(conn, params)
  end


  @doc """
  Returns comprehensive health check status as JSON.

  Uses the centralized Prismatic.Health module for consistent health checks
  across all interfaces (JSON API, LiveView, smoke tests).

  ## Response Format

      {
        "status": "ok|degraded|down",
        "checked_at": "2025-10-29T10:30:00Z",
        "components": [
          {
            "name": "db",
            "status": "ok",
            "latency_ms": 12,
            "error": null
          },
          ...
        ]
      }

  ## Status Codes

  - 200: System operational (ok or degraded)
  - 503: System down (critical components failed)
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    health_result = Prismatic.Health.check()

    status_code =
      case health_result.status do
        "down" -> 503
        _ -> 200
      end

    conn
    |> put_status(status_code)
    |> json(health_result)
  end
end
