defmodule PrismaticOsintMonitoring.Application do
  @moduledoc """
  OTP Application for comprehensive OSINT monitoring infrastructure.

  Provides production-grade monitoring including:
  - Prometheus metrics export
  - OpenTelemetry distributed tracing
  - PagerDuty alert integration
  - Deep health checks for 120+ OSINT adapters
  - Grafana dashboard configuration
  - Real-time performance monitoring

  ## Supervision Tree

  ```
  PrismaticOsintMonitoring.Supervisor
  ├── Telemetry.Supervisor (metrics collection)
  ├── PrometheusExporter (HTTP endpoint on port 9568)
  ├── HealthCheck.Supervisor (adapter health monitoring)
  ├── AlertManager (PagerDuty integration)
  └── Tracing.Supervisor (OpenTelemetry)
  ```

  ## Configuration

  ```elixir
  config :prismatic_osint_monitoring,
    prometheus_port: 9568,
    health_check_interval: 30_000,
    pagerduty_api_key: System.get_env("PAGERDUTY_API_KEY"),
    opentelemetry_endpoint: "http://localhost:4318"
  ```
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    if Application.get_env(:prismatic_osint_monitoring, :enabled, true) do
      Logger.debug("Starting PrismaticOsintMonitoring - Production Observability Infrastructure")

      children = [
        # Telemetry metrics collection and reporting
        {PrismaticOsintMonitoring.Telemetry.Supervisor, []},

        # Prometheus HTTP exporter (port 9568)
        {PrismaticOsintMonitoring.PrometheusExporter, port: prometheus_port()},

        # Health check subsystem for all OSINT adapters
        {PrismaticOsintMonitoring.HealthCheck.Supervisor, []},

        # PagerDuty alert integration
        {PrismaticOsintMonitoring.AlertManager, []},

        # OpenTelemetry distributed tracing
        {PrismaticOsintMonitoring.Tracing.Supervisor, []}
      ]

      opts = [strategy: :one_for_one, name: PrismaticOsintMonitoring.Supervisor]

      case Supervisor.start_link(children, opts) do
        {:ok, pid} ->
          Logger.debug("PrismaticOsintMonitoring started successfully")

          Logger.debug(
            "Prometheus metrics available at http://localhost:#{prometheus_port()}/metrics"
          )

          {:ok, pid}

        {:error, reason} = error ->
          Logger.error("Failed to start PrismaticOsintMonitoring: #{inspect(reason)}")
          error
      end
    else
      Logger.warning("PrismaticOsintMonitoring disabled by configuration")
      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticOsintMonitoring.Supervisor)
    end
  end

  defp prometheus_port do
    Application.get_env(:prismatic_osint_monitoring, :prometheus_port, 9568)
  end
end
