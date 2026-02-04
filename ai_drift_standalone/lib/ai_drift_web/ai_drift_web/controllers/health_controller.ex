defmodule AiDriftWeb.HealthController do
  @moduledoc """
  Health check controller for AI Drift application.

  Provides both basic and detailed health check endpoints to verify
  the application and its dependencies are functioning correctly.
  """

  use AiDriftWeb, :controller
  require Logger

  @doc """
  GET /health
  Basic health check endpoint for load balancers and uptime monitoring
  """
  def index(conn, _params) do
    json(conn, %{
      status: "healthy",
      service: "ai_drift_web",
      version: "1.0.0",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end

  @doc """
  GET /health/detailed
  Detailed health check with database and service connectivity verification
  """
  def detailed(conn, _params) do
    start_time = System.monotonic_time(:millisecond)

    checks = %{
      database: check_database(),
      pubsub: check_pubsub(),
      services: check_services()
    }

    elapsed_ms = System.monotonic_time(:millisecond) - start_time

    overall_status =
      if Enum.all?(checks, fn {_key, %{status: status}} -> status == "healthy" end) do
        "healthy"
      else
        "degraded"
      end

    response = %{
      status: overall_status,
      service: "ai_drift_web",
      version: "1.0.0",
      mode: "standalone",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      elapsed_ms: elapsed_ms,
      checks: checks,
      config: %{
        database: get_database_config(),
        endpoint: get_endpoint_config(),
        drift_settings: get_drift_settings()
      }
    }

    conn
    |> put_status(if overall_status == "healthy", do: 200, else: 503)
    |> json(response)
  end

  defp check_database do
    try do
      # Use the standalone repo module
      repo =
        if Code.ensure_loaded?(AiDriftStandalone.Repo) do
          AiDriftStandalone.Repo
        else
          AiDrift.Repo
        end

      # Execute a simple query to verify connectivity
      case repo.query("SELECT 1", []) do
        {:ok, _result} ->
          %{
            status: "healthy",
            message: "Database connection successful",
            pool_size: repo.config()[:pool_size] || 10
          }
        {:error, reason} ->
          %{
            status: "unhealthy",
            message: "Database query failed",
            error: inspect(reason)
          }
      end
    rescue
      e ->
        %{
          status: "unhealthy",
          message: "Database check failed",
          error: Exception.message(e)
        }
    end
  end

  defp check_pubsub do
    try do
      # Test PubSub by subscribing and unsubscribing
      Phoenix.PubSub.subscribe(AiDrift.PubSub, "health_check")
      Phoenix.PubSub.unsubscribe(AiDrift.PubSub, "health_check")

      %{
        status: "healthy",
        message: "PubSub operational"
      }
    rescue
      e ->
        %{
          status: "unhealthy",
          message: "PubSub check failed",
          error: Exception.message(e)
        }
    end
  end

  defp check_services do
    services = [
      {AiDrift.Ingestion.EventProcessor, "EventProcessor"},
      {AiDrift.Core.DriftDetection, "DriftDetection"},
      {AiDrift.Alerting.AlertManager, "AlertManager"},
      {AiDrift.Governance.DecisionRegistry, "DecisionRegistry"}
    ]

    service_statuses =
      Enum.map(services, fn {module, name} ->
        status =
          case Process.whereis(module) do
            nil -> "not_running"
            pid when is_pid(pid) ->
              if Process.alive?(pid), do: "healthy", else: "unhealthy"
          end

        {name, %{status: status}}
      end)

    overall =
      if Enum.all?(service_statuses, fn {_name, %{status: status}} ->
        status == "healthy"
      end) do
        "healthy"
      else
        "degraded"
      end

    %{
      status: overall,
      services: Map.new(service_statuses)
    }
  end

  defp get_database_config do
    repo =
      if Code.ensure_loaded?(AiDriftStandalone.Repo) do
        AiDriftStandalone.Repo
      else
        AiDrift.Repo
      end

    config = repo.config()

    %{
      database: config[:database],
      hostname: config[:hostname],
      pool_size: config[:pool_size] || 10
    }
  end

  defp get_endpoint_config do
    endpoint =
      if Code.ensure_loaded?(AiDriftStandalone.Endpoint) do
        AiDriftStandalone.Endpoint
      else
        AiDriftWeb.Endpoint
      end

    config = endpoint.config(:http) || endpoint.config(:https)

    %{
      port: config[:port],
      scheme: if(endpoint.config(:https), do: "https", else: "http")
    }
  end

  defp get_drift_settings do
    app =
      if Application.get_env(:ai_drift_standalone, AiDrift) do
        :ai_drift_standalone
      else
        :ai_drift
      end

    config = Application.get_env(app, AiDrift, %{})

    %{
      event_retention_days: config[:event_retention_days] || 90,
      baseline_interval_minutes: config[:baseline_interval_minutes] || 60,
      drift_sensitivity: config[:drift_sensitivity] || 0.75,
      risk_thresholds: config[:risk_thresholds] || %{}
    }
  end
end
