defmodule PrismaticOsintMonitoring.Telemetry.MetricsRegistry do
  @moduledoc """
  Registry of all OSINT telemetry metrics.

  Defines comprehensive metrics for monitoring OSINT operations including:
  - Investigation performance (duration, success rate, throughput)
  - Adapter health and availability
  - Rate limiting and throttling
  - Resource utilization (CPU, memory, schedulers)
  - Error rates and types
  """

  use GenServer

  require Logger

  alias Telemetry.Metrics

  @type metric ::
          Metrics.Counter.t()
          | Metrics.Sum.t()
          | Metrics.Distribution.t()
          | Metrics.LastValue.t()

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec metrics() :: [metric()]
  def metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("Initializing Telemetry Metrics Registry")

    metrics = define_metrics()
    Logger.debug("Registered #{length(metrics)} telemetry metrics")

    {:ok, %{metrics: metrics}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  ## Private Functions

  @duration_buckets [5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10_000, 30_000]

  defp define_metrics do
    [
      # Investigation Metrics
      Metrics.counter("prismatic.osint.investigation.start.count",
        description: "Total number of investigations started",
        tags: [:source, :type]
      ),
      Metrics.counter("prismatic.osint.investigation.complete.count",
        description: "Total number of investigations completed successfully",
        tags: [:source, :type]
      ),
      Metrics.counter("prismatic.osint.investigation.error.count",
        description: "Total number of investigation errors",
        tags: [:source, :type, :error_type]
      ),
      Metrics.distribution("prismatic.osint.investigation.duration",
        description: "Investigation duration in milliseconds",
        tags: [:source, :type],
        unit: {:native, :millisecond},
        reporter_options: [buckets: @duration_buckets]
      ),
      Metrics.last_value("prismatic.osint.investigation.active",
        description: "Number of currently active investigations",
        tags: []
      ),

      # Provider Metrics
      Metrics.counter("prismatic.osint.provider.request.count",
        description: "Total provider requests",
        tags: [:provider, :status]
      ),
      Metrics.distribution("prismatic.osint.provider.duration",
        description: "Provider request duration in milliseconds",
        tags: [:provider],
        unit: {:native, :millisecond},
        reporter_options: [buckets: @duration_buckets]
      ),
      Metrics.counter("prismatic.osint.provider.findings.count",
        description: "Total findings generated",
        tags: [:provider, :category, :risk_level]
      ),

      # Adapter Health Metrics
      Metrics.last_value("prismatic.osint.adapter.healthy.count",
        description: "Number of healthy adapters",
        tags: []
      ),
      Metrics.last_value("prismatic.osint.adapter.degraded.count",
        description: "Number of degraded adapters",
        tags: []
      ),
      Metrics.last_value("prismatic.osint.adapter.unhealthy.count",
        description: "Number of unhealthy adapters",
        tags: []
      ),
      Metrics.counter("prismatic.osint.adapter.health_check.count",
        description: "Total health check executions",
        tags: [:adapter, :status]
      ),
      Metrics.distribution("prismatic.osint.adapter.health_check.duration",
        description: "Health check duration in milliseconds",
        tags: [:adapter],
        unit: {:native, :millisecond},
        reporter_options: [buckets: @duration_buckets]
      ),

      # Rate Limiting Metrics
      Metrics.counter("prismatic.osint.rate_limit.hit.count",
        description: "Total rate limit hits",
        tags: [:source]
      ),
      Metrics.counter("prismatic.osint.rate_limit.wait.count",
        description: "Total rate limit waits",
        tags: [:source]
      ),
      Metrics.distribution("prismatic.osint.rate_limit.wait.duration",
        description: "Rate limit wait duration in milliseconds",
        tags: [:source],
        unit: {:native, :millisecond},
        reporter_options: [buckets: @duration_buckets]
      ),
      Metrics.last_value("prismatic.osint.rate_limit.utilization",
        description: "Rate limiter utilization percentage",
        tags: []
      ),

      # Source Metrics
      Metrics.counter("prismatic.osint.source.search.count",
        description: "Total source searches",
        tags: [:source, :status]
      ),
      Metrics.distribution("prismatic.osint.source.search.duration",
        description: "Source search duration in milliseconds",
        tags: [:source],
        unit: {:native, :millisecond},
        reporter_options: [buckets: @duration_buckets]
      ),
      Metrics.counter("prismatic.osint.source.results.count",
        description: "Total results returned from sources",
        tags: [:source]
      ),

      # BEAM VM Metrics
      Metrics.last_value("vm.memory.total",
        description: "Total BEAM memory in bytes",
        unit: :byte,
        tags: []
      ),
      Metrics.last_value("vm.memory.processes",
        description: "Process memory in bytes",
        unit: :byte,
        tags: []
      ),
      Metrics.last_value("vm.memory.ets",
        description: "ETS table memory in bytes",
        unit: :byte,
        tags: []
      ),
      Metrics.last_value("vm.process_count",
        description: "Number of BEAM processes",
        tags: []
      ),
      Metrics.last_value("vm.scheduler_utilization",
        description: "Scheduler utilization percentage",
        tags: []
      ),

      # Alert Metrics
      Metrics.counter("prismatic.osint.alert.sent.count",
        description: "Total alerts sent",
        tags: [:severity, :channel]
      ),
      Metrics.counter("prismatic.osint.alert.failed.count",
        description: "Total alert send failures",
        tags: [:severity, :channel, :error_type]
      )
    ]
  end
end
