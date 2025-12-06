defmodule PrismaticClaude.Blackboard.Telemetry do
  @moduledoc """
  Telemetry and Observability for Blackboard System.

  Provides comprehensive telemetry events, metrics collection, and observability
  for the Blackboard's biological memory architecture and production operations.

  ## Event Categories

  ### Memory Operations
  - `[:blackboard, :memory, :put]` - Memory frame storage
  - `[:blackboard, :memory, :get]` - Memory frame retrieval
  - `[:blackboard, :memory, :transition]` - Memory tier transitions
  - `[:blackboard, :memory, :breathing]` - Memory breathing cycles
  - `[:blackboard, :memory, :cleanup]` - Memory cleanup operations

  ### Query Operations
  - `[:blackboard, :query, :execute]` - Query execution
  - `[:blackboard, :query, :optimize]` - Query optimization
  - `[:blackboard, :query, :compile]` - Query compilation
  - `[:blackboard, :query, :plan]` - Query planning

  ### Error Handling
  - `[:blackboard, :error, :circuit_breaker]` - Circuit breaker events
  - `[:blackboard, :error, :retry]` - Retry operations
  - `[:blackboard, :error, :degradation]` - Degradation mode
  - `[:blackboard, :error, :recovery]` - Error recovery

  ### Coordination
  - `[:blackboard, :coordination, :task]` - Task coordination
  - `[:blackboard, :coordination, :sync]` - Multi-instance sync
  - `[:blackboard, :coordination, :conflict]` - Conflict resolution

  ### System Health
  - `[:blackboard, :health, :check]` - Health checks
  - `[:blackboard, :health, :subsystem]` - Subsystem status
  - `[:blackboard, :health, :performance]` - Performance metrics

  ## Usage Examples

      # Emit query execution event
      Telemetry.execute(
        [:blackboard, :query, :execute],
        %{duration: 150, results: 42},
        %{query_type: :complex, memory_tiers: [:hot, :warm]}
      )

      # Start timing an operation
      start_time = Telemetry.start_timer()
      # ... perform operation ...
      Telemetry.stop_timer(start_time, [:blackboard, :memory, :put])

      # Attach metrics collector
      Telemetry.attach_metrics_handler()
  """

  require Logger

  @doc """
  Execute a telemetry event.

  ## Parameters
  - `event` - List representing the event name
  - `measurements` - Map of numeric measurements
  - `metadata` - Map of event metadata

  ## Examples

      Telemetry.execute(
        [:blackboard, :query, :execute],
        %{duration: 150, result_count: 42, memory_usage: 1024},
        %{query_id: "q-123", complexity: :high}
      )
  """
  @spec execute(list(atom()), map(), map()) :: :ok
  def execute(event, measurements \\ %{}, metadata \\ %{}) do
    # Add standard metadata
    enriched_metadata = Map.merge(metadata, %{
      timestamp: System.system_time(:nanosecond),
      node: Node.self(),
      pid: self()
    })

    :telemetry.execute(event, measurements, enriched_metadata)
  end

  @doc """
  Start a timer for measuring operation duration.

  ## Returns
  - Start time for use with `stop_timer/2`

  ## Examples

      start_time = Telemetry.start_timer()
      result = expensive_operation()
      Telemetry.stop_timer(start_time, [:blackboard, :expensive_operation])
  """
  @spec start_timer() :: integer()
  def start_timer do
    System.monotonic_time(:nanosecond)
  end

  @doc """
  Stop a timer and emit telemetry event with duration.

  ## Parameters
  - `start_time` - Start time from `start_timer/0`
  - `event` - Event name to emit
  - `metadata` - Additional metadata (optional)

  ## Examples

      start_time = Telemetry.start_timer()
      result = query_execution()
      Telemetry.stop_timer(start_time, [:blackboard, :query, :execute], %{
        query_type: :complex,
        result_count: length(result)
      })
  """
  @spec stop_timer(integer(), list(atom()), map()) :: :ok
  def stop_timer(start_time, event, metadata \\ %{}) do
    duration = System.monotonic_time(:nanosecond) - start_time

    execute(event, %{duration: duration}, metadata)
  end

  @doc """
  Measure execution time of a function and emit telemetry.

  ## Parameters
  - `event` - Event name to emit
  - `fun` - Function to execute and measure
  - `metadata` - Additional metadata (optional)

  ## Returns
  - Result of function execution

  ## Examples

      result = Telemetry.measure([:blackboard, :query, :execute], fn ->
        complex_query(params)
      end, %{query_type: :aggregation})
  """
  @spec measure(list(atom()), function(), map()) :: term()
  def measure(event, fun, metadata \\ %{}) do
    start_time = start_timer()

    try do
      result = fun.()
      stop_timer(start_time, event, Map.put(metadata, :status, :success))
      result
    rescue
      e ->
        stop_timer(start_time, event, Map.merge(metadata, %{
          status: :error,
          error: inspect(e)
        }))
        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Attach metrics collection handler for Prometheus/StatsD export.

  ## Examples

      Telemetry.attach_metrics_handler()
  """
  @spec attach_metrics_handler() :: :ok | {:error, term()}
  def attach_metrics_handler do
    events = [
      # Memory operations
      [:blackboard, :memory, :put],
      [:blackboard, :memory, :get],
      [:blackboard, :memory, :transition],
      [:blackboard, :memory, :breathing],
      [:blackboard, :memory, :cleanup],

      # Query operations
      [:blackboard, :query, :execute],
      [:blackboard, :query, :optimize],
      [:blackboard, :query, :compile],
      [:blackboard, :query, :plan],

      # Error handling
      [:blackboard, :error, :circuit_breaker],
      [:blackboard, :error, :retry],
      [:blackboard, :error, :degradation],
      [:blackboard, :error, :recovery],

      # Coordination
      [:blackboard, :coordination, :task],
      [:blackboard, :coordination, :sync],
      [:blackboard, :coordination, :conflict],

      # System health
      [:blackboard, :health, :check],
      [:blackboard, :health, :subsystem],
      [:blackboard, :health, :performance]
    ]

    :telemetry.attach_many(
      "blackboard-metrics-handler",
      events,
      {__MODULE__, :handle_metrics_event},
      %{}
    )
  end

  @doc """
  Attach console logging handler for development and debugging.

  ## Examples

      Telemetry.attach_console_handler()
  """
  @spec attach_console_handler() :: :ok | {:error, term()}
  def attach_console_handler do
    :telemetry.attach_many(
      "blackboard-console-handler",
      [
        [:blackboard, :query, :execute],
        [:blackboard, :error, :circuit_breaker],
        [:blackboard, :health, :check]
      ],
      {__MODULE__, :handle_console_event},
      %{}
    )
  end

  @doc """
  Get current telemetry statistics and metrics summary.

  ## Returns
  - Map with telemetry statistics

  ## Examples

      stats = Telemetry.get_stats()
      IO.inspect(stats.query_metrics)
  """
  @spec get_stats() :: map()
  def get_stats do
    %{
      events_emitted: get_events_emitted_count(),
      query_metrics: get_query_metrics(),
      memory_metrics: get_memory_metrics(),
      error_metrics: get_error_metrics(),
      health_metrics: get_health_metrics(),
      performance_summary: get_performance_summary()
    }
  end

  @doc """
  Configure telemetry sampling rate to reduce overhead.

  ## Parameters
  - `sample_rate` - Float between 0.0 and 1.0 (1.0 = 100% sampling)

  ## Examples

      Telemetry.configure_sampling(0.1)  # 10% sampling
  """
  @spec configure_sampling(float()) :: :ok
  def configure_sampling(sample_rate) when sample_rate >= 0.0 and sample_rate <= 1.0 do
    Application.put_env(:prismatic_claude, :telemetry_sample_rate, sample_rate)
    Logger.info("Telemetry sampling configured", rate: sample_rate)
  end

  # Statistics getters (placeholders for real implementation)
  defp get_events_emitted_count, do: 0
  defp get_query_metrics do
    %{
      total_queries: 0,
      avg_duration_ms: 0.0,
      queries_per_second: 0.0,
      success_rate: 1.0
    }
  end

  defp get_memory_metrics do
    %{
      total_operations: 0,
      cache_hit_rate: 0.95,
      avg_operation_duration_ms: 0.0,
      memory_usage_bytes: 0
    }
  end

  defp get_error_metrics do
    %{
      total_errors: 0,
      error_rate: 0.0,
      circuit_breakers_open: 0,
      recovery_success_rate: 1.0
    }
  end

  defp get_health_metrics do
    %{
      total_health_checks: 0,
      healthy_subsystems: 0,
      degraded_subsystems: 0,
      unhealthy_subsystems: 0
    }
  end

  defp get_performance_summary do
    %{
      avg_query_duration_ms: 0.0,
      avg_memory_operation_ms: 0.0,
      throughput_ops_per_second: 0.0,
      p95_duration_ms: 0.0,
      p99_duration_ms: 0.0
    }
  end
end
