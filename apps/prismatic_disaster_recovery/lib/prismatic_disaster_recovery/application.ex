defmodule PrismaticDisasterRecovery.Application do
  @moduledoc """
  Disaster Recovery and Backup System Application.

  Orchestrates comprehensive backup, disaster recovery, and business continuity
  operations for the Prismatic platform with automated failover and recovery.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Configuration and Registry
      PrismaticDisasterRecovery.Config,
      {Registry, keys: :unique, name: PrismaticDisasterRecovery.Registry},

      # Core Services
      PrismaticDisasterRecovery.BackupOrchestrator,
      PrismaticDisasterRecovery.DisasterRecovery.Coordinator,
      PrismaticDisasterRecovery.PointInTimeRecovery,
      PrismaticDisasterRecovery.IntegrityChecker,

      # Monitoring and Alerting
      PrismaticDisasterRecovery.HealthMonitor,
      PrismaticDisasterRecovery.AlertManager,
      PrismaticDisasterRecovery.Telemetry,

      # Storage Management
      PrismaticDisasterRecovery.Storage.Manager,
      PrismaticDisasterRecovery.Storage.ReplicationCoordinator,

      # Schedulers
      PrismaticDisasterRecovery.Scheduler.BackupScheduler,
      PrismaticDisasterRecovery.Scheduler.MaintenanceScheduler,

      # Task Processing (Oban - only start if configured)
      oban_child(:prismatic_disaster_recovery),

      # PubSub for coordination
      {Phoenix.PubSub, name: PrismaticDisasterRecovery.PubSub, adapter: Phoenix.PubSub.PG2}
    ]

    children = Enum.reject(children, &is_nil/1)
    opts = [strategy: :one_for_one, name: PrismaticDisasterRecovery.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def prep_stop(_state) do
    # Gracefully stop ongoing operations
    PrismaticDisasterRecovery.BackupOrchestrator.shutdown()
    :ok
  end

  defp oban_child(app) do
    case Application.get_env(app, Oban) do
      nil -> nil
      config -> {Oban, config}
    end
  end
end