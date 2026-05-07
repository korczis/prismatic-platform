# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticCore.Integration.EventBus do
  @moduledoc """
  Enhanced Cross-Domain Event Bus with Persistence and Replay.

  Extends Phoenix.PubSub with structured event envelopes, domain-scoped
  topics, persistent event log, replay capability, and dead-letter handling.
  This module wraps (does NOT replace) the existing `Prismatic.PubSub` and
  `Prismatic.PubSub` systems documented in
  `docs/architecture/CROSS_DOMAIN_PUBSUB_INTEGRATION_PATTERNS.md`.

  ## Architecture

      Producer App (e.g. PrismaticBifurcation)
           |
      EventBus.emit/3  (structured envelope)
           |
      +---------+---------+
      |                   |
      Phoenix.PubSub      ETS Persistence
      (real-time)         (replay buffer)
           |
      +---------+---------+---------+
      |         |         |         |
     Sub1     Sub2      Sub3     Dead Letter
     (sync)  (async)   (filter)  (failed)

  ## Key Differences from Raw PubSub

  1. **Structured Envelopes** -- every event has id, timestamp, source, domain, schema version
  2. **Domain Scoping** -- topics are automatically namespaced: `integration:<domain>:<event_type>`
  3. **Event Persistence** -- configurable buffer for replay and audit
  4. **Dead Letter Queue** -- failed handler invocations are captured, not lost
  5. **Cross-Domain Correlation** -- correlation_id chains related events across domains
  6. **Schema Evolution** -- envelope version field enables backward-compatible changes

  ## Usage

      # Emit a cross-domain event
      PrismaticCore.Integration.EventBus.emit(:bifurcation, :detection_complete, %{
        type: :hopf,
        confidence: 0.92,
        source_signal: "signal_001"
      })

      # Subscribe to domain events
      PrismaticCore.Integration.EventBus.subscribe(:bifurcation)

      # Subscribe to specific event type
      PrismaticCore.Integration.EventBus.subscribe(:bifurcation, :detection_complete)

      # Replay recent events (useful for late-joining consumers)
      events = PrismaticCore.Integration.EventBus.replay(:bifurcation, since: 60_000)

      # Get dead letter queue entries
      failed = PrismaticCore.Integration.EventBus.dead_letters(limit: 50)

  ## Configuration

      config :prismatic_core, PrismaticCore.Integration.EventBus,
        pubsub: Prismatic.PubSub,
        persistence: :ets,          # :ets | :none
        buffer_size: 10_000,        # max events in replay buffer per domain
        buffer_ttl_ms: 3_600_000,   # 1 hour retention
        dead_letter_max: 1_000      # max dead letter entries

  """

  use GenServer
  require Logger

  # -------------------------------------------------------------------
  # Types
  # -------------------------------------------------------------------

  @type domain :: atom()
  @type event_type :: atom()
  @type correlation_id :: String.t() | nil

  @type envelope :: %{
          id: String.t(),
          version: String.t(),
          domain: domain(),
          event_type: event_type(),
          payload: map(),
          source: String.t(),
          correlation_id: correlation_id(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type emit_opts :: [
          correlation_id: String.t(),
          source: String.t(),
          metadata: map(),
          persist: boolean()
        ]

  @type replay_opts :: [
          since: pos_integer(),
          event_type: event_type(),
          limit: pos_integer()
        ]

  # -------------------------------------------------------------------
  # Constants
  # -------------------------------------------------------------------

  @envelope_version "1.0.0"
  @default_buffer_size 10_000
  @default_buffer_ttl_ms 3_600_000
  @default_dead_letter_max 1_000
  @topic_prefix "integration"

  # -------------------------------------------------------------------
  # State
  # -------------------------------------------------------------------

  defmodule State do
    @moduledoc false
    defstruct [
      :pubsub,
      :event_table,
      :dead_letter_table,
      :cleanup_timer,
      config: %{},
      event_count: 0
    ]
  end

  # -------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------

  @doc """
  Start the event bus process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Emit a structured event to the bus.

  Broadcasts via Phoenix.PubSub and optionally persists to the replay buffer.

  ## Parameters

  - `domain` -- source domain (e.g. `:bifurcation`, `:osint`, `:agents`)
  - `event_type` -- event type atom (e.g. `:detection_complete`, `:task_finished`)
  - `payload` -- event data map
  - `opts` -- emission options

  ## Options

  - `:correlation_id` -- chain related events across domains
  - `:source` -- source module/process identifier
  - `:metadata` -- additional context
  - `:persist` -- whether to persist to replay buffer (default: true)

  ## Examples

      EventBus.emit(:osint, :investigation_started, %{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        investigation_id: "inv_abc123"
      }, correlation_id: "session_xyz")

  """
  @spec emit(domain(), event_type(), map(), emit_opts()) :: :ok | {:error, term()}
  def emit(domain, event_type, payload, opts \\ []) do
    envelope = build_envelope(domain, event_type, payload, opts)

    # Broadcast to domain topic and specific event topic
    domain_topic = topic(domain)
    event_topic = topic(domain, event_type)

    with :ok <- broadcast(domain_topic, envelope),
         :ok <- broadcast(event_topic, envelope) do
      # Persist if requested (default: true)
      if Keyword.get(opts, :persist, true) do
        GenServer.cast(__MODULE__, {:persist, envelope})
      end

      emit_telemetry(:emitted, domain, event_type)
      :ok
    end
  end

  @doc """
  Subscribe to all events from a domain.

  ## Examples

      EventBus.subscribe(:bifurcation)
      # Will receive: {:integration_event, %{domain: :bifurcation, ...}}

  """
  @spec subscribe(domain()) :: :ok | {:error, term()}
  def subscribe(domain) do
    pubsub = get_pubsub()
    Phoenix.PubSub.subscribe(pubsub, topic(domain))
  end

  @doc """
  Subscribe to a specific event type from a domain.

  ## Examples

      EventBus.subscribe(:bifurcation, :detection_complete)

  """
  @spec subscribe(domain(), event_type()) :: :ok | {:error, term()}
  def subscribe(domain, event_type) do
    pubsub = get_pubsub()
    Phoenix.PubSub.subscribe(pubsub, topic(domain, event_type))
  end

  @doc """
  Unsubscribe from a domain topic.
  """
  @spec unsubscribe(domain()) :: :ok | {:error, term()}
  def unsubscribe(domain) do
    pubsub = get_pubsub()
    Phoenix.PubSub.unsubscribe(pubsub, topic(domain))
  end

  @doc """
  Unsubscribe from a specific event type.
  """
  @spec unsubscribe(domain(), event_type()) :: :ok | {:error, term()}
  def unsubscribe(domain, event_type) do
    pubsub = get_pubsub()
    Phoenix.PubSub.unsubscribe(pubsub, topic(domain, event_type))
  end

  @doc """
  Replay events from the persistence buffer.

  ## Options

  - `:since` -- replay events from the last N milliseconds
  - `:event_type` -- filter by event type
  - `:limit` -- maximum events to return (default: 100)

  ## Examples

      # Get last 5 minutes of bifurcation events
      events = EventBus.replay(:bifurcation, since: 300_000)

      # Get recent detection events
      events = EventBus.replay(:bifurcation,
        event_type: :detection_complete,
        since: 60_000,
        limit: 20
      )

  """
  @spec replay(domain(), replay_opts()) :: [envelope()]
  def replay(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:replay, domain, opts}, 5_000)
  end

  @doc """
  Get dead letter queue entries (events whose handlers failed).
  """
  @spec dead_letters(keyword()) :: [map()]
  def dead_letters(opts \\ []) do
    GenServer.call(__MODULE__, {:dead_letters, opts}, 5_000)
  end

  @doc """
  Record a handler failure in the dead letter queue.

  Typically called by handler wrappers when processing fails.
  """
  @spec record_dead_letter(envelope(), term()) :: :ok
  def record_dead_letter(envelope, error) do
    GenServer.cast(__MODULE__, {:dead_letter, envelope, error})
  end

  @doc """
  Get event bus metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics, 5_000)
  end

  @doc """
  Build a topic string for a domain.
  """
  @spec topic(domain()) :: String.t()
  def topic(domain) do
    "#{@topic_prefix}:#{domain}"
  end

  @doc """
  Build a topic string for a domain and event type.
  """
  @spec topic(domain(), event_type()) :: String.t()
  def topic(domain, event_type) do
    "#{@topic_prefix}:#{domain}:#{event_type}"
  end

  # -------------------------------------------------------------------
  # GenServer callbacks
  # -------------------------------------------------------------------

  @impl true
  def init(opts) do
    pubsub = Keyword.get(opts, :pubsub, default_pubsub())

    config = %{
      buffer_size: Keyword.get(opts, :buffer_size, @default_buffer_size),
      buffer_ttl_ms: Keyword.get(opts, :buffer_ttl_ms, @default_buffer_ttl_ms),
      dead_letter_max: Keyword.get(opts, :dead_letter_max, @default_dead_letter_max),
      persistence: Keyword.get(opts, :persistence, :ets)
    }

    event_table =
      :ets.new(:integration_event_buffer, [
        :ordered_set,
        :public,
        read_concurrency: true
      ])

    dead_letter_table =
      :ets.new(:integration_dead_letters, [
        :ordered_set,
        :public,
        read_concurrency: true
      ])

    timer = schedule_cleanup(config.buffer_ttl_ms)

    state = %State{
      pubsub: pubsub,
      event_table: event_table,
      dead_letter_table: dead_letter_table,
      cleanup_timer: timer,
      config: config
    }

    Logger.info("Integration EventBus started (pubsub: #{inspect(pubsub)})")
    {:ok, state}
  end

  @impl true
  def handle_call({:replay, domain, opts}, _from, state) do
    since_ms = Keyword.get(opts, :since, state.config.buffer_ttl_ms)
    event_type = Keyword.get(opts, :event_type, nil)
    limit = Keyword.get(opts, :limit, 100)

    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-since_ms, :millisecond)
      |> DateTime.truncate(:second)

    events =
      :ets.tab2list(state.event_table)
      |> Enum.map(fn {_key, envelope} -> envelope end)
      |> Enum.filter(fn env ->
        env.domain == domain &&
          DateTime.compare(env.timestamp, cutoff) != :lt &&
          (event_type == nil || env.event_type == event_type)
      end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, events, state}
  end

  @impl true
  def handle_call({:dead_letters, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)

    entries =
      :ets.tab2list(state.dead_letter_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.sort_by(& &1.failed_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, entries, state}
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    event_count = :ets.info(state.event_table, :size)
    dead_count = :ets.info(state.dead_letter_table, :size)

    metrics = %{
      total_events_emitted: state.event_count,
      buffer_size: event_count,
      dead_letter_count: dead_count,
      buffer_capacity: state.config.buffer_size,
      buffer_utilization:
        if(state.config.buffer_size > 0,
          do: event_count / state.config.buffer_size,
          else: 0.0
        )
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_cast({:persist, envelope}, state) do
    # Generate monotonic key for ordered storage
    key = {System.monotonic_time(:microsecond), envelope.id}
    :ets.insert(state.event_table, {key, envelope})

    # Enforce buffer size limit
    enforce_buffer_limit(state.event_table, state.config.buffer_size)

    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  @impl true
  def handle_cast({:dead_letter, envelope, error}, state) do
    entry = %{
      envelope: envelope,
      error: inspect(error),
      failed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      retry_count: 0
    }

    key = {System.monotonic_time(:microsecond), envelope.id}
    :ets.insert(state.dead_letter_table, {key, entry})

    # Enforce dead letter limit
    enforce_buffer_limit(state.dead_letter_table, state.config.dead_letter_max)

    emit_telemetry(:dead_letter, envelope.domain, envelope.event_type)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired events from buffer
    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-state.config.buffer_ttl_ms, :millisecond)
      |> DateTime.truncate(:second)

    expired =
      :ets.tab2list(state.event_table)
      |> Enum.filter(fn {_key, env} ->
        DateTime.compare(env.timestamp, cutoff) == :lt
      end)
      |> Enum.map(fn {key, _env} -> key end)

    Enum.each(expired, &:ets.delete(state.event_table, &1))

    timer = schedule_cleanup(state.config.buffer_ttl_ms)
    {:noreply, %{state | cleanup_timer: timer}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.event_table, do: safe_delete_table(state.event_table)
    if state.dead_letter_table, do: safe_delete_table(state.dead_letter_table)
    :ok
  end

  # -------------------------------------------------------------------
  # Private
  # -------------------------------------------------------------------

  defp build_envelope(domain, event_type, payload, opts) do
    %{
      id: generate_event_id(),
      version: @envelope_version,
      domain: domain,
      event_type: event_type,
      payload: payload,
      source: Keyword.get(opts, :source, "unknown"),
      correlation_id: Keyword.get(opts, :correlation_id, nil),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  defp broadcast(topic, envelope) do
    pubsub = get_pubsub()

    if pubsub do
      Phoenix.PubSub.broadcast(pubsub, topic, {:integration_event, envelope})
    else
      Logger.debug("EventBus: PubSub not available, event buffered only")
      :ok
    end
  rescue
    e ->
      Logger.warning("EventBus broadcast failed: #{inspect(e)}")
      :ok
  end

  defp get_pubsub do
    case Process.whereis(__MODULE__) do
      nil ->
        default_pubsub()

      pid ->
        try do
          :sys.get_state(pid).pubsub
        rescue
          _ -> default_pubsub()
        end
    end
  end

  defp default_pubsub do
    Application.get_env(:prismatic_core, __MODULE__, [])
    |> Keyword.get(:pubsub, Prismatic.PubSub)
  end

  defp generate_event_id do
    random = :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
    "evt_#{random}_#{System.unique_integer([:positive, :monotonic])}"
  end

  defp enforce_buffer_limit(table, max_size) do
    current = :ets.info(table, :size)

    if current > max_size do
      # Remove oldest entries (lowest monotonic keys in ordered_set)
      to_remove = current - max_size

      :ets.tab2list(table)
      |> Enum.take(to_remove)
      |> Enum.each(fn {key, _} -> :ets.delete(table, key) end)
    end
  end

  defp schedule_cleanup(ttl_ms) do
    # Run cleanup at half the TTL interval
    interval = div(ttl_ms, 2) |> max(60_000)
    Process.send_after(self(), :cleanup, interval)
  end

  defp emit_telemetry(event_type, domain, event_name) do
    :telemetry.execute(
      [:prismatic, :event_bus, event_type],
      %{count: 1},
      %{domain: domain, event_type: event_name}
    )
  rescue
    _ -> :ok
  end

  defp safe_delete_table(table) do
    :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end
end
