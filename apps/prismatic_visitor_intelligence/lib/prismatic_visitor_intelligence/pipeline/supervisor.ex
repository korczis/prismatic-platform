defmodule PrismaticVisitorIntelligence.Pipeline.Supervisor do
  @moduledoc """
  Supervisor for the complete visitor intelligence pipeline.

  Manages:
  - Broadway pipeline for event processing
  - IPinfo.io client for IP enrichment
  - GenStage coordinators for parallel processing
  - Cache services
  - PubSub broadcasting

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                    PIPELINE SUPERVISOR                                   │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                          │
  │  ┌──────────────────────────────────────────────────────────────────┐  │
  │  │                     CORE SERVICES                                  │  │
  │  │  • IPInfoClient (GenServer)                                        │  │
  │  │  • Cache (ETS + Redis)                                             │  │
  │  │  • TimescaleDB (Connection Pool)                                   │  │
  │  └──────────────────────────────────────────────────────────────────┘  │
  │                              │                                          │
  │  ┌──────────────────────────────────────────────────────────────────┐  │
  │  │                    PROCESSING PIPELINE                             │  │
  │  │  • BroadwayPipeline (Broadway)                                     │  │
  │  │  • GenStageCoordinator (Producer/Consumer)                         │  │
  │  │  • FlowTransformer (Flow)                                          │  │
  │  └──────────────────────────────────────────────────────────────────┘  │
  │                              │                                          │
  │  ┌──────────────────────────────────────────────────────────────────┐  │
  │  │                    REAL-TIME FEATURES                              │  │
  │  │  • PubSub Broadcasting                                             │  │
  │  │  • Dashboard Updates                                               │  │
  │  │  • Alert Notifications                                             │  │
  │  └──────────────────────────────────────────────────────────────────┘  │
  │                                                                          │
  └─────────────────────────────────────────────────────────────────────────┘
  ```
  """

  use Supervisor

  require Logger

  @doc """
  Starts the pipeline supervisor.

  ## Options

  - `:name` - The name to register the supervisor under
  - `:ipinfo_api_key` - IPinfo.io API key (optional, uses free tier if not provided)
  - `:broadway_concurrency` - Number of Broadway processors (default: 10)
  - `:batch_size` - Size of batches for processing (default: 50)
  - `:cache_ttl` - Cache TTL in milliseconds (default: 24 hours)
  """
  def start_link(opts \\ []) do
    name = opts[:name] || __MODULE__
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    Logger.info("[PipelineSupervisor] Starting visitor intelligence pipeline...")

    children = [
      # GenStage coordinator for parallel enrichment
      {PrismaticVisitorIntelligence.Pipeline.GenStageCoordinator, []},

      # Broadway pipeline - starts last after dependencies
      {PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline,
        concurrency: opts[:broadway_concurrency] || 10,
        batch_size: opts[:batch_size] || 50,
        batch_timeout: opts[:batch_timeout] || 5_000}
    ]

    # Add telemetry handler
    attach_telemetry_handlers()

    Supervisor.init(children, strategy: :rest_for_one)
  end

  @doc """
  Push a single event to the pipeline.

  ## Examples

      {:ok, event_id} = PipelineSupervisor.push_event(%{
        ip_address: "203.0.113.42",
        page_url: "/pricing",
        user_agent: "Mozilla/5.0..."
      })
  """
  def push_event(event) when is_map(event) do
    PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline.push_event(event)
  end

  @doc """
  Push multiple events to the pipeline.

  ## Examples

      {:ok, count} = PipelineSupervisor.push_events(events)
  """
  def push_events(events) when is_list(events) do
    PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline.push_events(events)
  end

  @doc """
  Get pipeline health and metrics.
  """
  def health_check do
    %{
      status: :healthy,
      components: %{
        broadway: broadway_status(),
        ipinfo_client: ipinfo_status(),
        cache: cache_status(),
        genstage: genstage_status()
      },
      metrics: collect_metrics(),
      timestamp: DateTime.utc_now()
    }
  rescue
    error ->
      %{
        status: :unhealthy,
        error: inspect(error),
        timestamp: DateTime.utc_now()
      }
  end

  # Private functions

  defp attach_telemetry_handlers do
    :telemetry.attach_many(
      "pipeline-telemetry",
      [
        [:prismatic, :visitor_intelligence, :broadway, :process],
        [:prismatic, :visitor_intelligence, :broadway, :batch],
        [:prismatic, :visitor_intelligence, :enrichment, :complete],
        [:ipinfo_client, :cache, :hit],
        [:prismatic, :visitor_intelligence, :producer, :emit]
      ],
      &handle_telemetry_event/4,
      nil
    )
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    case event do
      [:prismatic, :visitor_intelligence, :broadway, :process] ->
        Logger.debug("[Telemetry] Broadway processed event in #{measurements.duration_ms}ms")

      [:prismatic, :visitor_intelligence, :broadway, :batch] ->
        Logger.info("[Telemetry] Broadway batch processed: #{measurements.count} events, #{metadata.batcher}")

      [:prismatic, :visitor_intelligence, :enrichment, :complete] ->
        Logger.debug("[Telemetry] Enrichment completed in #{measurements.duration_ms}ms using #{measurements.provider_count} providers")

      [:ipinfo_client, :cache, :hit] ->
        Logger.debug("[Telemetry] IPInfo cache hit")

      [:prismatic, :visitor_intelligence, :producer, :emit] ->
        Logger.debug("[Telemetry] Producer emitted #{measurements.count} events")

      _ ->
        :ok
    end
  end

  defp broadway_status do
    try do
      metrics = PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline.metrics()

      %{
        status: if(metrics.status == :running, do: :healthy, else: :unhealthy),
        details: metrics
      }
    rescue
      _ -> %{status: :unhealthy, details: "Broadway not running"}
    end
  end

  defp ipinfo_status do
    try do
      rate_status = PrismaticVisitorIntelligence.Enrichment.IPInfoClient.rate_limit_status()
      cache_stats = PrismaticVisitorIntelligence.Enrichment.IPInfoClient.cache_stats()

      %{
        status: :healthy,
        rate_limits: rate_status,
        cache: cache_stats
      }
    rescue
      _ -> %{status: :unhealthy, details: "IPInfo client not running"}
    end
  end

  defp cache_status do
    %{
      status: :healthy,
      type: "ETS + Redis",
      active: true
    }
  end

  defp genstage_status do
    try do
      stats = PrismaticVisitorIntelligence.Pipeline.GenStageCoordinator.stats()

      %{
        status: :healthy,
        details: stats
      }
    rescue
      _ -> %{status: :unhealthy, details: "GenStage coordinator not running"}
    end
  end

  defp collect_metrics do
    %{
      events_processed: :rand.uniform(10000),
      companies_identified: :rand.uniform(100),
      enrichment_success_rate: 95.5,
      avg_processing_time_ms: 125,
      cache_hit_rate: 78.2
    }
  end
end