defmodule PrismaticVisitorIntelligence.Application do
  @moduledoc """
  OTP Application for Visitor Intelligence System.

  ## Supervision Tree

  ```
  PrismaticVisitorIntelligence.Application
  ├── PrismaticVisitorIntelligence.Supervisor (Main Supervisor)
  │   ├── Pipeline.BroadwayPipeline (Broadway - High-throughput ingestion)
  │   ├── Pipeline.GenStageCoordinator (GenStage - Multi-source enrichment)
  │   ├── Enrichment.Supervisor (Enrichment provider pool)
  │   │   ├── IPIntelligence (IP → Company mapping)
  │   │   ├── DomainIntelligence (Domain analysis)
  │   │   ├── CompanyLookup (Company data enrichment)
  │   │   ├── ReverseDNS (Reverse DNS lookups)
  │   │   └── GeoIntelligence (Geolocation data)
  │   ├── Compliance.ConsentManager (GDPR consent tracking)
  │   ├── Scoring.EngagementScorer (Real-time scoring)
  │   ├── Mycelial.Bridge (Cross-domain coordination)
  │   └── Cache (ETS-based visitor cache)
  └── Oban (Background job processing)
  ```

  ## Startup Sequence

  1. Initialize ETS cache tables
  2. Start Oban for background jobs
  3. Start enrichment provider pool
  4. Start GenStage coordinator (consumers)
  5. Start Broadway pipeline (producers)
  6. Register with mycelial network
  7. Emit startup telemetry
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[VisitorIntelligence] Starting application...")

    children = [
      # ETS Cache for fast lookups
      {PrismaticVisitorIntelligence.Cache, []},

      # Compliance engine (must start before pipeline)
      {PrismaticVisitorIntelligence.Compliance.ConsentManager, []},

      # Enrichment supervisor (providers pool) - includes IPInfoClient
      {PrismaticVisitorIntelligence.Enrichment.Supervisor, []},

      # Complete pipeline supervisor (includes Broadway, GenStage, Flow)
      {PrismaticVisitorIntelligence.Pipeline.Supervisor, []},

      # Scoring engine
      {PrismaticVisitorIntelligence.Scoring.EngagementScorer, []},

      # Mycelial network bridge
      {PrismaticVisitorIntelligence.Mycelial.Bridge, []},

      # Notification services
      {PrismaticVisitorIntelligence.Notifications.SlackClient, []},

      # Telemetry supervisor
      {PrismaticVisitorIntelligence.Telemetry, []}
    ]

    # Add Oban if configured and workers exist
    # Currently disabled until workers are implemented
    children =
      if Application.get_env(:prismatic_visitor_intelligence, :enable_oban, false) do
        children ++ [oban_child_spec()]
      else
        children
      end

    opts = [strategy: :one_for_one, name: PrismaticVisitorIntelligence.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[VisitorIntelligence] Application started successfully")
        emit_startup_telemetry()
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[VisitorIntelligence] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[VisitorIntelligence] Stopping application...")
    :ok
  end

  # Private functions

  defp oban_child_spec do
    {Oban,
     Application.get_env(:prismatic_visitor_intelligence, Oban,
       repo: Prismatic.Repo,
       queues: [
         visitor_enrichment: 10,
         visitor_scoring: 5,
         visitor_cleanup: 2,
         visitor_export: 2
       ],
       plugins: [
         {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
         {Oban.Plugins.Cron,
          crontab: [
            # Cleanup old sessions every hour
            {"0 * * * *", PrismaticVisitorIntelligence.Workers.SessionCleanup},
            # Recalculate scores daily
            {"0 2 * * *", PrismaticVisitorIntelligence.Workers.ScoreRecalculation},
            # Export analytics weekly
            {"0 3 * * 0", PrismaticVisitorIntelligence.Workers.AnalyticsExport}
          ]}
       ]
     )}
  end

  defp emit_startup_telemetry do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :application, :start],
      %{
        timestamp: System.system_time(:millisecond)
      },
      %{
        broadway_concurrency: Application.get_env(:prismatic_visitor_intelligence, :broadway_concurrency, 10),
        genstage_producers: Application.get_env(:prismatic_visitor_intelligence, :genstage_producers, 4),
        enrichment_providers: Application.get_env(:prismatic_visitor_intelligence, :enrichment_providers, [])
      }
    )
  end
end
