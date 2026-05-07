defmodule PrismaticTelemetry.Metrics do
  @moduledoc """
  Telemetry metrics definitions and handlers for the Prismatic Platform.

  Provides a comprehensive set of metrics for monitoring system performance,
  including Phoenix web metrics, database metrics, storage adapter metrics,
  and custom application metrics.
  """

  import Telemetry.Metrics

  @doc """
  Returns all telemetry metrics definitions for the Prismatic Platform.
  """
  @spec all() :: [Telemetry.Metrics.t()]
  def all do
    [
      # System metrics
      system_metrics(),
      # Phoenix metrics
      phoenix_metrics(),
      # Database metrics
      database_metrics(),
      # Storage adapter metrics
      storage_metrics(),
      # API metrics
      api_metrics(),
      # Agent execution metrics
      agent_metrics(),
      # OSINT tool metrics
      osint_metrics(),
      # Perimeter scanning metrics
      perimeter_metrics(),
      # Error tracking metrics
      error_metrics(),
      # Business logic metrics
      business_metrics()
    ]
    |> List.flatten()
  end

  @doc """
  System-level metrics including VM and OTP statistics.
  """
  @spec system_metrics() :: [Telemetry.Metrics.t()]
  def system_metrics do
    [
      # VM Memory metrics
      last_value("vm.memory.total", unit: {:byte, :megabyte}),
      last_value("vm.memory.processes", unit: {:byte, :megabyte}),
      last_value("vm.memory.system", unit: {:byte, :megabyte}),
      last_value("vm.memory.binary", unit: {:byte, :megabyte}),
      last_value("vm.memory.code", unit: {:byte, :megabyte}),
      last_value("vm.memory.ets", unit: {:byte, :megabyte}),

      # VM Process metrics
      last_value("vm.system_counts.process_count"),
      last_value("vm.system_counts.port_count"),
      last_value("vm.system_counts.atom_count"),

      # Run queue metrics
      last_value("vm.total_run_queue_lengths.total"),
      last_value("vm.total_run_queue_lengths.cpu"),
      last_value("vm.total_run_queue_lengths.io"),

      # System uptime
      counter("vm.uptime.total"),

      # Garbage collection
      summary("vm.gc.major_collections.duration", unit: :microsecond),
      summary("vm.gc.minor_collections.duration", unit: :microsecond),
      counter("vm.gc.major_collections.total"),
      counter("vm.gc.minor_collections.total")
    ]
  end

  @doc """
  Phoenix web framework metrics.
  """
  @spec phoenix_metrics() :: [Telemetry.Metrics.t()]
  def phoenix_metrics do
    [
      # Phoenix endpoint metrics
      summary("phoenix.endpoint.start.system_time",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.endpoint.stop.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.start.system_time",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.stop.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.exception.duration",
        unit: {:native, :millisecond}
      ),

      # LiveView metrics
      summary("phoenix.live_view.mount.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.live_view.handle_event.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.live_view.handle_info.duration",
        unit: {:native, :millisecond}
      ),

      # Channel metrics
      summary("phoenix.socket_connected.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_join.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_handled_in.duration",
        unit: {:native, :millisecond}
      ),

      # Request metrics
      counter("phoenix.router_dispatch.stop.total",
        tags: [:route, :method, :status]
      ),
      distribution("phoenix.router_dispatch.stop.duration",
        unit: {:native, :millisecond},
        buckets: [10, 25, 50, 100, 250, 500, 1000, 2500, 5000],
        tags: [:route, :method]
      )
    ]
  end

  @doc """
  Database and repository metrics.
  """
  @spec database_metrics() :: [Telemetry.Metrics.t()]
  def database_metrics do
    [
      # Ecto repository metrics
      summary("prismatic.repo.query.total_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.decode_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.query_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.queue_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.idle_time",
        unit: {:native, :millisecond}
      ),

      # Connection pool metrics
      last_value("prismatic.repo.pool.size"),
      last_value("prismatic.repo.pool.checked_out"),
      last_value("prismatic.repo.pool.checked_in"),

      # Query distribution by type
      counter("prismatic.repo.query.total",
        tags: [:source, :command]
      ),
      distribution("prismatic.repo.query.total_time",
        unit: {:native, :millisecond},
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000],
        tags: [:source, :command]
      )
    ]
  end

  @doc """
  Storage adapter metrics.
  """
  @spec storage_metrics() :: [Telemetry.Metrics.t()]
  def storage_metrics do
    [
      # Storage operations
      counter("prismatic.storage.operation.total",
        tags: [:adapter, :operation, :result]
      ),
      summary("prismatic.storage.operation.duration",
        unit: :millisecond,
        tags: [:adapter, :operation]
      ),
      distribution("prismatic.storage.operation.duration",
        unit: :millisecond,
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000],
        tags: [:adapter]
      ),

      # Cache metrics
      counter("prismatic.storage.cache.hit.total",
        tags: [:adapter, :table]
      ),
      counter("prismatic.storage.cache.miss.total",
        tags: [:adapter, :table]
      ),

      # ETS metrics
      last_value("prismatic.storage.ets.table_count"),
      last_value("prismatic.storage.ets.memory_usage", unit: {:byte, :kilobyte}),
      counter("prismatic.storage.ets.operations.total",
        tags: [:table, :operation]
      ),

      # Meilisearch metrics
      counter("prismatic.storage.meilisearch.index.total",
        tags: [:index, :operation]
      ),
      summary("prismatic.storage.meilisearch.search.duration",
        unit: :millisecond
      ),

      # KuzuDB metrics
      counter("prismatic.storage.kuzudb.query.total",
        tags: [:query_type]
      ),
      summary("prismatic.storage.kuzudb.query.duration",
        unit: :millisecond
      )
    ]
  end

  @doc """
  API request and response metrics.
  """
  @spec api_metrics() :: [Telemetry.Metrics.t()]
  def api_metrics do
    [
      # API Gateway metrics
      counter("prismatic.api.request.total",
        tags: [:method, :path, :status]
      ),
      summary("prismatic.api.request.duration",
        unit: :millisecond,
        tags: [:method, :path]
      ),
      distribution("prismatic.api.request.duration",
        unit: :millisecond,
        buckets: [10, 25, 50, 100, 250, 500, 1000, 2500, 5000],
        tags: [:method]
      ),

      # API discovery metrics
      counter("prismatic.api.discovery.scan.total"),
      counter("prismatic.api.discovery.endpoint.total"),
      summary("prismatic.api.discovery.scan.duration",
        unit: :millisecond
      ),

      # Rate limiting
      counter("prismatic.api.rate_limit.exceeded.total",
        tags: [:client_ip, :endpoint]
      ),
      counter("prismatic.api.auth.failure.total",
        tags: [:reason, :endpoint]
      )
    ]
  end

  @doc """
  Agent execution and orchestration metrics.
  """
  @spec agent_metrics() :: [Telemetry.Metrics.t()]
  def agent_metrics do
    [
      # Agent execution
      counter("prismatic.agent.execution.total",
        tags: [:agent_type, :command, :status]
      ),
      summary("prismatic.agent.execution.duration",
        unit: :millisecond,
        tags: [:agent_type, :command]
      ),

      # Agent registry
      last_value("prismatic.agent.registry.count"),
      counter("prismatic.agent.registry.lookup.total"),

      # Orchestration
      counter("prismatic.agent.orchestration.task.total",
        tags: [:status]
      ),
      summary("prismatic.agent.orchestration.task.duration",
        unit: :millisecond
      )
    ]
  end

  @doc """
  OSINT tool execution metrics.
  """
  @spec osint_metrics() :: [Telemetry.Metrics.t()]
  def osint_metrics do
    [
      # Tool execution
      counter("prismatic.osint.tool.execution.total",
        tags: [:tool, :category, :status]
      ),
      summary("prismatic.osint.tool.execution.duration",
        unit: :millisecond,
        tags: [:tool, :category]
      ),

      # Tool registry
      last_value("prismatic.osint.tool.registry.count"),
      counter("prismatic.osint.tool.registry.lookup.total"),

      # Results
      counter("prismatic.osint.result.processed.total",
        tags: [:tool, :result_type]
      ),
      last_value("prismatic.osint.result.cache.size")
    ]
  end

  @doc """
  Perimeter scanning and security metrics.
  """
  @spec perimeter_metrics() :: [Telemetry.Metrics.t()]
  def perimeter_metrics do
    [
      # Asset discovery
      counter("prismatic.perimeter.asset.discovered.total",
        tags: [:asset_type, :source]
      ),
      summary("prismatic.perimeter.scan.duration",
        unit: :millisecond,
        tags: [:scan_type]
      ),

      # Security ratings
      counter("prismatic.perimeter.rating.calculated.total"),
      distribution("prismatic.perimeter.rating.score",
        buckets: [300, 400, 500, 600, 700, 800, 900],
        tags: [:domain]
      ),

      # Compliance assessment
      counter("prismatic.perimeter.compliance.check.total",
        tags: [:framework, :status]
      )
    ]
  end

  @doc """
  Error tracking and monitoring metrics.
  """
  @spec error_metrics() :: [Telemetry.Metrics.t()]
  def error_metrics do
    [
      # Error counts
      counter("prismatic.error.total",
        tags: [:error_type, :module, :function]
      ),
      counter("prismatic.error.tracked.total",
        tags: [:error_category]
      ),

      # Exception details
      counter("prismatic.exception.total",
        tags: [:exception_type, :module]
      ),

      # Recovery metrics
      counter("prismatic.error.recovery.total",
        tags: [:recovery_strategy]
      )
    ]
  end

  @doc """
  Business logic and domain-specific metrics.
  """
  @spec business_metrics() :: [Telemetry.Metrics.t()]
  def business_metrics do
    [
      # Due diligence pipeline
      counter("prismatic.dd.entity.processed.total",
        tags: [:source, :status]
      ),
      summary("prismatic.dd.pipeline.duration",
        unit: :millisecond,
        tags: [:phase]
      ),

      # Academy interactions
      counter("prismatic.academy.topic.accessed.total",
        tags: [:topic, :difficulty]
      ),
      summary("prismatic.academy.session.duration",
        unit: :second
      ),

      # Labs usage
      counter("prismatic.labs.experiment.started.total",
        tags: [:lab_type]
      ),
      counter("prismatic.labs.experiment.completed.total",
        tags: [:lab_type, :status]
      )
    ]
  end

  @doc """
  Increment a counter metric with optional tags.
  """
  @spec increment(String.t() | atom(), pos_integer(), map()) :: :ok
  def increment(metric_name, value \\ 1, metadata \\ %{}) do
    event_name = [:prismatic, :metrics, :counter]
    measurements = %{count: value}
    metadata = Map.put(metadata, :metric_name, metric_name)

    :telemetry.execute(event_name, measurements, metadata)
  end

  @doc """
  Record a gauge metric value.
  """
  @spec gauge(String.t() | atom(), number(), map()) :: :ok
  def gauge(metric_name, value, metadata \\ %{}) do
    event_name = [:prismatic, :metrics, :gauge]
    measurements = %{value: value}
    metadata = Map.put(metadata, :metric_name, metric_name)

    :telemetry.execute(event_name, measurements, metadata)
  end

  @doc """
  Record a histogram metric value.
  """
  @spec histogram(String.t() | atom(), number(), map()) :: :ok
  def histogram(metric_name, value, metadata \\ %{}) do
    event_name = [:prismatic, :metrics, :histogram]
    measurements = %{value: value}
    metadata = Map.put(metadata, :metric_name, metric_name)

    :telemetry.execute(event_name, measurements, metadata)
  end

  @doc """
  Record a timer metric value in milliseconds.
  """
  @spec timer(String.t() | atom(), pos_integer(), map()) :: :ok
  def timer(metric_name, duration_ms, metadata \\ %{}) do
    event_name = [:prismatic, :metrics, :timer]
    measurements = %{duration: duration_ms}
    metadata = Map.put(metadata, :metric_name, metric_name)

    :telemetry.execute(event_name, measurements, metadata)
  end
end
