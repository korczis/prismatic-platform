defmodule PrismaticPerimeter.Application do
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
    # Check if we should start based on product isolation
    if should_start?() do
      start_supervised()
    else
      # Return minimal supervisor with no children for isolation
      opts = [strategy: :one_for_one, name: PrismaticPerimeter.MinimalSupervisor]
      Supervisor.start_link([], opts)
    end
  end

  defp should_start? do
    # Check if ProductGate is available and use it
    if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
      PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter)
    else
      # Fallback: Check environment directly
      case System.get_env("PRISMATIC_PRODUCT") do
        "perimeter" -> true
        nil -> true  # Default to starting if no product set
        _ -> false
      end
    end
  end

  defp start_supervised do
    base_children = [
      # Main hierarchical supervisor with ALL business logic
      # This supervisor starts: Telemetry, Registry, and all domain supervisors
      # DO NOT start individual services here - they are managed by the supervisor
      PrismaticPerimeter.Supervisor

      # NOTE: Endpoint is started by prismatic_perimeter_web, NOT here
      # This app provides business logic only
    ]

    # ChromicPDF is started by prismatic_perimeter_web ONLY for singleton compliance
    # This app depends on ChromicPDF but does NOT start it
    children = base_children

    # Add Sandbox.Supervisor conditionally based on configuration
    children =
      if Application.get_env(:prismatic_perimeter, :sandbox_enabled, true) do
        children ++ [{PrismaticPerimeter.Sandbox.Supervisor, sandbox_opts()}]
      else
        children
      end

    # Use different name for Application supervisor to avoid conflict with child PrismaticPerimeter.Supervisor
    opts = [strategy: :rest_for_one, name: PrismaticPerimeter.ApplicationSupervisor]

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
  Returns health status of the application.

  Delegates to PrismaticPerimeter.Supervisor for comprehensive health monitoring.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    PrismaticPerimeter.Supervisor.health()
  end

  @doc """
  Returns a quick legacy-format health check.
  """
  @spec quick_health_check() :: {:ok, map()}
  def quick_health_check do
    service_names = [
      :monitor_supervisor, :threat_intelligence, :compliance,
      :risk_scorer, :exposure_analyzer, :cve_inference,
      :breach_detector, :remediation_recommender, :audit_exporter
    ]

    services =
      Enum.into(service_names, %{}, fn name ->
        {name, check_service_health(name)}
      end)

    healthy = Enum.all?(Map.values(services), &(&1 == :healthy))

    {:ok, %{
      healthy: healthy,
      services: services,
      timestamp: DateTime.utc_now()
    }}
  end

  defp check_service_health(service_name) do
    process_name = service_to_process(service_name)

    case Process.whereis(process_name) do
      nil -> :down
      pid -> if Process.alive?(pid), do: :healthy, else: :down
    end
  end

  defp service_to_process(:monitor_supervisor), do: PrismaticPerimeter.AttackSurface.MonitorSupervisor
  defp service_to_process(:threat_intelligence), do: PrismaticPerimeter.ThreatIntelligence.Aggregator
  defp service_to_process(:compliance), do: PrismaticPerimeter.Compliance.Assessor
  defp service_to_process(:risk_scorer), do: PrismaticPerimeter.Risk.UnifiedScorer
  defp service_to_process(:exposure_analyzer), do: PrismaticPerimeter.Exposure.Analyzer
  defp service_to_process(:cve_inference), do: PrismaticPerimeter.CVE.Inference
  defp service_to_process(:breach_detector), do: PrismaticPerimeter.Breach.Detector
  defp service_to_process(:remediation_recommender), do: PrismaticPerimeter.Remediation.Recommender
  defp service_to_process(:audit_exporter), do: PrismaticPerimeter.Audit.Exporter

  @doc "Delegates to PrismaticPerimeter.Supervisor.domain_status/1"
  defdelegate domain_status(domain), to: PrismaticPerimeter.Supervisor

  @doc "Delegates to PrismaticPerimeter.Supervisor.list_monitors/0"
  defdelegate list_monitors(), to: PrismaticPerimeter.Supervisor

  @doc "Delegates to PrismaticPerimeter.Supervisor.process_counts/0"
  defdelegate process_counts(), to: PrismaticPerimeter.Supervisor

  defp sandbox_opts do
    Application.get_env(:prismatic_perimeter, :sandbox, [])
  end
end
