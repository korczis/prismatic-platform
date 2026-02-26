defmodule PrismaticSingularity.Application do
  @moduledoc """
  OTP Application for Prismatic Singularity Engine.

  Supervises the revolutionary breakthrough systems:
  - Autonomous Evolution Engine
  - Predictive Intelligence Core
  - Consciousness-Aware Orchestrator
  - Singularity Metrics Collector
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Singularity Engine Registry
      {Registry, keys: :unique, name: PrismaticSingularity.Registry},

      # Core Breakthrough Systems
      {PrismaticSingularity.AutonomousEvolution, []},
      {PrismaticSingularity.PredictiveIntelligence, []},
      {PrismaticSingularity.ConsciousnessOrchestrator, []},

      # Main Singularity Engine Coordinator
      {PrismaticSingularity, []},

      # Metrics and Monitoring
      PrismaticSingularity.SingularityMetrics
    ]

    opts = [strategy: :one_for_one, name: PrismaticSingularity.Supervisor]
    Supervisor.start_link(children, opts)
  end
end