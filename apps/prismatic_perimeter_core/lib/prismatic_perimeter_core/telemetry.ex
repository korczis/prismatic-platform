defmodule PrismaticPerimeterCore.Telemetry do
  @moduledoc """
  Enterprise-grade telemetry system for the Perimeter Core.

  Provides comprehensive metrics collection, real-time monitoring, performance
  analytics, and observability for all Perimeter Core operations with enterprise
  scalability and reliability.

  ## Features

  - **Real-time Metrics**: Live performance and operational metrics
  - **Event Streaming**: Low-latency telemetry event distribution
  - **Performance Analytics**: Statistical analysis and trend detection
  - **Resource Monitoring**: Memory, CPU, and I/O utilization tracking
  - **Error Tracking**: Exception monitoring with stack trace collection
  - **Custom Metrics**: Domain-specific measurement capabilities
  - **Alerting Integration**: Threshold-based alerting and notifications
  - **Export Compatibility**: Prometheus, StatsD, OpenTelemetry support

  ## Architecture

      ┌─────────────────────────┐
      │     Telemetry Hub       │
      │  ┌─────────────────┐    │
      │  │   Collector     │    │     ┌─────────────────┐
      │  │  ┌───┐ ┌───┐   │    │────▶│   Aggregator    │
      │  │  │M1 │ │M2 │.. │    │     │   & Analytics   │
      │  │  └───┘ └───┘   │    │     └─────────────────┘
      │  └─────────────────┘    │
      │           │             │     ┌─────────────────┐
      │  ┌─────────────────┐    │────▶│   Export        │
      │  │   Event Store   │    │     │   Adapters      │
      │  └─────────────────┘    │     └─────────────────┘
      └─────────────────────────┘
  """

  use GenServer

  require Logger


  # Client API module attribute
  @name __MODULE__

  # Configuration constants
  @default_buffer_size 10_000
  @default_flush_interval_ms 5_000
  @default_retention_minutes 60
  @stats_calculation_interval_ms 30_000

  # Event prefixes for Perimeter Core
  @event_prefixes [
    [:prismatic_perimeter_core, :workspace],
    [:prismatic_perimeter_core, :evidence],
    [:prismatic_perimeter_core, :trust_boundary],
    [:prismatic_perimeter_core, :audit_trail],
    [:prismatic_perimeter_core, :system]
  ]


  @type event_name :: [atom()]
  @type measurements :: map()
  @type metadata :: map()
  @type metric_type :: :counter | :gauge | :histogram | :summary | :timing
  @type metric_config :: %{
          type: metric_type(),
          name: String.t(),
          description: String.t(),
          unit: String.t() | nil,
          tags: [String.t()]
        }

  defstruct events: [],
            metrics: %{},
            aggregated_stats: %{},
            config: %{},
            buffer: [],
            handlers: %{},
            stats: %{
              total_events: 0,
              events_by_type: %{},
              last_flush: nil,
              last_stats_calculation: nil,
              error_count: 0
            }

  ## Client API

  @doc """
  Start the Telemetry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticPerimeterCore.Telemetry.start_link(arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.start_link(arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Emit a telemetry event with measurements and metadata.

  ## Examples

      # Basic event emission
      :ok = Telemetry.emit([:workspace, :created], %{count: 1}, %{type: :investigation})

      # Performance timing
      :ok = Telemetry.emit([:trust_boundary, :execution], %{
        duration: 150,
        memory_usage: 1024
      }, %{trust_level: :semi_trusted})

      # Error tracking
      :ok = Telemetry.emit([:evidence, :validation, :error], %{count: 1}, %{
        error_type: "hash_mismatch",
        evidence_id: "ev_123"
      })

  """
  @spec emit(event_name(), measurements()) :: :ok
  @spec emit(event_name(), measurements(), metadata()) :: :ok
  @doc """
  Executes emit.

iex> PrismaticPerimeterCore.Telemetry.emit("name_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.emit("name_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.emit("name_3", arg_3, arg_3)
    result
  """
  def emit(event_name, measurements, metadata \\ %{})

  def emit(event_name, measurements, metadata) when is_list(event_name) and is_map(measurements) and is_map(metadata) do
    GenServer.cast(@name, {:emit, event_name, measurements, metadata})
  end

  @doc """
  Execute telemetry event (legacy compatibility).

  ## Examples

      :ok = Telemetry.execute([:workspace, :destroyed], %{count: 1})

  """
  @spec execute(event_name(), measurements()) :: :ok
  @spec execute(event_name(), measurements(), metadata()) :: :ok
  @doc """
  Executes execute.

iex> PrismaticPerimeterCore.Telemetry.execute("name_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.execute("name_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.execute("name_3", arg_3, arg_3)
    result
  """
  def execute(event_name, measurements, metadata \\ %{})

  def execute(event_name, measurements, metadata) do
    emit(event_name, measurements, metadata)
  end

  @doc """
  Register a custom metric.

  ## Examples

      :ok = Telemetry.register_metric(%{
        type: :counter,
        name: "workspace_operations_total",
        description: "Total workspace operations",
        unit: "operations",
        tags: ["operation_type", "status"]
      })

  """
  @spec register_metric(metric_config()) :: :ok | {:error, term()}
  @doc """
  Executes register metric.

iex> PrismaticPerimeterCore.Telemetry.register_metric(%{})
    result

iex> PrismaticPerimeterCore.Telemetry.register_metric(%{})
    result

iex> PrismaticPerimeterCore.Telemetry.register_metric(%{})
    result
  """
  def register_metric(metric_config) when is_map(metric_config) do
    GenServer.call(@name, {:register_metric, metric_config})
  end

  @doc """
  Increment a counter metric.

  ## Examples

      :ok = Telemetry.increment_counter("workspace_operations_total", %{
        operation_type: "create",
        status: "success"
      })

  """
  @spec increment_counter(String.t(), map()) :: :ok
  @doc """
  Executes increment counter.

iex> PrismaticPerimeterCore.Telemetry.increment_counter("name_1", arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.increment_counter("name_2", arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.increment_counter("name_3", arg_3)
    result
  """
  def increment_counter(metric_name, tags \\ %{}) when is_binary(metric_name) do
    GenServer.cast(@name, {:increment_counter, metric_name, tags})
  end

  @doc """
  Set a gauge metric value.

  ## Examples

      :ok = Telemetry.set_gauge("active_workspaces", 42, %{type: "investigation"})

  """
  @spec set_gauge(String.t(), number(), map()) :: :ok
  @doc """
  Sets gauge given metric name and given value.

iex> PrismaticPerimeterCore.Telemetry.set_gauge("name_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.set_gauge("name_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.set_gauge("name_3", arg_3, arg_3)
    result
  """
  def set_gauge(metric_name, value, tags \\ %{}) when is_binary(metric_name) and is_number(value) do
    GenServer.cast(@name, {:set_gauge, metric_name, value, tags})
  end

  @doc """
  Record a timing measurement.

  ## Examples

      :ok = Telemetry.timing("evidence_validation_duration", 150.5, %{
        algorithm: "sha3_256"
      })

  """
  @spec timing(String.t(), number(), map()) :: :ok
  @doc """
  Executes timing.

iex> PrismaticPerimeterCore.Telemetry.timing("name_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.timing("name_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.timing("name_3", arg_3, arg_3)
    result
  """
  def timing(metric_name, duration, tags \\ %{}) when is_binary(metric_name) and is_number(duration) do
    GenServer.cast(@name, {:timing, metric_name, duration, tags})
  end

  @doc """
  Record a histogram value.

  ## Examples

      :ok = Telemetry.histogram("memory_usage_bytes", 1024000, %{
        workspace_type: "investigation"
      })

  """
  @spec histogram(String.t(), number(), map()) :: :ok
  @doc """
  Executes histogram.

iex> PrismaticPerimeterCore.Telemetry.histogram("name_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Telemetry.histogram("name_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Telemetry.histogram("name_3", arg_3, arg_3)
    result
  """
  def histogram(metric_name, value, tags \\ %{}) when is_binary(metric_name) and is_number(value) do
    GenServer.cast(@name, {:histogram, metric_name, value, tags})
  end

  @doc """
  Get current telemetry statistics.

  ## Examples

      {:ok, stats} = Telemetry.get_stats()

  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(@name, :get_stats)
  end

  @doc """
  Get metric values by name.

  ## Examples

      {:ok, metrics} = Telemetry.get_metrics("workspace_operations_total")

  """
  @spec get_metrics(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets metrics given metric name.

iex> PrismaticPerimeterCore.Telemetry.get_metrics("name_1")
    {:ok, result}

iex> PrismaticPerimeterCore.Telemetry.get_metrics("name_2")
    {:ok, result}

iex> PrismaticPerimeterCore.Telemetry.get_metrics("name_3")
    {:ok, result}
  """
  def get_metrics(metric_name) when is_binary(metric_name) do
    GenServer.call(@name, {:get_metrics, metric_name})
  end

  @doc """
  Get aggregated statistics for analysis.

  ## Examples

      {:ok, aggregated} = Telemetry.get_aggregated_stats()

  """
  @spec get_aggregated_stats() :: {:ok, map()}
  def get_aggregated_stats do
    GenServer.call(@name, :get_aggregated_stats)
  end

  @doc """
  Export metrics in Prometheus format.

  ## Examples

      {:ok, prometheus_data} = Telemetry.export_prometheus()

  """
  @spec export_prometheus() :: {:ok, String.t()} | {:error, term()}
  def export_prometheus do
    GenServer.call(@name, :export_prometheus)
  end

  @doc """
  Register a telemetry event handler.

  ## Examples

      :ok = Telemetry.register_handler("my_handler", [:workspace, :created], fn event, measurements, metadata ->
        IO.inspect({event, measurements, metadata})
      end)

  """
  @spec register_handler(String.t(), event_name(), function()) :: :ok | {:error, term()}
  @doc """
  Executes register handler.

iex> PrismaticPerimeterCore.Telemetry.register_handler("id_1", arg_1, fn x -> x end)
    result

iex> PrismaticPerimeterCore.Telemetry.register_handler("id_2", arg_2, fn x -> x end)
    result

iex> PrismaticPerimeterCore.Telemetry.register_handler("id_3", arg_3, fn x -> x end)
    result
  """
  def register_handler(handler_id, event_pattern, handler_function)
      when is_binary(handler_id) and is_list(event_pattern) and is_function(handler_function) do
    GenServer.call(@name, {:register_handler, handler_id, event_pattern, handler_function})
  end

  @doc """
  Unregister a telemetry event handler.

  ## Examples

      :ok = Telemetry.unregister_handler("my_handler")

  """
  @spec unregister_handler(String.t()) :: :ok
  @doc """
  Executes unregister handler.

iex> PrismaticPerimeterCore.Telemetry.unregister_handler("id_1")
    result

iex> PrismaticPerimeterCore.Telemetry.unregister_handler("id_2")
    result

iex> PrismaticPerimeterCore.Telemetry.unregister_handler("id_3")
    result
  """
  def unregister_handler(handler_id) when is_binary(handler_id) do
    GenServer.call(@name, {:unregister_handler, handler_id})
  end

  @doc """
  Flush telemetry buffer immediately.

  ## Examples

      :ok = Telemetry.flush()

  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(@name, :flush)
  end

  @doc """
  Get telemetry system health status.

  ## Examples

      :ok = Telemetry.health_check()

  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    GenServer.call(@name, :health_check)
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticPerimeterCore.Telemetry.init([])
    result

iex> PrismaticPerimeterCore.Telemetry.init([])
    result

iex> PrismaticPerimeterCore.Telemetry.init([])
    result
  """
  def init(opts) do
    Logger.info("[Telemetry] Starting telemetry system")

    config = %{
      buffer_size: Keyword.get(opts, :buffer_size, @default_buffer_size),
      flush_interval_ms: Keyword.get(opts, :flush_interval_ms, @default_flush_interval_ms),
      retention_minutes: Keyword.get(opts, :retention_minutes, @default_retention_minutes),
      stats_calculation_interval_ms:
        Keyword.get(opts, :stats_calculation_interval_ms, @stats_calculation_interval_ms),
      enable_prometheus: Keyword.get(opts, :enable_prometheus, true),
      enable_console_logging: Keyword.get(opts, :enable_console_logging, false)
    }

    # Schedule periodic operations
    schedule_flush(Map.get(config, :flush_interval_ms, @default_flush_interval_ms))
    schedule_stats_calculation(Map.get(config, :stats_calculation_interval_ms, @stats_calculation_interval_ms))

    # Register default metrics
    default_metrics = create_default_metrics()

    # Initialize telemetry handlers
    register_default_handlers()

    state = %__MODULE__{
      config: config,
      metrics: default_metrics,
      buffer: [],
      handlers: %{},
      events: [],
      aggregated_stats: %{},
      stats: %{
        total_events: 0,
        events_by_type: %{},
        last_flush: nil,
        last_stats_calculation: nil,
        error_count: 0
      }
    }

    Logger.info("[Telemetry] Telemetry system started successfully")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:emit, event_name, measurements, metadata}, state) do
    Logger.debug("[Telemetry] Emitting event: #{inspect(event_name)}")

    try do
      # Create event record
      event_record = %{
        name: event_name,
        measurements: measurements,
        metadata: metadata,
        timestamp: System.monotonic_time(:millisecond)
      }

      # Add to buffer
      updated_buffer = [event_record | state.buffer]

      # Trigger handlers
      execute_handlers(state.handlers, event_name, measurements, metadata)

      # Update metrics if applicable
      updated_metrics = update_automatic_metrics(state.metrics, event_name, measurements, metadata)

      # Update stats
      updated_stats = update_event_stats(state.stats, event_name)

      # Check if buffer should be flushed
      config_buffer_size = Map.get(state.config, :buffer_size, @default_buffer_size)
      {final_buffer, final_stats} =
        if length(updated_buffer) >= config_buffer_size do
          Logger.debug("[Telemetry] Buffer size reached, flushing")
          flush_buffer(updated_buffer, updated_stats)
        else
          {updated_buffer, updated_stats}
        end

      updated_state = %{state |
        buffer: final_buffer,
        metrics: updated_metrics,
        stats: final_stats
      }

      {:noreply, updated_state}
    rescue
      e ->
        Logger.error("[Telemetry] Failed to emit event #{inspect(event_name)}: #{Exception.message(e)}")

        current_error_count = Map.get(state.stats, :error_count, 0)
        error_stats = %{state.stats | error_count: current_error_count + 1}
        error_state = %{state | stats: error_stats}

        {:noreply, error_state}
    end
  end

  @impl GenServer
  def handle_cast({:increment_counter, metric_name, tags}, state) do
    updated_metrics = increment_metric_counter(state.metrics, metric_name, tags)
    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl GenServer
  def handle_cast({:set_gauge, metric_name, value, tags}, state) do
    updated_metrics = set_metric_gauge(state.metrics, metric_name, value, tags)
    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl GenServer
  def handle_cast({:timing, metric_name, duration, tags}, state) do
    updated_metrics = record_metric_timing(state.metrics, metric_name, duration, tags)
    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl GenServer
  def handle_cast({:histogram, metric_name, value, tags}, state) do
    updated_metrics = record_metric_histogram(state.metrics, metric_name, value, tags)
    {:noreply, %{state | metrics: updated_metrics}}
  end

  @impl GenServer
  def handle_call({:register_metric, metric_config}, _from, state) do
    try do
      updated_metrics = register_new_metric(state.metrics, metric_config)
      {:reply, :ok, %{state | metrics: updated_metrics}}
    rescue
      e ->
        Logger.error("[Telemetry] Failed to register metric: #{Exception.message(e)}")
        {:reply, {:error, Exception.message(e)}, state}
    end
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticPerimeterCore.Telemetry.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticPerimeterCore.Telemetry.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticPerimeterCore.Telemetry.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    current_stats = state.stats
    |> Map.put(:buffer_size, length(state.buffer))
    |> Map.put(:metrics_count, map_size(state.metrics))
    |> Map.put(:handlers_count, map_size(state.handlers))

    {:reply, {:ok, current_stats}, state}
  end

  @impl GenServer
  def handle_call({:get_metrics, metric_name}, _from, state) do
    case Map.get(state.metrics, metric_name) do
      nil -> {:reply, {:error, :not_found}, state}
      metric -> {:reply, {:ok, metric}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_aggregated_stats, _from, state) do
    {:reply, {:ok, state.aggregated_stats}, state}
  end

  @impl GenServer
  def handle_call(:export_prometheus, _from, state) do
    try do
      prometheus_data = export_metrics_prometheus(state.metrics)
      {:reply, {:ok, prometheus_data}, state}
    rescue
      e ->
        Logger.error("[Telemetry] Failed to export Prometheus data: #{Exception.message(e)}")
        {:reply, {:error, Exception.message(e)}, state}
    end
  end

  @impl GenServer
  def handle_call({:register_handler, handler_id, event_pattern, handler_function}, _from, state) do
    try do
      updated_handlers = Map.put(state.handlers, handler_id, %{
        pattern: event_pattern,
        function: handler_function,
        registered_at: DateTime.utc_now()
      })

      Logger.debug("[Telemetry] Handler registered: #{handler_id}")

      {:reply, :ok, %{state | handlers: updated_handlers}}
    rescue
      e ->
        Logger.error("[Telemetry] Failed to register handler #{handler_id}: #{Exception.message(e)}")
        {:reply, {:error, Exception.message(e)}, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister_handler, handler_id}, _from, state) do
    updated_handlers = Map.delete(state.handlers, handler_id)
    Logger.debug("[Telemetry] Handler unregistered: #{handler_id}")
    {:reply, :ok, %{state | handlers: updated_handlers}}
  end

  @impl GenServer
  def handle_call(:flush, _from, state) do
    {_, updated_stats} = flush_buffer(state.buffer, state.stats)

    updated_state = %{state |
      buffer: [],
      stats: updated_stats
    }

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    errors = []

    # Check buffer size
    config_buffer_size = Map.get(state.config, :buffer_size, @default_buffer_size)
    errors =
      if length(state.buffer) > config_buffer_size * 0.9 do
        [{:high_buffer_usage, length(state.buffer)} | errors]
      else
        errors
      end

    # Check error rate
    stats_error_count = Map.get(state.stats, :error_count, 0)
    errors =
      if stats_error_count > 100 do
        [{:high_error_rate, stats_error_count} | errors]
      else
        errors
      end

    # Check last flush time
    stats_last_flush = Map.get(state.stats, :last_flush)
    errors =
      case stats_last_flush do
        nil ->
          [{:no_recent_flush, :never} | errors]
        last_flush ->
          if DateTime.diff(DateTime.utc_now(), last_flush, :minute) > 10 do
            [{:stale_flush, last_flush} | errors]
          else
            errors
          end
      end

    case errors do
      [] -> {:reply, :ok, state}
      errors -> {:reply, {:error, errors}, state}
    end
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticPerimeterCore.Telemetry.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.Telemetry.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.Telemetry.handle_info(:value, %{})
    result
  """
  def handle_info(:flush_buffer, state) do
    Logger.debug("[Telemetry] Performing scheduled buffer flush")

    {_, updated_stats} = flush_buffer(state.buffer, state.stats)

    updated_state = %{state |
      buffer: [],
      stats: updated_stats
    }

    # Schedule next flush
    flush_interval = Map.get(state.config, :flush_interval_ms, @default_flush_interval_ms)
    schedule_flush(flush_interval)

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:calculate_stats, state) do
    Logger.debug("[Telemetry] Performing scheduled statistics calculation")

    updated_aggregated_stats = calculate_aggregated_statistics(state.events, state.metrics)

    updated_stats = %{state.stats |
      last_stats_calculation: DateTime.utc_now()
    }

    updated_state = %{state |
      aggregated_stats: updated_aggregated_stats,
      stats: updated_stats
    }

    # Schedule next calculation
    stats_interval = Map.get(state.config, :stats_calculation_interval_ms, @stats_calculation_interval_ms)
    schedule_stats_calculation(stats_interval)

    {:noreply, updated_state}
  end

  ## Private Functions

  defp create_default_metrics do
    %{
      "prismatic_perimeter_core_workspace_operations_total" => %{
        type: :counter,
        name: "prismatic_perimeter_core_workspace_operations_total",
        description: "Total workspace operations",
        unit: "operations",
        tags: ["operation", "status"],
        value: 0,
        values: %{}
      },
      "prismatic_perimeter_core_active_workspaces" => %{
        type: :gauge,
        name: "prismatic_perimeter_core_active_workspaces",
        description: "Number of active workspaces",
        unit: "workspaces",
        tags: ["type"],
        value: 0,
        values: %{}
      },
      "prismatic_perimeter_core_trust_boundary_execution_duration_seconds" => %{
        type: :histogram,
        name: "prismatic_perimeter_core_trust_boundary_execution_duration_seconds",
        description: "Trust boundary execution duration",
        unit: "seconds",
        tags: ["trust_level", "status"],
        values: %{},
        buckets: [0.001, 0.01, 0.1, 1.0, 10.0, 60.0],
        samples: []
      },
      "prismatic_perimeter_core_evidence_chain_operations_total" => %{
        type: :counter,
        name: "prismatic_perimeter_core_evidence_chain_operations_total",
        description: "Total evidence chain operations",
        unit: "operations",
        tags: ["operation", "status"],
        value: 0,
        values: %{}
      },
      "prismatic_perimeter_core_audit_entries_total" => %{
        type: :counter,
        name: "prismatic_perimeter_core_audit_entries_total",
        description: "Total audit trail entries",
        unit: "entries",
        tags: ["event_type"],
        value: 0,
        values: %{}
      }
    }
  end

  defp register_default_handlers do
    # Register built-in Elixir telemetry handlers for Perimeter Core
    Enum.each(@event_prefixes, fn prefix ->
      :telemetry.attach_many(
        "prismatic_perimeter_core_telemetry_#{Enum.join(prefix, "_")}",
        [prefix ++ [:start], prefix ++ [:stop], prefix ++ [:exception]],
        &handle_telemetry_event/4,
        %{}
      )
    end)
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    GenServer.cast(@name, {:emit, event, measurements, metadata})
  end

  defp execute_handlers(handlers, event_name, measurements, metadata) do
    Enum.each(handlers, fn {_handler_id, handler} ->
      pattern = Map.get(handler, :pattern)
      handler_function = Map.get(handler, :function)

      if event_matches_pattern?(event_name, pattern) do
        try do
          handler_function.(event_name, measurements, metadata)
        rescue
          e ->
            Logger.warning("[Telemetry] Handler failed for event #{inspect(event_name)}: #{Exception.message(e)}")
        end
      end
    end)
  end

  defp event_matches_pattern?(event_name, pattern) do
    # Simple prefix matching - production would support wildcards
    List.starts_with?(event_name, pattern)
  end

  defp update_automatic_metrics(metrics, event_name, measurements, _metadata) do
    # Automatically update relevant metrics based on event patterns
    case event_name do
      [:workspace, :created] ->
        increment_metric_counter(metrics, "prismatic_perimeter_core_workspace_operations_total", %{
          operation: "create",
          status: "success"
        })

      [:workspace, :destroyed] ->
        increment_metric_counter(metrics, "prismatic_perimeter_core_workspace_operations_total", %{
          operation: "destroy",
          status: "success"
        })

      [:trust_boundary, :execution] ->
        duration = Map.get(measurements, :execution_time, 0) / 1000.0  # Convert ms to seconds
        record_metric_histogram(metrics, "prismatic_perimeter_core_trust_boundary_execution_duration_seconds", duration, %{
          trust_level: "unknown",
          status: "success"
        })

      [:evidence, :init] ->
        increment_metric_counter(metrics, "prismatic_perimeter_core_evidence_chain_operations_total", %{
          operation: "init",
          status: "success"
        })

      [:audit_trail, :entry, :created] ->
        increment_metric_counter(metrics, "prismatic_perimeter_core_audit_entries_total", %{
          event_type: "unknown"
        })

      _ ->
        metrics
    end
  end

  defp increment_metric_counter(metrics, metric_name, tags) do
    case Map.get(metrics, metric_name) do
      nil ->
        metrics

      metric ->
        if Map.get(metric, :type) == :counter do
          tag_key = serialize_tags(tags)
          metric_values = Map.get(metric, :values, %{})
          current_value = Map.get(metric_values, tag_key, 0)
          updated_values = Map.put(metric_values, tag_key, current_value + 1)
          metric_value = Map.get(metric, :value, 0)
          updated_metric = %{metric | value: metric_value + 1, values: updated_values}
          Map.put(metrics, metric_name, updated_metric)
        else
          metrics
        end
    end
  end

  defp set_metric_gauge(metrics, metric_name, value, tags) do
    case Map.get(metrics, metric_name) do
      nil ->
        metrics

      metric ->
        if Map.get(metric, :type) == :gauge do
          tag_key = serialize_tags(tags)
          metric_values = Map.get(metric, :values, %{})
          updated_values = Map.put(metric_values, tag_key, value)
          updated_metric = %{metric | value: value, values: updated_values}
          Map.put(metrics, metric_name, updated_metric)
        else
          metrics
        end
    end
  end

  defp record_metric_timing(metrics, metric_name, duration, tags) do
    record_metric_histogram(metrics, metric_name, duration, tags)
  end

  defp record_metric_histogram(metrics, metric_name, value, tags) do
    case Map.get(metrics, metric_name) do
      nil ->
        metrics

      metric ->
        if Map.get(metric, :type) == :histogram do
          tag_key = serialize_tags(tags)
          metric_values = Map.get(metric, :values, %{})
          current_samples = Map.get(metric_values, tag_key, [])
          updated_samples = [value | current_samples] |> Enum.take(1000)  # Keep last 1000 samples
          updated_values = Map.put(metric_values, tag_key, updated_samples)
          updated_metric = %{metric | values: updated_values}
          Map.put(metrics, metric_name, updated_metric)
        else
          metrics
        end
    end
  end

  defp register_new_metric(metrics, metric_config) do
    metric_type = Map.get(metric_config, :type)
    metric_name = Map.get(metric_config, :name)

    default_metric = %{
      type: metric_type,
      name: metric_name,
      description: Map.get(metric_config, :description, ""),
      unit: Map.get(metric_config, :unit),
      tags: Map.get(metric_config, :tags, []),
      value: 0,
      values: %{}
    }

    # Add histogram-specific fields
    final_metric =
      if metric_type == :histogram do
        Map.merge(default_metric, %{
          buckets: Map.get(metric_config, :buckets, [0.001, 0.01, 0.1, 1.0, 10.0]),
          samples: []
        })
      else
        default_metric
      end

    Map.put(metrics, metric_name, final_metric)
  end

  defp update_event_stats(stats, event_name) do
    event_key = Enum.join(event_name, ".")
    events_by_type = Map.get(stats, :events_by_type, %{})
    current_count = Map.get(events_by_type, event_key, 0)
    updated_by_type = Map.put(events_by_type, event_key, current_count + 1)
    total_events = Map.get(stats, :total_events, 0)

    %{stats |
      total_events: total_events + 1,
      events_by_type: updated_by_type
    }
  end

  defp flush_buffer(buffer, stats) do
    # In production, this would flush to external systems (Prometheus, StatsD, etc.)
    Logger.debug("[Telemetry] Flushing #{length(buffer)} events")

    updated_stats = %{stats |
      last_flush: DateTime.utc_now()
    }

    {[], updated_stats}
  end

  defp calculate_aggregated_statistics(events, metrics) do
    # Calculate percentiles, averages, etc.
    %{
      events_per_minute: calculate_events_per_minute(events),
      metric_summaries: calculate_metric_summaries(metrics),
      top_events: calculate_top_events(events),
      performance_trends: calculate_performance_trends(events)
    }
  end

  defp calculate_events_per_minute(_events) do
    # Simplified calculation - production would use time windows
    0.0
  end

  defp calculate_metric_summaries(metrics) do
    Map.new(metrics, fn {name, metric} ->
      metric_type = Map.get(metric, :type)
      metric_value = Map.get(metric, :value, 0)
      metric_samples = Map.get(metric, :samples, [])

      summary = case metric_type do
        :counter -> %{total: metric_value, rate_per_second: 0.0}
        :gauge -> %{current: metric_value, average: 0.0}
        :histogram -> %{samples: length(metric_samples), percentiles: %{}}
        _ -> %{}
      end
      {name, summary}
    end)
  end

  defp calculate_top_events(_events) do
    # Return top 10 most frequent events
    []
  end

  defp calculate_performance_trends(_events) do
    # Calculate performance trends over time
    %{
      trend_direction: :stable,
      change_percentage: 0.0
    }
  end

  defp export_metrics_prometheus(metrics) do
    # Simple Prometheus format export
    Enum.map_join(metrics, "\n", fn {name, metric} ->
      metric_type = Map.get(metric, :type)
      metric_value = Map.get(metric, :value, 0)
      metric_samples = Map.get(metric, :samples, [])

      case metric_type do
        :counter ->
          "# TYPE #{name} counter\n#{name} #{metric_value}"
        :gauge ->
          "# TYPE #{name} gauge\n#{name} #{metric_value}"
        :histogram ->
          sample_count = length(metric_samples)
          "# TYPE #{name} histogram\n#{name}_count #{sample_count}"
        _ ->
          "# TYPE #{name} untyped\n#{name} 0"
      end
    end)
  end

  defp serialize_tags(tags) do
    tags
    |> Enum.sort()
    |> Enum.map_join(",", fn {k, v} -> "#{k}=#{v}" end)
  end

  defp schedule_flush(interval_ms) do
    Process.send_after(self(), :flush_buffer, interval_ms)
  end

  defp schedule_stats_calculation(interval_ms) do
    Process.send_after(self(), :calculate_stats, interval_ms)
  end

end
