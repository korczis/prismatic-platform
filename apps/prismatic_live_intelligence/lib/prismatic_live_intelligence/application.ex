defmodule PrismaticLiveIntelligence.Application do
  @moduledoc """
  Application module for Prismatic Live Intelligence.

  Starts supervision tree for real-time intelligence coordination:
  - LiveOrchestrator for central coordination
  - EventCorrelator for pattern detection
  - IntelligenceStream Broadway pipeline
  - AdaptiveWorkflow for dynamic orchestration
  - ThreatAssessment for predictive analysis
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Event correlation with ETS tables
      PrismaticLiveIntelligence.EventCorrelator,

      # Central live intelligence coordinator
      PrismaticLiveIntelligence.LiveOrchestrator,

      # NOTE: Broadway pipeline requires a module with `use Broadway` callbacks.
      # Pipeline module needs to be implemented before enabling here.

      # Adaptive workflow coordinator
      PrismaticLiveIntelligence.AdaptiveWorkflow,

      # Threat assessment engine
      PrismaticLiveIntelligence.ThreatAssessment,

      # Task supervisor for async operations
      {Task.Supervisor, name: PrismaticLiveIntelligence.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticLiveIntelligence.Supervisor]
    Supervisor.start_link(children, opts)
  end

end