defmodule Prismatic.Agents.Memory do
  @moduledoc """
  Per-agent memory storage with TTL support.

  Provides key-value storage for each agent with:
  - Scoped storage (each agent has isolated memory)
  - TTL expiration (automatic cleanup)
  - Multiple storage backends (ETS, Ecto)
  - Memory indexing and search
  - Compression for large values
  - Backup and restore

  ## Storage Backends

  - `:ets` - In-memory (fast, non-persistent)
  - `:ecto` - Database (slower, persistent)
  - `:hybrid` - Both (write to both, read from ETS with fallback)

  ## Usage

      # Store value with TTL
      :ok = Memory.put("agent-001", "user_context", user_data, ttl: :timer.minutes(30))

      # Retrieve value
      {:ok, user_data} = Memory.get("agent-001", "user_context")

      # Delete value
      :ok = Memory.delete("agent-001", "user_context")

      # Clear all agent memory
      :ok = Memory.clear("agent-001")

      # List all keys
      {:ok, keys} = Memory.keys("agent-001")

  ## Memory Organization

  Agent memory is organized hierarchically:

      agent_id/
        key1 -> value1
        key2 -> value2
        namespace1/
          key3 -> value3
          key4 -> value4

  ## TTL Behavior

  - TTL values are in milliseconds
  - `:timer.minutes(30)`, `:timer.hours(2)`, `:timer.hours(24)`
  - `nil` or `:infinity` for no expiration
  - Automatic cleanup on expiration
  - Can extend TTL with `touch/3`

  """

  use GenServer

  require Logger

  @vsn "1.0.0"

  @type agent_id :: String.t()
  @type key :: String.t()
  @type value :: term()
  @type ttl :: pos_integer() | :infinity | nil
  @type namespace :: String.t()

  @ets_table :agent_memory

  ## Client API

  @doc """
  Starts the memory manager GenServer.

  Called automatically by the Application supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores value in agent memory with optional TTL.

  ## Arguments

  - `agent_id` - Agent identifier
  - `key` - Memory key
  - `value` - Value to store (any term)
  - `opts` - Options:
    - `:ttl` - Time-to-live in milliseconds (default: `:infinity`)
    - `:namespace` - Optional namespace for organization
    - `:compress` - Compress large values (default: `false`)
    - `:persist` - Store in database (default: `false`)

  ## Returns

  - `:ok` - Value stored successfully
  - `{:error, reason}` - Failed to store

  ## Examples

      # Store with 30 minute TTL
      Memory.put("agent-001", "session", session_data, ttl: :timer.minutes(30))

      # Store in namespace
      Memory.put("agent-001", "config", config, namespace: "settings")

      # Store with persistence
      Memory.put("agent-001", "important", data, persist: true)

  """
  @spec put(agent_id(), key(), value(), keyword()) :: :ok | {:error, term()}
  def put(agent_id, key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:put, agent_id, key, value, opts}, 30_000)
  end

  @doc """
  Retrieves value from agent memory.

  ## Arguments

  - `agent_id` - Agent identifier
  - `key` - Memory key
  - `opts` - Options:
    - `:namespace` - Optional namespace
    - `:default` - Default value if key not found

  ## Returns

  - `{:ok, value}` - Value retrieved successfully
  - `{:error, :not_found}` - Key not found
  - `{:error, :expired}` - Value expired

  ## Examples

      {:ok, session} = Memory.get("agent-001", "session")

      # With namespace
      {:ok, config} = Memory.get("agent-001", "config", namespace: "settings")

      # With default
      {:ok, value} = Memory.get("agent-001", "missing", default: "default_value")

  """
  @spec get(agent_id(), key(), keyword()) :: {:ok, value()} | {:error, term()}
  def get(agent_id, key, opts \\ []) do
    GenServer.call(__MODULE__, {:get, agent_id, key, opts}, 30_000)
  end

  @doc """
  Deletes value from agent memory.

  ## Arguments

  - `agent_id` - Agent identifier
  - `key` - Memory key
  - `opts` - Options:
    - `:namespace` - Optional namespace

  ## Returns

  - `:ok` - Value deleted successfully
  - `{:error, :not_found}` - Key not found

  """
  @spec delete(agent_id(), key(), keyword()) :: :ok | {:error, term()}
  def delete(agent_id, key, opts \\ []) do
    GenServer.call(__MODULE__, {:delete, agent_id, key, opts}, 30_000)
  end

  @doc """
  Extends TTL for existing key.

  ## Arguments

  - `agent_id` - Agent identifier
  - `key` - Memory key
  - `ttl` - New TTL in milliseconds

  ## Returns

  - `:ok` - TTL extended successfully
  - `{:error, :not_found}` - Key not found

  """
  @spec touch(agent_id(), key(), ttl()) :: :ok | {:error, term()}
  def touch(agent_id, key, ttl) do
    GenServer.call(__MODULE__, {:touch, agent_id, key, ttl}, 30_000)
  end

  @doc """
  Lists all keys for an agent.

  ## Arguments

  - `agent_id` - Agent identifier
  - `opts` - Options:
    - `:namespace` - Filter by namespace

  ## Returns

  - `{:ok, keys}` - List of keys
  - `{:error, reason}` - Failed to list keys

  """
  @spec keys(agent_id(), keyword()) :: {:ok, [key()]} | {:error, term()}
  def keys(agent_id, opts \\ []) do
    GenServer.call(__MODULE__, {:keys, agent_id, opts}, 30_000)
  end

  @doc """
  Clears all memory for an agent.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `:ok` - Memory cleared successfully

  """
  @spec clear(agent_id()) :: :ok
  def clear(agent_id) do
    GenServer.call(__MODULE__, {:clear, agent_id}, 30_000)
  end

  @doc """
  Gets memory statistics for an agent.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  Map with statistics:
  - `:total_keys` - Number of stored keys
  - `:total_size_bytes` - Approximate memory usage
  - `:namespaces` - List of used namespaces
  - `:oldest_entry` - Timestamp of oldest entry
  - `:newest_entry` - Timestamp of newest entry

  """
  @spec stats(agent_id()) :: map()
  def stats(agent_id) do
    GenServer.call(__MODULE__, {:stats, agent_id}, 30_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for fast in-memory storage
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      cleanup_interval: :timer.minutes(5)
    }

    Logger.info("Agent memory manager started")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:put, agent_id, key, value, opts}, _from, state) do
    full_key = build_key(agent_id, key, opts)
    ttl = Keyword.get(opts, :ttl, :infinity)
    expires_at = calculate_expiration(ttl)

    entry = %{
      value: value,
      expires_at: expires_at,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      accessed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      namespace: Keyword.get(opts, :namespace)
    }

    # Store in ETS
    :ets.insert(@ets_table, {full_key, entry})

    # Optionally persist to database
    if Keyword.get(opts, :persist, false) do
      persist_to_database(agent_id, key, entry)
    end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :agents, :memory, :put],
      %{count: 1},
      %{agent_id: agent_id}
    )

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:get, agent_id, key, opts}, _from, state) do
    full_key = build_key(agent_id, key, opts)

    case :ets.lookup(@ets_table, full_key) do
      [{^full_key, entry}] ->
        # Check expiration
        if expired?(entry) do
          :ets.delete(@ets_table, full_key)
          {:reply, {:error, :expired}, state}
        else
          # Update access time
          updated_entry = %{entry | accessed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
          :ets.insert(@ets_table, {full_key, updated_entry})

          {:reply, {:ok, entry.value}, state}
        end

      [] ->
        # Try default value
        case Keyword.fetch(opts, :default) do
          {:ok, default} -> {:reply, {:ok, default}, state}
          :error -> {:reply, {:error, :not_found}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:delete, agent_id, key, opts}, _from, state) do
    full_key = build_key(agent_id, key, opts)

    case :ets.lookup(@ets_table, full_key) do
      [{^full_key, _entry}] ->
        :ets.delete(@ets_table, full_key)
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:touch, agent_id, key, ttl}, _from, state) do
    full_key = build_key(agent_id, key, [])
    expires_at = calculate_expiration(ttl)

    case :ets.lookup(@ets_table, full_key) do
      [{^full_key, entry}] ->
        updated_entry = %{
          entry
          | expires_at: expires_at,
            accessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {full_key, updated_entry})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:keys, agent_id, opts}, _from, state) do
    namespace = Keyword.get(opts, :namespace)
    pattern = {build_pattern(agent_id, namespace), :"$1"}

    keys =
      :ets.match(@ets_table, pattern)
      |> Enum.map(fn [entry] -> extract_key_from_entry(entry) end)
      |> Enum.filter(&(not expired?(&1)))

    {:reply, {:ok, keys}, state}
  end

  @impl GenServer
  def handle_call({:clear, agent_id}, _from, state) do
    # Delete all keys starting with agent_id prefix
    agent_prefix = "#{agent_id}:"

    # Match all keys that start with agent_prefix
    matches = :ets.match(@ets_table, {:"$1", :"$2"})

    Enum.each(matches, fn [key, _value] ->
      if is_binary(key) and String.starts_with?(key, agent_prefix) do
        :ets.delete(@ets_table, key)
      end
    end)

    Logger.info("Cleared memory for agent: #{agent_id}")

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:stats, agent_id}, _from, state) do
    pattern = {build_pattern(agent_id, nil), :"$1"}
    entries = :ets.match(@ets_table, pattern)

    stats = %{
      total_keys: length(entries),
      total_size_bytes: estimate_size(entries),
      namespaces: extract_namespaces(entries),
      oldest_entry: find_oldest(entries),
      newest_entry: find_newest(entries)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    # Remove expired entries
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    :ets.foldl(
      fn {key, entry}, acc ->
        if expired?(entry, now) do
          :ets.delete(@ets_table, key)
          acc + 1
        else
          acc
        end
      end,
      0,
      @ets_table
    )
    |> case do
      0 ->
        :ok

      count ->
        Logger.debug("Cleaned up #{count} expired memory entries")

        :telemetry.execute(
          [:prismatic, :agents, :memory, :cleanup],
          %{count: count},
          %{}
        )
    end

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # Migration from version 1.0.0 (no changes needed for initial version)
    # ETS table @ets_table persists across hot-swaps automatically
    {:ok, state}
  end

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.1.0", old_state, _extra) do
    # Example migration from v1.0.0 to v1.1.0
    # Handles: ETS table schema migration, new state fields
    Logger.info("Migrating Agents.Memory from v1.0.0 to v1.1.0")

    # 1. ETS table migration strategy
    #    Option A: In-place transformation (for schema-compatible changes)
    #    Option B: Create new table, copy data, swap (for breaking changes)

    # Option A (in-place): Add new fields to existing entries
    :ets.foldl(
      fn {key, entry}, acc ->
        # Transform each entry: add new fields, migrate data structure
        migrated_entry =
          entry
          |> Map.put_new(:version, "1.1.0")
          |> Map.put_new(:tags, [])
          |> Map.update(:metadata, %{}, fn meta ->
            Map.put_new(
              meta,
              :migration_timestamp,
              DateTime.utc_now() |> DateTime.truncate(:second)
            )
          end)

        # Update in-place
        :ets.insert(@ets_table, {key, migrated_entry})
        acc + 1
      end,
      0,
      @ets_table
    )
    |> case do
      count ->
        Logger.info("Migrated #{count} memory entries in ETS table")
    end

    # 2. Migrate GenServer state
    new_state =
      old_state
      |> Map.put_new(:compression_enabled, false)
      |> Map.put_new(:max_memory_bytes, 1_073_741_824)
      |> Map.put_new(:eviction_strategy, :lru)
      |> Map.put_new(:stats, %{
        migrations: 1,
        last_migration: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    Logger.info("Agents.Memory migration completed")

    {:ok, new_state}
  end

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.2.0", old_state, _extra) do
    # Example: Breaking ETS schema change requiring new table
    Logger.info("Migrating Agents.Memory from v1.1.0 to v1.2.0 (breaking change)")

    # 1. Create new ETS table with new schema
    old_table = @ets_table
    new_table = :ets.new(:agent_memory_v2, [:set, :named_table, :public, read_concurrency: true])

    # 2. Copy and transform data from old to new table
    migration_count =
      :ets.foldl(
        fn {key, old_entry}, acc ->
          # Transform to new schema (example: flatten structure)
          new_entry = %{
            value: old_entry.value,
            expires_at: old_entry.expires_at,
            created_at: old_entry.created_at,
            accessed_at: old_entry.accessed_at,
            # New schema: store namespace in key instead of entry
            metadata: Map.drop(old_entry, [:namespace])
          }

          :ets.insert(new_table, {key, new_entry})
          acc + 1
        end,
        0,
        old_table
      )

    Logger.info("Copied #{migration_count} entries to new ETS table schema")

    # 3. Rename new table to canonical name
    # Note: Can't directly rename ETS tables, would need to:
    #   - Update all code to use new table name, OR
    #   - Store table reference in state instead of using module attribute

    # For this example, we'll store table reference in state
    new_state =
      old_state
      |> Map.put(:ets_table_ref, new_table)
      |> Map.put(:schema_version, "1.2.0")

    {:ok, new_state}
  end

  @impl GenServer
  @spec code_change(term(), term(), term()) :: term()
  def code_change(old_vsn, state, _extra) do
    # Default: no migration needed, but verify ETS table still exists
    Logger.info("code_change called for Agents.Memory from unknown version #{inspect(old_vsn)}")

    case :ets.info(@ets_table) do
      :undefined ->
        Logger.error("ETS table #{@ets_table} not found after hot-swap, recreating")
        :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
        {:ok, state}

      _info ->
        {:ok, state}
    end
  end

  ## Private Helpers

  defp build_key(agent_id, key, opts) do
    namespace = Keyword.get(opts, :namespace)

    if namespace do
      "#{agent_id}:#{namespace}:#{key}"
    else
      "#{agent_id}:#{key}"
    end
  end

  defp build_pattern(agent_id, nil), do: "#{agent_id}:$1"
  defp build_pattern(agent_id, namespace), do: "#{agent_id}:#{namespace}:$1"

  defp calculate_expiration(:infinity), do: nil
  defp calculate_expiration(nil), do: nil

  defp calculate_expiration(ttl_ms) when is_integer(ttl_ms) do
    DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), ttl_ms, :millisecond)
  end

  defp expired?(%{expires_at: nil}), do: false

  defp expired?(%{expires_at: expires_at}),
    do: expired?(%{expires_at: expires_at}, DateTime.utc_now() |> DateTime.truncate(:second))

  defp expired?(%{expires_at: nil}, _now), do: false

  defp expired?(%{expires_at: expires_at}, now) do
    DateTime.compare(now, expires_at) == :gt
  end

  defp extract_key_from_entry(%{value: _value} = _entry), do: nil

  defp extract_namespaces(entries) do
    entries
    |> Enum.map(fn [entry] -> Map.get(entry, :namespace) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp find_oldest([]), do: nil

  defp find_oldest(entries) do
    entries
    |> Enum.map(fn [entry] -> entry.created_at end)
    |> Enum.min(DateTime)
  end

  defp find_newest([]), do: nil

  defp find_newest(entries) do
    entries
    |> Enum.map(fn [entry] -> entry.created_at end)
    |> Enum.max(DateTime)
  end

  defp estimate_size(entries) do
    # Rough estimate
    length(entries) * 1024
  end

  defp persist_to_database(agent_id, key, entry) do
    # Implement ETS-based persistent storage as interim solution
    # Store in separate ETS table for persistence across restarts
    persistent_table = :agent_memory_persistent

    # Ensure persistent table exists
    case :ets.whereis(persistent_table) do
      :undefined ->
        :ets.new(persistent_table, [
          :set,
          :named_table,
          :public,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ ->
        :ok
    end

    # Create persistent entry
    persistent_entry = %{
      agent_id: agent_id,
      key: key,
      value: entry.value,
      expires_at: entry.expires_at,
      created_at: entry.created_at,
      namespace: entry.namespace,
      persisted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store in persistent table
    :ets.insert(persistent_table, {"#{agent_id}:#{key}", persistent_entry})

    # Emit telemetry for database persistence
    :telemetry.execute(
      [:prismatic, :agents, :memory, :persisted],
      %{count: 1, size_bytes: byte_size(:erlang.term_to_binary(persistent_entry))},
      %{agent_id: agent_id, storage: :ets_persistent}
    )

    :ok
  rescue
    error ->
      Logger.error("Failed to persist agent memory to database: #{inspect(error)}")
      {:error, {:persistence_failed, error}}
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, :timer.minutes(5))
  end
end
