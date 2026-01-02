defmodule PVM.BlackboardTracer do
  @moduledoc """
  Real-time PVM execution trace streaming to blackboard.

  Enables cross-investigation performance pattern analysis via shared memory (ETS-based MCP Blackboard).

  This GenServer manages:
  - Asynchronous trace event streaming to blackboard
  - High-frequency trace buffering (10-100 events/sec)
  - Performance percentile indexing (p50/p95/p99)
  - Session-based trace aggregation
  - Memory-efficient circular buffer for recent traces

  ## Architecture

  ```
  PVM.Runtime
       ↓ trace_event
  BlackboardTracer (GenServer + Buffer)
       ↓ async stream
  MCP Blackboard (ETS)
       ↓ query
  Performance Analysis
  ```

  ## Blackboard Key Design

  ```
  # Session traces (list of trace events)
  pvm:traces:session:{session_id}:list       # All traces for session

  # Performance indexes
  pvm:traces:performance:p50:list            # Fast executions (<100ms)
  pvm:traces:performance:p95:list            # Moderate executions (100-500ms)
  pvm:traces:performance:p99:list            # Slow executions (>500ms)

  # Performance patterns
  pvm:patterns:session:{session_id}          # Aggregated patterns
  ```

  ## Buffering Strategy

  - **Buffer size**: 100 events
  - **Flush interval**: 5 seconds
  - **Async writes**: Non-blocking
  - **Memory limit**: <10MB per session

  ## Performance Targets

  - Trace event recording: <1ms (async)
  - Blackboard write: <50ms (p99)
  - Query traces: <20ms (p99)
  - Memory overhead: <100KB per 1000 traces

  ## Usage

      # Start tracer for session
      {:ok, pid} = PVM.BlackboardTracer.start_link(session_id: "session-abc123")

      # Record trace event
      :ok = PVM.BlackboardTracer.trace_event(pid, :instruction_executed, %{
        instruction_id: "i1",
        duration_ms: 150,
        status: :completed
      })

      # Get all traces for session
      {:ok, traces} = PVM.BlackboardTracer.get_traces("session-abc123")

      # Query by performance
      {:ok, slow_traces} = PVM.BlackboardTracer.query_by_performance(:p99)

      # Analyze patterns
      {:ok, patterns} = PVM.BlackboardTracer.analyze_patterns("session-abc123")
  """

  use GenServer
  alias Prismatic.MCP.Client, as: MCPClient
  require Logger

  @vsn "1.0.0"

  # Configuration
  @frame "pvm_traces"
  @buffer_size 100
  @flush_interval :timer.seconds(5)

  # Performance thresholds (milliseconds)
  @p50_threshold 100
  @p95_threshold 500

  # State structure
  defstruct [
    :session_id,
    :buffer,
    :buffer_count,
    :flush_timer,
    :total_traces,
    :started_at
  ]

  @type t :: %__MODULE__{
    session_id: String.t(),
    buffer: [trace_event()],
    buffer_count: non_neg_integer(),
    flush_timer: reference() | nil,
    total_traces: non_neg_integer(),
    started_at: DateTime.t()
  }

  @type trace_event :: %{
    event_type: atom(),
    data: map(),
    timestamp: DateTime.t(),
    duration_ms: non_neg_integer() | nil
  }

  # === Client API ===

  @doc """
  Start tracer for a session.

  ## Options

    * `:session_id` - SessionContext UUID (required)
    * `:name` - Process name (optional)

  ## Examples

      {:ok, pid} = PVM.BlackboardTracer.start_link(session_id: "session-abc123")
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> PVM.BlackboardTracer.start_link([])
    result

    iex> PVM.BlackboardTracer.start_link([])
    result

    iex> PVM.BlackboardTracer.start_link([])
    result
  """
  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    name = Keyword.get(opts, :name)

    start_opts = if name, do: [name: name], else: []

    GenServer.start_link(__MODULE__, %{session_id: session_id}, start_opts)
  end

  @doc """
  Record trace event.

  ## Parameters

    * `tracer` - Tracer PID or name
    * `event_type` - Event type atom (:instruction_executed, :fault_recovered, :skip_occurred, etc.)
    * `data` - Event data map with event-specific fields

  ## Returns

    * `:ok` - Event buffered successfully

  ## Examples

      :ok = PVM.BlackboardTracer.trace_event(pid, :instruction_executed, %{
        instruction_id: "i1",
        op: :read_data,
        duration_ms: 150,
        status: :completed,
        inputs: %{"r1" => "data"},
        outputs: %{"r2" => "result"}
      })
  """
  @spec trace_event(GenServer.server(), atom(), map()) :: :ok
  @doc """
  Executes trace event.

    iex> PVM.BlackboardTracer.trace_event(arg_1, arg_1, arg_1)
    result

    iex> PVM.BlackboardTracer.trace_event(arg_2, arg_2, arg_2)
    result

    iex> PVM.BlackboardTracer.trace_event(arg_3, arg_3, arg_3)
    result
  """
  def trace_event(tracer, event_type, data) when is_atom(event_type) and is_map(data) do
    GenServer.cast(tracer, {:trace_event, event_type, data})
  end

  @doc """
  Get all traces for session.

  ## Parameters

    * `session_id` - SessionContext UUID

  ## Returns

    * `{:ok, [trace_event]}` - List of trace events
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, traces} = PVM.BlackboardTracer.get_traces("session-abc123")
  """
  @spec get_traces(String.t()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets traces given session id.

    iex> PVM.BlackboardTracer.get_traces("id_1")
    {:ok, result}

    iex> PVM.BlackboardTracer.get_traces("id_2")
    {:ok, result}

    iex> PVM.BlackboardTracer.get_traces("id_3")
    {:ok, result}
  """
  def get_traces(session_id) when is_binary(session_id) do
    trace_key = "pvm:traces:session:#{session_id}:list"

    case MCPClient.retrieve(trace_key, frame: @frame) do
      {:ok, %{"traces" => traces}} when is_list(traces) ->
        {:ok, traces}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("[PVM.BlackboardTracer] Failed to retrieve traces",
          session_id: session_id,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Query traces by performance percentile.

  ## Parameters

    * `percentile` - Performance level (:p50 | :p95 | :p99)

  ## Returns

    * `{:ok, [trace_event]}` - List of matching trace events
    * `{:error, term()}` - Error details

  ## Percentile Definitions

    * `:p50` - Fast executions (<100ms)
    * `:p95` - Moderate executions (100-500ms)
    * `:p99` - Slow executions (>500ms)

  ## Examples

      {:ok, slow_traces} = PVM.BlackboardTracer.query_by_performance(:p99)
  """
  @spec query_by_performance(atom()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes query by performance.

    iex> PVM.BlackboardTracer.query_by_performance(arg_1)
    result

    iex> PVM.BlackboardTracer.query_by_performance(arg_2)
    result

    iex> PVM.BlackboardTracer.query_by_performance(arg_3)
    result
  """
  def query_by_performance(percentile) when percentile in [:p50, :p95, :p99] do
    index_key = "pvm:traces:performance:#{percentile}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"trace_refs" => trace_refs}} when is_list(trace_refs) ->
        # Retrieve full traces
        traces = trace_refs
          |> Enum.map(fn %{"session_id" => session_id, "trace_index" => trace_index} ->
            retrieve_trace_by_index(session_id, trace_index)
          end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, trace} -> trace end)

        {:ok, traces}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("[PVM.BlackboardTracer] Performance query failed",
          percentile: percentile,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Analyze performance patterns for session.

  Computes aggregated statistics:
  - Total traces
  - Average duration
  - p50/p95/p99 latencies
  - Fault rate
  - Most common operations

  ## Parameters

    * `session_id` - SessionContext UUID

  ## Returns

    * `{:ok, patterns}` - Performance pattern map
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, patterns} = PVM.BlackboardTracer.analyze_patterns("session-abc123")
      # => %{
      #   total_traces: 150,
      #   avg_duration_ms: 125,
      #   p50_ms: 80,
      #   p95_ms: 300,
      #   p99_ms: 650,
      #   fault_rate: 0.03,
      #   top_operations: ["read_data", "transform", "write_result"]
      # }
  """
  @spec analyze_patterns(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze patterns.

    iex> PVM.BlackboardTracer.analyze_patterns("id_1")
    result

    iex> PVM.BlackboardTracer.analyze_patterns("id_2")
    result

    iex> PVM.BlackboardTracer.analyze_patterns("id_3")
    result
  """
  def analyze_patterns(session_id) when is_binary(session_id) do
    case get_traces(session_id) do
      {:ok, traces} ->
        patterns = compute_patterns(traces)
        # Cache patterns in blackboard
        pattern_key = "pvm:patterns:session:#{session_id}"
        MCPClient.store(pattern_key, patterns, frame: @frame)
        {:ok, patterns}

      {:error, reason} = error ->
        Logger.error("[PVM.BlackboardTracer] Pattern analysis failed",
          session_id: session_id,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Flush buffered traces to blackboard.

  Forces immediate write of buffered traces. Useful for testing or graceful shutdown.

  ## Parameters

    * `tracer` - Tracer PID or name

  ## Returns

    * `:ok` - Flush completed

  ## Examples

      :ok = PVM.BlackboardTracer.flush(pid)
  """
  @spec flush(GenServer.server()) :: :ok
  @doc """
  Executes flush.

    iex> PVM.BlackboardTracer.flush(arg_1)
    result

    iex> PVM.BlackboardTracer.flush(arg_2)
    result

    iex> PVM.BlackboardTracer.flush(arg_3)
    result
  """
  def flush(tracer) do
    GenServer.call(tracer, :flush)
  end

  # === GenServer Callbacks ===

  @impl true
  @spec init(map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  from the map.

    iex> PVM.BlackboardTracer.init(%{key: "value"})
    result

    iex> PVM.BlackboardTracer.init(%{key: "value"})
    result

    iex> PVM.BlackboardTracer.init(%{key: "value"})
    result
  """
  def init(%{session_id: session_id}) do
    Logger.info("[PVM.BlackboardTracer] Starting tracer",
      session_id: session_id
    )

    # Schedule first flush
    flush_timer = Process.send_after(self(), :flush_buffer, @flush_interval)

    state = %__MODULE__{
      session_id: session_id,
      buffer: [],
      buffer_count: 0,
      flush_timer: flush_timer,
      total_traces: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:trace_event, event_type, data}, state) do
    # Create trace event
    trace_event = %{
      event_type: event_type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      duration_ms: Map.get(data, :duration_ms)
    }

    # Add to buffer
    updated_buffer = [trace_event | state.buffer]
    updated_count = state.buffer_count + 1

    # Check if buffer is full
    new_state = if updated_count >= @buffer_size do
      # Flush immediately
      flush_buffer(%{state | buffer: updated_buffer, buffer_count: updated_count})
    else
      %{state | buffer: updated_buffer, buffer_count: updated_count}
    end

    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.BlackboardTracer.handle_call(:value, arg_1, %{})
    result

    iex> PVM.BlackboardTracer.handle_call(:value, arg_2, %{})
    result

    iex> PVM.BlackboardTracer.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:flush, _from, state) do
    new_state = flush_buffer(state)
    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.BlackboardTracer.handle_info(:value, %{})
    result

    iex> PVM.BlackboardTracer.handle_info(:value, %{})
    result

    iex> PVM.BlackboardTracer.handle_info(:value, %{})
    result
  """
  def handle_info(:flush_buffer, state) do
    # Flush buffer
    new_state = flush_buffer(state)

    # Schedule next flush
    flush_timer = Process.send_after(self(), :flush_buffer, @flush_interval)

    {:noreply, %{new_state | flush_timer: flush_timer}}
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PVM.BlackboardTracer.terminate(arg_1, %{})
    result

    iex> PVM.BlackboardTracer.terminate(arg_2, %{})
    result

    iex> PVM.BlackboardTracer.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("[PVM.BlackboardTracer] Terminating tracer",
      session_id: state.session_id,
      reason: inspect(reason),
      pending_traces: state.buffer_count
    )

    # Flush remaining traces
    flush_buffer(state)

    :ok
  end

  # === Private Helpers ===

  # Flush buffer to blackboard
  @spec flush_buffer(t()) :: t()
  defp flush_buffer(%__MODULE__{buffer: [], buffer_count: 0} = state) do
    # Nothing to flush
    state
  end

  defp flush_buffer(%__MODULE__{buffer: buffer, session_id: session_id} = state) do
    # Reverse buffer (oldest first)
    traces = Enum.reverse(buffer)

    # Store traces in blackboard
    trace_key = "pvm:traces:session:#{session_id}:list"

    case MCPClient.retrieve(trace_key, frame: @frame) do
      {:ok, %{"traces" => existing_traces}} when is_list(existing_traces) ->
        # Append new traces
        updated_traces = existing_traces ++ traces
        MCPClient.store(trace_key, %{"traces" => updated_traces}, frame: @frame)

        # Update performance indexes
        update_performance_indexes(session_id, traces, length(existing_traces))

      {:ok, _other} ->
        # First traces
        MCPClient.store(trace_key, %{"traces" => traces}, frame: @frame)
        update_performance_indexes(session_id, traces, 0)

      {:error, :not_found} ->
        # Create new trace list
        MCPClient.store(trace_key, %{"traces" => traces}, frame: @frame)
        update_performance_indexes(session_id, traces, 0)

      {:error, reason} ->
        Logger.error("[PVM.BlackboardTracer] Failed to flush traces",
          session_id: session_id,
          error: inspect(reason)
        )
    end

    # Clear buffer
    %{state | buffer: [], buffer_count: 0, total_traces: state.total_traces + length(traces)}
  end

  # Update performance indexes
  @spec update_performance_indexes(String.t(), [map()], integer()) :: :ok
  defp update_performance_indexes(session_id, traces, start_index) do
    traces
    |> Enum.with_index(start_index)
    |> Enum.each(fn {trace, trace_index} ->
      # Only index traces with duration
      if duration_ms = Map.get(trace, :duration_ms) do
        percentile = classify_performance(duration_ms)
        index_key = "pvm:traces:performance:#{percentile}:list"

        trace_ref = %{
          "session_id" => session_id,
          "trace_index" => trace_index
        }

        case MCPClient.retrieve(index_key, frame: @frame) do
          {:ok, %{"trace_refs" => trace_refs}} when is_list(trace_refs) ->
            updated_refs = [trace_ref | trace_refs]
            MCPClient.store(index_key, %{"trace_refs" => updated_refs}, frame: @frame)

          _ ->
            MCPClient.store(index_key, %{"trace_refs" => [trace_ref]}, frame: @frame)
        end
      end
    end)

    :ok
  end

  # Classify performance into percentile
  @spec classify_performance(integer()) :: :p50 | :p95 | :p99
  defp classify_performance(duration_ms) when duration_ms < @p50_threshold, do: :p50
  defp classify_performance(duration_ms) when duration_ms < @p95_threshold, do: :p95
  defp classify_performance(_duration_ms), do: :p99

  # Retrieve trace by index
  @spec retrieve_trace_by_index(String.t(), integer()) :: {:ok, map()} | {:error, term()}
  defp retrieve_trace_by_index(session_id, trace_index) do
    case get_traces(session_id) do
      {:ok, traces} ->
        if trace_index < length(traces) do
          {:ok, Enum.at(traces, trace_index)}
        else
          {:error, :index_out_of_bounds}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Compute performance patterns from traces
  @spec compute_patterns([map()]) :: map()
  defp compute_patterns(traces) do
    # Extract durations
    durations = traces
      |> Enum.map(fn trace -> Map.get(trace, "duration_ms") || Map.get(trace, :duration_ms) end)
      |> Enum.filter(& &1)
      |> Enum.sort()

    # Compute statistics
    total_traces = length(traces)
    total_duration = Enum.sum(durations)

    avg_duration = if total_traces > 0, do: div(total_duration, total_traces), else: 0

    p50 = percentile(durations, 0.50)
    p95 = percentile(durations, 0.95)
    p99 = percentile(durations, 0.99)

    # Count faults
    fault_count = traces
      |> Enum.count(fn trace ->
        event_type = trace["event_type"] || Map.get(trace, :event_type)
        event_type == "fault_occurred" or event_type == :fault_occurred
      end)

    fault_rate = if total_traces > 0, do: fault_count / total_traces, else: 0.0

    # Top operations
    operation_counts = traces
      |> Enum.map(fn trace ->
        data = Map.get(trace, "data") || Map.get(trace, :data) || %{}
        Map.get(data, "op") || Map.get(data, :op)
      end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_op, count} -> count end, :desc)
      |> Enum.take(5)
      |> Enum.map(fn {op, _count} -> to_string(op) end)

    %{
      "total_traces" => total_traces,
      "avg_duration_ms" => avg_duration,
      "p50_ms" => p50,
      "p95_ms" => p95,
      "p99_ms" => p99,
      "fault_count" => fault_count,
      "fault_rate" => Float.round(fault_rate, 3),
      "top_operations" => operation_counts
    }
  end

  # Compute percentile from sorted list
  @spec percentile([number()], float()) :: number()
  defp percentile([], _p), do: 0
  defp percentile(sorted_list, p) when p >= 0.0 and p <= 1.0 do
    index = (length(sorted_list) - 1) * p
    lower = trunc(index)
    upper = min(lower + 1, length(sorted_list) - 1)

    lower_value = Enum.at(sorted_list, lower)
    upper_value = Enum.at(sorted_list, upper)

    # Linear interpolation
    fraction = index - lower
    round(lower_value + (upper_value - lower_value) * fraction)
  end
end
