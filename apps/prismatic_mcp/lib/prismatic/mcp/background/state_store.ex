defmodule Prismatic.MCP.Background.StateStore do
  @moduledoc """
  Persistent State Store for MCP coordination.

  Provides hybrid ETS + persistent storage with:
  - Fast ETS-based reads (O(1) lookups)
  - Background persistence to configured backend
  - Automatic state recovery on restart
  - Version-based conflict detection
  - TTL-based expiration

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │                    StateStore Engine                         │
      │                                                              │
      │  ┌────────────┐         ┌────────────────────────────────┐ │
      │  │ ETS Cache  │◀───────▶│ Background Persister           │ │
      │  │ (Hot Data) │         │ (Async Write-Behind)           │ │
      │  └────────────┘         └────────────────────────────────┘ │
      │        ▲                              │                     │
      │        │                              ▼                     │
      │  ┌────────────┐         ┌────────────────────────────────┐ │
      │  │ Read       │         │ Persistent Backend             │ │
      │  │ Operations │         │ (File/DETS/External)           │ │
      │  └────────────┘         └────────────────────────────────┘ │
      └─────────────────────────────────────────────────────────────┘

  ## Namespaces

  - `:context` - Shared context state
  - `:coordination` - Coordination session state
  - `:cache` - Cached computation results
  - `:config` - Configuration state

  ## Usage

      # Store a value
      :ok = StateStore.put(:context, "session:123", %{user: "test"})

      # Store with TTL (seconds)
      :ok = StateStore.put(:cache, "result:abc", result, ttl: 300)

      # Retrieve a value
      {:ok, value} = StateStore.get(:context, "session:123")

      # Update atomically
      {:ok, new_value} = StateStore.update(:context, "session:123", fn v ->
        Map.put(v, :count, v.count + 1)
      end)

      # Delete a value
      :ok = StateStore.delete(:context, "session:123")
  """

  use GenServer
  require Logger

  @type namespace :: :context | :coordination | :cache | :config
  @type key :: String.t()
  @type value :: term()
  @type version :: non_neg_integer()

  @table_name :mcp_state_store
  @persist_interval 5_000
  @cleanup_interval 60_000
  @default_ttl nil

  # Client API

  @doc """
  Starts the State Store.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a value in the specified namespace.

  ## Options

    * `:ttl` - Time-to-live in seconds (default: nil = no expiration)
    * `:version` - Expected version for optimistic locking

  ## Examples

      :ok = StateStore.put(:context, "session:123", %{user: "test"})
      :ok = StateStore.put(:cache, "result:abc", result, ttl: 300)
  """
  @spec put(namespace(), key(), value(), keyword()) :: :ok | {:error, :version_conflict}
  def put(namespace, key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:put, namespace, key, value, opts}, 30_000)
  end

  @doc """
  Retrieves a value from the specified namespace.

  Returns `{:ok, value}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get(namespace(), key()) :: {:ok, value()} | {:error, :not_found | :expired}
  def get(namespace, key) do
    # Direct ETS lookup for performance
    full_key = {namespace, key}

    case :ets.lookup(@table_name, full_key) do
      [{^full_key, entry}] ->
        if expired?(entry) do
          # Schedule async cleanup
          GenServer.cast(__MODULE__, {:cleanup_expired, full_key})
          {:error, :expired}
        else
          {:ok, entry.value}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets a value with metadata (version, timestamps).
  """
  @spec get_with_metadata(namespace(), key()) :: {:ok, map()} | {:error, :not_found}
  def get_with_metadata(namespace, key) do
    full_key = {namespace, key}

    case :ets.lookup(@table_name, full_key) do
      [{^full_key, entry}] ->
        if expired?(entry) do
          {:error, :expired}
        else
          {:ok, entry}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Updates a value atomically using the provided function.

  The function receives the current value and should return the new value.
  If the key doesn't exist, an error is returned.
  """
  @spec update(namespace(), key(), (value() -> value())) :: {:ok, value()} | {:error, term()}
  def update(namespace, key, update_fun) when is_function(update_fun, 1) do
    GenServer.call(__MODULE__, {:update, namespace, key, update_fun}, 30_000)
  end

  @doc """
  Deletes a value from the specified namespace.
  """
  @spec delete(namespace(), key()) :: :ok
  def delete(namespace, key) do
    GenServer.call(__MODULE__, {:delete, namespace, key}, 30_000)
  end

  @doc """
  Lists all keys in a namespace.
  """
  @spec list_keys(namespace()) :: [key()]
  def list_keys(namespace) do
    :ets.match(@table_name, {{namespace, :"$1"}, :_})
    |> List.flatten()
  end

  @doc """
  Returns statistics about the state store.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Forces immediate persistence of all dirty entries.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush, 60_000)
  end

  @doc """
  Clears all entries in a namespace.
  """
  @spec clear_namespace(namespace()) :: :ok
  def clear_namespace(namespace) do
    GenServer.call(__MODULE__, {:clear_namespace, namespace}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Create or reuse ETS table
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [
            :named_table,
            :public,
            :set,
            {:read_concurrency, true},
            {:write_concurrency, true}
          ])

        _existing ->
          @table_name
      end

    # Persistence backend configuration
    persist_path = Keyword.get(opts, :persist_path, "priv/mcp_state_store.dets")

    # Try to open DETS for persistence (optional)
    dets_table =
      case :dets.open_file(:mcp_state_persist,
             file: String.to_charlist(persist_path),
             auto_save: 60_000
           ) do
        {:ok, dets} ->
          # Recover state from DETS
          recover_from_dets(dets, table)
          dets

        {:error, reason} ->
          Logger.warning(
            "[MCP.StateStore] Could not open DETS: #{inspect(reason)}, running without persistence"
          )

          nil
      end

    state = %{
      table: table,
      dets: dets_table,
      dirty_keys: MapSet.new(),
      stats: %{
        gets: 0,
        puts: 0,
        updates: 0,
        deletes: 0,
        persisted: 0,
        recovered: 0
      }
    }

    # Schedule periodic persistence
    if dets_table, do: schedule_persist()
    schedule_cleanup()

    Logger.info("[MCP.StateStore] Started with table: #{@table_name}")

    {:ok, state}
  end

  @impl true
  def handle_call({:put, namespace, key, value, opts}, _from, state) do
    full_key = {namespace, key}
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    expected_version = Keyword.get(opts, :version)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check version if provided
    case :ets.lookup(@table_name, full_key) do
      [{^full_key, existing}]
      when expected_version != nil and existing.version != expected_version ->
        {:reply, {:error, :version_conflict}, state}

      existing_entries ->
        current_version =
          case existing_entries do
            [{^full_key, entry}] -> entry.version
            [] -> 0
          end

        entry = %{
          value: value,
          version: current_version + 1,
          created_at:
            case existing_entries do
              [{^full_key, e}] -> e.created_at
              [] -> now
            end,
          updated_at: now,
          expires_at: if(ttl, do: DateTime.add(now, ttl, :second), else: nil),
          namespace: namespace,
          key: key
        }

        :ets.insert(@table_name, {full_key, entry})

        # Mark as dirty for persistence
        updated_dirty = MapSet.put(state.dirty_keys, full_key)
        updated_stats = Map.update!(state.stats, :puts, &(&1 + 1))

        :telemetry.execute(
          [:mcp, :state_store, :put],
          %{version: entry.version},
          %{namespace: namespace, key: key}
        )

        {:reply, :ok, %{state | dirty_keys: updated_dirty, stats: updated_stats}}
    end
  end

  @impl true
  def handle_call({:update, namespace, key, update_fun}, _from, state) do
    full_key = {namespace, key}

    case :ets.lookup(@table_name, full_key) do
      [] ->
        {:reply, {:error, :not_found}, state}

      [{^full_key, entry}] ->
        if expired?(entry) do
          {:reply, {:error, :expired}, state}
        else
          try do
            new_value = update_fun.(entry.value)
            now = DateTime.utc_now() |> DateTime.truncate(:second)

            updated_entry = %{
              entry
              | value: new_value,
                version: entry.version + 1,
                updated_at: now
            }

            :ets.insert(@table_name, {full_key, updated_entry})

            updated_dirty = MapSet.put(state.dirty_keys, full_key)
            updated_stats = Map.update!(state.stats, :updates, &(&1 + 1))

            :telemetry.execute(
              [:mcp, :state_store, :update],
              %{version: updated_entry.version},
              %{namespace: namespace, key: key}
            )

            {:reply, {:ok, new_value}, %{state | dirty_keys: updated_dirty, stats: updated_stats}}
          rescue
            error ->
              {:reply, {:error, {:update_failed, error}}, state}
          end
        end
    end
  end

  @impl true
  def handle_call({:delete, namespace, key}, _from, state) do
    full_key = {namespace, key}

    :ets.delete(@table_name, full_key)

    # Also delete from DETS if available
    if state.dets do
      :dets.delete(state.dets, full_key)
    end

    updated_dirty = MapSet.delete(state.dirty_keys, full_key)
    updated_stats = Map.update!(state.stats, :deletes, &(&1 + 1))

    :telemetry.execute(
      [:mcp, :state_store, :delete],
      %{},
      %{namespace: namespace, key: key}
    )

    {:reply, :ok, %{state | dirty_keys: updated_dirty, stats: updated_stats}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    ets_size = :ets.info(@table_name, :size)

    namespace_counts =
      [:context, :coordination, :cache, :config]
      |> Enum.map(fn ns -> {ns, length(list_keys(ns))} end)
      |> Map.new()

    stats =
      Map.merge(state.stats, %{
        total_entries: ets_size,
        dirty_count: MapSet.size(state.dirty_keys),
        namespace_counts: namespace_counts,
        persistence_enabled: state.dets != nil
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    state = persist_dirty_keys(state)
    {:reply, :ok, %{state | dirty_keys: MapSet.new()}}
  end

  @impl true
  def handle_call({:clear_namespace, namespace}, _from, state) do
    keys = list_keys(namespace)

    for key <- keys do
      full_key = {namespace, key}
      :ets.delete(@table_name, full_key)

      if state.dets do
        :dets.delete(state.dets, full_key)
      end
    end

    updated_dirty =
      state.dirty_keys
      |> Enum.reject(fn {ns, _} -> ns == namespace end)
      |> MapSet.new()

    Logger.info("[MCP.StateStore] Cleared namespace :#{namespace} (#{length(keys)} entries)")

    {:reply, :ok, %{state | dirty_keys: updated_dirty}}
  end

  @impl true
  def handle_cast({:cleanup_expired, full_key}, state) do
    :ets.delete(@table_name, full_key)

    if state.dets do
      :dets.delete(state.dets, full_key)
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:persist, state) do
    state = persist_dirty_keys(state)
    schedule_persist()
    {:noreply, %{state | dirty_keys: MapSet.new()}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Clean up expired entries
    now = DateTime.utc_now()

    expired_count =
      :ets.foldl(
        fn {full_key, entry}, count ->
          if expired?(entry, now) do
            :ets.delete(@table_name, full_key)

            if state.dets do
              :dets.delete(state.dets, full_key)
            end

            count + 1
          else
            count
          end
        end,
        0,
        @table_name
      )

    if expired_count > 0 do
      Logger.debug("[MCP.StateStore] Cleaned up #{expired_count} expired entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Final persist on shutdown
    if state.dets do
      persist_dirty_keys(state)
      :dets.close(state.dets)
    end

    :ok
  end

  # Private Functions

  defp expired?(entry, now \\ DateTime.utc_now()) do
    case entry.expires_at do
      nil -> false
      expires_at -> DateTime.compare(now, expires_at) == :gt
    end
  end

  defp persist_dirty_keys(state) do
    if state.dets && MapSet.size(state.dirty_keys) > 0 do
      for full_key <- state.dirty_keys do
        case :ets.lookup(@table_name, full_key) do
          [{^full_key, entry}] ->
            :dets.insert(state.dets, {full_key, entry})

          [] ->
            :dets.delete(state.dets, full_key)
        end
      end

      :dets.sync(state.dets)

      updated_stats = Map.update!(state.stats, :persisted, &(&1 + MapSet.size(state.dirty_keys)))

      Logger.debug("[MCP.StateStore] Persisted #{MapSet.size(state.dirty_keys)} entries")

      %{state | stats: updated_stats}
    else
      state
    end
  end

  defp recover_from_dets(dets, ets_table) do
    count =
      :dets.foldl(
        fn {full_key, entry}, acc ->
          # Only recover non-expired entries
          unless expired?(entry) do
            :ets.insert(ets_table, {full_key, entry})
          end

          acc + 1
        end,
        0,
        dets
      )

    if count > 0 do
      Logger.info("[MCP.StateStore] Recovered #{count} entries from persistent storage")
    end
  end

  defp schedule_persist do
    Process.send_after(self(), :persist, @persist_interval)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
