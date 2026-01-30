defmodule PrismaticOverride.Application do
  @moduledoc """
  OTP Application for Prismatic Override - Moral Disengagement Detection Layer.

  Manages supervised processes for:
  - Pattern detection engines
  - Decision audit coordinators
  - Drift measurement systems
  - Ethical constraint enforcement

  ## Supervision Tree

      PrismaticOverride.Supervisor (one_for_one)
      ├── Registry (DetectionRegistry)
      ├── Task.Supervisor (AnalysisSupervisor)
      ├── PrismaticOverride.PatternCache (ETS-based cache)
      ├── PrismaticOverride.DriftMonitor (GenServer)
      └── PrismaticOverride.EthicsEnforcer (GenServer)

  ## Ethical Enforcement

  The application enforces detection-only mode at startup and continuously
  monitors for any attempts to use the system for rationalization generation.
  All operations are logged for audit purposes.

  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticOverride] Starting moral disengagement detection layer")
    Logger.info("[PrismaticOverride] MODE: DETECTION ONLY - No rationalization generation")

    # Validate ethical constraints before starting
    case PrismaticOverride.Ethics.validate_startup_constraints() do
      :ok ->
        start_supervised_children()

      {:error, reason} ->
        Logger.error("[PrismaticOverride] Ethical constraint violation: #{inspect(reason)}")
        {:error, {:ethical_violation, reason}}
    end
  end

  defp start_supervised_children do
    children = [
      # Detection Pattern Registry
      {Registry, keys: :unique, name: PrismaticOverride.DetectionRegistry},

      # Pattern Analysis Pool
      {Task.Supervisor, name: PrismaticOverride.AnalysisSupervisor},

      # Pattern Cache with TTL
      PrismaticOverride.PatternCache,

      # Drift Monitor
      PrismaticOverride.DriftMonitor,

      # Ethics Enforcer - ensures detection-only mode
      PrismaticOverride.EthicsEnforcer
    ]

    Logger.info("[PrismaticOverride] Starting #{length(children)} supervised processes")

    opts = [strategy: :one_for_one, name: PrismaticOverride.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticOverride] Shutting down moral disengagement detection layer")
    :ok
  end
end
