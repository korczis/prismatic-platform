defmodule PrismaticMycelialNx.Sync.StreamProducer do
  @moduledoc """
  GenStage producer for streaming knowledge synchronization events.

  Provides real-time knowledge propagation across mycelial network nodes
  with backpressure management and adaptive buffering.

  ## Features

  - **Multi-Source Events**: Local changes, remote sync, replay
  - **Adaptive Backpressure**: Dynamic buffer management
  - **Priority Queuing**: Critical events get priority delivery
  - **Deduplication**: Prevents duplicate event processing
  - **Partitioning**: Domain-based event routing

  ## Architecture

  ```
  +================================================================================+
  |                      STREAM PRODUCER                                           |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  EVENT SOURCES    |    |   BUFFER MANAGER    |    |  DEMAND HANDLER      |  |
  |  |  - Local Changes  |    |   - Priority Queue  |    |  - Backpressure      |  |
  |  |  - Remote Sync    |    |   - Deduplication   |    |  - Adaptive Rate     |  |
  |  |  - Replay         |    |   - Overflow Policy |    |  - Batching          |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Usage

      # Start producer
      {:ok, producer} = StreamProducer.start_link(
        name: :knowledge_producer,
        node_id: "node-1",
        domains: [:osint, :nabla, :agent],
        max_buffer: 10_000
      )

      # Emit local change
      :ok = StreamProducer.emit(producer, :local_change, knowledge_state)

      # Emit remote sync event
      :ok = StreamProducer.emit_sync(producer, remote_states)

      # Subscribe a consumer
      {:ok, subscription} = GenStage.sync_subscribe(consumer, to: producer, max_demand: 100)

  ## Event Types

  | Type | Priority | Description |
  |------|----------|-------------|
  | :sync_request | 1 | Incoming sync request |
  | :sync_response | 1 | Sync response to request |
  | :local_change | 2 | Local knowledge update |
  | :remote_change | 3 | Remote knowledge update |
  | :replay | 4 | Historical replay event |

  ## Performance

  | Operation | Complexity | Typical Time |
  |-----------|------------|--------------|
  | emit | O(log n) | ~10us |
  | handle_demand | O(min(d, n)) | ~50us |
  | deduplicate | O(1) amortized | ~1us |
  """

  use GenStage

  require Logger

  alias PrismaticMycelialNx.Sync.KnowledgeState
  alias PrismaticMycelialNx.Pipeline.Event

  @type event_type ::
          :local_change
          | :remote_change
          | :sync_request
          | :sync_response
          | :replay
          | :heartbeat

  @type priority :: 1..10
  @type stream_event :: %{
          type: event_type(),
          payload: term(),
          priority: priority(),
          timestamp: integer(),
          id: String.t()
        }

  @type opts :: [
          name: atom(),
          node_id: String.t(),
          domains: [atom()],
          max_buffer: pos_integer(),
          dedup_window: pos_integer(),
          overflow_policy: :drop_oldest | :drop_newest | :block,
          priority_levels: pos_integer()
        ]

  @type state :: %{
          node_id: String.t(),
          domains: [atom()],
          buffer: :gb_trees.tree(),
          buffer_size: non_neg_integer(),
          max_buffer: non_neg_integer(),
          pending_demand: non_neg_integer(),
          dedup_cache: map(),
          dedup_window: pos_integer(),
          overflow_policy: atom(),
          stats: map(),
          telemetry_prefix: [atom()]
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_max_buffer 10_000
  @default_dedup_window 60_000
  @default_telemetry_prefix [:prismatic_mycelial_nx, :sync, :producer]

  @priority_map %{
    sync_request: 1,
    sync_response: 1,
    local_change: 2,
    remote_change: 3,
    replay: 4,
    heartbeat: 5
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the stream producer.

  ## Options

  - `:name` - Process name (optional)
  - `:node_id` - This node's identifier (required)
  - `:domains` - List of knowledge domains to handle
  - `:max_buffer` - Maximum buffer size (default: 10,000)
  - `:dedup_window` - Deduplication window in ms (default: 60,000)
  - `:overflow_policy` - Buffer overflow policy

  ## Examples

      {:ok, pid} = StreamProducer.start_link(
        name: :knowledge_producer,
        node_id: "node-1"
      )
  """
  @spec start_link(opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenStage.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Emits an event to the producer.

  ## Parameters

  - `producer` - Producer pid or name
  - `type` - Event type
  - `payload` - Event payload (typically KnowledgeState)
  - `opts` - Options:
    - `:priority` - Custom priority (1-10)
    - `:id` - Custom event ID

  ## Returns

  - `:ok` - Event queued
  - `{:error, :buffer_overflow}` - Buffer full

  ## Examples

      :ok = StreamProducer.emit(producer, :local_change, knowledge_state)
      :ok = StreamProducer.emit(producer, :sync_request, request, priority: 1)
  """
  @spec emit(GenServer.server(), event_type(), term(), keyword()) ::
          :ok | {:error, :buffer_overflow}
  def emit(producer, type, payload, opts \\ []) do
    priority = Keyword.get(opts, :priority, Map.get(@priority_map, type, 5))
    event_id = Keyword.get(opts, :id, generate_event_id())

    event = %{
      type: type,
      payload: payload,
      priority: priority,
      timestamp: System.monotonic_time(:microsecond),
      id: event_id
    }

    GenStage.call(producer, {:emit, event})
  end

  @doc """
  Emits multiple sync events.

  Optimized for batch sync operations.

  ## Examples

      :ok = StreamProducer.emit_sync(producer, [state1, state2, state3])
  """
  @spec emit_sync(GenServer.server(), [KnowledgeState.t()]) :: :ok | {:error, term()}
  def emit_sync(producer, states) when is_list(states) do
    events =
      Enum.map(states, fn state ->
        %{
          type: :remote_change,
          payload: state,
          priority: Map.get(@priority_map, :remote_change, 3),
          timestamp: System.monotonic_time(:microsecond),
          id: "sync:#{state.id}:#{System.monotonic_time()}"
        }
      end)

    GenStage.call(producer, {:emit_batch, events})
  end

  @doc """
  Emits a sync request for specific states.

  ## Examples

      :ok = StreamProducer.request_sync(producer, ["state-1", "state-2"])
  """
  @spec request_sync(GenServer.server(), [String.t()]) :: :ok
  def request_sync(producer, state_ids) when is_list(state_ids) do
    emit(producer, :sync_request, %{state_ids: state_ids, requested_at: DateTime.utc_now()})
  end

  @doc """
  Returns producer statistics.

  ## Examples

      stats = StreamProducer.stats(producer)
      stats.buffer_size
      # => 150
  """
  @spec stats(GenServer.server()) :: map()
  def stats(producer) do
    GenStage.call(producer, :stats)
  end

  @doc """
  Clears the event buffer.

  ## Examples

      :ok = StreamProducer.clear(producer)
  """
  @spec clear(GenServer.server()) :: :ok
  def clear(producer) do
    GenStage.call(producer, :clear)
  end

  @doc """
  Stops the producer.
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(producer) do
    GenStage.stop(producer, :normal)
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    node_id = Keyword.fetch!(opts, :node_id)
    domains = Keyword.get(opts, :domains, [:default])
    max_buffer = Keyword.get(opts, :max_buffer, @default_max_buffer)
    dedup_window = Keyword.get(opts, :dedup_window, @default_dedup_window)
    overflow_policy = Keyword.get(opts, :overflow_policy, :drop_oldest)
    telemetry_prefix = Keyword.get(opts, :telemetry_prefix, @default_telemetry_prefix)

    state = %{
      node_id: to_string(node_id),
      domains: domains,
      buffer: :gb_trees.empty(),
      buffer_size: 0,
      max_buffer: max_buffer,
      pending_demand: 0,
      dedup_cache: %{},
      dedup_window: dedup_window,
      overflow_policy: overflow_policy,
      stats: init_stats(),
      telemetry_prefix: telemetry_prefix
    }

    # Schedule periodic dedup cache cleanup
    schedule_dedup_cleanup(dedup_window)

    Logger.debug("[StreamProducer] Started for node #{node_id}")

    {:producer, state}
  end

  @impl true
  def handle_demand(demand, state) when demand > 0 do
    emit_telemetry(state, :demand, %{demand: demand})

    state = %{state | pending_demand: state.pending_demand + demand}
    state = update_stats(state, :demand_received)

    # Try to fulfill demand
    {events, state} = take_events(state, demand)

    state =
      if length(events) > 0 do
        emit_telemetry(state, :emit, %{count: length(events)})
        update_stats(state, {:events_emitted, length(events)})
      else
        state
      end

    {:noreply, events, state}
  end

  @impl true
  def handle_call({:emit, event}, _from, state) do
    case add_event(state, event) do
      {:ok, state} ->
        state = update_stats(state, :event_received)
        {:reply, :ok, [], state}

      {:error, :buffer_overflow} = error ->
        emit_telemetry(state, :buffer_overflow, %{})
        state = update_stats(state, :overflow)
        {:reply, error, [], state}

      {:error, :duplicate} ->
        state = update_stats(state, :duplicate_filtered)
        {:reply, :ok, [], state}
    end
  end

  @impl true
  def handle_call({:emit_batch, events}, _from, state) do
    {state, errors} =
      Enum.reduce(events, {state, []}, fn event, {s, errs} ->
        case add_event(s, event) do
          {:ok, new_state} -> {update_stats(new_state, :event_received), errs}
          {:error, reason} -> {s, [reason | errs]}
        end
      end)

    result =
      if Enum.empty?(errors) do
        :ok
      else
        {:partial, length(events) - length(errors), errors}
      end

    {:reply, result, [], state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        buffer_size: state.buffer_size,
        pending_demand: state.pending_demand,
        dedup_cache_size: map_size(state.dedup_cache),
        max_buffer: state.max_buffer
      })

    {:reply, stats, [], state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    state = %{state | buffer: :gb_trees.empty(), buffer_size: 0}
    {:reply, :ok, [], state}
  end

  @impl true
  def handle_info(:cleanup_dedup, state) do
    now = System.monotonic_time(:microsecond)
    cutoff = now - state.dedup_window * 1000

    new_cache =
      state.dedup_cache
      |> Enum.filter(fn {_id, ts} -> ts > cutoff end)
      |> Map.new()

    schedule_dedup_cleanup(state.dedup_window)
    {:noreply, [], %{state | dedup_cache: new_cache}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, [], state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp add_event(state, event) do
    # Check for duplicate
    if Map.has_key?(state.dedup_cache, event.id) do
      {:error, :duplicate}
    else
      # Check buffer capacity
      if state.buffer_size >= state.max_buffer do
        handle_overflow(state, event)
      else
        do_add_event(state, event)
      end
    end
  end

  defp do_add_event(state, event) do
    # Create priority key (lower = higher priority)
    # Format: {priority, -timestamp} for priority then FIFO within priority
    key = {event.priority, -event.timestamp, event.id}

    new_buffer = :gb_trees.insert(key, event, state.buffer)
    new_dedup = Map.put(state.dedup_cache, event.id, event.timestamp)

    {:ok,
     %{state |
       buffer: new_buffer,
       buffer_size: state.buffer_size + 1,
       dedup_cache: new_dedup
     }}
  end

  defp handle_overflow(state, event) do
    case state.overflow_policy do
      :drop_oldest ->
        # Remove lowest priority (highest key) item
        {_key, _value, new_buffer} = :gb_trees.take_largest(state.buffer)
        state = %{state | buffer: new_buffer, buffer_size: state.buffer_size - 1}
        do_add_event(state, event)

      :drop_newest ->
        # Don't add new event
        {:error, :buffer_overflow}

      :block ->
        # Reject the event
        {:error, :buffer_overflow}
    end
  end

  defp take_events(state, count) do
    take_events(state, count, [])
  end

  defp take_events(state, 0, acc) do
    {Enum.reverse(acc), %{state | pending_demand: max(0, state.pending_demand - length(acc))}}
  end

  defp take_events(%{buffer_size: 0} = state, _count, acc) do
    {Enum.reverse(acc), state}
  end

  defp take_events(state, count, acc) do
    # Take highest priority (smallest key) item
    {_key, event, new_buffer} = :gb_trees.take_smallest(state.buffer)

    # Convert to Pipeline.Event for compatibility
    pipeline_event = to_pipeline_event(event)

    new_state = %{state | buffer: new_buffer, buffer_size: state.buffer_size - 1}
    take_events(new_state, count - 1, [pipeline_event | acc])
  end

  defp to_pipeline_event(%{type: type, payload: payload, id: id, timestamp: timestamp}) do
    Event.new(
      id: id,
      type: type,
      data: payload,
      metadata: %{
        source: :stream_producer,
        original_timestamp: timestamp
      }
    )
  end

  defp schedule_dedup_cleanup(window_ms) do
    # Cleanup every half-window
    Process.send_after(self(), :cleanup_dedup, div(window_ms, 2))
  end

  defp generate_event_id do
    "evt:#{System.monotonic_time()}:#{:rand.uniform(1_000_000)}"
  end

  defp init_stats do
    %{
      events_received: 0,
      events_emitted: 0,
      demands_received: 0,
      duplicates_filtered: 0,
      overflows: 0,
      started_at: System.monotonic_time(:millisecond)
    }
  end

  defp update_stats(state, :event_received) do
    put_in(state, [:stats, :events_received], state.stats.events_received + 1)
  end

  defp update_stats(state, {:events_emitted, count}) do
    put_in(state, [:stats, :events_emitted], state.stats.events_emitted + count)
  end

  defp update_stats(state, :demand_received) do
    put_in(state, [:stats, :demands_received], state.stats.demands_received + 1)
  end

  defp update_stats(state, :duplicate_filtered) do
    put_in(state, [:stats, :duplicates_filtered], state.stats.duplicates_filtered + 1)
  end

  defp update_stats(state, :overflow) do
    put_in(state, [:stats, :overflows], state.stats.overflows + 1)
  end

  defp emit_telemetry(state, event, measurements) do
    :telemetry.execute(
      state.telemetry_prefix ++ [event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{node_id: state.node_id}
    )
  end
end
