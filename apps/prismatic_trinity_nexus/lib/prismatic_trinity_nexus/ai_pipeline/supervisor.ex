defmodule PrismaticTrinityNexus.AIPipeline.Supervisor do
  @moduledoc """
  Supervision tree for the AI Pipeline subsystem.

  Manages:
  - Main AI Pipeline GenServer
  - Model client pools
  - Analysis task supervision
  - Result correlation engine
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Main AI Pipeline coordinator
      PrismaticTrinityNexus.AIPipeline,

      # Model client pools for concurrent requests
      {Task.Supervisor, name: AIPipeline.AnalysisTaskSupervisor},

      # Correlation engine for cross-reference detection
      PrismaticTrinityNexus.AIPipeline.CorrelationEngine,

      # Cost tracking and optimization
      PrismaticTrinityNexus.AIPipeline.CostTracker,

      # Analysis result cache
      PrismaticTrinityNexus.AIPipeline.ResultCache
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
