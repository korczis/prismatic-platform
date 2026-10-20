defmodule PrismaticSystem.PersistentStore do
  @moduledoc """
  Handles selective persistence of system events for analysis and SEADF integration.

  The PersistentStore provides durable storage for important system events
  (errors, crashes, supervisor failures) while filtering out noise. It supports
  multiple storage backends and provides efficient querying capabilities.

  Features:
  - Selective persistence (only level >= :warn and crashes/supervisor events)
  - Multiple storage backends (ETS, Mnesia, external DB)
  - Efficient querying with indexing
  - Automatic cleanup/rotation
  - Integration with SEADF for analysis

  Storage Strategy:
  - ETS: In-memory cache for recent events (fast queries)
  - Mnesia: Distributed persistent storage for cluster deployments
  - External: PostgreSQL/other for long-term analysis

  Events are filtered based on:
  - Level (:error, :warn prioritized)
  - Kind (:crash, :supervisor, :sasl always stored)
  - Classification (certain patterns always stored)
  """

  use GenServer
  require Logger

  alias PrismaticSystem.Events.SystemEvent

  @ets_table :prismatic_system_events
  @default_max_events 10_000
  # 5 minutes
  @default_cleanup_interval 300_000

  @type storage_backend :: :ets | :mnesia | :external
  @type query_opts :: [
          limit: integer(),
          offset: integer(),
          level: SystemEvent.level(),
          kind: SystemEvent.kind(),
          classification: SystemEvent.classification(),
          source: module(),
          since: integer(),
          until: integer()
        ]

  @type state :: %{
          backend: storage_backend(),
          max_events: integer(),
          cleanup_interval: integer(),
          ets_table: atom(),
          stats: map()
        }

  # Public API

  @doc """
  Starts the PersistentStore GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a system event if it meets persistence criteria.
  """
  @spec store(SystemEvent.t()) :: :ok | :ignored
  def store(%SystemEvent{} = event) do
    GenServer.cast(__MODULE__, {:store_event, event})
  end

  @doc """
  Queries stored events with filtering and pagination.

  ## Options

    * `:limit` - Maximum number of events to return (default: 50)
    * `:offset` - Number of events to skip (default: 0)
    * `:level` - Filter by event level
    * `:kind` - Filter by event kind
    * `:classification` - Filter by event classification
    * `:source` - Filter by source module
    * `:since` - Events after this timestamp (milliseconds)
    * `:until` - Events before this timestamp (milliseconds)

  ## Examples

      iex> query(limit: 10, level: :error)
      [%{id: "...", level: :error, ...}, ...]

      iex> query(kind: :crash, since: yesterday_timestamp)
      [%{...}, ...]
  """
  @spec query(query_opts()) :: list(map())
  def query(opts \\ []) do
    GenServer.call(__MODULE__, {:query_events, opts}, 15_000)
  end

  @doc """
  Gets event by ID.
  """
  @spec get_event(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_event(id) do
    GenServer.call(__MODULE__, {:get_event, id}, 15_000)
  end

  @doc """
  Gets events for a specific classification.
  """
  @spec get_by_classification(SystemEvent.classification()) :: list(map())
  def get_by_classification(classification) do
    query(classification: classification)
  end

  @doc """
  Gets recent crash events for autoheal analysis.
  """
  @spec get_recent_crashes(integer()) :: list(map())
  def get_recent_crashes(limit \\ 20) do
    one_hour_ago = System.system_time(:millisecond) - 3_600_000
    query(kind: :crash, since: one_hour_ago, limit: limit)
  end

  @doc """
  Gets events that suggest autoheal actions.
  """
  @spec get_autoheal_candidates(integer()) :: list(map())
  def get_autoheal_candidates(limit \\ 10) do
    one_hour_ago = System.system_time(:millisecond) - 3_600_000

    classifications = [:child_start_failure, :resource_exhaustion, :supervisor_failure]

    Enum.flat_map(classifications, fn classification ->
      query(classification: classification, since: one_hour_ago, limit: div(limit, 3))
    end)
    |> Enum.take(limit)
  end

  @doc """
  Gets storage statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Triggers manual cleanup of old events.
  """
  @spec cleanup() :: :ok
  def cleanup do
    GenServer.cast(__MODULE__, :cleanup)
  end

  @doc """
  Exports events for SEADF analysis.
  """
  @spec export_for_seadf(query_opts()) :: list(map())
  def export_for_seadf(opts \\ []) do
    # Get events with full metadata for SEADF
    events = query(opts)

    Enum.map(events, fn event ->
      Map.merge(event, %{
        export_timestamp: System.system_time(:millisecond),
        seadf_format: "v1.0",
        platform: "prismatic"
      })
    end)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    backend = Keyword.get(opts, :backend, :ets)
    max_events = Keyword.get(opts, :max_events, @default_max_events)
    cleanup_interval = Keyword.get(opts, :cleanup_interval, @default_cleanup_interval)

    # Initialize storage backend
    {:ok, ets_table} = initialize_backend(backend)

    # Start cleanup timer
    :timer.send_interval(cleanup_interval, :cleanup)

    state = %{
      backend: backend,
      max_events: max_events,
      cleanup_interval: cleanup_interval,
      ets_table: ets_table,
      stats: %{
        events_stored: 0,
        events_ignored: 0,
        events_cleaned: 0,
        storage_errors: 0,
        storage_size: 0,
        last_cleanup: System.system_time(:millisecond),
        last_reset: System.system_time(:millisecond)
      }
    }

    Logger.info("PersistentStore started with backend=#{backend}, max_events=#{max_events}")
    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:store_event, event}, state) do
    if should_persist?(event) do
      new_state = do_store_event(event, state)
      {:noreply, new_state}
    else
      new_stats = increment_stat(state.stats, :events_ignored)
      {:noreply, %{state | stats: new_stats}}
    end
  end

  @impl GenServer
  def handle_cast(:cleanup, state) do
    new_state = do_cleanup(state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call({:query_events, opts}, _from, state) do
    events = do_query_events(opts, state)
    {:reply, events, state}
  end

  @impl GenServer
  def handle_call({:get_event, id}, _from, state) do
    result = do_get_event(id, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    enhanced_stats =
      Map.merge(state.stats, %{
        backend: state.backend,
        max_events: state.max_events,
        storage_size: get_storage_size(state)
      })

    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    new_state = do_cleanup(state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp should_persist?(%SystemEvent{should_persist: true}), do: true
  defp should_persist?(%SystemEvent{level: level}) when level in [:error, :critical], do: true

  defp should_persist?(%SystemEvent{kind: kind}) when kind in [:crash, :supervisor, :sasl],
    do: true

  defp should_persist?(%SystemEvent{classification: :unknown}), do: false

  defp should_persist?(%SystemEvent{classification: classification})
       when classification != :unknown, do: true

  defp should_persist?(_), do: false

  defp initialize_backend(:ets) do
    table =
      :ets.new(@ets_table, [
        :ordered_set,
        :public,
        :named_table,
        {:read_concurrency, true},
        {:write_concurrency, false}
      ])

    {:ok, table}
  end

  defp initialize_backend(:mnesia) do
    # Mnesia backend for distributed deployments
    with :ok <- ensure_mnesia_schema(),
         :ok <- start_mnesia(),
         :ok <- create_events_table() do
      Logger.info("Mnesia backend initialized successfully")
      {:ok, :mnesia_events}
    else
      {:error, reason} ->
        Logger.warning("Mnesia initialization failed: #{inspect(reason)}, falling back to ETS")
        initialize_backend(:ets)

      _ ->
        Logger.warning("Mnesia initialization failed, falling back to ETS")
        initialize_backend(:ets)
    end
  end

  defp initialize_backend(:external) do
    # External database backend with connection pooling
    case Application.get_env(:prismatic_system, :external_db_config) do
      nil ->
        Logger.warning("No external database configuration found, falling back to ETS")
        initialize_backend(:ets)

      config ->
        with :ok <- validate_external_config(config),
             {:ok, pool} <- setup_connection_pool(config),
             :ok <- ensure_external_schema(pool) do
          Logger.info("External database backend initialized successfully")
          {:ok, {:external_pool, pool}}
        else
          {:error, reason} ->
            Logger.warning(
              "External database initialization failed: #{inspect(reason)}, falling back to ETS"
            )

            initialize_backend(:ets)
        end
    end
  end

  defp do_store_event(event, state) do
    # Create storage key (timestamp + event ID for ordering)
    storage_key = {event.ts, event.id}

    # Prepare event for storage
    stored_event = %{
      id: event.id,
      timestamp: event.ts,
      level: event.level,
      kind: event.kind,
      classification: event.classification,
      source: event.source,
      pid: format_pid_for_storage(event.pid),
      function: event.function,
      message: event.message,
      reason: format_reason_for_storage(event.reason),
      metadata: event.metadata,
      node: event.node,
      stored_at: System.system_time(:millisecond)
    }

    # Store in appropriate backend
    case store_in_backend(storage_key, stored_event, state) do
      :ok ->
        # Update statistics
        new_stats =
          state.stats
          |> increment_stat(:events_stored)
          # The event is already in the table, so the size read now includes it
          # (the former `+ 1` counted it twice, and crashed on an unmeasured size).
          |> Map.put(:storage_size, get_storage_size(state))

        %{state | stats: new_stats}

      {:error, reason} ->
        Logger.debug("Failed to store event: #{inspect(reason)}")
        new_stats = increment_stat(state.stats, :storage_errors)
        %{state | stats: new_stats}
    end
  end

  defp do_query_events(opts, state) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    # Get all events and apply filters
    all_events =
      :ets.tab2list(state.ets_table)
      |> Enum.map(fn {_key, event} -> event end)
      # Most recent first
      |> Enum.sort_by(& &1.timestamp, :desc)

    # Apply filters
    filtered = apply_filters(all_events, opts)

    # Apply pagination
    filtered
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp do_get_event(id, state) do
    case :ets.lookup(state.ets_table, id) do
      [{^id, event}] -> {:ok, event}
      [] -> {:error, :not_found}
    end
  end

  defp apply_filters(events, opts) do
    Enum.reduce(opts, events, fn
      {:level, level}, acc ->
        Enum.filter(acc, &(&1.level == level))

      {:kind, kind}, acc ->
        Enum.filter(acc, &(&1.kind == kind))

      {:classification, classification}, acc ->
        Enum.filter(acc, &(&1.classification == classification))

      {:source, source}, acc ->
        Enum.filter(acc, &(&1.source == source))

      {:since, timestamp}, acc ->
        Enum.filter(acc, &(&1.timestamp >= timestamp))

      {:until, timestamp}, acc ->
        Enum.filter(acc, &(&1.timestamp <= timestamp))

      {_key, _value}, acc ->
        acc
    end)
  end

  # Retention reads the size from the ETS table. The :mnesia and :external
  # backends have no such table (get_storage_size/1 answers nil), so nothing can
  # be evicted there: say so, and leave last_cleanup alone instead of stamping a
  # cleanup that did not run. (`nil > n` is true in term order, and the former
  # `:undefined - max_events` crashed the store.)
  defp do_cleanup(state) do
    case get_storage_size(state) do
      nil ->
        Logger.warning(
          "PersistentStore cleanup skipped: storage size of backend=#{state.backend} " <>
            "is not measurable, retention (max_events=#{state.max_events}) not enforced"
        )

        state

      current_size ->
        do_cleanup(state, current_size)
    end
  end

  defp do_cleanup(state, current_size) do
    if current_size > state.max_events do
      # Remove oldest events
      events_to_remove = current_size - state.max_events

      # Get oldest events
      oldest_keys =
        :ets.tab2list(state.ets_table)
        |> Enum.sort_by(fn {{ts, _id}, _event} -> ts end)
        |> Enum.take(events_to_remove)
        |> Enum.map(fn {key, _event} -> key end)

      # Delete oldest events
      Enum.each(oldest_keys, fn key ->
        :ets.delete(state.ets_table, key)
      end)

      new_stats =
        state.stats
        |> increment_stat(:events_cleaned, events_to_remove)
        |> Map.put(:storage_size, current_size - events_to_remove)
        |> Map.put(:last_cleanup, System.system_time(:millisecond))

      Logger.debug("PersistentStore cleanup: removed #{events_to_remove} old events")
      %{state | stats: new_stats}
    else
      # Just update last cleanup time
      new_stats = Map.put(state.stats, :last_cleanup, System.system_time(:millisecond))
      %{state | stats: new_stats}
    end
  end

  # Number of stored events, or nil where it cannot be read from an ETS table:
  # the :mnesia and :external backends keep events elsewhere (state.ets_table is
  # then :mnesia_events or {:external_pool, pool}). The former `|| 0` size
  # fallback returned :undefined for :mnesia_events — truthy, so `||` never
  # fell back — and raised ArgumentError for the pool tuple.
  # (prismatic_system does not depend on prismatic_core, so its EtsInfo helper
  # is not available here.)
  @spec get_storage_size(map()) :: non_neg_integer() | nil
  defp get_storage_size(%{ets_table: table}) when is_atom(table) or is_reference(table) do
    case :ets.info(table, :size) do
      :undefined -> nil
      size -> size
    end
  end

  defp get_storage_size(_state), do: nil

  defp format_pid_for_storage(nil), do: nil
  defp format_pid_for_storage(pid) when is_pid(pid), do: inspect(pid)
  defp format_pid_for_storage(pid), do: pid

  defp format_reason_for_storage(nil), do: nil
  defp format_reason_for_storage(reason), do: inspect(reason, limit: 500, printable_limit: 500)

  defp increment_stat(stats, key, amount \\ 1) do
    Map.update(stats, key, amount, &(&1 + amount))
  end

  # Mnesia backend implementation functions
  # Using apply/3 to avoid compile-time warnings when :mnesia is not available
  defp ensure_mnesia_schema do
    if Code.ensure_loaded?(:mnesia) do
      case apply(:mnesia, :system_info, [:db_nodes]) do
        [_ | _] ->
          :ok

        [] ->
          case apply(:mnesia, :create_schema, [[Node.self()]]) do
            :ok -> :ok
            {:error, {_, {:already_exists, _}}} -> :ok
            {:error, reason} -> {:error, {:schema_creation_failed, reason}}
          end
      end
    else
      {:error, :mnesia_not_available}
    end
  end

  defp start_mnesia do
    if Code.ensure_loaded?(:mnesia) do
      case apply(:mnesia, :start, []) do
        :ok -> :ok
        {:error, {_, {:already_started, :mnesia}}} -> :ok
        {:error, reason} -> {:error, {:mnesia_start_failed, reason}}
      end
    else
      {:error, :mnesia_not_available}
    end
  end

  defp create_events_table do
    if Code.ensure_loaded?(:mnesia) do
      table_def = [
        attributes: [:key, :event_data, :timestamp],
        type: :ordered_set,
        disc_copies: [Node.self()],
        record_name: :persistent_event
      ]

      case apply(:mnesia, :create_table, [:persistent_events, table_def]) do
        {:atomic, :ok} -> :ok
        {:aborted, {:already_exists, :persistent_events}} -> :ok
        {:aborted, reason} -> {:error, {:table_creation_failed, reason}}
      end
    else
      {:error, :mnesia_not_available}
    end
  end

  # External database backend implementation functions
  defp validate_external_config(config) do
    required_keys = [:database, :username, :hostname]

    case Enum.find(required_keys, &(not Map.has_key?(config, &1))) do
      nil -> :ok
      missing_key -> {:error, {:missing_config_key, missing_key}}
    end
  end

  defp setup_connection_pool(config) do
    pool_config = [
      name: {:local, :external_events_pool},
      worker_module: DBConnection,
      size: Map.get(config, :pool_size, 10),
      max_overflow: Map.get(config, :max_overflow, 20)
    ]

    case :poolboy.start_link(pool_config, build_db_config(config)) do
      {:ok, pid} -> {:ok, pid}
      {:error, reason} -> {:error, {:pool_creation_failed, reason}}
    end
  end

  defp build_db_config(config) do
    [
      hostname: config.hostname,
      username: config.username,
      password: Map.get(config, :password, ""),
      database: config.database,
      port: Map.get(config, :port, 5432)
    ]
  end

  defp ensure_external_schema(_pool) do
    # For MVP, assume schema exists
    # In production, would verify/create table schema
    :ok
  end

  # Backend-specific storage functions
  # ETS backend. initialize_backend(:ets) creates a :named_table, and :ets.new/2
  # returns the table *name* for a named table, so ets_table is @ets_table here;
  # a guard on is_reference/1 alone sent every event to :unsupported_backend.
  defp store_in_backend(storage_key, stored_event, %{ets_table: ets_table})
       when is_reference(ets_table) or ets_table == @ets_table do
    :ets.insert(ets_table, {storage_key, stored_event})
    :ok
  end

  defp store_in_backend(storage_key, stored_event, %{ets_table: :mnesia_events}) do
    # Mnesia backend
    if Code.ensure_loaded?(:mnesia) do
      record = {:persistent_event, storage_key, stored_event, elem(storage_key, 0)}

      case apply(:mnesia, :dirty_write, [:persistent_events, record]) do
        :ok -> :ok
        {:aborted, reason} -> {:error, {:mnesia_write_failed, reason}}
      end
    else
      {:error, :mnesia_not_available}
    end
  end

  defp store_in_backend(storage_key, stored_event, %{ets_table: {:external_pool, pool}}) do
    # External database backend
    case :poolboy.transaction(pool, fn worker ->
           # Simplified SQL insert - in production would use proper prepared statements
           query = """
           INSERT INTO persistent_events (storage_key, event_data, timestamp)
           VALUES ($1, $2, $3)
           ON CONFLICT (storage_key) DO UPDATE SET
             event_data = EXCLUDED.event_data,
             timestamp = EXCLUDED.timestamp
           """

           GenServer.call(
             worker,
             {:query, query,
              [
                inspect(storage_key),
                Jason.encode!(stored_event),
                elem(storage_key, 0)
              ]},
             15_000
           )
         end) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, {:external_db_error, reason}}
    end
  end

  defp store_in_backend(_storage_key, _stored_event, _state) do
    {:error, :unsupported_backend}
  end
end
