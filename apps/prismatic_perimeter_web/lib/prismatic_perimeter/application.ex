defmodule PrismaticPerimeterWeb.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter.

  Manages supervision tree for attack surface monitoring, threat intelligence,
  and compliance assessment services.

  ## Supervision Strategy

  Uses `:rest_for_one` strategy to ensure proper dependency ordering:
  1. Telemetry handlers
  2. Tenant context registry
  3. Attack surface monitor supervisor
  4. Threat intelligence aggregator
  5. Compliance assessor

  ## Configuration

      config :prismatic_perimeter,
        # Monitoring defaults
        default_check_interval: 60,
        default_alert_threshold: :medium,

        # Discovery settings
        discovery_timeout: 60_000,
        max_concurrent_discoveries: 10,

        # Threat intelligence
        ti_feed_refresh_interval: 3600,
        ti_ioc_cache_ttl: 1800,

        # Compliance
        default_frameworks: [:nis2, :zkb]
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    base_children = [
      # Phoenix Endpoint for standalone web server
      PrismaticPerimeterWeb.Endpoint,

      # Telemetry
      PrismaticPerimeterWeb.Telemetry,

      # Registry for tenant contexts
      {Registry, keys: :unique, name: PrismaticPerimeterWeb.TenantRegistry},

      # PRODUCTION SECURITY INFRASTRUCTURE (P0 #1315)
      # Authentication and authorization
      PrismaticPerimeterWeb.Security.Authentication,

      # Rate limiting for DDoS protection
      PrismaticPerimeterWeb.Security.RateLimiter,

      # PRODUCTION MONITORING INFRASTRUCTURE (P0 #1316)
      # Metrics collection for Prometheus
      PrismaticPerimeterWeb.Monitoring.MetricsCollector,

      # Health check endpoints
      PrismaticPerimeterWeb.Monitoring.HealthCheck,

      # Attack Surface Monitoring
      {DynamicSupervisor,
       strategy: :one_for_one, name: PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor},

      # Threat Intelligence
      PrismaticPerimeterWeb.ThreatIntelligence.Aggregator,

      # Compliance Assessment
      PrismaticPerimeterWeb.Compliance.Assessor,

      # Risk Scoring
      PrismaticPerimeterWeb.Risk.UnifiedScorer,

      # MVP-03: Exposure & Configuration Analysis
      PrismaticPerimeterWeb.Exposure.Analyzer,

      # MVP-04: Passive CVE Inference
      PrismaticPerimeterWeb.CVE.Inference,

      # MVP-06: Breach & Credential Exposure Detection
      PrismaticPerimeterWeb.Breach.Detector,

      # MVP-08: Deterministic Remediation Recommendations
      PrismaticPerimeterWeb.Remediation.Recommender,

      # MVP-10: Audit Export & Deterministic Replay
      PrismaticPerimeterWeb.Audit.Exporter
    ]

    # Add ChromicPDF only in non-test environments
    children =
      if Mix.env() != :test do
        # Insert ChromicPDF after health check, before attack surface monitor
        base_children
        |> List.insert_at(7, {ChromicPDF, []})
      else
        base_children
      end

    # Add Sandbox.Supervisor conditionally based on configuration
    children =
      if Application.get_env(:prismatic_perimeter, :sandbox_enabled, true) do
        children ++ [{PrismaticPerimeterWeb.Sandbox.Supervisor, sandbox_opts()}]
      else
        children
      end

    opts = [strategy: :rest_for_one, name: PrismaticPerimeterWeb.Supervisor]

    Logger.info("[PrismaticPerimeter] Starting application...")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticPerimeter] Application started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticPerimeter] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  @spec stop(map() | term()) :: term()
  def stop(_state) do
    Logger.info("[PrismaticPerimeter] Stopping application...")
    :ok
  end

  @doc """
  Returns health status of all services.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    checks = %{
      # Security Infrastructure (P0 #1315)
      authentication: check_genserver(PrismaticPerimeterWeb.Security.Authentication),
      rate_limiter: check_genserver(PrismaticPerimeterWeb.Security.RateLimiter),

      # Monitoring Infrastructure (P0 #1316)
      metrics_collector: check_genserver(PrismaticPerimeterWeb.Monitoring.MetricsCollector),
      health_check: check_genserver(PrismaticPerimeterWeb.Monitoring.HealthCheck),

      # Core Services
      monitor_supervisor: check_supervisor(PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor),
      threat_intelligence: check_genserver(PrismaticPerimeterWeb.ThreatIntelligence.Aggregator),
      compliance: check_genserver(PrismaticPerimeterWeb.Compliance.Assessor),
      risk_scorer: check_genserver(PrismaticPerimeterWeb.Risk.UnifiedScorer),
      exposure_analyzer: check_genserver(PrismaticPerimeterWeb.Exposure.Analyzer),
      cve_inference: check_genserver(PrismaticPerimeterWeb.CVE.Inference),
      breach_detector: check_genserver(PrismaticPerimeterWeb.Breach.Detector),
      remediation: check_genserver(PrismaticPerimeterWeb.Remediation.Recommender),
      audit_exporter: check_genserver(PrismaticPerimeterWeb.Audit.Exporter)
    }

    all_healthy = Enum.all?(checks, fn {_k, v} -> v == :healthy end)

    status = %{
      healthy: all_healthy,
      services: checks,
      timestamp: DateTime.utc_now()
    }

    {:ok, status}
  end

  defp check_supervisor(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) -> :healthy
    end
  end

  defp check_genserver(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) -> :healthy
    end
  end

  defp sandbox_opts do
    Application.get_env(:prismatic_perimeter, :sandbox, [])
  end
end
