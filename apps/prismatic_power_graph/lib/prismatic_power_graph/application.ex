defmodule PrismaticPowerGraph.Application do
  @moduledoc """
  The PrismaticPowerGraph application for versioned entity storage and graph synchronization.

  Provides infrastructure for:
  - Versioned per-entity JSON storage on disk
  - Bidirectional KuzuDB graph synchronization
  - CZ+EU public power network pipeline coordination
  - Atomic file operations for data integrity
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for dynamic VersionedStore processes
      {Registry, keys: :unique, name: PrismaticPowerGraph.Registry},

      # Dynamic supervisor for per-entity stores
      {DynamicSupervisor, name: PrismaticPowerGraph.StoreSupervisor, strategy: :one_for_one},

      # Versioned storage coordinator
      PrismaticPowerGraph.VersionedStore.Coordinator,

      # KuzuDB synchronization service
      PrismaticPowerGraph.KuzuSync,

      # File layout manager
      PrismaticPowerGraph.FileLayout,

      # OSINT result ingestion pipeline (auto-subscribes to OSINT execution events)
      {PrismaticPowerGraph.OsintIngestion, [enabled: osint_ingestion_enabled?()]}
    ]

    opts = [strategy: :one_for_one, name: PrismaticPowerGraph.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp osint_ingestion_enabled? do
    Application.get_env(:prismatic_power_graph, :osint_ingestion_enabled, true)
  end
end
