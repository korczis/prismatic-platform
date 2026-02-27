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

      # Broadway pipeline for stream processing
      {Broadway,
       name: PrismaticLiveIntelligence.IntelligenceStream.Pipeline,
       producer: [
         module: {
           PrismaticLiveIntelligence.IntelligenceStream.Producer,
           [topics: intelligence_topics()]
         },
         stages: 2
       ],
       processors: [
         default: [
           stages: 4,
           min_demand: 5,
           max_demand: 20
         ]
       ],
       batchers: [
         correlation: [
           stages: 2,
           batch_size: 10,
           batch_timeout: 500
         ],
         notification: [
           stages: 1,
           batch_size: 5,
           batch_timeout: 1000
         ]
       ]},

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

  defp intelligence_topics do
    [
      # OSINT stream events
      "osint:tool:*",
      "osint:run:*",

      # DD pipeline events
      "dd:pipeline",
      "dd:entity:*",

      # Academy events
      "academy:case:*",
      "academy:progress:*",

      # Intelligence Fusion events
      "intelligence:fusion:*",

      # Security events
      "security:threat:*",
      "security:vulnerability:*",

      # Market intelligence
      "market:competitive:*",
      "market:industry:*",

      # Live intelligence test events
      "live_intelligence:test_events"
    ]
  end
end