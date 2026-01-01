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

  @doc """
  Kubernetes-style liveness probe endpoint.

  Fast check - only verifies application is running and responsive.
  Does NOT check database or external dependencies.

  Used by load balancers for quick failure detection.

  ## Response

  - 200: Application is alive and responding
  - 503: Application is not responding (should restart)
  """
  @spec live(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def live(conn, _params) do
    # Minimal check - just verify application is running
    conn
    |> put_status(200)
    |> json(%{
      status: "ok",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      check: "liveness"
    })
  end

  @doc """
  Kubernetes-style readiness probe endpoint.

  Comprehensive check - verifies application AND critical dependencies.
  Checks database connectivity and other essential services.

  Used by load balancers for routing decisions.

  ## Response

  - 200: Application is ready to serve traffic
  - 503: Application is alive but not ready (temporary issues)
  """
  @spec ready(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def ready(conn, _params) do
    # Comprehensive readiness check
    case check_readiness() do
      {:ok, checks} ->
        conn
        |> put_status(200)
        |> json(%{
          status: "ready",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          checks: checks
        })

      {:error, failed_checks} ->
        conn
        |> put_status(503)
        |> json(%{
          status: "not_ready",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          failed_checks: failed_checks
        })
    end
  end

  # Private helper to check readiness
  defp check_readiness do
    checks = [
      check_database(),
      check_phoenix_endpoint(),
      check_pubsub()
    ]

    failed = Enum.filter(checks, fn {status, _name} -> status == :error end)

    if Enum.empty?(failed) do
      {:ok, Enum.map(checks, fn {:ok, name} -> %{component: name, status: "ok"} end)}
    else
      {:error, Enum.map(failed, fn {:error, name} -> %{component: name, status: "failed"} end)}
    end
  end

  defp check_database do
    try do
      Prismatic.Repo.query!("SELECT 1", [], timeout: 5000)
      {:ok, "database"}
    rescue
      _ -> {:error, "database"}
    end
  end

  defp check_phoenix_endpoint do
    if Process.whereis(PrismaticWeb.Endpoint) do
      {:ok, "phoenix_endpoint"}
    else
      {:error, "phoenix_endpoint"}
    end
  end

  defp check_pubsub do
    if Process.whereis(Prismatic.PubSub) do
      {:ok, "pubsub"}
    else
      {:error, "pubsub"}
    end
  end
end
