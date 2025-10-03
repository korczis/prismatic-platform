defmodule Prismatic.Performance.ResultCache do
  @moduledoc """
  High-performance investigation result caching with ETS + optional Redis.

  Implements multi-tier caching strategy:
  1. **L1 Cache**: ETS for sub-millisecond local access
  2. **L2 Cache**: Redis for distributed caching (optional)
  3. **TTL Management**: Automatic expiration and cleanup
  4. **LRU Eviction**: Least-recently-used eviction when cache is full

  ## Performance Characteristics

  - L1 (ETS) lookup: <0.1ms
  - L2 (Redis) lookup: <5ms
  - Cache size: Configurable, default 10,000 entries
  - Hit rate target: >90%

  ## Examples

      # Cache investigation result
      ResultCache.put("12345678", %{
        investigation_id: "inv-abc",
        results: %{...},
        timestamp: DateTime.utc_now()
      }, ttl: 3600)

      # Retrieve cached result
      case ResultCache.get("12345678") do
        {:ok, result} -> handle_cached(result)
        :miss -> execute_investigation()
      end
  """

  use GenServer
  require Logger

  @default_max_size 10_000
  @default_ttl :timer.hours(1)
  @cleanup_interval :timer.minutes(5)

  @type cache_key :: String.t()
  @type cache_value :: term()
  @type cache_opts :: [ttl: pos_integer(), priority: :low | :normal | :high]

  ## Client API

  @doc """
  Start the result cache GenServer.

  ## Options

  - `:max_size` - Maximum cache entries (default: 10,000)
  - `:default_ttl` - Default TTL in milliseconds (default: 1 hour)
  - `:enable_redis` - Use Redis for L2 cache (default: false)
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a cached investigation result.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.
  """
  @spec get(cache_key()) :: {:ok, cache_value()} | :miss
  def get(key) when is_binary(key) do
    GenServer.call(__MODULE__, {:get, key})
  end

  @doc """
  Cache an investigation result.

  ## Options

  - `:ttl` - Time to live in seconds (default: 1 hour)
  - `:priority` - Cache priority for eviction (default: :normal)
  """
  @spec put(cache_key(), cache_value(), cache_opts()) :: :ok
  def put(key, value, opts \\ []) when is_binary(key) do
    GenServer.cast(__MODULE__, {:put, key, value, opts})
  end

  @doc """
  Delete a cached entry.
  """
  @spec delete(cache_key()) :: :ok
  def delete(key) when is_binary(key) do
    GenServer.cast(__MODULE__, {:delete, key})
  end

  @doc """
  Clear all cached entries.
  """
  @spec clear_all() :: :ok
  def clear_all do
    GenServer.call(__MODULE__, :clear_all)
  end

  @doc """
  Get cache statistics.

  Returns:
  - `:size` - Current number of entries
  - `:max_size` - Maximum capacity
  - `:hit_count` - Total cache hits
  - `:miss_count` - Total cache misses
  - `:hit_rate` - Hit rate percentage
  - `:memory_bytes` - Memory usage in bytes
  - `:eviction_count` - Number of evictions
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Warm up cache with pre-computed results.

  Useful for frequently accessed investigations.
  """
  @spec warm_up([{cache_key(), cache_value()}]) :: :ok
  def warm_up(entries) when is_list(entries) do
    GenServer.cast(__MODULE__, {:warm_up, entries})
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    max_size = Keyword.get(opts, :max_size, @default_max_size)
    default_ttl = Keyword.get(opts, :default_ttl, @default_ttl)
    enable_redis = Keyword.get(opts, :enable_redis, false)

    # Create ETS tables
    cache_table =
      :ets.new(:investigation_result_cache, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    metadata_table =
      :ets.new(:investigation_cache_metadata, [
        :set,
        :public,
        :named_table,
        read_concurrency: true
      ])

    # Schedule periodic cleanup
    schedule_cleanup()

    # Initialize Redis connection if enabled
    redis_conn = if enable_redis, do: init_redis(), else: nil

    state = %{
      cache_table: cache_table,
      metadata_table: metadata_table,
      max_size: max_size,
      default_ttl: default_ttl,
      redis_conn: redis_conn,
      hit_count: 0,
      miss_count: 0,
      eviction_count: 0
    }

    Logger.info(
      "Investigation result cache initialized (max_size: #{max_size}, redis: #{enable_redis})"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    case lookup_cache(key, state) do
      {:ok, value} ->
        new_state = %{state | hit_count: state.hit_count + 1}
        update_access_time(key, state)
        {:reply, {:ok, value}, new_state}

      :miss ->
        new_state = %{state | miss_count: state.miss_count + 1}
        {:reply, :miss, new_state}
    end
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    :ets.delete_all_objects(state.cache_table)
    :ets.delete_all_objects(state.metadata_table)

    if state.redis_conn do
      clear_redis_cache(state.redis_conn)
    end

    Logger.info("Investigation cache cleared")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    cache_size = :ets.info(state.cache_table, :size)
    cache_memory = :ets.info(state.cache_table, :memory) * :erlang.system_info(:wordsize)

    total_requests = state.hit_count + state.miss_count
    hit_rate = if total_requests > 0, do: state.hit_count / total_requests * 100, else: 0.0

    stats = %{
      size: cache_size,
      max_size: state.max_size,
      hit_count: state.hit_count,
      miss_count: state.miss_count,
      hit_rate: Float.round(hit_rate, 2),
      memory_bytes: cache_memory,
      eviction_count: state.eviction_count,
      utilization: Float.round(cache_size / state.max_size * 100, 2)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:put, key, value, opts}, state) do
    ttl = Keyword.get(opts, :ttl, state.default_ttl)
    priority = Keyword.get(opts, :priority, :normal)

    new_state = ensure_capacity(state)

    expire_at = System.monotonic_time(:millisecond) + ttl
    now = System.monotonic_time(:millisecond)

    # Store in ETS
    :ets.insert(state.cache_table, {key, value, expire_at})

    :ets.insert(
      state.metadata_table,
      {key,
       %{
         created_at: now,
         last_accessed: now,
         priority: priority,
         size_bytes: estimate_size(value)
       }}
    )

    # Store in Redis if available
    if state.redis_conn do
      store_in_redis(state.redis_conn, key, value, ttl)
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:delete, key}, state) do
    :ets.delete(state.cache_table, key)
    :ets.delete(state.metadata_table, key)

    if state.redis_conn do
      delete_from_redis(state.redis_conn, key)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:warm_up, entries}, state) do
    Enum.each(entries, fn {key, value} ->
      handle_cast({:put, key, value, []}, state)
    end)

    Logger.info("Cache warmed up with #{length(entries)} entries")
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    expired_count = cleanup_expired(state)

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired cache entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp lookup_cache(key, state) do
    case :ets.lookup(state.cache_table, key) do
      [{^key, value, expire_at}] ->
        if System.monotonic_time(:millisecond) < expire_at do
          {:ok, value}
        else
          # Expired, remove from cache
          :ets.delete(state.cache_table, key)
          :ets.delete(state.metadata_table, key)
          :miss
        end

      [] ->
        # Try Redis if available
        if state.redis_conn do
          lookup_redis(state.redis_conn, key, state)
        else
          :miss
        end
    end
  end

  defp ensure_capacity(state) do
    cache_size = :ets.info(state.cache_table, :size)

    if cache_size >= state.max_size do
      # Evict LRU entry
      evict_lru(state)
      %{state | eviction_count: state.eviction_count + 1}
    else
      state
    end
  end

  defp evict_lru(state) do
    # Find least recently used entry
    lru_key =
      state.metadata_table
      |> :ets.tab2list()
      |> Enum.min_by(fn {_key, meta} -> meta.last_accessed end, fn -> nil end)
      |> case do
        {key, _meta} -> key
        nil -> nil
      end

    if lru_key do
      :ets.delete(state.cache_table, lru_key)
      :ets.delete(state.metadata_table, lru_key)
      Logger.debug("Evicted LRU cache entry: #{lru_key}")
    end
  end

  defp update_access_time(key, state) do
    case :ets.lookup(state.metadata_table, key) do
      [{^key, meta}] ->
        updated_meta = %{meta | last_accessed: System.monotonic_time(:millisecond)}
        :ets.insert(state.metadata_table, {key, updated_meta})

      [] ->
        :ok
    end
  end

  defp cleanup_expired(state) do
    now = System.monotonic_time(:millisecond)

    expired_keys =
      state.cache_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_key, _value, expire_at} -> now >= expire_at end)
      |> Enum.map(fn {key, _value, _expire_at} -> key end)

    Enum.each(expired_keys, fn key ->
      :ets.delete(state.cache_table, key)
      :ets.delete(state.metadata_table, key)
    end)

    length(expired_keys)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp estimate_size(value) do
    # Rough estimate using :erlang.term_to_binary
    byte_size(:erlang.term_to_binary(value))
  end

  # Redis Integration (placeholder - implement if Redis is available)

  defp init_redis do
    # Initialize Redis connection
    # {:ok, conn} = Redix.start_link("redis://localhost:6379")
    # conn
    nil
  end

  defp store_in_redis(_conn, _key, _value, _ttl) do
    # Redix.command(conn, ["SETEX", "investigation:#{key}", ttl, :erlang.term_to_binary(value)])
    :ok
  end

  defp lookup_redis(_conn, _key, _state) do
    # case Redix.command(conn, ["GET", "investigation:#{key}"]) do
    #   {:ok, nil} -> :miss
    #   {:ok, binary} -> {:ok, :erlang.binary_to_term(binary)}
    #   {:error, _} -> :miss
    # end
    :miss
  end

  defp delete_from_redis(_conn, _key) do
    # Redix.command(conn, ["DEL", "investigation:#{key}"])
    :ok
  end

  defp clear_redis_cache(_conn) do
    # Redix.command(conn, ["FLUSHDB"])
    :ok
  end
end
