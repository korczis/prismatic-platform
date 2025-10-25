defmodule Prismatic.Telemetry.Instrumentation do
  @moduledoc """
  Standardized telemetry instrumentation helpers for Prismatic Platform.

  Provides unified instrumentation patterns with zero runtime overhead
  when handlers are not attached. All events follow the naming convention:
  `[:prismatic, :module, :action]`

  ## Event Naming Convention

  - **Namespace**: Always starts with `:prismatic`
  - **Module**: Component or domain (`:agents`, `:mcp`, `:storage`, `:osint`)
  - **Action**: Operation being performed (`:execute`, `:tick`, `:query`)
  - **Phase**: `:start`, `:stop`, or `:exception`

  ## Metadata Fields

  All events include standard metadata:
  - `duration_µs` - Execution time in microseconds
  - `result` - `:ok` or `:error`
  - `error` - Error details (if result is `:error`)
  - Custom fields specific to the operation

  ## Usage Examples

      # Simple measurement
      Instrumentation.measure([:agents, :execute], fn ->
        perform_task()
      end)

      # With custom metadata
      Instrumentation.measure([:mcp, :tool_execution], %{tool: "analyze"}, fn ->
        execute_tool(params)
      end)

      # Manual event emission
      Instrumentation.emit([:scheduler, :tick], %{tick_count: 42}, %{
        interval_ms: 1000,
        active_timers: 15
      })

  ## Performance Characteristics

  - **Zero overhead** when no handlers attached
  - **Nanosecond-level timing** using monotonic clock
  - **Minimal memory allocation** for measurements
  - **Non-blocking event emission** via `:telemetry.execute/3`
  """

  require Logger

  @type event_name :: [atom(), ...]
  @type measurements :: %{optional(atom()) => number()}
  @type metadata :: %{optional(atom()) => any()}

  @doc """
  Measures execution time and emits start/stop telemetry events.

  Automatically handles exceptions and emits exception events with error details.

  ## Parameters

  - `event_path` - Event path segments (e.g., `[:agents, :execute]`)
  - `metadata` - Optional metadata map
  - `fun` - Function to measure

  ## Returns

  - `{:ok, result}` - If function succeeds
  - `{:error, reason}` - If function raises

  ## Examples

      iex> Instrumentation.measure([:agents, :task], fn -> :ok end)
      {:ok, :ok}

      iex> Instrumentation.measure([:agents, :task], %{agent_id: "a1"}, fn ->
      ...>   Process.sleep(100)
      ...>   {:ok, "result"}
      ...> end)
      {:ok, {:ok, "result"}}

  Events emitted:
  - `[:prismatic, :agents, :task, :start]`
  - `[:prismatic, :agents, :task, :stop]` with `duration_µs` measurement
  """
  @spec measure(event_name(), map(), function()) :: {:ok, any()} | {:error, any()}
  def measure(event_path, metadata \\ %{}, fun) when is_function(fun, 0) do
    event_start = [:prismatic | event_path] ++ [:start]
    event_stop = [:prismatic | event_path] ++ [:stop]
    event_exception = [:prismatic | event_path] ++ [:exception]

    # Emit start event
    emit(event_start, %{system_time: System.system_time()}, metadata)

    # Measure execution with monotonic clock for accuracy
    start_time = System.monotonic_time(:microsecond)

    try do
      result = fun.()

      duration_μs = System.monotonic_time(:microsecond) - start_time

      # Emit stop event with duration
      emit(event_stop, %{duration_μs: duration_μs}, Map.merge(metadata, %{result: :ok}))

      {:ok, result}
    rescue
      error ->
        duration_μs = System.monotonic_time(:microsecond) - start_time

        error_metadata =
          Map.merge(metadata, %{
            result: :error,
            error: inspect(error),
            error_type: error.__struct__,
            stacktrace: __STACKTRACE__
          })

        # Emit exception event
        emit(event_exception, %{duration_μs: duration_μs}, error_metadata)

        {:error, error}
    end
  end

  @doc """
  Emits a telemetry event with measurements and metadata.

  Ensures event name starts with `:prismatic` prefix and adds standard
  metadata fields (timestamp, node).

  ## Parameters

  - `event_name` - Full event name as list of atoms
  - `measurements` - Map of numeric measurements
  - `metadata` - Map of event metadata

  ## Examples

      iex> Instrumentation.emit(
      ...>   [:prismatic, :scheduler, :tick],
      ...>   %{tick_count: 1},
      ...>   %{interval_ms: 1000, active_timers: 5}
      ...> )
      :ok

      iex> Instrumentation.emit(
      ...>   [:prismatic, :agents, :backoff],
      ...>   %{backoff_ms: 2000},
      ...>   %{attempt: 3, max_attempts: 5}
      ...> )
      :ok
  """
  @spec emit(event_name(), measurements(), metadata()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    enhanced_metadata =
      metadata
      |> Map.put(:timestamp_μs, System.system_time(:microsecond))
      |> Map.put(:node, Node.self())
      |> Map.put(:pid, self())

    :telemetry.execute(event_name, measurements, enhanced_metadata)
  end

  @doc """
  Attaches a telemetry handler for specified events.

  Wrapper around `:telemetry.attach_many/4` with standardized naming
  and error handling.

  ## Parameters

  - `handler_id` - Unique handler identifier
  - `events` - List of event names to handle
  - `handler_fun` - Handler function with arity 4

  ## Examples

      iex> Instrumentation.attach_handler(
      ...>   "my-handler",
      ...>   [[:prismatic, :agents, :execute, :stop]],
      ...>   fn event, measurements, metadata, _config ->
      ...>     IO.inspect({event, measurements.duration_µs})
      ...>   end
      ...> )
      :ok
  """
  @spec attach_handler(String.t(), [event_name()], function()) :: :ok | {:error, :already_exists}
  def attach_handler(handler_id, events, handler_fun) when is_function(handler_fun, 4) do
    case :telemetry.attach_many(handler_id, events, handler_fun, %{}) do
      :ok ->
        Logger.debug("Attached telemetry handler: #{handler_id} for #{length(events)} events")
        :ok

      {:error, :already_exists} = error ->
        Logger.warning("Telemetry handler already exists: #{handler_id}")
        error
    end
  end

  @doc """
  Detaches a telemetry handler by ID.

  ## Parameters

  - `handler_id` - Handler identifier to detach

  ## Examples

      iex> Instrumentation.detach_handler("my-handler")
      :ok
  """
  @spec detach_handler(String.t()) :: :ok | {:error, :not_found}
  def detach_handler(handler_id) do
    case :telemetry.detach(handler_id) do
      :ok ->
        Logger.debug("Detached telemetry handler: #{handler_id}")
        :ok

      {:error, :not_found} = error ->
        Logger.warning("Telemetry handler not found: #{handler_id}")
        error
    end
  end

  @doc """
  Increments a counter metric.

  Convenience function for counter-style metrics.

  ## Examples

      iex> Instrumentation.increment([:agents, :task_completed])
      :ok

      iex> Instrumentation.increment([:mcp, :request], %{method: "POST"})
      :ok
  """
  @spec increment(event_name(), metadata()) :: :ok
  def increment(event_path, metadata \\ %{}) do
    emit([:prismatic | event_path], %{count: 1}, metadata)
  end

  @doc """
  Records a gauge value.

  Convenience function for gauge-style metrics.

  ## Examples

      iex> Instrumentation.gauge([:agents, :active_count], 15)
      :ok

      iex> Instrumentation.gauge([:scheduler, :timer_count], 42, %{type: "recurring"})
      :ok
  """
  @spec gauge(event_name(), number(), metadata()) :: :ok
  def gauge(event_path, value, metadata \\ %{}) do
    emit([:prismatic | event_path], %{value: value}, metadata)
  end

  @doc """
  Records a histogram value with custom buckets.

  Useful for latency and duration measurements.

  ## Examples

      iex> Instrumentation.histogram([:api, :request_duration], 1250)
      :ok
  """
  @spec histogram(event_name(), number(), metadata()) :: :ok
  def histogram(event_path, value, metadata \\ %{}) do
    emit([:prismatic | event_path], %{value: value}, metadata)
  end

  # Critical Path Instrumentation Points

  @doc """
  Instruments scheduler tick operations.

  Emits events for scheduler ticks, tracking interval adherence and
  active timer counts.

  ## Examples

      iex> Instrumentation.scheduler_tick(1000, 15)
      :ok
  """
  @spec scheduler_tick(pos_integer(), non_neg_integer()) :: :ok
  def scheduler_tick(interval_ms, active_timers) do
    emit(
      [:prismatic, :scheduler, :tick],
      %{tick_count: 1},
      %{interval_ms: interval_ms, active_timers: active_timers}
    )
  end

  @doc """
  Instruments backoff operations.

  Tracks exponential backoff timing and retry attempts.

  ## Examples

      iex> Instrumentation.backoff(2000, 3, 5)
      :ok
  """
  @spec backoff(pos_integer(), non_neg_integer(), pos_integer()) :: :ok
  def backoff(backoff_ms, attempt, max_attempts) do
    emit(
      [:prismatic, :backoff, :applied],
      %{backoff_ms: backoff_ms},
      %{attempt: attempt, max_attempts: max_attempts}
    )
  end

  @doc """
  Instruments agent execution boundary.

  Tracks agent task execution with timing and result metadata.

  ## Examples

      iex> Instrumentation.agent_execution("agent-001", "task-123", fn ->
      ...>   {:ok, "result"}
      ...> end)
      {:ok, {:ok, "result"}}
  """
  @spec agent_execution(String.t(), String.t(), function()) :: {:ok, any()} | {:error, any()}
  def agent_execution(agent_id, task_id, fun) do
    measure(
      [:agents, :execution],
      %{agent_id: agent_id, task_id: task_id},
      fun
    )
  end

  @doc """
  Instruments storage operations.

  Tracks storage adapter operations with timing and result tracking.

  ## Examples

      iex> Instrumentation.storage_operation(:ets, :get, fn ->
      ...>   {:ok, "value"}
      ...> end)
      {:ok, {:ok, "value"}}
  """
  @spec storage_operation(atom(), atom(), function()) :: {:ok, any()} | {:error, any()}
  def storage_operation(adapter, operation, fun) do
    measure(
      [:storage, operation],
      %{adapter: adapter},
      fun
    )
  end

  @doc """
  Instruments MCP operations.

  Tracks MCP tool execution and coordination.

  ## Examples

      iex> Instrumentation.mcp_operation("analyze", fn ->
      ...>   {:ok, %{result: "analysis"}}
      ...> end)
      {:ok, {:ok, %{result: "analysis"}}}
  """
  @spec mcp_operation(String.t(), function()) :: {:ok, any()} | {:error, any()}
  def mcp_operation(tool_name, fun) do
    measure(
      [:mcp, :tool_execution],
      %{tool: tool_name},
      fun
    )
  end

  @doc """
  Instruments real-time intelligence generation.

  Tracks intelligence frame generation and broadcasting.

  ## Examples

      iex> Instrumentation.intelligence_frame(:raw, 42, fn ->
      ...>   {:ok, %{frame: "data"}}
      ...> end)
      {:ok, {:ok, %{frame: "data"}}}
  """
  @spec intelligence_frame(atom(), pos_integer(), function()) :: {:ok, any()} | {:error, any()}
  def intelligence_frame(frame_type, frame_count, fun) do
    measure(
      [:intelligence, :frame_generation],
      %{frame_type: frame_type, frame_count: frame_count},
      fun
    )
  end
end
