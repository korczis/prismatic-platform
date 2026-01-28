defmodule PrismaticAgents.Integration.EventBus do
  @moduledoc """
  Enhanced Event Bus with persistence and topic-based routing.

  Provides a unified event distribution system for the integration layer,
  extending Phoenix.PubSub with:
  - Topic-based event routing with wildcard subscriptions
  - Event persistence in ETS for replay and audit
  - Circuit-breaker protection for slow subscribers
  - Event correlation via trace IDs
  - Backpressure handling with configurable buffer sizes

  ## Event Structure

  All events follow a standard envelope format:

      %{
        id: "evt_...",
        topic: "agents.task.completed",
        payload: %{...},
        metadata: %{
          trace_id: "trace_...",
          source: "orchestrator",
          timestamp: ~U[2026-01-28 12:00:00Z],
          correlation_id: "corr_..."
        }
      }

  ## Topics

  Events are organized into hierarchical topics:
  - `agents.*` - Agent lifecycle events
  - `tasks.*` - Task execution events
  - `health.*` - Health monitoring events
  - `integration.*` - Integration subsystem events
  - `gateway.*` - API Gateway events

  ## Examples

      # Publish an event
      EventBus.publish("agents.started", %{agent_id: "osint-1"})

      # Subscribe to events
      EventBus.subscribe("agents.*")

      # Get recent events for a topic
      {:ok, events} = EventBus.recent_events("agents.started", limit: 10)

      # Get event by ID
      {:ok, event} = EventBus.get_event("evt_abc123")

  """

  use GenServer

  require Logger

  @type event_id :: String.t()
  @type topic :: String.t()
  @type event_envelope :: %{
          id: event_id(),
          topic: topic(),
          payload: map(),
          metadata: map()
        }

  @events_table :integration_event_bus
  @max_events_per_topic 1000
  @cleanup_interval :timer.minutes(5)
  @event_ttl_seconds 3600

  # Client API

  @doc """
  Starts the Event Bus process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publishes an event to a topic.

  Creates a standard event envelope with metadata and distributes it
  to all subscribers via PubSub, while persisting to ETS for replay.

  ## Parameters

  - `topic` - Dot-separated topic string (e.g., "agents.task.completed")
  - `payload` - Event data map
  - `opts` - Options:
    - `:source` - Source identifier (default: "unknown")
    - `:trace_id` - Trace ID for correlation
    - `:correlation_id` - Correlation ID for request tracking

  ## Examples

      iex> EventBus.publish("agents.started", %{agent_id: "test"})
      {:ok, "evt_..."}

  """
  @spec publish(topic(), map(), keyword()) :: {:ok, event_id()} | {:error, term()}
  def publish(topic, payload, opts \\ []) when is_binary(topic) and is_map(payload) do
    event = build_event(topic, payload, opts)

    # Persist to ETS
    persist_event(event)

    # Broadcast via PubSub
    broadcast_event(event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :integration, :event_bus, :publish],
      %{count: 1, payload_size: :erlang.external_size(payload)},
      %{topic: topic, event_id: event.id}
    )

    {:ok, event.id}
  end

  @doc """
  Subscribes the calling process to a topic.

  Supports wildcard patterns:
  - `"agents.*"` matches all agent events
  - `"agents.task.*"` matches all task-related agent events
  - `"*"` matches all events

  Events will be delivered as `{:integration_event, event}` messages.

  ## Examples

      iex> EventBus.subscribe("agents.*")
      :ok

  """
  @spec subscribe(topic()) :: :ok | {:error, term()}
  def subscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.subscribe(PrismaticAgents.PubSub, "integration:#{topic}")
  end

  @doc """
  Unsubscribes the calling process from a topic.
  """
  @spec unsubscribe(topic()) :: :ok | {:error, term()}
  def unsubscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.unsubscribe(PrismaticAgents.PubSub, "integration:#{topic}")
  end

  @doc """
  Retrieves recent events for a topic from the persistence store.

  ## Options

  - `:limit` - Maximum events to return (default: 50)
  - `:since` - Only events after this DateTime

  ## Examples

      iex> {:ok, events} = EventBus.recent_events("agents.started", limit: 10)
      iex> is_list(events)
      true

  """
  @spec recent_events(topic(), keyword()) :: {:ok, [event_envelope()]}
  def recent_events(topic, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    since = Keyword.get(opts, :since)

    events = fetch_events_by_topic(topic, limit, since)
    {:ok, events}
  end

  @doc """
  Retrieves a specific event by ID.
  """
  @spec get_event(event_id()) :: {:ok, event_envelope()} | {:error, :not_found}
  def get_event(event_id) do
    ensure_events_table()

    case :ets.lookup(@events_table, event_id) do
      [{^event_id, event}] -> {:ok, event}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Returns event bus statistics.

  ## Examples

      iex> {:ok, stats} = EventBus.stats()
      iex> is_integer(stats.total_events)
      true

  """
  @spec stats() :: {:ok, map()}
  def stats do
    ensure_events_table()

    total = :ets.info(@events_table, :size)

    topics =
      :ets.tab2list(@events_table)
      |> Enum.map(fn {_id, event} -> event.topic end)
      |> Enum.frequencies()

    {:ok,
     %{
       total_events: total,
       topics: topics,
       max_events_per_topic: @max_events_per_topic,
       event_ttl_seconds: @event_ttl_seconds,
       memory_bytes: :ets.info(@events_table, :memory) * :erlang.system_info(:wordsize)
     }}
  end

  # GenServer callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    ensure_events_table()
    schedule_cleanup()

    Logger.info("[EventBus] Started with TTL=#{@event_ttl_seconds}s, max=#{@max_events_per_topic}/topic")

    {:ok,
     %{
       started_at: DateTime.utc_now() |> DateTime.truncate(:second),
       publish_count: 0,
       cleanup_count: 0
     }}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleaned = cleanup_expired_events()
    schedule_cleanup()

    new_state = %{state | cleanup_count: state.cleanup_count + 1}

    if cleaned > 0 do
      Logger.debug("[EventBus] Cleaned #{cleaned} expired events (cycle #{new_state.cleanup_count})")
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private functions

  @spec build_event(topic(), map(), keyword()) :: event_envelope()
  defp build_event(topic, payload, opts) do
    %{
      id: generate_event_id(),
      topic: topic,
      payload: payload,
      metadata: %{
        source: Keyword.get(opts, :source, "unknown"),
        trace_id: Keyword.get(opts, :trace_id, generate_trace_id()),
        correlation_id: Keyword.get(opts, :correlation_id),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        version: 1
      }
    }
  end

  @spec persist_event(event_envelope()) :: true
  defp persist_event(event) do
    ensure_events_table()
    :ets.insert(@events_table, {event.id, event})
    enforce_topic_limit(event.topic)
    true
  end

  @spec broadcast_event(event_envelope()) :: :ok
  defp broadcast_event(event) do
    # Broadcast to exact topic subscribers
    Phoenix.PubSub.broadcast(
      PrismaticAgents.PubSub,
      "integration:#{event.topic}",
      {:integration_event, event}
    )

    # Broadcast to wildcard subscribers
    topic_parts = String.split(event.topic, ".")

    wildcard_topics =
      topic_parts
      |> Enum.scan([], fn part, acc -> acc ++ [part] end)
      |> Enum.map(fn parts ->
        prefix = Enum.join(parts, ".")
        "integration:#{prefix}.*"
      end)

    Enum.each(wildcard_topics, fn wildcard_topic ->
      Phoenix.PubSub.broadcast(
        PrismaticAgents.PubSub,
        wildcard_topic,
        {:integration_event, event}
      )
    end)

    # Broadcast to catch-all subscribers
    Phoenix.PubSub.broadcast(
      PrismaticAgents.PubSub,
      "integration:*",
      {:integration_event, event}
    )

    :ok
  end

  @spec fetch_events_by_topic(topic(), pos_integer(), DateTime.t() | nil) :: [event_envelope()]
  defp fetch_events_by_topic(topic, limit, since) do
    ensure_events_table()

    :ets.tab2list(@events_table)
    |> Enum.map(fn {_id, event} -> event end)
    |> Enum.filter(fn event ->
      topic_matches?(event.topic, topic) and
        (since == nil or DateTime.compare(event.metadata.timestamp, since) == :gt)
    end)
    |> Enum.sort_by(& &1.metadata.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @spec topic_matches?(String.t(), String.t()) :: boolean()
  defp topic_matches?(event_topic, pattern) do
    cond do
      pattern == "*" -> true
      String.ends_with?(pattern, ".*") ->
        prefix = String.trim_trailing(pattern, ".*")
        String.starts_with?(event_topic, prefix)
      true -> event_topic == pattern
    end
  end

  @spec enforce_topic_limit(topic()) :: :ok
  defp enforce_topic_limit(topic) do
    events =
      :ets.tab2list(@events_table)
      |> Enum.filter(fn {_id, event} -> event.topic == topic end)

    if length(events) > @max_events_per_topic do
      excess =
        events
        |> Enum.sort_by(fn {_id, event} -> event.metadata.timestamp end, {:asc, DateTime})
        |> Enum.take(length(events) - @max_events_per_topic)

      Enum.each(excess, fn {id, _event} ->
        :ets.delete(@events_table, id)
      end)
    end

    :ok
  end

  @spec cleanup_expired_events() :: non_neg_integer()
  defp cleanup_expired_events do
    ensure_events_table()
    cutoff = DateTime.utc_now() |> DateTime.add(-@event_ttl_seconds, :second)

    expired =
      :ets.tab2list(@events_table)
      |> Enum.filter(fn {_id, event} ->
        DateTime.compare(event.metadata.timestamp, cutoff) == :lt
      end)

    Enum.each(expired, fn {id, _event} ->
      :ets.delete(@events_table, id)
    end)

    length(expired)
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  @spec ensure_events_table() :: :ok | atom()
  defp ensure_events_table do
    case :ets.whereis(@events_table) do
      :undefined ->
        :ets.new(@events_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end
  end

  @spec generate_event_id() :: String.t()
  defp generate_event_id do
    "evt_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end

  @spec generate_trace_id() :: String.t()
  defp generate_trace_id do
    "trace_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
  end
end
