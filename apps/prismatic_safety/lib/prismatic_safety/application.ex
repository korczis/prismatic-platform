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

    # Always-on infrastructure: in-process only, no external mix subprocesses.
    base_children = [
      # Task Supervisor for async operations (required by QualityFloorGuardian)
      {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},

      # Persistent audit log for safety incidents (DETS-backed)
      {Prismatic.Safety.SafetyAuditLog, []}
    ]

    # Guardian children: periodically spawn `mix quality.gates` / `mix compile` /
    # `mix credo` / `mix autoevolve` via System.cmd/2. Each subprocess holds
    # `_build/<env>` lock for seconds-to-minutes; combined with Phoenix's
    # CodeReloader.Server (GenServer.call(..., :infinity, 5_000)) this deadlocks every
    # dynamic HTTP request in dev. Gated off in dev/test via
    # `config :prismatic_safety, :guardians_enabled, false` (see config/dev.exs,
    # config/test.exs). Default true so prod/staging keep the full safety net.
    guardian_children =
      if guardians_enabled?() do
        [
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
      else
        Logger.info(
          "[PrismaticSafety] Guardians disabled via config (:guardians_enabled false). " <>
            "Mix-subprocess monitoring inactive — base infrastructure (TaskSupervisor, AuditLog) still running."
        )

        []
      end

    children = base_children ++ guardian_children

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

        # Fallback to core safety supervision without complex dependencies.
        # When guardians are disabled (dev/test), keep only base infrastructure.
        fallback_children =
          if guardians_enabled?() do
            [
              {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
              {Prismatic.Safety.SafetyAuditLog, []},
              {Prismatic.Safety.QualityFloorGuardian, []},
              {Prismatic.Safety.Prediction.QualityPredictionEngine, []}
            ]
          else
            [
              {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
              {Prismatic.Safety.SafetyAuditLog, []}
            ]
          end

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
            minimal =
              if guardians_enabled?() do
                [
                  {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
                  {Prismatic.Safety.SafetyAuditLog, []},
                  {Prismatic.Safety.QualityFloorGuardian, []},
                  {Prismatic.Safety.Prediction.QualityPredictionEngine, []}
                ]
              else
                [
                  {Task.Supervisor, name: Prismatic.Safety.TaskSupervisor},
                  {Prismatic.Safety.SafetyAuditLog, []}
                ]
              end

            Supervisor.start_link(minimal,
              strategy: :one_for_one,
              name: PrismaticSafety.Supervisor
            )
        end
    end
  end

  # Default true so prod/staging keep the full safety net automatically.
  # Override to false in config/dev.exs and config/test.exs to keep
  # Phoenix dev's CodeReloader from contending with subprocess `mix` runs.
  defp guardians_enabled? do
    Application.get_env(:prismatic_safety, :guardians_enabled, true)
  end
end
