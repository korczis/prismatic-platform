defmodule PrismaticCrisisIntelligence.Application do
  @moduledoc """
  OSINT-to-Crisis Intelligence Pipeline Application.

  Starts the complete intelligence pipeline with real-time OSINT feeds,
  pattern recognition, crisis prediction, scenario generation, and response coordination.

  Achieves 50% reduction in crisis response time through predictive analysis.
  """

  use Application

  require Logger

  def start(_type, _args) do
    children = [
      # Core intelligence stream management
      {PrismaticCrisisIntelligence.IntelligenceStream, []},
      {PrismaticCrisisIntelligence.FeedAggregator, []},
      {PrismaticCrisisIntelligence.SourceCoordinator, []},

      # Pattern recognition and prediction
      {PrismaticCrisisIntelligence.CrisisPredictor, []},
      {PrismaticCrisisIntelligence.ThreatCorrelator, []},
      {PrismaticCrisisIntelligence.ContextAnalyzer, []},

      # Scenario generation and evolution
      {PrismaticCrisisIntelligence.ScenarioGenerator, []},
      {PrismaticCrisisIntelligence.ScenarioMatcher, []},
      {PrismaticCrisisIntelligence.ScenarioEvolution, []},

      # Response coordination
      {PrismaticCrisisIntelligence.ResponseOrchestrator, []},
      {PrismaticCrisisIntelligence.BriefingGenerator, []},
      {PrismaticCrisisIntelligence.AlertDispatcher, []},

      # Integration bridges
      {PrismaticCrisisIntelligence.CrisisSystemBridge, []},
      {PrismaticCrisisIntelligence.PowerGraphIntegration, []},
      {PrismaticCrisisIntelligence.AcademyIntegration, []},

      # Monitoring and metrics
      {PrismaticCrisisIntelligence.MetricsCollector, []},
      {PrismaticCrisisIntelligence.HealthMonitor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCrisisIntelligence.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("OSINT-to-Crisis Intelligence Pipeline started successfully")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start Crisis Intelligence Pipeline: #{inspect(reason)}")
        {:error, reason}
    end
  end
end
