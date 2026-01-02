defmodule PrismaticCore.Utils.Telemetry do
  @moduledoc """
  Telemetry utilities and helpers for the Prismatic Platform.

  This module provides standardized telemetry emission, measurement,
  and event handling patterns used across all Prismatic applications.

  ## Features

  - Standardized telemetry event emission
  - Performance measurement and timing
  - Custom metrics and counters
  - Event aggregation and reporting
  - Telemetry middleware for common patterns

  ## Event Naming Convention

  All telemetry events follow the pattern:
  `[:prismatic, :app_name, :component, :action, :phase]`

  Where:
  - `app_name` is the specific Prismatic app (core, web, storage, etc.)
  - `component` is the module or feature (llm, osint, agent, etc.)
  - `action` is the operation (request, query, migration, etc.)
  - `phase` is start, stop, or exception

  ## Examples

      # Simple event emission
      PrismaticCore.Utils.Telemetry.emit(
        [:prismatic, :core, :uuid, :generation, :stop],
        %{duration: 1250},
        %{type: "osint_path", input_length: 45}
      )

      # Measure execution time
      {result, measurements} = PrismaticCore.Utils.Telemetry.span(
        [:prismatic, :storage, :adapter, :query],
        %{adapter: "ets", query_type: "get"},
        fn ->
          MyAdapter.get("key")
        end
      )

      # Counter increment
      PrismaticCore.Utils.Telemetry.increment(
        [:prismatic, :web, :requests, :total],
        %{route: "/dashboard", method: "GET"}
      )

  """

  require Logger

  @type event_name :: [atom()]
  @type measurements :: map()
  @type metadata :: map()
  @type telemetry_span :: {any(), measurements()}

  @doc """
  Emits a telemetry event with measurements and metadata.

  ## Parameters

    - `event_name` - List of atoms representing the event name
    - `measurements` - Map of numeric measurements
    - `metadata` - Map of metadata for the event

  ## Examples

      iex> PrismaticCore.Utils.Telemetry.emit(
      ...>   [:prismatic, :core, :config, :load, :stop],
      ...>   %{duration: 1250, keys_loaded: 42},
      ...>   %{environment: "dev", source: "file"}
      ...> )
      :ok

  """
  @spec emit(event_name(), measurements(), metadata()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    enhanced_metadata =
      metadata
      |> Map.put(:timestamp, System.system_time(:microsecond))
      |> Map.put(:node, Node.self())

    :telemetry.execute(event_name, measurements, enhanced_metadata)
  end

  @doc """
  Measures the execution time of a function and emits start/stop events.

  ## Parameters

    - `event_prefix` - Event name prefix (stop and start will be appended)
    - `metadata` - Metadata to include with both events
    - `fun` - Function to execute and measure

  ## Returns

    - `{result, measurements}` - Function result and timing measurements

  ## Examples

      {result, measurements} = PrismaticCore.Utils.Telemetry.span(
        [:prismatic, :storage, :migration],
        %{from: "ets", to: "ecto"},
        fn ->
          perform_migration()
        end
      )

  """
  @spec span(event_name(), metadata(), function()) :: telemetry_span()
  @doc """
  Executes span.

    iex> PrismaticCore.Utils.Telemetry.span(make_ref(), arg_1, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.span(make_ref(), arg_2, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.span(make_ref(), arg_3, fn x -> x end)
    result
  """
  def span(event_prefix, metadata \\ %{}, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()
    start_system_time = System.system_time()

    start_event = event_prefix ++ [:start]
    emit(start_event, %{system_time: start_system_time}, metadata)

    try do
      result = fun.()

      end_time = System.monotonic_time()
      duration = end_time - start_time

      measurements = %{
        duration: duration,
        monotonic_time: end_time
      }

      stop_event = event_prefix ++ [:stop]
      emit(stop_event, measurements, metadata)

      {result, measurements}
    rescue
      exception ->
        end_time = System.monotonic_time()
        duration = end_time - start_time

        measurements = %{
          duration: duration,
          monotonic_time: end_time
        }

        exception_metadata = Map.merge(metadata, %{
          exception: exception.__struct__,
          reason: Exception.message(exception)
        })

        exception_event = event_prefix ++ [:exception]
        emit(exception_event, measurements, exception_metadata)

        reraise exception, __STACKTRACE__
    end
  end

  @doc """
  Increments a counter metric.

  ## Parameters

    - `event_name` - Counter event name
    - `metadata` - Metadata for grouping/filtering
    - `value` - Value to increment by (default: 1)

  ## Examples

      PrismaticCore.Utils.Telemetry.increment(
        [:prismatic, :web, :requests, :total],
        %{status: 200, route: "/api/health"}
      )

  """
  @spec increment(event_name(), metadata(), number()) :: :ok
  @doc """
  Executes increment.

    iex> PrismaticCore.Utils.Telemetry.increment("name_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Telemetry.increment("name_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Telemetry.increment("name_3", arg_3, arg_3)
    result
  """
  def increment(event_name, metadata \\ %{}, value \\ 1) do
    emit(event_name, %{value: value}, metadata)
  end

  @doc """
  Records a gauge value.

  ## Parameters

    - `event_name` - Gauge event name
    - `value` - Current gauge value
    - `metadata` - Metadata for grouping/filtering

  ## Examples

      PrismaticCore.Utils.Telemetry.gauge(
        [:prismatic, :storage, :memory, :usage],
        memory_usage_bytes,
        %{adapter: "ets"}
      )

  """
  @spec gauge(event_name(), number(), metadata()) :: :ok
  @doc """
  Executes gauge.

    iex> PrismaticCore.Utils.Telemetry.gauge("name_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Telemetry.gauge("name_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Telemetry.gauge("name_3", arg_3, arg_3)
    result
  """
  def gauge(event_name, value, metadata \\ %{}) do
    emit(event_name, %{value: value}, metadata)
  end

  @doc """
  Records a histogram value for timing distributions.

  ## Parameters

    - `event_name` - Histogram event name
    - `value` - Value to record
    - `metadata` - Metadata for grouping/filtering

  ## Examples

      PrismaticCore.Utils.Telemetry.histogram(
        [:prismatic, :llm, :request, :duration],
        response_time_ms,
        %{provider: "openai", model: "gpt-4"}
      )

  """
  @spec histogram(event_name(), number(), metadata()) :: :ok
  @doc """
  Executes histogram.

    iex> PrismaticCore.Utils.Telemetry.histogram("name_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Telemetry.histogram("name_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Telemetry.histogram("name_3", arg_3, arg_3)
    result
  """
  def histogram(event_name, value, metadata \\ %{}) do
    emit(event_name, %{value: value}, metadata)
  end

  @doc """
  Attaches a telemetry handler function to specific events.

  ## Parameters

    - `handler_id` - Unique identifier for the handler
    - `events` - List of event patterns to handle
    - `handler_function` - Function to call for matching events

  ## Examples

      PrismaticCore.Utils.Telemetry.attach(
        "my-performance-handler",
        [[:prismatic, :storage, :adapter, :query, :stop]],
        fn event_name, measurements, metadata, _config ->
          if measurements.duration > 5_000_000 do  # 5 seconds
            Logger.warning("Slow query detected",
              duration_ms: measurements.duration / 1000,
              adapter: metadata.adapter
            )
          end
        end
      )

  """
  @spec attach(String.t(), [event_name()], function()) :: :ok | {:error, :already_exists}
  @doc """
  Executes attach.

    iex> PrismaticCore.Utils.Telemetry.attach("id_1", arg_1, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.attach("id_2", arg_2, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.attach("id_3", arg_3, fn x -> x end)
    result
  """
  def attach(handler_id, events, handler_function) when is_function(handler_function, 4) do
    :telemetry.attach_many(handler_id, events, handler_function, nil)
  end

  @doc """
  Attaches multiple telemetry handlers at once.

  ## Parameters

    - `handler_id` - Unique identifier for the handler group
    - `events` - List of event patterns to handle
    - `handler_function` - Function to call for matching events

  ## Examples

      events = [
        [:prismatic, :storage, :adapter, :query, :stop],
        [:prismatic, :storage, :adapter, :put, :stop],
        [:prismatic, :storage, :adapter, :delete, :stop]
      ]

      PrismaticCore.Utils.Telemetry.attach_many(
        "storage-performance-monitor",
        events,
        &MyApp.TelemetryHandler.handle_storage_event/4
      )

  """
  @spec attach_many(String.t(), [event_name()], function()) :: :ok | {:error, :already_exists}
  @doc """
  Executes attach many.

    iex> PrismaticCore.Utils.Telemetry.attach_many("id_1", arg_1, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.attach_many("id_2", arg_2, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.attach_many("id_3", arg_3, fn x -> x end)
    result
  """
  def attach_many(handler_id, events, handler_function) when is_function(handler_function, 4) do
    :telemetry.attach_many(handler_id, events, handler_function, nil)
  end

  @doc """
  Detaches a telemetry handler.

  ## Parameters

    - `handler_id` - Handler identifier to detach

  ## Examples

      PrismaticCore.Utils.Telemetry.detach("my-performance-handler")

  """
  @spec detach(String.t()) :: :ok | {:error, :not_found}
  @doc """
  Executes detach.

    iex> PrismaticCore.Utils.Telemetry.detach("id_1")
    result

    iex> PrismaticCore.Utils.Telemetry.detach("id_2")
    result

    iex> PrismaticCore.Utils.Telemetry.detach("id_3")
    result
  """
  def detach(handler_id) do
    :telemetry.detach(handler_id)
  end

  @doc """
  Lists all currently attached telemetry handlers.

  ## Returns

    - List of handler configurations

  ## Examples

      handlers = PrismaticCore.Utils.Telemetry.list_handlers()

  """
  @spec list_handlers() :: [map()]
  def list_handlers do
    :telemetry.list_handlers([])
  end

  @doc """
  Creates a telemetry middleware for common instrumentation patterns.

  ## Parameters

    - `event_prefix` - Base event name
    - `metadata_fun` - Function to extract metadata from arguments

  ## Returns

    - Middleware function

  ## Examples

      middleware = PrismaticCore.Utils.Telemetry.middleware(
        [:prismatic, :storage, :adapter],
        fn [adapter, operation | _] ->
          %{adapter: adapter, operation: operation}
        end
      )

      # Use in a pipeline
      @spec get(term(), term()) :: term()
      def get(adapter, key) do
        middleware.([adapter, :get, key], fn ->
          do_get(adapter, key)
        end)
      end

  """
  @spec middleware(event_name(), function()) :: function()
  @doc """
  Executes middleware.

    iex> PrismaticCore.Utils.Telemetry.middleware(make_ref(), fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.middleware(make_ref(), fn x -> x end)
    result

    iex> PrismaticCore.Utils.Telemetry.middleware(make_ref(), fn x -> x end)
    result
  """
  def middleware(event_prefix, metadata_fun) when is_function(metadata_fun, 1) do
    fn args, fun ->
      metadata = metadata_fun.(args)
      span(event_prefix, metadata, fun)
    end
  end

  @doc """
  Emits an application startup event with system information.

  ## Parameters

    - `app_name` - Name of the application starting up

  ## Examples

      PrismaticCore.Utils.Telemetry.emit_startup(:prismatic_core)

  """
  @spec emit_startup(atom()) :: :ok
  @doc """
  Emits startup given app name.

    iex> PrismaticCore.Utils.Telemetry.emit_startup("name_1")
    result

    iex> PrismaticCore.Utils.Telemetry.emit_startup("name_2")
    result

    iex> PrismaticCore.Utils.Telemetry.emit_startup("name_3")
    result
  """
  def emit_startup(app_name) when is_atom(app_name) do
    system_info = %{
      elixir_version: System.version(),
      otp_release: System.otp_release(),
      node: Node.self(),
      vm_args: :init.get_arguments(),
      schedulers: :erlang.system_info(:schedulers)
    }

    emit(
      [:prismatic, app_name, :application, :startup],
      %{timestamp: System.system_time(:microsecond)},
      system_info
    )
  end

  @doc """
  Emits an application shutdown event.

  ## Parameters

    - `app_name` - Name of the application shutting down

  ## Examples

      PrismaticCore.Utils.Telemetry.emit_shutdown(:prismatic_core)

  """
  @spec emit_shutdown(atom()) :: :ok
  @doc """
  Emits shutdown given app name.

    iex> PrismaticCore.Utils.Telemetry.emit_shutdown("name_1")
    result

    iex> PrismaticCore.Utils.Telemetry.emit_shutdown("name_2")
    result

    iex> PrismaticCore.Utils.Telemetry.emit_shutdown("name_3")
    result
  """
  def emit_shutdown(app_name) when is_atom(app_name) do
    emit(
      [:prismatic, app_name, :application, :shutdown],
      %{timestamp: System.system_time(:microsecond)},
      %{node: Node.self()}
    )
  end
end
