defmodule PrismaticWeb.Telemetry.PrometheusExporter do
  @moduledoc """
  Prometheus metrics exporter for authentication security.

  Exports telemetry metrics in Prometheus format via `/metrics` endpoint.

  ## Integration

  Add to your router:

      scope "/metrics" do
        pipe_through :api
        forward "/", PrismaticWeb.Telemetry.PrometheusExporter
      end

  Configure Prometheus to scrape:

      scrape_configs:
        - job_name: 'prismatic_auth'
          static_configs:
            - targets: ['localhost:4000']
          metrics_path: '/metrics'
          scrape_interval: 15s

  ## Exported Metrics

  ### Counters
  - `auth_cache_hits_total` - Total cache hits
  - `auth_cache_misses_total` - Total cache misses
  - `auth_rate_limit_blocks_total` - Total rate limit blocks
  - `auth_account_lockouts_total` - Total account lockouts
  - `auth_failed_logins_total` - Failed login attempts
  - `auth_successful_logins_total` - Successful logins
  - `auth_token_cleanup_runs_total` - Token cleanup runs
  - `auth_tokens_deleted_total` - Tokens deleted by type

  ### Gauges
  - `auth_cache_size` - Current cache size
  - `auth_cache_memory_bytes` - Cache memory usage
  - `auth_locked_accounts` - Currently locked accounts
  - `auth_active_lockouts` - Active rate limit lockouts
  - `auth_cleanup_last_run_seconds` - Last cleanup timestamp

  ### Histograms
  - `auth_cache_lookup_duration_seconds` - Cache lookup latency
  - `auth_token_cleanup_duration_seconds` - Cleanup duration
  - `auth_lockout_duration_seconds` - Account lockout duration
  """

  # TODO: Add prometheus dependency to mix.exs
  # use Prometheus.PlugExporter
  require Logger

  alias PrismaticWeb.Telemetry.AuthMetrics

  @doc """
  Sets up Prometheus metrics collectors and registers metrics.
  """
  def setup do
    # TODO: Implement when prometheus dependency is added
    Logger.warn("[PrometheusExporter] Prometheus dependency not available - metrics export disabled")
    :ok
  end

  ## Metric Definitions

  defp setup_counters do
    Prometheus.Counter.declare(
      name: :auth_cache_hits_total,
      help: "Total user cache hits",
      labels: [:cache_type]
    )

    Prometheus.Counter.declare(
      name: :auth_cache_misses_total,
      help: "Total user cache misses",
      labels: [:cache_type]
    )

    Prometheus.Counter.declare(
      name: :auth_rate_limit_blocks_total,
      help: "Total rate limit blocks",
      labels: [:type, :ip_prefix]
    )

    Prometheus.Counter.declare(
      name: :auth_account_lockouts_total,
      help: "Total account lockouts triggered",
      labels: [:reason]
    )

    Prometheus.Counter.declare(
      name: :auth_failed_logins_total,
      help: "Failed login attempts",
      labels: [:reason]
    )

    Prometheus.Counter.declare(
      name: :auth_successful_logins_total,
      help: "Successful logins"
    )

    Prometheus.Counter.declare(
      name: :auth_token_cleanup_runs_total,
      help: "Total token cleanup runs"
    )

    Prometheus.Counter.declare(
      name: :auth_tokens_deleted_total,
      help: "Total tokens deleted",
      labels: [:token_type]
    )

    Prometheus.Counter.declare(
      name: :auth_brute_force_detected_total,
      help: "Brute force attacks detected",
      labels: [:ip_prefix]
    )

    Prometheus.Counter.declare(
      name: :auth_credential_stuffing_detected_total,
      help: "Credential stuffing attacks detected"
    )
  end

  defp setup_gauges do
    Prometheus.Gauge.declare(
      name: :auth_cache_size,
      help: "Current user cache size (entries)"
    )

    Prometheus.Gauge.declare(
      name: :auth_cache_memory_bytes,
      help: "User cache memory usage in bytes"
    )

    Prometheus.Gauge.declare(
      name: :auth_cache_hit_rate,
      help: "User cache hit rate (0.0 to 1.0)"
    )

    Prometheus.Gauge.declare(
      name: :auth_locked_accounts,
      help: "Currently locked accounts"
    )

    Prometheus.Gauge.declare(
      name: :auth_active_lockouts,
      help: "Active rate limit lockouts"
    )

    Prometheus.Gauge.declare(
      name: :auth_cleanup_last_run_seconds,
      help: "Unix timestamp of last token cleanup run"
    )

    Prometheus.Gauge.declare(
      name: :auth_cleanup_last_deleted,
      help: "Tokens deleted in last cleanup run"
    )
  end

  defp setup_histograms do
    Prometheus.Histogram.declare(
      name: :auth_cache_lookup_duration_seconds,
      help: "User cache lookup duration in seconds",
      buckets: [0.0001, 0.0005, 0.001, 0.005, 0.01, 0.05, 0.1, 0.5, 1.0]
    )

    Prometheus.Histogram.declare(
      name: :auth_token_cleanup_duration_seconds,
      help: "Token cleanup duration in seconds",
      buckets: [0.1, 0.5, 1, 5, 10, 30, 60, 120, 300]
    )

    Prometheus.Histogram.declare(
      name: :auth_lockout_duration_seconds,
      help: "Account lockout duration in seconds",
      buckets: [60, 300, 900, 1800, 3600, 7200, 14400, 28800]
    )

    Prometheus.Histogram.declare(
      name: :auth_rate_limit_lockout_duration_seconds,
      help: "Rate limit lockout duration in seconds",
      buckets: [60, 300, 900, 1800, 3600, 7200]
    )
  end

  ## Telemetry Handlers

  defp attach_telemetry_handlers do
    events = [
      [:prismatic_web, :accounts, :user_cache, :hit],
      [:prismatic_web, :accounts, :user_cache, :miss],
      [:prismatic_web, :accounts, :user_cache, :lookup],
      [:prismatic_web, :accounts, :token_cleanup, :start],
      [:prismatic_web, :accounts, :token_cleanup, :stop],
      [:prismatic_web, :auth, :rate_limit, :blocked],
      [:prismatic_web, :auth, :rate_limit, :lockout_extended],
      [:prismatic_web, :accounts, :lockout, :triggered],
      [:prismatic_web, :accounts, :lockout, :auto_unlocked],
      [:prismatic_web, :auth, :login, :failed],
      [:prismatic_web, :auth, :login, :success],
      [:prismatic_web, :auth, :attack, :brute_force],
      [:prismatic_web, :auth, :attack, :credential_stuffing]
    ]

    :telemetry.attach_many(
      "prometheus-auth-exporter",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )

    # Schedule periodic gauge updates
    schedule_gauge_update()
  end

  @doc false
  def handle_telemetry_event(
        [:prismatic_web, :accounts, :user_cache, :hit],
        _measurements,
        metadata,
        _config
      ) do
    cache_type = Map.get(metadata, :cache_type, :default)
    Prometheus.Counter.inc(name: :auth_cache_hits_total, labels: [cache_type])
  end

  def handle_telemetry_event(
        [:prismatic_web, :accounts, :user_cache, :miss],
        _measurements,
        metadata,
        _config
      ) do
    cache_type = Map.get(metadata, :cache_type, :default)
    Prometheus.Counter.inc(name: :auth_cache_misses_total, labels: [cache_type])
  end

  def handle_telemetry_event(
        [:prismatic_web, :accounts, :user_cache, :lookup],
        measurements,
        _metadata,
        _config
      ) do
    duration_seconds = System.convert_time_unit(measurements.duration, :native, :second)

    Prometheus.Histogram.observe(
      [name: :auth_cache_lookup_duration_seconds],
      duration_seconds
    )
  end

  def handle_telemetry_event(
        [:prismatic_web, :accounts, :token_cleanup, :stop],
        measurements,
        metadata,
        _config
      ) do
    Prometheus.Counter.inc(name: :auth_token_cleanup_runs_total)

    # Update tokens deleted counters
    deleted_by_type = Map.get(metadata, :deleted_by_type, %{})

    Enum.each(deleted_by_type, fn {token_type, count} ->
      Prometheus.Counter.inc(
        [name: :auth_tokens_deleted_total, labels: [token_type]],
        count
      )
    end)

    # Record cleanup duration
    duration_seconds = System.convert_time_unit(measurements.duration, :native, :second)

    Prometheus.Histogram.observe(
      [name: :auth_token_cleanup_duration_seconds],
      duration_seconds
    )

    # Update last run timestamp
    Prometheus.Gauge.set(
      [name: :auth_cleanup_last_run_seconds],
      System.system_time(:second)
    )

    Prometheus.Gauge.set(
      [name: :auth_cleanup_last_deleted],
      Map.get(metadata, :total_deleted, 0)
    )
  end

  def handle_telemetry_event(
        [:prismatic_web, :auth, :rate_limit, :blocked],
        _measurements,
        metadata,
        _config
      ) do
    limit_type = Map.get(metadata, :type, :unknown)
    ip = Map.get(metadata, :ip, "unknown")
    ip_prefix = extract_ip_prefix(ip)

    Prometheus.Counter.inc(
      name: :auth_rate_limit_blocks_total,
      labels: [limit_type, ip_prefix]
    )
  end

  def handle_telemetry_event(
        [:prismatic_web, :accounts, :lockout, :triggered],
        measurements,
        metadata,
        _config
      ) do
    reason = Map.get(metadata, :reason, :failed_attempts)

    Prometheus.Counter.inc(
      name: :auth_account_lockouts_total,
      labels: [reason]
    )

    # Record lockout duration if provided
    if duration = Map.get(measurements, :duration) do
      duration_seconds = System.convert_time_unit(duration, :native, :second)

      Prometheus.Histogram.observe(
        [name: :auth_lockout_duration_seconds],
        duration_seconds
      )
    end
  end

  def handle_telemetry_event(
        [:prismatic_web, :auth, :login, :failed],
        _measurements,
        metadata,
        _config
      ) do
    reason = Map.get(metadata, :reason, :invalid_credentials)

    Prometheus.Counter.inc(
      name: :auth_failed_logins_total,
      labels: [reason]
    )
  end

  def handle_telemetry_event(
        [:prismatic_web, :auth, :login, :success],
        _measurements,
        _metadata,
        _config
      ) do
    Prometheus.Counter.inc(name: :auth_successful_logins_total)
  end

  def handle_telemetry_event(
        [:prismatic_web, :auth, :attack, :brute_force],
        _measurements,
        metadata,
        _config
      ) do
    ip = Map.get(metadata, :ip, "unknown")
    ip_prefix = extract_ip_prefix(ip)

    Prometheus.Counter.inc(
      name: :auth_brute_force_detected_total,
      labels: [ip_prefix]
    )
  end

  def handle_telemetry_event(
        [:prismatic_web, :auth, :attack, :credential_stuffing],
        _measurements,
        _metadata,
        _config
      ) do
    Prometheus.Counter.inc(name: :auth_credential_stuffing_detected_total)
  end

  def handle_telemetry_event(_event, _measurements, _metadata, _config) do
    # Ignore other events
    :ok
  end

  ## Periodic Updates

  defp schedule_gauge_update do
    # Update gauges every 10 seconds
    Process.send_after(self(), :update_gauges, 10_000)
  end

  @doc false
  def handle_info(:update_gauges, state) do
    update_gauges()
    schedule_gauge_update()
    {:noreply, state}
  end

  defp update_gauges do
    stats = AuthMetrics.get_stats()

    # Update cache gauges
    Prometheus.Gauge.set(
      [name: :auth_cache_size],
      stats.cache.size
    )

    Prometheus.Gauge.set(
      [name: :auth_cache_memory_bytes],
      stats.cache.memory_bytes
    )

    Prometheus.Gauge.set(
      [name: :auth_cache_hit_rate],
      stats.cache.hit_rate / 100
    )

    # Update lockout gauges
    Prometheus.Gauge.set(
      [name: :auth_locked_accounts],
      stats.account_security.currently_locked
    )

    Prometheus.Gauge.set(
      [name: :auth_active_lockouts],
      stats.rate_limiting.active_lockouts
    )
  rescue
    error ->
      Logger.warning("[PrometheusExporter] Failed to update gauges: #{inspect(error)}")
      :ok
  end

  ## Helper Functions

  defp extract_ip_prefix(ip) when is_binary(ip) do
    # Extract /24 prefix for IPv4
    ip
    |> String.split(".")
    |> Enum.take(3)
    |> Enum.join(".")
  end

  defp extract_ip_prefix(_), do: "unknown"
end
