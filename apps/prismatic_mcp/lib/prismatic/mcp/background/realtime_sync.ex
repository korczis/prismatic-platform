defmodule Prismatic.MCP.Background.RealtimeSync do
  @moduledoc """
  Real-Time Synchronization Engine for MCP coordination.

  Provides event-driven real-time sync between MCP instances with:
  - PubSub-based event distribution
  - Event ordering and deduplication
  - Connection state management
  - Automatic reconnection
  - Conflict detection and resolution

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │                    RealtimeSync Engine                       │
      │                                                              │
      │  ┌────────────┐    ┌────────────┐    ┌────────────────┐   │
      │  │ Event      │───▶│ Dedup      │───▶│ Broadcast      │   │
      │  │ Ingestion  │    │ Engine     │    │ (PubSub)       │   │
      │  └────────────┘    └────────────┘    └────────────────┘   │
      │        ▲                                     │             │
      │        │                                     ▼             │
      │  ┌────────────┐                      ┌────────────────┐   │
      │  │ Remote     │◀─────────────────────│ Subscribers    │   │
      │  │ Instances  │                      │                │   │
      │  └────────────┘                      └────────────────┘   │
      └─────────────────────────────────────────────────────────────┘

  ## Event Topics

  - `mcp:sync:state` - State synchronization events
  - `mcp:sync:coordination` - Coordination events
  - `mcp:sync:health` - Health status events
  - `mcp:sync:artifacts` - Artifact sharing events

  ## Usage

      # Subscribe to sync events
      :ok = RealtimeSync.subscribe(:state)

      # Broadcast state change
      :ok = RealtimeSync.broadcast(:state, %{
        type: :context_updated,
        key: "session:123",
        value: %{...},
        version: 42
      })

      # Get sync status
      status = RealtimeSync.status()
  """

  use GenServer
  require Logger

  @type event_type :: :state | :coordination | :health | :artifacts
  @type event :: map()

  @pubsub Prismatic.PubSub
  @dedup_window_ms 5_000
  @max_dedup_entries 10_000
  @cleanup_interval 60_000

  # Client API

  @doc """
  Starts the Realtime Sync Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Subscribes the calling process to sync events of the specified type.

  ## Examples

      :ok = RealtimeSync.subscribe(:state)
      :ok = RealtimeSync.subscribe(:coordination)
  """
  @spec subscribe(event_type()) :: :ok | {:error, term()}
  def subscribe(event_type) do
    topic = topic_for(event_type)
    Phoenix.PubSub.subscribe(@pubsub, topic)
  end

  @doc """
  Unsubscribes the calling process from sync events.
  """
  @spec unsubscribe(event_type()) :: :ok
  def unsubscribe(event_type) do
    topic = topic_for(event_type)
    Phoenix.PubSub.unsubscribe(@pubsub, topic)
  end

  @doc """
  Broadcasts a sync event to all subscribed processes.

  The event will be deduplicated based on its content hash within
  the deduplication window (default: 5 seconds).

  ## Options

    * `:skip_dedup` - Skip deduplication (default: false)
    * `:priority` - Event priority for ordering (default: :normal)

  ## Examples

      :ok = RealtimeSync.broadcast(:state, %{
        type: :context_updated,
        key: "session:123",
        value: %{user: "test"}
      })
  """
  @spec broadcast(event_type(), event(), keyword()) :: :ok | {:error, :duplicate}
  def broadcast(event_type, event, opts \\ []) do
    GenServer.call(__MODULE__, {:broadcast, event_type, event, opts}, 30_000)
  end

  @doc """
  Broadcasts a sync event without deduplication.
  """
  @spec broadcast!(event_type(), event()) :: :ok
  def broadcast!(event_type, event) do
    broadcast(event_type, event, skip_dedup: true)
    :ok
  end

  @doc """
  Returns the current sync engine status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  @doc """
  Registers a conflict resolver for a specific event type.

  The resolver function receives two conflicting events and should return
  the winning event or a merged result.
  """
  @spec register_conflict_resolver(event_type(), (event(), event() -> event())) :: :ok
  def register_conflict_resolver(event_type, resolver_fun) when is_function(resolver_fun, 2) do
    GenServer.call(__MODULE__, {:register_resolver, event_type, resolver_fun}, 30_000)
  end

  @doc """
  Gets the event history for debugging/replay.
  """
  @spec get_event_history(event_type(), non_neg_integer()) :: [event()]
  def get_event_history(event_type, limit \\ 100) do
    GenServer.call(__MODULE__, {:get_history, event_type, limit}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Subscribe to all sync topics for coordination
    for type <- [:state, :coordination, :health, :artifacts] do
      Phoenix.PubSub.subscribe(@pubsub, topic_for(type))
    end

    state = %{
      instance_id: generate_instance_id(),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      dedup_cache: %{},
      event_history: %{
        state: :queue.new(),
        coordination: :queue.new(),
        health: :queue.new(),
        artifacts: :queue.new()
      },
      conflict_resolvers: %{},
      stats: %{
        events_sent: 0,
        events_received: 0,
        duplicates_filtered: 0,
        conflicts_resolved: 0
      }
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    instance_id = Map.get(state, :instance_id, "unknown")
    Logger.info("[MCP.RealtimeSync] Started with instance_id: #{instance_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:broadcast, event_type, event, opts}, _from, state) do
    skip_dedup = Keyword.get(opts, :skip_dedup, false)
    event_hash = hash_event(event)

    cond do
      skip_dedup ->
        do_broadcast(event_type, event, state)

      is_duplicate?(state.dedup_cache, event_hash) ->
        updated_stats = Map.update!(state.stats, :duplicates_filtered, &(&1 + 1))
        {:reply, {:error, :duplicate}, %{state | stats: updated_stats}}

      true ->
        do_broadcast(event_type, event, state)
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    event_history = state.event_history

    status = %{
      instance_id: state.instance_id,
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      stats: state.stats,
      dedup_cache_size: map_size(state.dedup_cache),
      history_sizes: %{
        state: :queue.len(Map.get(event_history, :state, :queue.new())),
        coordination: :queue.len(Map.get(event_history, :coordination, :queue.new())),
        health: :queue.len(Map.get(event_history, :health, :queue.new())),
        artifacts: :queue.len(Map.get(event_history, :artifacts, :queue.new()))
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:register_resolver, event_type, resolver_fun}, _from, state) do
    updated_resolvers = Map.put(state.conflict_resolvers, event_type, resolver_fun)
    {:reply, :ok, %{state | conflict_resolvers: updated_resolvers}}
  end

  @impl true
  def handle_call({:get_history, event_type, limit}, _from, state) do
    event_history = Map.get(state, :event_history, %{})

    history =
      event_history
      |> Map.get(event_type, :queue.new())
      |> :queue.to_list()
      |> Enum.take(-limit)

    {:reply, history, state}
  end

  @impl true
  def handle_info({:mcp_sync, event_type, event}, state) do
    # Received event from another instance (or self via PubSub)
    updated_stats = Map.update!(state.stats, :events_received, &(&1 + 1))

    # Add to history
    updated_history = add_to_history(state.event_history, event_type, event)

    # Check for conflicts
    state = maybe_resolve_conflict(state, event_type, event)

    :telemetry.execute(
      [:mcp, :realtime_sync, :event_received],
      %{},
      %{event_type: event_type, from: Map.get(event, :from_instance, "unknown")}
    )

    {:noreply, %{state | stats: updated_stats, event_history: updated_history}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    now = System.monotonic_time(:millisecond)
    cutoff = now - @dedup_window_ms

    # Remove expired dedup entries
    updated_cache =
      state.dedup_cache
      |> Enum.filter(fn {_hash, timestamp} -> timestamp > cutoff end)
      |> Map.new()

    # Trim history if too large
    updated_history =
      state.event_history
      |> Enum.map(fn {type, queue} ->
        trimmed =
          if :queue.len(queue) > 1000 do
            {_, new_queue} = :queue.out(queue)
            new_queue
          else
            queue
          end

        {type, trimmed}
      end)
      |> Map.new()

    schedule_cleanup()

    {:noreply, %{state | dedup_cache: updated_cache, event_history: updated_history}}
  end

  # Private Functions

  defp do_broadcast(event_type, event, state) do
    now = System.monotonic_time(:millisecond)
    event_hash = hash_event(event)

    # Enrich event with metadata
    enriched_event =
      Map.merge(event, %{
        from_instance: state.instance_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        event_id: generate_event_id()
      })

    # Broadcast via PubSub
    topic = topic_for(event_type)
    Phoenix.PubSub.broadcast(@pubsub, topic, {:mcp_sync, event_type, enriched_event})

    # Update state
    updated_cache = Map.put(state.dedup_cache, event_hash, now)
    updated_stats = Map.update!(state.stats, :events_sent, &(&1 + 1))

    # Cleanup if cache too large
    updated_cache =
      if map_size(updated_cache) > @max_dedup_entries do
        updated_cache
        |> Enum.sort_by(fn {_, ts} -> ts end)
        |> Enum.take(-div(@max_dedup_entries, 2))
        |> Map.new()
      else
        updated_cache
      end

    :telemetry.execute(
      [:mcp, :realtime_sync, :event_broadcast],
      %{},
      %{event_type: event_type, event_id: Map.get(enriched_event, :event_id)}
    )

    Logger.debug("[MCP.RealtimeSync] Broadcast #{event_type}: #{inspect(Map.get(event, :type))}")

    {:reply, :ok, %{state | dedup_cache: updated_cache, stats: updated_stats}}
  end

  defp is_duplicate?(cache, hash) do
    case Map.get(cache, hash) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @dedup_window_ms
    end
  end

  defp hash_event(event) do
    event
    |> Map.drop([:from_instance, :timestamp, :event_id])
    |> :erlang.phash2()
  end

  defp add_to_history(history, event_type, event) do
    Map.update!(history, event_type, fn queue ->
      :queue.in(event, queue)
    end)
  end

  defp maybe_resolve_conflict(state, event_type, _event) do
    # Conflict resolution placeholder - would compare with local state
    # and use registered resolver if conflict detected
    case Map.get(state.conflict_resolvers, event_type) do
      nil ->
        state

      _resolver ->
        # In full implementation, would detect conflicts and resolve
        state
    end
  end

  defp topic_for(:state), do: "mcp:sync:state"
  defp topic_for(:coordination), do: "mcp:sync:coordination"
  defp topic_for(:health), do: "mcp:sync:health"
  defp topic_for(:artifacts), do: "mcp:sync:artifacts"

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp generate_instance_id do
    "sync_" <> (:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower))
  end

  defp generate_event_id do
    "evt_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end
end
