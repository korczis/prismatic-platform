defmodule PrismaticTracking.Storage.Manager do
  @moduledoc """
  Production storage manager for tracking detection system.

  Provides hybrid ETS + DETS persistence with:
  - Fast ETS-based reads (O(1) lookups)
  - Background DETS persistence for crash recovery
  - TTL-based record expiration
  - Secondary indexing by type
  - Batch store/retrieve operations
  - Automatic data retention cleanup
  - Comprehensive statistics and telemetry

  ## Architecture

      +-----------------------------------------------+
      |           Storage Manager (GenServer)          |
      |                                                |
      |  +------------+       +--------------------+   |
      |  | ETS Cache  |<----->| DETS Persistence   |   |
      |  | (Hot Data) |       | (Write-Behind)     |   |
      |  +------------+       +--------------------+   |
      |       ^                        |               |
      |       |                        v               |
      |  +------------+       +--------------------+   |
      |  | Type Index |       | TTL Cleanup        |   |
      |  | (ETS)      |       | (Periodic)         |   |
      |  +------------+       +--------------------+   |
      +-----------------------------------------------+

  ## Usage

      # Store with TTL and type tag
      :ok = Manager.store(:session_key, %{data: 1}, ttl: 60_000, type: :session)

      # Retrieve
      {:ok, value} = Manager.retrieve(:session_key)

      # Query by type
      {:ok, results} = Manager.query_by_type(:session)

      # Batch operations
      :ok = Manager.store_batch([{:k1, "v1"}, {:k2, "v2", [type: :batch]}])
      {:ok, results} = Manager.retrieve_batch([:k1, :k2])

  ## Persistence

  Data is persisted to DETS on a configurable interval (default 5s).
  On startup, all non-expired records are recovered from DETS automatically.
  On graceful shutdown, all dirty records are flushed to DETS.
  """

  use GenServer

  require Logger

  @type key :: term()
  @type value :: term()
  @type record_type :: atom()
  @type store_opts :: [ttl: non_neg_integer(), type: record_type(), metadata: map()]

  # Configuration
  @primary_table :tracking_storage
  @type_index_table :tracking_storage_type_index
  @default_ttl nil
  @max_records 100_000
  @persist_interval 5_000
  @cleanup_interval 30_000

  # --- Client API ---

  @doc """
  Start the storage manager.

  ## Options

    * `:persist_path` - Path for DETS persistence file (default: `priv/tracking_storage.dets`)
    * `:max_records` - Maximum number of records (default: #{@max_records})
    * `:persist_interval` - DETS write-behind interval in ms (default: #{@persist_interval})
    * `:cleanup_interval` - TTL cleanup interval in ms (default: #{@cleanup_interval})
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a value with the given key.

  ## Options

    * `:ttl` - Time-to-live in milliseconds (default: nil = no expiration)
    * `:type` - Type tag for secondary indexing (default: nil)
    * `:metadata` - Arbitrary metadata map (default: %{})

  ## Examples

      :ok = Manager.store(:my_key, "my_value")
      :ok = Manager.store(:session, %{data: 1}, ttl: 60_000, type: :session)
  """
  @spec store(key(), value(), store_opts()) :: :ok
  def store(key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:store, key, value, opts}, 15_000)
  end

  @doc """
  Retrieve a value by key.

  Returns `{:ok, value}` if found and not expired,
  `{:error, :not_found}` if missing,
  `{:error, :expired}` if TTL has elapsed.
  """
  @spec retrieve(key()) :: {:ok, value()} | {:error, :not_found | :expired}
  def retrieve(key) do
    GenServer.call(__MODULE__, {:retrieve, key}, 15_000)
  end

  @doc """
  Delete a value by key.
  """
  @spec delete(key()) :: :ok
  def delete(key) do
    GenServer.call(__MODULE__, {:delete, key}, 15_000)
  end

  @doc """
  Check if a key exists and is not expired.
  """
  @spec exists?(key()) :: boolean()
  def exists?(key) do
    case retrieve(key) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @doc """
  Update an existing key with a new value.

  Returns `{:error, :not_found}` if key does not exist or is expired.
  """
  @spec update(key(), value()) :: :ok | {:error, :not_found}
  def update(key, new_value) do
    GenServer.call(__MODULE__, {:update, key, new_value}, 15_000)
  end

  @doc """
  Query all records matching the given type tag.

  Returns `{:ok, [{key, value}, ...]}` for all matching, non-expired records.
  """
  @spec query_by_type(record_type()) :: {:ok, [{key(), value()}]}
  def query_by_type(type) do
    GenServer.call(__MODULE__, {:query_by_type, type}, 15_000)
  end

  @doc """
  Store multiple entries at once.

  Entries can be 2-tuples `{key, value}` or 3-tuples `{key, value, opts}`.
  """
  @spec store_batch([{key(), value()} | {key(), value(), store_opts()}]) :: :ok
  def store_batch(entries) when is_list(entries) do
    GenServer.call(__MODULE__, {:store_batch, entries}, 15_000)
  end

  @doc """
  Retrieve multiple keys at once.

  Returns `{:ok, %{key => value}}` for all found, non-expired keys.
  Missing or expired keys are omitted from the result map.
  """
  @spec retrieve_batch([key()]) :: {:ok, map()}
  def retrieve_batch(keys) when is_list(keys) do
    GenServer.call(__MODULE__, {:retrieve_batch, keys}, 15_000)
  end

  @doc """
  Get storage statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Force immediate cleanup of expired records.

  Returns `{:ok, count}` with the number of records cleaned.
  """
  @spec force_cleanup() :: {:ok, non_neg_integer()}
  def force_cleanup do
    GenServer.call(__MODULE__, :force_cleanup, 15_000)
  end

  @doc """
  Clear all stored data.
  """
  @spec clear_all() :: :ok
  def clear_all do
    GenServer.call(__MODULE__, :clear_all, 15_000)
  end

  @doc """
  Force immediate persistence of all dirty records to DETS.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush, 15_000)
  end

  @doc """
  Returns the configured maximum records limit.
  """
  @spec max_records() :: non_neg_integer()
  def max_records do
    @max_records
  end

  @doc """
  Export all non-expired records as a list of maps for backup.

  Each map contains `:key`, `:value`, `:type`, `:metadata`, `:inserted_at`, `:expires_at`.
  """
  @spec export() :: {:ok, [map()]}
  def export do
    GenServer.call(__MODULE__, :export, 15_000)
  end

  @doc """
  Import records from a previously exported backup.

  Returns `{:ok, count}` with number of records imported.
  """
  @spec import_records([map()]) :: {:ok, non_neg_integer()}
  def import_records(records) when is_list(records) do
    GenServer.call(__MODULE__, {:import_records, records}, 15_000)
  end

  # --- Server Callbacks ---

  @impl true
  def init(opts) do
    # Create or reuse primary ETS table
    primary_table = create_or_reuse_ets(@primary_table, [:set, :named_table, :public, {:read_concurrency, true}])

    # Create or reuse type index ETS table
    type_index = create_or_reuse_ets(@type_index_table, [:bag, :named_table, :public, {:read_concurrency, true}])

    # Open DETS for persistence
    persist_path = Keyword.get(opts, :persist_path, persistence_path())

    dets_ref = open_dets(persist_path)

    # Recover state from DETS
    recovered_count = recover_from_dets(dets_ref, primary_table, type_index)

    if recovered_count > 0 do
      Logger.info("[PrismaticTracking.Storage.Manager] Recovered #{recovered_count} records from persistent storage")
    end

    state = %{
      primary_table: primary_table,
      type_index: type_index,
      dets: dets_ref,
      dirty_keys: MapSet.new(),
      records_count: :ets.info(primary_table, :size),
      records_stored_total: recovered_count,
      records_deleted_total: 0,
      records_expired_total: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic tasks
    if dets_ref, do: schedule_persist()
    schedule_cleanup()

    Logger.info("[PrismaticTracking.Storage.Manager] Storage manager started")

    {:ok, state}
  end

  @impl true
  def handle_call({:store, key, value, opts}, _from, state) do
    now = System.monotonic_time(:millisecond)
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    type = Keyword.get(opts, :type)
    metadata = Keyword.get(opts, :metadata, %{})

    expires_at =
      case ttl do
        nil -> nil
        ms when is_integer(ms) and ms > 0 -> now + ms
      end

    record = %{
      key: key,
      value: value,
      type: type,
      metadata: metadata,
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: expires_at,
      ttl: ttl
    }

    # Remove old type index entry if key existed with different type
    remove_type_index_for_key(state.type_index, state.primary_table, key)

    # Insert into primary table
    :ets.insert(state.primary_table, {key, record})

    # Insert into type index if type provided
    if type do
      :ets.insert(state.type_index, {type, key})
    end

    # Mark dirty for persistence
    dirty_keys = MapSet.put(state.dirty_keys, key)

    emit_telemetry(:store, %{key: key, type: type})

    {:reply, :ok,
     %{
       state
       | dirty_keys: dirty_keys,
         records_count: :ets.info(state.primary_table, :size),
         records_stored_total: state.records_stored_total + 1
     }}
  end

  @impl true
  def handle_call({:retrieve, key}, _from, state) do
    result = do_retrieve(state.primary_table, key)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:delete, key}, _from, state) do
    # Remove type index entry
    remove_type_index_for_key(state.type_index, state.primary_table, key)

    # Delete from primary table
    :ets.delete(state.primary_table, key)

    # Delete from DETS if available
    if state.dets, do: :dets.delete(state.dets, key)

    dirty_keys = MapSet.delete(state.dirty_keys, key)

    emit_telemetry(:delete, %{key: key})

    {:reply, :ok,
     %{
       state
       | dirty_keys: dirty_keys,
         records_count: :ets.info(state.primary_table, :size),
         records_deleted_total: state.records_deleted_total + 1
     }}
  end

  @impl true
  def handle_call({:update, key, new_value}, _from, state) do
    case :ets.lookup(state.primary_table, key) do
      [{^key, record}] ->
        if expired?(record) do
          # Expired: clean up and return not found
          cleanup_expired_record(state, key, record)

          {:reply, {:error, :not_found},
           %{
             state
             | records_count: :ets.info(state.primary_table, :size),
               records_expired_total: state.records_expired_total + 1
           }}
        else
          updated_record = %{record | value: new_value}
          :ets.insert(state.primary_table, {key, updated_record})
          dirty_keys = MapSet.put(state.dirty_keys, key)

          emit_telemetry(:update, %{key: key})

          {:reply, :ok, %{state | dirty_keys: dirty_keys}}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:query_by_type, type}, _from, state) do
    # Look up keys from type index
    key_entries = :ets.lookup(state.type_index, type)

    results =
      key_entries
      |> Enum.map(fn {^type, key} -> key end)
      |> Enum.reduce([], fn key, acc ->
        case do_retrieve(state.primary_table, key) do
          {:ok, value} -> [{key, value} | acc]
          _ -> acc
        end
      end)
      |> Enum.reverse()

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call({:store_batch, entries}, _from, state) do
    now = System.monotonic_time(:millisecond)

    {new_dirty, stored_count} =
      Enum.reduce(entries, {state.dirty_keys, 0}, fn entry, {dirty, count} ->
        {key, value, opts} = normalize_batch_entry(entry)

        ttl = Keyword.get(opts, :ttl, @default_ttl)
        type = Keyword.get(opts, :type)
        metadata = Keyword.get(opts, :metadata, %{})

        expires_at =
          case ttl do
            nil -> nil
            ms when is_integer(ms) and ms > 0 -> now + ms
          end

        record = %{
          key: key,
          value: value,
          type: type,
          metadata: metadata,
          inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          expires_at: expires_at,
          ttl: ttl
        }

        remove_type_index_for_key(state.type_index, state.primary_table, key)
        :ets.insert(state.primary_table, {key, record})

        if type do
          :ets.insert(state.type_index, {type, key})
        end

        {MapSet.put(dirty, key), count + 1}
      end)

    emit_telemetry(:store_batch, %{count: stored_count})

    {:reply, :ok,
     %{
       state
       | dirty_keys: new_dirty,
         records_count: :ets.info(state.primary_table, :size),
         records_stored_total: state.records_stored_total + stored_count
     }}
  end

  @impl true
  def handle_call({:retrieve_batch, keys}, _from, state) do
    results =
      keys
      |> Enum.reduce(%{}, fn key, acc ->
        case do_retrieve(state.primary_table, key) do
          {:ok, value} -> Map.put(acc, key, value)
          _ -> acc
        end
      end)

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    memory_bytes = :ets.info(state.primary_table, :memory) * :erlang.system_info(:wordsize)
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    stats = %{
      records_count: :ets.info(state.primary_table, :size),
      records_stored_total: state.records_stored_total,
      records_deleted_total: state.records_deleted_total,
      records_expired_total: state.records_expired_total,
      memory_bytes: memory_bytes,
      uptime_seconds: uptime_seconds,
      started_at: state.started_at,
      dirty_count: MapSet.size(state.dirty_keys),
      persistence_enabled: state.dets != nil,
      max_records: @max_records
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:force_cleanup, _from, state) do
    {cleaned, new_expired_total} = do_cleanup(state)

    {:reply, {:ok, cleaned},
     %{state | records_count: :ets.info(state.primary_table, :size), records_expired_total: new_expired_total}}
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    :ets.delete_all_objects(state.primary_table)
    :ets.delete_all_objects(state.type_index)

    if state.dets do
      :dets.delete_all_objects(state.dets)
      :dets.sync(state.dets)
    end

    emit_telemetry(:clear_all, %{})

    {:reply, :ok, %{state | dirty_keys: MapSet.new(), records_count: 0}}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    new_state = persist_dirty_keys(state)
    {:reply, :ok, %{new_state | dirty_keys: MapSet.new()}}
  end

  @impl true
  def handle_call(:export, _from, state) do
    records =
      :ets.foldl(
        fn {_key, record}, acc ->
          if expired?(record) do
            acc
          else
            export_entry = %{
              key: record.key,
              value: record.value,
              type: record.type,
              metadata: record.metadata,
              inserted_at: record.inserted_at,
              expires_at: record.expires_at,
              ttl: record.ttl
            }

            [export_entry | acc]
          end
        end,
        [],
        state.primary_table
      )

    {:reply, {:ok, Enum.reverse(records)}, state}
  end

  @impl true
  def handle_call({:import_records, records}, _from, state) do
    now = System.monotonic_time(:millisecond)

    {dirty, count} =
      Enum.reduce(records, {state.dirty_keys, 0}, fn entry, {dirty_acc, count_acc} ->
        key = Map.fetch!(entry, :key)
        value = Map.fetch!(entry, :value)
        type = Map.get(entry, :type)
        metadata = Map.get(entry, :metadata, %{})
        ttl = Map.get(entry, :ttl)

        expires_at =
          case ttl do
            nil -> nil
            ms when is_integer(ms) and ms > 0 -> now + ms
            _ -> nil
          end

        record = %{
          key: key,
          value: value,
          type: type,
          metadata: metadata,
          inserted_at: Map.get(entry, :inserted_at, DateTime.utc_now() |> DateTime.truncate(:second)),
          expires_at: expires_at,
          ttl: ttl
        }

        remove_type_index_for_key(state.type_index, state.primary_table, key)
        :ets.insert(state.primary_table, {key, record})

        if type do
          :ets.insert(state.type_index, {type, key})
        end

        {MapSet.put(dirty_acc, key), count_acc + 1}
      end)

    emit_telemetry(:import, %{count: count})

    {:reply, {:ok, count},
     %{
       state
       | dirty_keys: dirty,
         records_count: :ets.info(state.primary_table, :size),
         records_stored_total: state.records_stored_total + count
     }}
  end

  @impl true
  def handle_info(:persist, state) do
    new_state = persist_dirty_keys(state)
    schedule_persist()
    {:noreply, %{new_state | dirty_keys: MapSet.new()}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    {cleaned, new_expired_total} = do_cleanup(state)

    if cleaned > 0 do
      Logger.debug("[PrismaticTracking.Storage.Manager] Cleaned #{cleaned} expired records")
    end

    schedule_cleanup()

    {:noreply,
     %{state | records_count: :ets.info(state.primary_table, :size), records_expired_total: new_expired_total}}
  end

  @impl true
  def terminate(_reason, state) do
    # Final flush on shutdown
    if state.dets do
      persist_dirty_keys(state)
      :dets.close(state.dets)
    end

    :ok
  end

  # --- Private Functions ---

  defp do_retrieve(table, key) do
    case :ets.lookup(table, key) do
      [{^key, record}] ->
        if expired?(record) do
          {:error, :expired}
        else
          {:ok, record.value}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp expired?(%{expires_at: nil}), do: false

  defp expired?(%{expires_at: expires_at}) do
    System.monotonic_time(:millisecond) > expires_at
  end

  defp remove_type_index_for_key(type_index, primary_table, key) do
    case :ets.lookup(primary_table, key) do
      [{^key, %{type: old_type}}] when old_type != nil ->
        :ets.delete_object(type_index, {old_type, key})

      _ ->
        :ok
    end
  end

  defp cleanup_expired_record(state, key, record) do
    if record.type do
      :ets.delete_object(state.type_index, {record.type, key})
    end

    :ets.delete(state.primary_table, key)

    if state.dets do
      :dets.delete(state.dets, key)
    end
  end

  defp do_cleanup(state) do
    now = System.monotonic_time(:millisecond)

    cleaned =
      :ets.foldl(
        fn {key, record}, count ->
          if record.expires_at != nil and now > record.expires_at do
            cleanup_expired_record(state, key, record)
            count + 1
          else
            count
          end
        end,
        0,
        state.primary_table
      )

    {cleaned, state.records_expired_total + cleaned}
  end

  defp normalize_batch_entry({key, value}), do: {key, value, []}
  defp normalize_batch_entry({key, value, opts}) when is_list(opts), do: {key, value, opts}

  defp persist_dirty_keys(state) do
    if state.dets && MapSet.size(state.dirty_keys) > 0 do
      for key <- state.dirty_keys do
        case :ets.lookup(state.primary_table, key) do
          [{^key, record}] ->
            # Persist with wall-clock expiration for DETS recovery
            dets_record = convert_to_dets_record(record)
            :dets.insert(state.dets, {key, dets_record})

          [] ->
            :dets.delete(state.dets, key)
        end
      end

      :dets.sync(state.dets)

      Logger.debug("[PrismaticTracking.Storage.Manager] Persisted #{MapSet.size(state.dirty_keys)} records to DETS")

      state
    else
      state
    end
  end

  defp convert_to_dets_record(record) do
    # Convert monotonic expires_at to wall-clock DateTime for DETS recovery
    dets_expires_at =
      case record.expires_at do
        nil ->
          nil

        mono_ms ->
          remaining_ms = max(0, mono_ms - System.monotonic_time(:millisecond))

          DateTime.utc_now()
          |> DateTime.add(remaining_ms, :millisecond)
          |> DateTime.truncate(:second)
      end

    %{record | expires_at: dets_expires_at}
  end

  defp recover_from_dets(nil, _ets_table, _type_index), do: 0

  defp recover_from_dets(dets, ets_table, type_index) do
    now = DateTime.utc_now()
    mono_now = System.monotonic_time(:millisecond)

    :dets.foldl(
      fn {key, record}, count ->
        # Check if wall-clock expiration has passed
        if dets_record_expired?(record, now) do
          count
        else
          # Convert wall-clock expires_at back to monotonic for ETS
          ets_record = convert_from_dets_record(record, mono_now, now)
          :ets.insert(ets_table, {key, ets_record})

          if record.type do
            :ets.insert(type_index, {record.type, key})
          end

          count + 1
        end
      end,
      0,
      dets
    )
  end

  defp dets_record_expired?(%{expires_at: nil}, _now), do: false

  defp dets_record_expired?(%{expires_at: %DateTime{} = expires_at}, now) do
    DateTime.after?(now, expires_at)
  end

  defp dets_record_expired?(_record, _now), do: false

  defp convert_from_dets_record(record, mono_now, wall_now) do
    new_expires_at =
      case record.expires_at do
        nil ->
          nil

        %DateTime{} = expires_at ->
          remaining_ms = DateTime.diff(expires_at, wall_now, :millisecond)

          if remaining_ms > 0 do
            mono_now + remaining_ms
          else
            # Already expired, but recovery filter should have caught this
            mono_now
          end

        other ->
          # Legacy format or unknown, treat as no expiration
          Logger.warning("[PrismaticTracking.Storage.Manager] Unknown expires_at format: #{inspect(other)}")
          nil
      end

    %{record | expires_at: new_expires_at}
  end

  defp create_or_reuse_ets(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, opts)

      _existing ->
        name
    end
  end

  defp open_dets(persist_path) do
    # Ensure directory exists
    dir = Path.dirname(persist_path)
    File.mkdir_p!(dir)

    case :dets.open_file(:tracking_storage_persist, file: String.to_charlist(persist_path), auto_save: 60_000) do
      {:ok, dets} ->
        dets

      {:error, reason} ->
        Logger.warning(
          "[PrismaticTracking.Storage.Manager] Could not open DETS at #{persist_path}: #{inspect(reason)}, running without persistence"
        )

        nil
    end
  end

  defp persistence_path do
    priv_dir =
      case :code.priv_dir(:prismatic_tracking) do
        {:error, _} -> Path.join([File.cwd!(), "priv"])
        dir -> List.to_string(dir)
      end

    Path.join(priv_dir, "tracking_storage.dets")
  end

  defp schedule_persist do
    Process.send_after(self(), :persist, @persist_interval)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_tracking, :storage, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
