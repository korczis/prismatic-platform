defmodule PrismaticSafety.Application do
  @moduledoc """
  PrismaticSafety Application - Generation 16+ Safety Infrastructure

  Supervises all safety-critical systems including:
  - Generation 16 Omega Point Trinity Gate (9-layer verification)
  - Autonomous Evolution Engine with safety bounds
  - Consciousness Pipeline with epistemic validation
  - Quality Floor Guardian for 100/100 preservation
  - Quality Prediction Engine for proactive quality intelligence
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
      # Task Supervisor for async operations (required by QualityFloorGuardian)
      {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},

      # Persistent audit log for safety incidents (DETS-backed)
      {Prismatic.Safety.SafetyAuditLog, []},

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
      {Prismatic.Safety.Gen16AutonomousEvolutionEngine, []},

      # L7: Quality Prediction Engine - ML-based quality forecasting and early warning
      {Prismatic.Safety.Prediction.QualityPredictionEngine, []}
    ]

    Logger.info("[PrismaticSafety] Starting #{length(children)} safety systems...")

    # Use :rest_for_one because children have L1->L6 dependency ordering:
    # If an earlier component crashes, all later dependents must restart
    opts = [
      strategy: :rest_for_one,
      name: PrismaticSafety.Supervisor,
      max_restarts: 5,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticSafety] Generation 16 Safety Infrastructure OPERATIONAL")

        Logger.info(
          "[PrismaticSafety] 9-Layer Trinity Gate ACTIVE - Omega Point Convergence enabled"
        )

        {:ok, pid}

      {:error, reason} ->
        Logger.debug(
          "[PrismaticSafety] Full supervision tree unavailable, starting minimal safety: #{inspect(reason)}"
        )

        # Fallback to core safety supervision without complex dependencies
        # Quality Floor Guardian + Quality Prediction Engine are the essentials
        fallback_children = [
          {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
          {Prismatic.Safety.SafetyAuditLog, []},
          {Prismatic.Safety.QualityFloorGuardian, []},
          {Prismatic.Safety.Prediction.QualityPredictionEngine, []}
        ]

        fallback_opts = [
          strategy: :one_for_one,
          name: PrismaticSafety.Supervisor,
          max_restarts: 10,
          max_seconds: 60
        ]

        case Supervisor.start_link(fallback_children, fallback_opts) do
          {:ok, pid} ->
            Logger.debug(
              "[PrismaticSafety] Running with #{length(fallback_children)} core safety systems (some subsystems unavailable)"
            )

            {:ok, pid}

          {:error, _} ->
            # Last resort: minimal prediction-capable setup
            minimal = [
              {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
              {Prismatic.Safety.SafetyAuditLog, []},
              {Prismatic.Safety.QualityFloorGuardian, []},
              {Prismatic.Safety.Prediction.QualityPredictionEngine, []}
            ]

            Supervisor.start_link(minimal,
              strategy: :one_for_one,
              name: PrismaticSafety.Supervisor
            )
        end
    end
  end
end
