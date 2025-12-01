defmodule PrismaticWeb.CIMetricsController do
  @moduledoc """
  REST API controller for CI/CD metrics.

  Exposes performance metrics for monitoring and alerting:
  - GET /api/ci/metrics - Comprehensive metrics dashboard
  - GET /api/ci/metrics/lead_time - Lead time metrics
  - GET /api/ci/metrics/mttr - MTTR metrics
  - GET /api/ci/metrics/cache - Cache hit rates
  - GET /api/ci/metrics/health - Overall health status
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Telemetry.CIMetrics

  @doc """
  Returns comprehensive CI/CD metrics dashboard.

  ## Response

      {
        "lead_time": {
          "average_ms": 420000,
          "average_minutes": 7.0,
          "target_ms": 600000,
          "meets_target": true
        },
        "mttr": {
          "average_ms": 240000,
          "average_minutes": 4.0,
          "target_ms": 300000,
          "meets_target": true
        },
        "flaky_tests": {
          "rate": 0.005,
          "count": 2,
          "target": 0.01,
          "meets_target": true
        },
        "cache_hit_rate": {
          "overall": 0.895,
          "target": 0.80,
          "meets_target": true,
          "by_type": {
            "deps": 0.92,
            "build": 0.88,
            "plt": 0.95,
            "docker": 0.83
          }
        },
        "deployment_success": {
          "rate": 0.985,
          "percentage": 98.5,
          "target": 0.98,
          "meets_target": true
        },
        "change_failure": {
          "rate": 0.015,
          "percentage": 1.5,
          "target": 0.02,
          "meets_target": true
        },
        "health_status": "excellent"
      }
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    metrics = CIMetrics.get_dashboard_metrics()

    conn
    |> put_resp_content_type("application/json")
    |> json(metrics)
  end

  @doc """
  Returns lead time metrics.
  """
  @spec lead_time(term(), term()) :: term()
  def lead_time(conn, params) do
    days = params |> Map.get("days", "7") |> String.to_integer()
    {:ok, avg_lead_time} = CIMetrics.average_lead_time(days)

    metrics = %{
      average_ms: avg_lead_time,
      average_minutes: Float.round(avg_lead_time / 60_000, 2),
      target_ms: 600_000,
      target_minutes: 10,
      meets_target: avg_lead_time <= 600_000,
      period_days: days
    }

    json(conn, metrics)
  end

  @doc """
  Returns MTTR metrics.
  """
  @spec mttr(term(), term()) :: term()
  def mttr(conn, params) do
    days = params |> Map.get("days", "7") |> String.to_integer()
    {:ok, avg_mttr} = CIMetrics.average_mttr(days)

    metrics = %{
      average_ms: avg_mttr,
      average_minutes: Float.round(avg_mttr / 60_000, 2),
      target_ms: 300_000,
      target_minutes: 5,
      meets_target: avg_mttr <= 300_000,
      period_days: days
    }

    json(conn, metrics)
  end

  @doc """
  Returns cache hit rate metrics.
  """
  @spec cache(term(), term()) :: term()
  def cache(conn, _params) do
    rates = CIMetrics.get_cache_hit_rates()
    overall = rates |> Map.values() |> Enum.sum() |> Kernel./(map_size(rates))

    metrics = %{
      overall: Float.round(overall, 3),
      overall_percentage: Float.round(overall * 100, 1),
      target: 0.80,
      target_percentage: 80.0,
      meets_target: overall >= 0.80,
      by_type:
        Map.new(rates, fn {k, v} ->
          {k, %{rate: v, percentage: Float.round(v * 100, 1)}}
        end)
    }

    json(conn, metrics)
  end

  @doc """
  Returns flaky test metrics.
  """
  @spec flaky_tests(term(), term()) :: term()
  def flaky_tests(conn, _params) do
    flaky_tests = CIMetrics.get_flaky_tests()
    # This should come from actual test count
    total_tests = 500
    rate = length(flaky_tests) / max(1, total_tests)

    metrics = %{
      count: length(flaky_tests),
      rate: Float.round(rate, 4),
      percentage: Float.round(rate * 100, 2),
      target: 0.01,
      target_percentage: 1.0,
      meets_target: rate <= 0.01,
      tests: flaky_tests
    }

    json(conn, metrics)
  end

  @doc """
  Returns deployment success rate.
  """
  @spec deployment_success(term(), term()) :: term()
  def deployment_success(conn, params) do
    days = params |> Map.get("days", "30") |> String.to_integer()
    {:ok, success_rate} = CIMetrics.get_deployment_success_rate(days)

    metrics = %{
      rate: success_rate,
      percentage: Float.round(success_rate * 100, 2),
      target: 0.98,
      target_percentage: 98.0,
      meets_target: success_rate >= 0.98,
      period_days: days
    }

    json(conn, metrics)
  end

  @doc """
  Returns change failure rate.
  """
  @spec change_failure(term(), term()) :: term()
  def change_failure(conn, params) do
    days = params |> Map.get("days", "30") |> String.to_integer()
    {:ok, failure_rate} = CIMetrics.get_change_failure_rate(days)

    metrics = %{
      rate: failure_rate,
      percentage: Float.round(failure_rate * 100, 2),
      target: 0.02,
      target_percentage: 2.0,
      meets_target: failure_rate <= 0.02,
      period_days: days
    }

    json(conn, metrics)
  end

  @doc """
  Returns overall CI/CD health status.

  ## Response

      {
        "status": "excellent",
        "score": 100,
        "checks": {
          "lead_time": {"status": "pass", "value": 7.0, "target": 10.0},
          "mttr": {"status": "pass", "value": 4.0, "target": 5.0},
          "flaky_tests": {"status": "pass", "value": 0.5, "target": 1.0},
          "cache_hit_rate": {"status": "pass", "value": 89.5, "target": 80.0},
          "deployment_success": {"status": "pass", "value": 98.5, "target": 98.0},
          "change_failure": {"status": "pass", "value": 1.5, "target": 2.0}
        },
        "timestamp": "2025-10-16T12:00:00Z"
      }
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    metrics = CIMetrics.get_dashboard_metrics()

    checks = %{
      lead_time: %{
        status: if(metrics.lead_time.meets_target, do: "pass", else: "fail"),
        value: metrics.lead_time.average_minutes,
        target: 10.0,
        unit: "minutes"
      },
      mttr: %{
        status: if(metrics.mttr.meets_target, do: "pass", else: "fail"),
        value: metrics.mttr.average_minutes,
        target: 5.0,
        unit: "minutes"
      },
      flaky_tests: %{
        status: if(metrics.flaky_tests.meets_target, do: "pass", else: "fail"),
        value: Float.round(metrics.flaky_tests.rate * 100, 2),
        target: 1.0,
        unit: "percentage"
      },
      cache_hit_rate: %{
        status: if(metrics.cache_hit_rate.meets_target, do: "pass", else: "fail"),
        value: Float.round(metrics.cache_hit_rate.overall * 100, 2),
        target: 80.0,
        unit: "percentage"
      },
      deployment_success: %{
        status: if(metrics.deployment_success.meets_target, do: "pass", else: "fail"),
        value: metrics.deployment_success.percentage,
        target: 98.0,
        unit: "percentage"
      },
      change_failure: %{
        status: if(metrics.change_failure.meets_target, do: "pass", else: "fail"),
        value: metrics.change_failure.percentage,
        target: 2.0,
        unit: "percentage"
      }
    }

    passing_checks = checks |> Map.values() |> Enum.count(&(&1.status == "pass"))
    total_checks = map_size(checks)
    score = round(passing_checks / total_checks * 100)

    health = %{
      status: metrics.health_status,
      score: score,
      checks: checks,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Set appropriate HTTP status based on health
    status_code =
      case metrics.health_status do
        :excellent -> 200
        :good -> 200
        :acceptable -> 200
        :degraded -> 503
        :critical -> 503
      end

    conn
    |> put_status(status_code)
    |> json(health)
  end

  @doc """
  Records a deployment event (for CI/CD pipeline integration).

  ## Request Body

      {
        "commit_sha": "abc123",
        "commit_timestamp": "2025-01-01T10:00:00Z",
        "deploy_timestamp": "2025-01-01T10:08:00Z",
        "success": true,
        "environment": "production"
      }
  """
  @spec record_deployment(term(), term()) :: term()
  def record_deployment(conn, params) do
    with {:ok, commit_ts} <- parse_timestamp(params["commit_timestamp"]),
         {:ok, deploy_ts} <- parse_timestamp(params["deploy_timestamp"]) do
      deployment_params = %{
        commit_sha: params["commit_sha"],
        commit_timestamp: commit_ts,
        deploy_timestamp: deploy_ts,
        success: params["success"],
        environment: params["environment"] || "production"
      }

      {:ok, lead_time_ms} = CIMetrics.record_deployment(deployment_params)

      conn
      |> put_status(:created)
      |> json(%{
        success: true,
        lead_time_ms: lead_time_ms,
        lead_time_minutes: Float.round(lead_time_ms / 60_000, 2)
      })
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid timestamp: #{reason}"})
    end
  end

  defp parse_timestamp(nil), do: {:error, "missing timestamp"}

  defp parse_timestamp(ts_string) do
    case DateTime.from_iso8601(ts_string) do
      {:ok, dt, _offset} -> {:ok, dt}
      {:error, reason} -> {:error, reason}
    end
  end
end
