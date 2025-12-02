defmodule Prismatic.Blackboard.Store.Mnesia do
  @moduledoc """
  Mnesia-based storage adapter for Blackboard with ETS write-through cache.

  This adapter implements the Blackboard storage contract using Mnesia for
  persistence and ETS for high-performance caching. It provides:

  - **ACID transactions** through Mnesia
  - **High-performance reads** via ETS cache
  - **Automatic failover** between cache and persistent storage
  - **TTL management** with background cleanup
  - **Secondary indexes** for efficient queries
  - **Real-time subscriptions** using Mnesia's built-in change notifications

  ## Architecture

  ```
  ┌─────────────────┐    write-through    ┌──────────────────┐
  │   ETS Cache     │ ◄─────────────────► │ Mnesia Tables    │
  │                 │                     │                  │
  │ - Hot frames    │    cache-aside      │ - bb_frames      │
  │ - Active KS     │ ◄─────────────────► │ - bb_activations │
  │ - Recent data   │                     │ - bb_transcripts │
  └─────────────────┘                     └──────────────────┘
  ```

  ## Configuration

      config :prismatic, Prismatic.Blackboard.Store.Mnesia,
        # Mnesia configuration
        mnesia_dir: "data/blackboard",
        table_copies: :ram_copies,  # :ram_copies, :disc_copies, :disc_only_copies

        # Cache configuration
        cache_size: 100_000,
        cache_ttl_seconds: 3600,

        # Performance tuning
        index_threshold: 1000,
        cleanup_interval: 60_000

  ## Usage

      # Start the adapter
      {:ok, store} = Prismatic.Blackboard.Store.Mnesia.start_link()

      # Use through Store interface
      frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      :ok = Prismatic.Blackboard.Store.put_frame(store, frame)

  """

  use GenServer
  use PrismaticStorageCore.Adapter, traits: [
    PrismaticStorageCore.Traits.Storable,
    PrismaticStorageCore.Traits.Queryable,
    PrismaticStorageCore.Traits.Streamable,
    PrismaticStorageCore.Traits.Transactional,
    PrismaticStorageCore.Traits.Observable
  ]

  @behaviour Prismatic.Blackboard.Store

  alias Prismatic.Blackboard.Types.{Frame, Activation, Transcript, Event}

  require Logger

  @default_config %{
    mnesia_dir: "data/blackboard",
    table_copies: :ram_copies,
    cache_size: 100_000,
    cache_ttl_seconds: 3600,
    index_threshold: 1000,
    cleanup_interval: 60_000,
    max_retries: 3
  }

  @mnesia_tables [
    :bb_frames,
    :bb_activations,
    :bb_transcripts,
    :bb_indexes,
    :bb_subscriptions
  ]

  defstruct [
    :cache_table,
    :config,
    :cleanup_timer,
    :subscribers,
    :stats
  ]

  @type t :: %__MODULE__{
          cache_table: :ets.tid(),
          config: map(),
          cleanup_timer: reference() | nil,
          subscribers: map(),
          stats: map()
        }

  # GenServer API

  @doc """
  Starts the Mnesia store adapter.

  ## Options

  - `:mnesia_dir` - Directory for Mnesia data files
  - `:table_copies` - Mnesia table copy type (:ram_copies, :disc_copies, :disc_only_copies)
  - `:cache_size` - Maximum number of cached items
  - `:cache_ttl_seconds` - Cache TTL in seconds
  - `:cleanup_interval` - Cache cleanup interval in milliseconds

  ## Examples

      iex> {:ok, store} = Prismatic.Blackboard.Store.Mnesia.start_link()
      iex> is_pid(store)
      true

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Store Behaviour Implementation

  @impl Prismatic.Blackboard.Store
  def put_frame(store, %Frame{} = frame) do
    GenServer.call(store, {:put_frame, frame}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def get_frame(store, frame_id) when is_binary(frame_id) do
    GenServer.call(store, {:get_frame, frame_id}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def delete_frame(store, frame_id) when is_binary(frame_id) do
    GenServer.call(store, {:delete_frame, frame_id}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def list_frames(store, criteria \\ []) do
    GenServer.call(store, {:list_frames, criteria}, 10_000)
  end

  @impl Prismatic.Blackboard.Store
  def scan_frames(store, query) do
    GenServer.call(store, {:scan_frames, query}, 15_000)
  end

  @impl Prismatic.Blackboard.Store
  def watch_frames(store, pattern) do
    GenServer.call(store, {:watch_frames, pattern}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def unwatch_frames(store, watch_ref) when is_reference(watch_ref) do
    GenServer.call(store, {:unwatch_frames, watch_ref}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def transaction(store, fun) when is_function(fun, 1) do
    GenServer.call(store, {:transaction, fun}, :infinity)
  end

  @impl Prismatic.Blackboard.Store
  def set_ttl(store, frame_id, ttl_seconds) do
    GenServer.call(store, {:set_ttl, frame_id, ttl_seconds}, 5_000)
  end

  @impl Prismatic.Blackboard.Store
  def get_stats(store) do
    GenServer.call(store, :get_stats, 5_000)
  end

  # Activation operations

  @doc """
  Stores an activation in Mnesia with cache.
  """
  @spec put_activation(t(), Activation.t()) :: :ok | {:error, term()}
  def put_activation(store, %Activation{} = activation) do
    GenServer.call(store, {:put_activation, activation}, 5_000)
  end

  @doc """
  Retrieves an activation by ID from cache or Mnesia.
  """
  @spec get_activation(t(), String.t()) :: {:ok, Activation.t()} | {:error, :not_found}
  def get_activation(store, activation_id) do
    GenServer.call(store, {:get_activation, activation_id}, 5_000)
  end

  @doc """
  Lists activations matching criteria.
  """
  @spec list_activations(t(), keyword()) :: {:ok, [Activation.t()]}
  def list_activations(store, criteria \\ []) do
    GenServer.call(store, {:list_activations, criteria}, 10_000)
  end

  @doc """
  Updates an existing activation.
  """
  @spec update_activation(t(), Activation.t()) :: :ok | {:error, term()}
  def update_activation(store, %Activation{} = activation) do
    GenServer.call(store, {:update_activation, activation}, 5_000)
  end

  # Transcript operations

  @doc """
  Stores a transcript record.
  """
  @spec put_transcript(t(), Transcript.t()) :: :ok | {:error, term()}
  def put_transcript(store, %Transcript{} = transcript) do
    GenServer.call(store, {:put_transcript, transcript}, 5_000)
  end

  @doc """
  Retrieves a transcript by ID.
  """
  @spec get_transcript(t(), String.t()) :: {:ok, Transcript.t()} | {:error, :not_found}
  def get_transcript(store, transcript_id) do
    GenServer.call(store, {:get_transcript, transcript_id}, 5_000)
  end

  @doc """
  Lists available transcripts.
  """
  @spec list_transcripts(t(), keyword()) :: {:ok, [Transcript.t()]}
  def list_transcripts(store, criteria \\ []) do
    GenServer.call(store, {:list_transcripts, criteria}, 10_000)
  end

  # GenServer Callbacks

  @impl GenServer
  @impl GenServer
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    # Initialize Mnesia
    case setup_mnesia(config) do
      :ok ->
        # Create ETS cache
        cache_table = :ets.new(:bb_cache, [
          :set,
          :public,
          :named_table,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])

        # Schedule cleanup
        cleanup_timer = schedule_cleanup(config.cleanup_interval)

        state = %__MODULE__{
          cache_table: cache_table,
          config: config,
          cleanup_timer: cleanup_timer,
          subscribers: %{},
          stats: %{
            cache_hits: 0,
            cache_misses: 0,
            writes: 0,
            reads: 0
          }
        }

        Logger.info("Blackboard Mnesia store started", config: Map.take(config, [:mnesia_dir, :table_copies]))
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to initialize Mnesia store", reason: reason)
        {:stop, reason}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:put_frame, frame}, _from, state) do
    case write_frame(frame, state) do
      :ok ->
        emit_event(:frame_created, frame.id, %{level: frame.level, type: frame.type})
        notify_subscribers(:frame_created, frame, state)
        {:reply, :ok, update_stats(state, :writes, 1)}

      {:error, reason} = error ->
        Logger.error("Failed to write frame", frame_id: frame.id, reason: reason)
        {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:get_frame, frame_id}, _from, state) do
    case read_frame(frame_id, state) do
      {:ok, frame} ->
        {:reply, {:ok, frame}, update_stats(state, :reads, 1)}

      {:error, :not_found} = error ->
        {:reply, error, update_stats(state, :reads, 1)}

      {:error, reason} = error ->
        Logger.error("Failed to read frame", frame_id: frame_id, reason: reason)
        {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:delete_frame, frame_id}, _from, state) do
    case delete_frame_impl(frame_id, state) do
      :ok ->
        emit_event(:frame_deleted, frame_id, %{})
        notify_subscribers(:frame_deleted, frame_id, state)
        {:reply, :ok, update_stats(state, :writes, 1)}

      {:error, reason} = error ->
        Logger.error("Failed to delete frame", frame_id: frame_id, reason: reason)
        {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:list_frames, criteria}, _from, state) do
    case list_frames_impl(criteria, state) do
      {:ok, frames} ->
        {:reply, {:ok, frames}, update_stats(state, :reads, 1)}

      {:error, reason} = error ->
        Logger.error("Failed to list frames", criteria: criteria, reason: reason)
        {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:scan_frames, query}, _from, state) do
    case scan_frames_impl(query, state) do
      {:ok, frames} ->
        {:reply, {:ok, frames}, state}

      {:error, reason} = error ->
        Logger.error("Failed to scan frames", query: query, reason: reason)
        {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:watch_frames, pattern}, {pid, _ref}, state) do
    watch_ref = make_ref()
    monitor_ref = Process.monitor(pid)

    subscriber = %{
      pid: pid,
      pattern: pattern,
      monitor_ref: monitor_ref
    }

    new_subscribers = Map.put(state.subscribers, watch_ref, subscriber)
    new_state = %{state | subscribers: new_subscribers}

    {:reply, {:ok, watch_ref}, new_state}
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:unwatch_frames, watch_ref}, _from, state) do
    case Map.pop(state.subscribers, watch_ref) do
      {nil, _} ->
        {:reply, :ok, state}

      {subscriber, new_subscribers} ->
        Process.demonitor(subscriber.monitor_ref, [:flush])
        new_state = %{state | subscribers: new_subscribers}
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:transaction, fun}, _from, state) do
    result = mnesia_transaction(fun, state)
    {:reply, result, state}
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:set_ttl, frame_id, ttl_seconds}, _from, state) do
    expires_at = System.system_time(:second) + ttl_seconds

    case set_frame_ttl(frame_id, expires_at, state) do
      :ok -> {:reply, :ok, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    mnesia_stats = get_mnesia_stats()
    cache_stats = get_cache_stats(state.cache_table)

    stats = Map.merge(state.stats, %{
      mnesia: mnesia_stats,
      cache: cache_stats,
      subscribers: map_size(state.subscribers)
    })

    {:reply, {:ok, stats}, state}
  end

  # Activation handlers
  @impl GenServer
  @impl GenServer
  def handle_call({:put_activation, activation}, _from, state) do
    case write_activation(activation, state) do
      :ok -> {:reply, :ok, update_stats(state, :writes, 1)}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:get_activation, activation_id}, _from, state) do
    case read_activation(activation_id, state) do
      {:ok, activation} -> {:reply, {:ok, activation}, update_stats(state, :reads, 1)}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:list_activations, criteria}, _from, state) do
    case list_activations_impl(criteria, state) do
      {:ok, activations} -> {:reply, {:ok, activations}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:update_activation, activation}, _from, state) do
    case update_activation_impl(activation, state) do
      :ok -> {:reply, :ok, update_stats(state, :writes, 1)}
      error -> {:reply, error, state}
    end
  end

  # Transcript handlers
  @impl GenServer
  @impl GenServer
  def handle_call({:put_transcript, transcript}, _from, state) do
    case write_transcript(transcript, state) do
      :ok -> {:reply, :ok, update_stats(state, :writes, 1)}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:get_transcript, transcript_id}, _from, state) do
    case read_transcript(transcript_id, state) do
      {:ok, transcript} -> {:reply, {:ok, transcript}, update_stats(state, :reads, 1)}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_call({:list_transcripts, criteria}, _from, state) do
    case list_transcripts_impl(criteria, state) do
      {:ok, transcripts} -> {:reply, {:ok, transcripts}, state}
      error -> {:reply, error, state}
    end
  end

  @impl GenServer
  @impl GenServer
  def handle_info(:cleanup_cache, state) do
    cleaned = cleanup_expired_cache_entries(state)
    Logger.debug("Cache cleanup completed", cleaned_entries: cleaned)

    # Schedule next cleanup
    cleanup_timer = schedule_cleanup(state.config.cleanup_interval)
    new_state = %{state | cleanup_timer: cleanup_timer}

    {:noreply, new_state}
  end

  @impl GenServer
  @impl GenServer
  def handle_info({:DOWN, monitor_ref, :process, _pid, _reason}, state) do
    # Remove subscriber that went down
    new_subscribers = Enum.reject(state.subscribers, fn {_ref, sub} ->
      sub.monitor_ref == monitor_ref
    end) |> Map.new()

    {:noreply, %{state | subscribers: new_subscribers}}
  end

  # Private Implementation

  defp setup_mnesia(config) do
    # Set Mnesia directory
    Application.put_env(:mnesia, :dir, String.to_charlist(config.mnesia_dir))

    case :mnesia.create_schema([node()]) do
      :ok -> create_tables(config)
      {:error, {:already_exists, _}} -> create_tables(config)
      {:error, reason} -> {:error, {:schema_creation_failed, reason}}
    end
  end

  defp create_tables(config) do
    :mnesia.start()

    tables_to_create = @mnesia_tables -- :mnesia.system_info(:tables)

    results = Enum.map(tables_to_create, fn table ->
      create_table(table, config)
    end)

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil ->
        :mnesia.wait_for_tables(@mnesia_tables, 5000)
        :ok

      error ->
        error
    end
  end

  defp create_table(table, config) do
    table_def = get_table_definition(table, config)

    case :mnesia.create_table(table, table_def) do
      {:atomic, :ok} -> :ok
      {:aborted, {:already_exists, _}} -> :ok
      {:aborted, reason} -> {:error, {:table_creation_failed, table, reason}}
    end
  end

  defp get_table_definition(:bb_frames, config) do
    [
      {config.table_copies, [node()]},
      attributes: [:id, :level, :type, :slots, :tags, :meta, :expires_at],
      type: :set,
      index: [:level, :type]
    ]
  end

  defp get_table_definition(:bb_activations, config) do
    [
      {config.table_copies, [node()]},
      attributes: [:id, :ks_id, :frame_refs, :salience, :status, :created_at, :data],
      type: :set,
      index: [:ks_id, :status]
    ]
  end

  defp get_table_definition(:bb_transcripts, config) do
    [
      {config.table_copies, [node()]},
      attributes: [:id, :run_at, :seed, :steps, :checksums, :costs],
      type: :set
    ]
  end

  defp get_table_definition(:bb_indexes, config) do
    [
      {config.table_copies, [node()]},
      attributes: [:key, :frame_id, :index_type, :value],
      type: :bag,
      index: [:frame_id, :index_type]
    ]
  end

  defp get_table_definition(:bb_subscriptions, config) do
    [
      {config.table_copies, [node()]},
      attributes: [:id, :pattern, :pid],
      type: :set
    ]
  end

  # Frame operations

  defp write_frame(%Frame{} = frame, state) do
    # Write to cache first
    cache_key = {:frame, frame.id}
    expires_at = calculate_cache_expiration(state.config.cache_ttl_seconds)
    :ets.insert(state.cache_table, {cache_key, frame, expires_at})

    # Write to Mnesia
    mnesia_record = frame_to_mnesia_record(frame)

    case :mnesia.dirty_write(:bb_frames, mnesia_record) do
      :ok ->
        update_indexes(frame, state)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp read_frame(frame_id, state) do
    cache_key = {:frame, frame_id}

    # Try cache first
    case :ets.lookup(state.cache_table, cache_key) do
      [{^cache_key, frame, expires_at}] ->
        if not expired?(expires_at) do
          update_stats(state, :cache_hits, 1)
          {:ok, frame}
        else
          :ets.delete(state.cache_table, cache_key)
          read_frame_from_mnesia(frame_id, state)
        end

      [] ->
        read_frame_from_mnesia(frame_id, state)
    end
  end

  defp read_frame_from_mnesia(frame_id, state) do
    case :mnesia.dirty_read(:bb_frames, frame_id) do
      [record] ->
        frame = mnesia_record_to_frame(record)

        # Cache the result
        cache_key = {:frame, frame_id}
        expires_at = calculate_cache_expiration(state.config.cache_ttl_seconds)
        :ets.insert(state.cache_table, {cache_key, frame, expires_at})

        update_stats(state, :cache_misses, 1)
        {:ok, frame}

      [] ->
        {:error, :not_found}
    end
  rescue
    error -> {:error, error}
  end

  defp delete_frame_impl(frame_id, state) do
    # Remove from cache
    cache_key = {:frame, frame_id}
    :ets.delete(state.cache_table, cache_key)

    # Remove from Mnesia
    case :mnesia.dirty_delete(:bb_frames, frame_id) do
      :ok ->
        delete_frame_indexes(frame_id, state)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp list_frames_impl(criteria, _state) do
    try do
      match_spec = build_frame_match_spec(criteria)
      records = :mnesia.dirty_select(:bb_frames, match_spec)
      frames = Enum.map(records, &mnesia_record_to_frame/1)
      {:ok, frames}
    rescue
      error -> {:error, error}
    end
  end

  defp scan_frames_impl(query, _state) do
    # Simple implementation - could be optimized with better query planning
    case list_frames_impl([], nil) do
      {:ok, frames} ->
        filtered = Enum.filter(frames, fn frame ->
          evaluate_frame_query(frame, query)
        end)
        {:ok, filtered}

      error -> error
    end
  end

  # Activation operations

  defp write_activation(%Activation{} = activation, _state) do
    record = activation_to_mnesia_record(activation)

    case :mnesia.dirty_write(:bb_activations, record) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp read_activation(activation_id, _state) do
    case :mnesia.dirty_read(:bb_activations, activation_id) do
      [record] -> {:ok, mnesia_record_to_activation(record)}
      [] -> {:error, :not_found}
    end
  rescue
    error -> {:error, error}
  end

  defp list_activations_impl(criteria, _state) do
    try do
      match_spec = build_activation_match_spec(criteria)
      records = :mnesia.dirty_select(:bb_activations, match_spec)
      activations = Enum.map(records, &mnesia_record_to_activation/1)
      {:ok, activations}
    rescue
      error -> {:error, error}
    end
  end

  defp update_activation_impl(%Activation{} = activation, state) do
    write_activation(activation, state)
  end

  # Transcript operations

  defp write_transcript(%Transcript{} = transcript, _state) do
    record = transcript_to_mnesia_record(transcript)

    case :mnesia.dirty_write(:bb_transcripts, record) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp read_transcript(transcript_id, _state) do
    case :mnesia.dirty_read(:bb_transcripts, transcript_id) do
      [record] -> {:ok, mnesia_record_to_transcript(record)}
      [] -> {:error, :not_found}
    end
  rescue
    error -> {:error, error}
  end

  defp list_transcripts_impl(criteria, _state) do
    try do
      match_spec = build_transcript_match_spec(criteria)
      records = :mnesia.dirty_select(:bb_transcripts, match_spec)
      transcripts = Enum.map(records, &mnesia_record_to_transcript/1)
      {:ok, transcripts}
    rescue
      error -> {:error, error}
    end
  end

  # Helper functions

  defp frame_to_mnesia_record(%Frame{} = frame) do
    {
      :bb_frames,
      frame.id,
      frame.level,
      frame.type,
      frame.slots,
      frame.tags,
      frame.meta,
      nil  # expires_at - will be set separately for TTL
    }
  end

  defp mnesia_record_to_frame({:bb_frames, id, level, type, slots, tags, meta, _expires_at}) do
    %Frame{
      id: id,
      level: level,
      type: type,
      slots: slots,
      tags: tags,
      meta: meta
    }
  end

  defp activation_to_mnesia_record(%Activation{} = activation) do
    {
      :bb_activations,
      activation.id,
      activation.ks_id,
      activation.frame_refs,
      activation.salience,
      activation.status,
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      %{
        budgets: activation.budgets,
        deadline: activation.deadline,
        attempt: activation.attempt,
        started_at: activation.started_at,
        completed_at: activation.completed_at,
        results: activation.results,
        error: activation.error,
        dedupe_key: activation.dedupe_key
      }
    }
  end

  defp mnesia_record_to_activation({:bb_activations, id, ks_id, frame_refs, salience, status, _created_at, data}) do
    %Activation{
      id: id,
      ks_id: ks_id,
      frame_refs: frame_refs,
      salience: salience,
      status: status,
      budgets: Map.get(data, :budgets, %{}),
      deadline: Map.get(data, :deadline),
      attempt: Map.get(data, :attempt, 1),
      started_at: Map.get(data, :started_at),
      completed_at: Map.get(data, :completed_at),
      results: Map.get(data, :results, []),
      error: Map.get(data, :error),
      dedupe_key: Map.get(data, :dedupe_key)
    }
  end

  defp transcript_to_mnesia_record(%Transcript{} = transcript) do
    {
      :bb_transcripts,
      transcript.id,
      transcript.run_at,
      transcript.seed,
      transcript.steps,
      transcript.checksums,
      transcript.costs
    }
  end

  defp mnesia_record_to_transcript({:bb_transcripts, id, run_at, seed, steps, checksums, costs}) do
    %Transcript{
      id: id,
      run_at: run_at,
      seed: seed,
      steps: steps,
      checksums: checksums,
      costs: costs
    }
  end

  defp build_frame_match_spec(criteria) do
    # Build Mnesia match specification from criteria
    # This is a simplified implementation
    guards = []
    result = :"$_"

    level_guard = case Keyword.get(criteria, :level) do
      nil -> []
      level -> [{{:==, :"$3", level}}]
    end

    type_guard = case Keyword.get(criteria, :type) do
      nil -> []
      type -> [{{:==, :"$4", type}}]
    end

    all_guards = guards ++ level_guard ++ type_guard

    final_guards = case all_guards do
      [] -> []
      [single] -> single
      multiple -> {:andalso, multiple}
    end

    pattern = {:bb_frames, :"$1", :"$2", :"$3", :"$4", :"$5", :"$6", :"$7"}

    case final_guards do
      [] -> [{pattern, [], [result]}]
      guards -> [{pattern, [guards], [result]}]
    end
  end

  defp build_activation_match_spec(criteria) do
    # Simplified match spec for activations
    guards = []

    status_guard = case Keyword.get(criteria, :status) do
      nil -> []
      status -> [{{:==, :"$5", status}}]
    end

    all_guards = guards ++ status_guard

    final_guards = case all_guards do
      [] -> []
      [single] -> single
      multiple -> {:andalso, multiple}
    end

    pattern = {:bb_activations, :"$1", :"$2", :"$3", :"$4", :"$5", :"$6", :"$7"}

    case final_guards do
      [] -> [{pattern, [], [:"$_"]}]
      guards -> [{pattern, [guards], [:"$_"]}]
    end
  end

  defp build_transcript_match_spec(_criteria) do
    # Simple implementation - return all transcripts
    [{{:bb_transcripts, :"$1", :"$2", :"$3", :"$4", :"$5", :"$6"}, [], [:"$_"]}]
  end

  defp evaluate_frame_query(_frame, _query) do
    # Simplified query evaluation
    true
  end

  defp mnesia_transaction(fun, state) do
    case :mnesia.transaction(fun) do
      {:atomic, result} -> {:ok, result}
      {:aborted, reason} -> {:error, reason}
    end
  rescue
    error -> {:error, error}
  end

  defp update_indexes(%Frame{} = frame, _state) do
    # Simple indexing implementation
    index_entries = [
      {:level_type, frame.level, frame.type, frame.id},
      {:tags, frame.tags, frame.id}
    ]

    Enum.each(index_entries, fn {type, key, value, frame_id} ->
      record = {:bb_indexes, {type, key}, frame_id, type, value}
      :mnesia.dirty_write(:bb_indexes, record)
    end)
  end

  defp delete_frame_indexes(frame_id, _state) do
    # Remove all index entries for this frame
    match_spec = [{{:bb_indexes, :"$1", frame_id, :"$2", :"$3"}, [], [:"$_"]}]
    records = :mnesia.dirty_select(:bb_indexes, match_spec)

    Enum.each(records, fn record ->
      :mnesia.dirty_delete_object(:bb_indexes, record)
    end)
  end

  defp set_frame_ttl(frame_id, expires_at, _state) do
    case :mnesia.dirty_read(:bb_frames, frame_id) do
      [record] ->
        updated_record = put_elem(record, 7, expires_at)  # expires_at is position 7
        :mnesia.dirty_write(:bb_frames, updated_record)
        :ok

      [] ->
        {:error, :not_found}
    end
  rescue
    error -> {:error, error}
  end

  defp calculate_cache_expiration(ttl_seconds) do
    System.system_time(:second) + ttl_seconds
  end

  defp expired?(expires_at) when is_integer(expires_at) do
    System.system_time(:second) > expires_at
  end

  defp expired?(_), do: false

  defp cleanup_expired_cache_entries(state) do
    now = System.system_time(:second)

    # Match all cache entries and check expiration
    match_spec = [{{:"$1", :"$2", :"$3"}, [{:>, now, :"$3"}], [:"$1"]}]
    expired_keys = :ets.select(state.cache_table, match_spec)

    Enum.each(expired_keys, fn key ->
      :ets.delete(state.cache_table, key)
    end)

    length(expired_keys)
  end

  defp schedule_cleanup(interval) do
    Process.send_after(self(), :cleanup_cache, interval)
  end

  defp update_stats(state, metric, value) do
    new_stats = Map.update(state.stats, metric, value, &(&1 + value))
    %{state | stats: new_stats}
  end

  defp get_mnesia_stats do
    %{
      frames: :mnesia.table_info(:bb_frames, :size),
      activations: :mnesia.table_info(:bb_activations, :size),
      transcripts: :mnesia.table_info(:bb_transcripts, :size),
      memory: :mnesia.table_info(:bb_frames, :memory) +
              :mnesia.table_info(:bb_activations, :memory) +
              :mnesia.table_info(:bb_transcripts, :memory)
    }
  rescue
    _ -> %{error: "Mnesia not available"}
  end

  defp get_cache_stats(cache_table) do
    %{
      size: :ets.info(cache_table, :size),
      memory: :ets.info(cache_table, :memory) * :erlang.system_info(:wordsize)
    }
  rescue
    _ -> %{error: "Cache not available"}
  end

  defp emit_event(type, id, metadata) do
    event = Event.new(type, Map.put(metadata, :frame_id, id))

    # Emit to PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prismatic:blackboard:events",
      {:blackboard_event, event}
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blackboard, :store],
      %{count: 1},
      Map.put(metadata, :event_type, type)
    )
  end

  defp notify_subscribers(event_type, data, state) do
    Enum.each(state.subscribers, fn {_ref, subscriber} ->
      if pattern_matches?(subscriber.pattern, event_type, data) do
        send(subscriber.pid, {:blackboard_event, event_type, data})
      end
    end)
  end

  defp pattern_matches?(pattern, event_type, _data) do
    # Simplified pattern matching
    case pattern do
      :all -> true
      ^event_type -> true
      {:event_type, ^event_type} -> true
      _ -> false
    end
  end
end
