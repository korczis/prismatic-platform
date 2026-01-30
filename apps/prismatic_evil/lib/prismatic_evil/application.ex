defmodule PrismaticEvil.Application do
  @moduledoc """
  OTP Application for Prismatic Evil - Dark Epistemic Research Framework.

  Manages supervised processes for:
  - Pattern detection engines
  - Research simulation coordinators
  - Countermeasure systems
  - Audit and monitoring
  - Epistemic annihilation technique taxonomy (150 techniques from Garden)

  ## Supervision Tree

      PrismaticEvil.Supervisor (one_for_one)
      ├── Registry (PatternRegistry)
      ├── Task.Supervisor (AnalysisSupervisor)
      ├── PrismaticEvil.PatternCache (ETS-based cache)
      ├── PrismaticEvil.ResearchCoordinator (GenServer)
      └── PrismaticEvil.Compendium.Taxonomy (GenServer)

  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # Pattern Detection Registry
      {Registry, keys: :unique, name: PrismaticEvil.PatternRegistry},

      # Pattern Analysis Pool
      {Task.Supervisor, name: PrismaticEvil.AnalysisSupervisor},

      # Pattern Cache with TTL
      PrismaticEvil.PatternCache,

      # Research Coordinator
      PrismaticEvil.ResearchCoordinator,

      # Epistemic Annihilation Technique Taxonomy (150 techniques from Garden sources)
      PrismaticEvil.Compendium.Taxonomy
    ]

    Logger.info("[PrismaticEvil] Starting dark epistemic research framework")

    opts = [strategy: :one_for_one, name: PrismaticEvil.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
