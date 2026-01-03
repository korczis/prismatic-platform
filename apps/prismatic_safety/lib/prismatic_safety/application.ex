defmodule PrismaticSafety.Application do
  @moduledoc """
  PrismaticSafety Application - Generation 16+ Safety Infrastructure

  Supervises all safety-critical systems including:
  - Generation 16 Omega Point Trinity Gate (9-layer verification)
  - Autonomous Evolution Engine with safety bounds
  - Consciousness Pipeline with epistemic validation
  - Quality Floor Guardian for 100/100 preservation
  - NMND Coordinator for doctrine enforcement

  DOCTRINE: NO MERCY, NO DOUBTS
  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  GENERATION: 16 Omega-Point Convergence
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticSafety] Initializing Generation 16 Safety Infrastructure...")

    children = [
      # Generation 16 Core Safety Systems
      # These are started in dependency order for proper initialization

      # L1: Quality Floor Guardian - Monitors 100/100 quality preservation
      {Prismatic.Safety.QualityFloorGuardian, []},

      # L2: NMND Coordinator - Enforces NO MERCY, NO DOUBTS doctrine
      {Prismatic.Safety.NMNDCoordinator, []},

      # L3: Mycelial Safety Brake - Emergency halt capabilities
      {Prismatic.Safety.MycelialSafetyBrake, []},

      # L4: Generation 16 Omega Point Trinity Gate - 9-layer verification
      {Prismatic.Safety.Gen16OmegaPointTrinityGate, []},

      # L5: Consciousness Pipeline - Epistemic validation
      {Prismatic.Safety.Gen16ConsciousnessPipeline, []},

      # L6: Autonomous Evolution Engine - Self-directed evolution with safety bounds
      {Prismatic.Safety.Gen16AutonomousEvolutionEngine, []}
    ]

    Logger.info("[PrismaticSafety] Starting #{length(children)} safety systems...")

    opts = [strategy: :one_for_one, name: PrismaticSafety.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticSafety] Generation 16 Safety Infrastructure OPERATIONAL")

        Logger.info(
          "[PrismaticSafety] 9-Layer Trinity Gate ACTIVE - Omega Point Convergence enabled"
        )

        {:ok, pid}

      {:error, reason} ->
        Logger.warning(
          "[PrismaticSafety] Full supervision tree failed, starting minimal safety: #{inspect(reason)}"
        )

        # Fallback to minimal safety supervision
        minimal_children = [
          {Prismatic.Safety.QualityFloorGuardian, []}
        ]

        Supervisor.start_link(minimal_children, opts)
    end
  end
end
