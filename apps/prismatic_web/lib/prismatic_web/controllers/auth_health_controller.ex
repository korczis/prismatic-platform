defmodule PrismaticWeb.AuthHealthController do
  @moduledoc """
  Health check endpoint for authentication security system.

  Provides comprehensive health status for monitoring tools:
  - User cache performance
  - Token cleanup status
  - Rate limiting health
  - Account lockout metrics

  ## Endpoints

  - `GET /api/auth/health` - Overall auth system health
  - `GET /api/auth/health/cache` - Cache-specific health
  - `GET /api/auth/health/cleanup` - Token cleanup health
  - `GET /api/auth/health/rate-limit` - Rate limiting health
  - `GET /api/auth/health/lockout` - Account lockout health

  ## Response Format

      {
        "status": 200,  // or 503 for degraded
        "health": "healthy",  // healthy | degraded | warning | critical
        "details": { ... },
        "timestamp": "2025-10-11T12:00:00Z"
      }

  ## Integration

  Configure your monitoring system to:
  - Poll `/api/auth/health` every 30 seconds
  - Alert on 503 status or "degraded"/"critical" health
  - Track detailed metrics from subsystem endpoints
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Alerts.AuthAlerts
  alias PrismaticWeb.Telemetry.AuthMetrics

  @doc """
  Overall authentication system health check.

  Returns 200 if healthy, 503 if degraded.
  """
  @spec auth_health(term(), term()) :: term()
  def auth_health(conn, _params) do
    health_data = %{
      cache: check_cache_health(),
      token_cleanup: check_cleanup_health(),
      rate_limiting: check_rate_limit_health(),
      lockout: check_lockout_health(),
      alerts: check_alerts_health()
    }

    overall_status = determine_overall_status(health_data)
    http_status = if overall_status == :healthy, do: 200, else: 503

    response = %{
      status: http_status,
      health: overall_status,
      details: health_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    conn
    |> put_status(http_status)
    |> json(response)
  end

  @doc """
  Cache subsystem health check.
  """
  @spec cache_health(term(), term()) :: term()
  def cache_health(conn, _params) do
    health = check_cache_health()
    http_status = health_to_http_status(health.status)

    response = %{
      status: http_status,
      health: health.status,
      metrics: health,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    conn
    |> put_status(http_status)
    |> json(response)
  end

  @doc """
  Token cleanup subsystem health check.
  """
  @spec cleanup_health(term(), term()) :: term()
  def cleanup_health(conn, _params) do
    health = check_cleanup_health()
    http_status = health_to_http_status(health.status)

    response = %{
      status: http_status,
      health: health.status,
      metrics: health,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    conn
    |> put_status(http_status)
    |> json(response)
  end

  @doc """
  Rate limiting subsystem health check.
  """
  @spec rate_limit_health(term(), term()) :: term()
  def rate_limit_health(conn, _params) do
    health = check_rate_limit_health()
    http_status = health_to_http_status(health.status)

    response = %{
      status: http_status,
      health: health.status,
      metrics: health,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    conn
    |> put_status(http_status)
    |> json(response)
  end

  @doc """
  Account lockout subsystem health check.
  """
  @spec lockout_health(term(), term()) :: term()
  def lockout_health(conn, _params) do
    health = check_lockout_health()
    http_status = health_to_http_status(health.status)

    response = %{
      status: http_status,
      health: health.status,
      metrics: health,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    conn
    |> put_status(http_status)
    |> json(response)
  end

  ## Private Functions - Health Checkers

  defp check_cache_health do
    stats = AuthMetrics.get_stats()
    cache = stats.cache

    hit_rate = cache.hit_rate / 100
    memory_mb = cache.memory_mb

    status =
      cond do
        hit_rate < 0.5 -> :critical
        hit_rate < 0.8 -> :degraded
        memory_mb > 200 -> :warning
        memory_mb > 100 -> :degraded
        true -> :healthy
      end

    checks = %{
      hit_rate_ok: hit_rate >= 0.8,
      memory_ok: memory_mb <= 100,
      cache_responsive: cache_responsive?()
    }

    %{
      status: status,
      hit_rate: hit_rate,
      hit_rate_percent: Float.round(hit_rate * 100, 2),
      memory_mb: memory_mb,
      size: cache.size,
      checks: checks,
      recommendation: cache_recommendation(status, hit_rate, memory_mb)
    }
  end

  defp check_cleanup_health do
    stats = AuthMetrics.get_stats()
    cleanup = stats.token_cleanup

    delay_hours =
      case cleanup.last_run_at do
        nil -> 0
        datetime -> (DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)) / 3600
      end

    status =
      cond do
        delay_hours > 48 -> :critical
        delay_hours > 25 -> :degraded
        delay_hours > 24.5 -> :warning
        true -> :healthy
      end

    checks = %{
      running_on_schedule: delay_hours <= 25,
      cleanup_responsive: cleanup_responsive?(),
      deletion_counts_normal: cleanup.last_run_deleted < 100_000
    }

    %{
      status: status,
      last_run_hours_ago: Float.round(delay_hours, 1),
      last_run_at: cleanup.last_run_at,
      total_runs: cleanup.total_runs,
      last_deleted: cleanup.last_run_deleted,
      checks: checks,
      recommendation: cleanup_recommendation(status, delay_hours)
    }
  end

  defp check_rate_limit_health do
    stats = AuthMetrics.get_stats()
    rate_limit = stats.rate_limiting

    total_blocks = rate_limit.total_blocks
    active_lockouts = rate_limit.active_lockouts

    # Detect attack patterns
    attack_detected = total_blocks > 100

    status =
      cond do
        total_blocks > 1000 -> :critical
        total_blocks > 500 -> :warning
        active_lockouts > 100 -> :warning
        true -> :healthy
      end

    checks = %{
      no_mass_blocking: total_blocks <= 100,
      lockouts_normal: active_lockouts <= 50,
      no_attack_pattern: not attack_detected
    }

    %{
      status: status,
      total_blocks: total_blocks,
      active_lockouts: active_lockouts,
      attack_detected: attack_detected,
      top_blocked_ips: Enum.take(rate_limit.top_blocked_ips, 5),
      checks: checks,
      recommendation: rate_limit_recommendation(status, attack_detected)
    }
  end

  defp check_lockout_health do
    stats = AuthMetrics.get_stats()
    account = stats.account_security

    currently_locked = account.currently_locked
    total_lockouts = account.total_lockouts

    # Mass lockout detection
    mass_lockout = currently_locked > 50

    status =
      cond do
        currently_locked > 100 -> :critical
        currently_locked > 50 -> :warning
        true -> :healthy
      end

    checks = %{
      no_mass_lockout: not mass_lockout,
      lockout_count_normal: currently_locked <= 20,
      unlocking_working: account.unlocked_count > 0 or total_lockouts == 0
    }

    %{
      status: status,
      currently_locked: currently_locked,
      total_lockouts: total_lockouts,
      unlocked_count: account.unlocked_count,
      mass_lockout_detected: mass_lockout,
      checks: checks,
      recommendation: lockout_recommendation(status, mass_lockout)
    }
  end

  defp check_alerts_health do
    active_alerts = AuthAlerts.active_alerts()

    critical_count = Enum.count(active_alerts, &(&1.severity == :critical))
    warning_count = Enum.count(active_alerts, &(&1.severity == :warning))

    status =
      cond do
        critical_count > 0 -> :critical
        warning_count > 3 -> :warning
        warning_count > 0 -> :degraded
        true -> :healthy
      end

    %{
      status: status,
      active_count: length(active_alerts),
      critical_count: critical_count,
      warning_count: warning_count,
      active_alerts:
        Enum.map(active_alerts, fn alert ->
          %{
            id: alert.id,
            severity: alert.severity,
            message: alert.message,
            triggered_at: alert.triggered_at
          }
        end)
    }
  end

  ## Private Functions - Helpers

  defp determine_overall_status(health_data) do
    statuses = [
      health_data.cache.status,
      health_data.token_cleanup.status,
      health_data.rate_limiting.status,
      health_data.lockout.status,
      health_data.alerts.status
    ]

    cond do
      :critical in statuses -> :critical
      :degraded in statuses -> :degraded
      :warning in statuses -> :warning
      true -> :healthy
    end
  end

  defp health_to_http_status(:healthy), do: 200
  defp health_to_http_status(:degraded), do: 503
  defp health_to_http_status(:warning), do: 200
  defp health_to_http_status(:critical), do: 503

  # Simple check: can we call stats?
  defp cache_responsive? do
    AuthMetrics.get_stats()
    true
  rescue
    _ -> false
  end

  defp cleanup_responsive? do
    # Check if TokenCleanup process exists
    Process.whereis(PrismaticWeb.Accounts.TokenCleanup) != nil
  end

  defp cache_recommendation(:critical, hit_rate, _memory_mb) when hit_rate < 0.5 do
    "CRITICAL: Cache hit rate extremely low (#{Float.round(hit_rate * 100, 1)}%). Investigate cache invalidation immediately."
  end

  defp cache_recommendation(:degraded, hit_rate, _memory_mb) when hit_rate < 0.8 do
    "Cache hit rate below target (#{Float.round(hit_rate * 100, 1)}%). Review cache TTL and invalidation patterns."
  end

  defp cache_recommendation(:degraded, _hit_rate, memory_mb) when memory_mb > 100 do
    "Cache memory usage high (#{Float.round(memory_mb, 1)}MB). Consider reducing TTL or implementing LRU eviction."
  end

  defp cache_recommendation(:warning, _hit_rate, memory_mb) when memory_mb > 200 do
    "Cache memory usage very high (#{Float.round(memory_mb, 1)}MB). Immediate action required to prevent OOM."
  end

  defp cache_recommendation(:healthy, _hit_rate, _memory_mb) do
    "Cache operating normally."
  end

  defp cache_recommendation(_, _, _), do: "Review cache metrics."

  defp cleanup_recommendation(:critical, delay_hours) do
    "CRITICAL: Token cleanup hasn't run in #{Float.round(delay_hours, 1)} hours. Check TokenCleanup GenServer status and logs immediately."
  end

  defp cleanup_recommendation(:degraded, delay_hours) do
    "Token cleanup overdue (#{Float.round(delay_hours, 1)} hours since last run). Investigate scheduler issues."
  end

  defp cleanup_recommendation(:warning, _delay_hours) do
    "Token cleanup approaching schedule threshold. Monitor closely."
  end

  defp cleanup_recommendation(:healthy, _delay_hours) do
    "Token cleanup running on schedule."
  end

  defp rate_limit_recommendation(:critical, _attack) do
    "CRITICAL: High rate limit block count. Active attack likely in progress. Review blocked IPs and consider firewall rules."
  end

  defp rate_limit_recommendation(:warning, true) do
    "Attack pattern detected. Monitor rate limit blocks and consider additional security measures."
  end

  defp rate_limit_recommendation(:warning, false) do
    "Elevated rate limit blocks. Review for legitimate traffic patterns."
  end

  defp rate_limit_recommendation(:healthy, _attack) do
    "Rate limiting operating normally."
  end

  defp lockout_recommendation(:critical, _mass) do
    "CRITICAL: Mass account lockout detected. Investigate for credential stuffing or brute force attack immediately."
  end

  defp lockout_recommendation(:warning, true) do
    "High number of locked accounts. Possible credential stuffing attack. Review attack patterns and source IPs."
  end

  defp lockout_recommendation(:warning, false) do
    "Elevated account lockouts. Monitor for attack patterns."
  end

  defp lockout_recommendation(:healthy, _mass) do
    "Account lockouts within normal range."
  end
end
