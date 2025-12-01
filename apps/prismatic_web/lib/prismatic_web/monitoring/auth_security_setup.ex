defmodule PrismaticWeb.Monitoring.AuthSecuritySetup do
  @moduledoc """
  Centralized setup for authentication security monitoring infrastructure.

  This module initializes and configures all monitoring components:
  - Telemetry handlers for metrics collection
  - Alert engine for automated alerting
  - Prometheus exporter for external monitoring
  - LiveDashboard integration

  ## Usage

  Add to application supervision tree in `application.ex`:

      children = [
        # ... other children
        PrismaticWeb.Monitoring.AuthSecuritySetup
      ]

  Or call setup manually during application initialization:

      PrismaticWeb.Monitoring.AuthSecuritySetup.setup()

  ## Components Initialized

  1. **AuthMetrics** - Telemetry handler (`PrismaticWeb.Telemetry.AuthMetrics`)
  2. **AuthAlerts** - Alert engine (`PrismaticWeb.Alerts.AuthAlerts`)
  3. **PrometheusExporter** - Metrics export (optional, if prometheus available)

  ## Configuration

  Add to `config/config.exs`:

      config :prismatic_web, :auth_monitoring,
        enabled: true,
        alert_check_interval: :timer.minutes(1),
        metrics_update_interval: :timer.seconds(10)

  ## Health Check Endpoints

  Automatically registers the following routes (add to router.ex):

      scope "/api", PrismaticWeb do
        pipe_through :secure_api

        get "/auth/health", AuthHealthController, :auth_health
        get "/auth/health/cache", AuthHealthController, :cache_health
        get "/auth/health/cleanup", AuthHealthController, :cleanup_health
        get "/auth/health/rate-limit", AuthHealthController, :rate_limit_health
        get "/auth/health/lockout", AuthHealthController, :lockout_health
      end

  ## LiveDashboard Integration

  Add to `config/config.exs`:

      config :prismatic_web, :live_dashboard,
        additional_pages: [
          auth_security: {PrismaticWeb.Telemetry.AuthSecurityPage, []}
        ]
  """

  use GenServer

  alias PrismaticWeb.Alerts.AuthAlerts
  alias PrismaticWeb.Telemetry.AuthMetrics
  alias PrismaticWeb.Telemetry.PrometheusExporter

  require Logger

  ## Client API

  @doc """
  Starts the auth security setup supervisor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs one-time setup of monitoring infrastructure.

  This is called automatically when the GenServer starts, but can also
  be called manually for testing or re-initialization.
  """
  @spec setup() :: term()
  def setup do
    Logger.info("[AuthSecuritySetup] Initializing authentication security monitoring...")

    # Setup telemetry metrics handler
    setup_metrics()

    # Setup alert engine
    setup_alerts()

    # Setup Prometheus exporter (if available)
    setup_prometheus()

    # Log summary
    log_setup_summary()

    :ok
  end

  @doc """
  Returns status of all monitoring components.
  """
  @spec status() :: term()
  def status do
    %{
      metrics: metrics_status(),
      alerts: alerts_status(),
      prometheus: prometheus_status(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Perform setup on initialization
    setup()

    {:ok, %{initialized_at: DateTime.truncate(DateTime.utc_now(), :second)}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:status, _from, state) do
    {:reply, status(), state}
  end

  ## Private Functions - Setup

  defp setup_metrics do
    case Process.whereis(AuthMetrics) do
      nil ->
        # Start metrics handler if not already running
        case AuthMetrics.start_link([]) do
          {:ok, _pid} ->
            Logger.info("[AuthSecuritySetup] ✓ Telemetry metrics handler started")
            :ok

          {:error, {:already_started, _pid}} ->
            Logger.info("[AuthSecuritySetup] ✓ Telemetry metrics handler already running")
            :ok

          {:error, reason} ->
            Logger.error("[AuthSecuritySetup] ✗ Failed to start metrics handler: #{inspect(reason)}")

            :error
        end

      _pid ->
        Logger.info("[AuthSecuritySetup] ✓ Telemetry metrics handler already running")
        :ok
    end
  end

  defp setup_alerts do
    case Process.whereis(AuthAlerts) do
      nil ->
        # Start alert engine if not already running
        case AuthAlerts.start_link([]) do
          {:ok, _pid} ->
            Logger.info("[AuthSecuritySetup] ✓ Alert engine started")
            :ok

          {:error, {:already_started, _pid}} ->
            Logger.info("[AuthSecuritySetup] ✓ Alert engine already running")
            :ok

          {:error, reason} ->
            Logger.error("[AuthSecuritySetup] ✗ Failed to start alert engine: #{inspect(reason)}")
            :error
        end

      _pid ->
        Logger.info("[AuthSecuritySetup] ✓ Alert engine already running")
        :ok
    end
  end

  defp setup_prometheus do
    # Prometheus is optional - only setup if dependency is available
    if Code.ensure_loaded?(Prometheus) do
      # PrometheusExporter.setup() always returns :ok
      :ok = PrometheusExporter.setup()
      Logger.info("[AuthSecuritySetup] ✓ Prometheus exporter configured")
      :ok
    else
      Logger.info("[AuthSecuritySetup] ℹ Prometheus not available (optional) - skipping exporter setup")

      :skipped
    end
  end

  defp log_setup_summary do
    status_map = status()

    summary = """

    ╔═══════════════════════════════════════════════════════════════════╗
    ║  Authentication Security Monitoring - Initialization Complete     ║
    ╠═══════════════════════════════════════════════════════════════════╣
    ║                                                                   ║
    ║  Components Status:                                               ║
    ║    • Telemetry Metrics:  #{format_component_status(status_map.metrics)}
    ║    • Alert Engine:       #{format_component_status(status_map.alerts)}
    ║    • Prometheus Export:  #{format_component_status(status_map.prometheus)}
    ║                                                                   ║
    ║  Endpoints Available:                                             ║
    ║    • GET /api/auth/health           - Overall health             ║
    ║    • GET /api/auth/health/cache     - Cache metrics              ║
    ║    • GET /api/auth/health/cleanup   - Token cleanup              ║
    ║    • GET /api/auth/health/rate-limit - Rate limiting             ║
    ║    • GET /api/auth/health/lockout   - Account lockouts           ║
    ║                                                                   ║
    ║  Dashboards:                                                      ║
    ║    • LiveDashboard: /dashboard → Auth Security tab               ║
    ║    • Grafana: Import ops/grafana/dashboards/auth_security.json   ║
    ║                                                                   ║
    ║  Documentation:                                                   ║
    ║    • Runbook: ops/runbooks/auth-security-monitoring.md           ║
    ║                                                                   ║
    ╚═══════════════════════════════════════════════════════════════════╝
    """

    Logger.info(summary)
  end

  ## Private Functions - Status

  defp metrics_status do
    case Process.whereis(AuthMetrics) do
      nil -> %{status: :not_running, pid: nil}
      pid -> %{status: :running, pid: inspect(pid), stats: get_metrics_stats()}
    end
  end

  defp alerts_status do
    case Process.whereis(AuthAlerts) do
      nil ->
        %{status: :not_running, pid: nil}

      pid ->
        active_alerts = AuthAlerts.active_alerts()

        %{
          status: :running,
          pid: inspect(pid),
          active_alerts: length(active_alerts),
          critical_count: Enum.count(active_alerts, &(&1.severity == :critical))
        }
    end
  end

  defp prometheus_status do
    if Code.ensure_loaded?(Prometheus) do
      %{status: :configured, available: true}
    else
      %{status: :not_available, available: false}
    end
  end

  defp get_metrics_stats do
    stats = AuthMetrics.get_stats()

    %{
      cache_hit_rate: stats.cache.hit_rate,
      cleanup_runs: stats.token_cleanup.total_runs,
      rate_limit_blocks: stats.rate_limiting.total_blocks,
      locked_accounts: stats.account_security.currently_locked
    }
  rescue
    _ -> %{error: "Failed to fetch stats"}
  end

  defp format_component_status(%{status: :running}), do: "✓ Running          "
  defp format_component_status(%{status: :not_running}), do: "✗ Not Running      "
  defp format_component_status(%{status: :configured}), do: "✓ Configured       "
  defp format_component_status(%{status: :not_available}), do: "ℹ Not Available    "
  defp format_component_status(_), do: "? Unknown          "

  ## Router Integration Helper

  @doc """
  Returns route definitions for easy integration into Phoenix router.

  ## Usage

  In `router.ex`:

      # Authentication security health endpoints
      #{inspect(__MODULE__)}.routes()
      |> Enum.each(fn {method, path, controller, action} ->
        match method, path, controller, action
      end)

  Or manually add:

      get "/auth/health", AuthHealthController, :auth_health
      get "/auth/health/cache", AuthHealthController, :cache_health
      # ... etc
  """
  @spec routes() :: term()
  def routes do
    [
      {:get, "/auth/health", PrismaticWeb.AuthHealthController, :auth_health},
      {:get, "/auth/health/cache", PrismaticWeb.AuthHealthController, :cache_health},
      {:get, "/auth/health/cleanup", PrismaticWeb.AuthHealthController, :cleanup_health},
      {:get, "/auth/health/rate-limit", PrismaticWeb.AuthHealthController, :rate_limit_health},
      {:get, "/auth/health/lockout", PrismaticWeb.AuthHealthController, :lockout_health}
    ]
  end

  @doc """
  Returns LiveDashboard page configuration.

  ## Usage

  In `config/config.exs`:

      config :prismatic_web, :live_dashboard,
        additional_pages: #{inspect(__MODULE__)}.dashboard_pages()
  """
  @spec dashboard_pages() :: term()
  def dashboard_pages do
    [
      auth_security: {PrismaticWeb.Telemetry.AuthSecurityPage, []}
    ]
  end
end
