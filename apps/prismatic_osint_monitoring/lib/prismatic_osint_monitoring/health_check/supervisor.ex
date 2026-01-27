defmodule PrismaticOsintMonitoring.HealthCheck.Supervisor do
  @moduledoc """
  Supervisor for OSINT adapter health checking subsystem.

  Manages periodic health checks for all 120+ OSINT adapters including:
  - Czech legal sources (ARES, Justice, Courts)
  - Business registries
  - Social media adapters
  - Network intelligence sources
  - EU institutions
  """

  use Supervisor

  require Logger

  @impl true
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting HealthCheck Supervisor")

    children = [
      # Registry for tracking adapter health status
      {Registry, keys: :unique, name: PrismaticOsintMonitoring.HealthCheck.Registry},

      # Aggregator for health status rollup
      PrismaticOsintMonitoring.HealthCheck.Aggregator,

      # Scheduler for periodic health checks
      PrismaticOsintMonitoring.HealthCheck.Scheduler,

      # Individual adapter health monitors (dynamic)
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticOsintMonitoring.HealthCheck.MonitorSupervisor}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
