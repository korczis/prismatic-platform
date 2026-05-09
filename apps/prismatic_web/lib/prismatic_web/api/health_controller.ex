defmodule PrismaticWeb.API.HealthController do
  @moduledoc """
  Comprehensive Health API Controller following NO MERCY principles.

  Provides detailed system health information for monitoring,
  alerting, and operational diagnostics.

  ## Endpoints

  - GET /api/v1/health - Comprehensive health report
  - GET /api/v1/health/live - Fast liveness check
  - GET /api/v1/health/ready - Readiness probe
  - GET /api/v1/health/components - Individual component status
  - GET /api/v1/health/history - Health check history
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.HealthMonitor

  require Logger

  # `:persistent_term` cache TTL for the comprehensive health report.
  # The full HealthMonitor scan touches database, ETS, file I/O, meilisearch,
  # and external services (~50-150ms cold). For monitoring probes hitting
  # `/api/v1/health` every few seconds, recomputing every time is wasteful
  # AND breaches the 10ms perf budget. 5s TTL balances freshness vs. cost.
  @health_cache_key :prismatic_api_health_cache
  @health_cache_ttl_ms 5_000

  @doc """
  Comprehensive health check with detailed component information.

  Returns complete system health report including:
  - Overall status (healthy/degraded/critical)
  - Individual component status
  - Performance metrics
  - Recommendations for issues

  Uses a 5s `:persistent_term` cache so monitoring probes don't trigger
  expensive component scans on every poll. Cache hits return in <1ms.
  """
  def index(conn, _params) do
    start_time = System.monotonic_time(:millisecond)

    try do
      health_report = cached_or_compute_health()

      # Add API metadata
      api_metadata = %{
        api_version: "1.0.0",
        check_duration_ms: System.monotonic_time(:millisecond) - start_time,
        timestamp: DateTime.to_iso8601(DateTime.utc_now()),
        request_id: get_request_id(conn),
        cached: health_report[:_cached_at] != nil
      }

      response = Map.put(health_report, :meta, api_metadata)

      status_code =
        case health_report.overall_status do
          :healthy -> 200
          :degraded -> 200
          :critical -> 503
          _ -> 503
        end

      conn
      |> put_status(status_code)
      |> json(response)
    rescue
      e ->
        Logger.error("[HealthAPI] Health check failed: #{Exception.message(e)}")

        conn
        |> put_status(503)
        |> json(%{
          overall_status: :error,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          error: "Health monitoring system failure",
          details: Exception.message(e),
          meta: %{
            api_version: "1.0.0",
            check_duration_ms: System.monotonic_time(:millisecond) - start_time
          }
        })
    end
  end

  defp cached_or_compute_health do
    now = System.monotonic_time(:millisecond)

    case :persistent_term.get(@health_cache_key, nil) do
      {report, expires_at} when expires_at > now ->
        Map.put(report, :_cached_at, expires_at - @health_cache_ttl_ms)

      _ ->
        report = HealthMonitor.check_system_health()
        :persistent_term.put(@health_cache_key, {report, now + @health_cache_ttl_ms})
        report
    end
  end

  @doc """
  Fast liveness check for load balancer health checks.

  Returns minimal response indicating if the application is alive.
  This endpoint should respond within 1 second.
  """
  def liveness(conn, _params) do
    case HealthMonitor.check_liveness() do
      :ok ->
        conn
        |> put_status(200)
        |> json(%{
          status: :alive,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          uptime_ms: get_uptime_ms()
        })

      :error ->
        conn
        |> put_status(503)
        |> json(%{
          status: :not_alive,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          error: "Liveness check failed"
        })
    end
  end

  @doc """
  Readiness probe for Kubernetes/container orchestration.

  Returns whether the application is ready to serve traffic.
  Checks critical components only for fast response.
  """
  def readiness(conn, _params) do
    case HealthMonitor.check_readiness() do
      :ready ->
        conn
        |> put_status(200)
        |> json(%{
          status: :ready,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          ready: true
        })

      :not_ready ->
        conn
        |> put_status(503)
        |> json(%{
          status: :not_ready,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          ready: false,
          reason: "Critical components not operational"
        })

      :error ->
        conn
        |> put_status(503)
        |> json(%{
          status: :error,
          timestamp: DateTime.to_iso8601(DateTime.utc_now()),
          ready: false,
          reason: "Health monitoring system error"
        })
    end
  end

  @doc """
  Individual component status endpoint.

  Returns detailed status for each system component with
  performance metrics and error information.
  """
  def components(conn, _params) do
    health_report = HealthMonitor.check_system_health()

    # Extract component information
    all_components =
      health_report.critical_components ++
        health_report.essential_components ++
        health_report.optional_components

    # Group by status for summary
    components_by_status = Enum.group_by(all_components, & &1.status)

    response = %{
      components: all_components,
      summary: %{
        total: length(all_components),
        ok: length(components_by_status[:ok] || []),
        warning: length(components_by_status[:warning] || []),
        error: length(components_by_status[:error] || []),
        timeout: length(components_by_status[:timeout] || [])
      },
      timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }

    # Return 200 if no critical errors, 503 if any critical component failed
    critical_failed = Enum.any?(health_report.critical_components, &(&1.status == :error))
    status_code = if critical_failed, do: 503, else: 200

    conn
    |> put_status(status_code)
    |> json(response)
  rescue
    e ->
      Logger.error("[HealthAPI] Component check failed: #{Exception.message(e)}")

      conn
      |> put_status(503)
      |> json(%{
        error: "Component health check failed",
        details: Exception.message(e),
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })
  end

  @doc """
  Health check history endpoint.

  Returns recent health check results for trend analysis.
  """
  def history(conn, params) do
    limit = params |> Map.get("limit", "10") |> String.to_integer() |> min(50)

    # Get history from HealthMonitor (would need to implement this)
    # For now, return current status only
    current_health = HealthMonitor.check_system_health()

    response = %{
      history: [current_health],
      meta: %{
        limit: limit,
        count: 1,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }
    }

    conn
    |> put_status(200)
    |> json(response)
  rescue
    e ->
      Logger.error("[HealthAPI] History check failed: #{Exception.message(e)}")

      conn
      |> put_status(500)
      |> json(%{
        error: "Health history retrieval failed",
        details: Exception.message(e),
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })
  end

  @doc """
  System metrics endpoint for monitoring integration.

  Returns key performance metrics for external monitoring systems.
  """
  def metrics(conn, _params) do
    health_report = HealthMonitor.check_system_health()

    # Extract key metrics
    metrics = %{
      uptime_ms: health_report.uptime_ms,
      overall_status: health_report.overall_status,
      component_counts: %{
        critical: length(health_report.critical_components),
        essential: length(health_report.essential_components),
        optional: length(health_report.optional_components)
      },
      component_health: %{
        critical_ok: count_ok_components(health_report.critical_components),
        essential_ok: count_ok_components(health_report.essential_components),
        optional_ok: count_ok_components(health_report.optional_components)
      },
      performance: %{
        average_latency_ms: calculate_average_latency(health_report),
        max_latency_ms: calculate_max_latency(health_report),
        min_latency_ms: calculate_min_latency(health_report)
      },
      timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }

    conn
    |> put_status(200)
    |> json(metrics)
  rescue
    e ->
      Logger.error("[HealthAPI] Metrics check failed: #{Exception.message(e)}")

      conn
      |> put_status(500)
      |> json(%{
        error: "Metrics collection failed",
        details: Exception.message(e),
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })
  end

  # Private helper functions

  defp get_request_id(conn) do
    case get_req_header(conn, "x-request-id") do
      [id] -> id
      _ -> [:positive] |> System.unique_integer() |> Integer.to_string()
    end
  end

  defp get_uptime_ms do
    start_time = Application.get_env(:prismatic_web, :start_time, System.system_time(:second))
    (System.system_time(:second) - start_time) * 1000
  end

  defp count_ok_components(components) do
    Enum.count(components, fn comp -> comp.status == :ok end)
  end

  defp calculate_average_latency(health_report) do
    all_components =
      health_report.critical_components ++
        health_report.essential_components ++
        health_report.optional_components

    latencies =
      all_components
      |> Enum.map(& &1.latency_ms)
      |> Enum.reject(&is_nil/1)

    case latencies do
      [] -> 0
      list -> Float.round(Enum.sum(list) / length(list), 2)
    end
  end

  defp calculate_max_latency(health_report) do
    all_components =
      health_report.critical_components ++
        health_report.essential_components ++
        health_report.optional_components

    all_components
    |> Enum.map(& &1.latency_ms)
    |> Enum.reject(&is_nil/1)
    |> Enum.max(fn -> 0 end)
  end

  defp calculate_min_latency(health_report) do
    all_components =
      health_report.critical_components ++
        health_report.essential_components ++
        health_report.optional_components

    all_components
    |> Enum.map(& &1.latency_ms)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(fn -> 0 end)
  end
end
