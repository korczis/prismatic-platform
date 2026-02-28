defmodule PrismaticEmbodiment.Application do
  @moduledoc """
  PrismaticEmbodiment OTP Application.

  Manages the supervision tree for the Community Embodiment Layer,
  providing persistent presence analysis, reputation tracking,
  and trust network capabilities.

  ## Architecture

  The application supervises:
  - Community registry for tracking active community contexts
  - Presence analyzer for activity pattern detection
  - Reputation tracker for reputation metric aggregation
  - Language adapter for terminology analysis
  - Ontology extractor for concept mapping

  ## Safety Constraints

  This application is designed with deliberate limitations:
  - No persistent identity storage across sessions
  - No autonomous interaction capabilities
  - All operations are read-only analysis
  - No social memory persistence
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticEmbodiment - Community Embodiment Layer")

    children = [
      # Registry for active community contexts
      {Registry, keys: :unique, name: PrismaticEmbodiment.ContextRegistry},

      # Community context supervisor
      {DynamicSupervisor,
       strategy: :one_for_one, name: PrismaticEmbodiment.CommunitySupervisor},

      # Telemetry handler
      PrismaticEmbodiment.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticEmbodiment.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("PrismaticEmbodiment started successfully")
        log_safety_constraints()
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start PrismaticEmbodiment: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticEmbodiment - Community Embodiment Layer")
    :ok
  end

  @spec log_safety_constraints() :: :ok
  defp log_safety_constraints do
    Logger.info("""

    ================================================================================
    PRISMATIC EMBODIMENT - SAFETY CONSTRAINTS ACTIVE
    ================================================================================

    This module operates with deliberate limitations:

    [X] NO persistent identity storage
    [X] NO autonomous posting or interaction
    [X] NO social memory across sessions
    [X] READ-ONLY analysis operations only

    These constraints are by design to prevent autonomous social manipulation.
    ================================================================================
    """)

    :ok
  end
end
