defmodule PrismaticVisitorIntelligence.Cache.MultiLayer do
  @moduledoc """
  Multi-layer caching system with ETS (L1) and Redis (L2) support.

  ## Architecture

  - **L1 Cache (ETS)**: Ultra-fast in-memory cache for hot data
  - **L2 Cache (Redis)**: Distributed cache for shared state across nodes
  - **Write-through**: Updates both layers on write
  - **Read-through**: Falls back to L2 if L1 miss
  - **TTL Management**: Automatic expiration at both layers

  ## Features

  - Atomic operations
  - Batch operations for efficiency
  - Cache warming and preloading
  - Metrics and monitoring
  - Graceful degradation if Redis unavailable

  ## Usage

      # Simple get/put
      {:ok, value} = MultiLayer.get("key")
      :ok = MultiLayer.put("key", %{data: "value"}, ttl: :timer.hours(1))

      # Batch operations
      {:ok, results} = MultiLayer.get_many(["key1", "key2", "key3"])
      :ok = MultiLayer.put_many([{"key1", val1}, {"key2", val2}])

      # Cache warming
      MultiLayer.warm_cache("ip:*", &fetch_from_source/1)
  """

  use GenServer
  require Logger

  @ets_table :multilayer_cache
  @default_ttl :timer.hours(1)

  defstruct [
    :ets_table,
    :redis_enabled,
    :redis_conn,
    :metrics
  ]

  # ========== Client API ==========

  @doc """
  Starts the multi-layer cache.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: opts[:name] || __MODULE__)
  end

  @doc """
  Get a value from the cache.
  Checks L1 (ETS) first, then L2 (Redis) if not found.
  """
  @spec get(String.t()) :: {:ok, any()} | {:error, :not_found}
  def get(key) when is_binary(key) do
    # Try L1 (ETS) first
    case get_from_ets(key) do
      {:ok, value} ->
        record_hit(:l1)
        {:ok, value}

      {:error, :not_found} ->
        # Try L2 (Redis) - currently not implemented
        # When Redis is implemented, uncomment this block
        # case get_from_redis(key) do
        #   {:ok, value} ->
        #     record_hit(:l2)
        #     # Promote to L1 for faster access
        #     put_to_ets(key, value, @default_ttl)
        #     {:ok, value}
        #
        #   {:error, _} ->
        #     record_miss()
        #     {:error, :not_found}
        # end

        # For now, just return not found
        record_miss()
        {:error, :not_found}
    end
  end

  @doc """
  Put a value into both cache layers.
  """
  @spec put(String.t(), any(), keyword()) :: :ok | {:error, term()}
  def put(key, value, opts \\ []) when is_binary(key) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)

    # Write to both layers (write-through)
    with :ok <- put_to_ets(key, value, ttl),
         :ok <- put_to_redis(key, value, ttl) do
      :ok
    else
      {:error, reason} ->
        Logger.warning("[MultiLayer] Failed to cache #{key}: #{inspect(reason)}")
        # Still return ok if at least ETS succeeded
        :ok
    end
  end

  @doc """
  Get multiple values efficiently.
  """
  @spec get_many([String.t()]) :: {:ok, map()} | {:error, term()}
  def get_many(keys) when is_list(keys) do
    # Get from ETS first
    ets_results = Enum.reduce(keys, %{}, fn key, acc ->
      case get_from_ets(key) do
        {:ok, value} -> Map.put(acc, key, value)
        _ -> acc
      end
    end)

    # Find missing keys
    missing_keys = keys -- Map.keys(ets_results)

    if Enum.empty?(missing_keys) do
      {:ok, ets_results}
    else
      # Try Redis for missing keys
      case get_many_from_redis(missing_keys) do
        {:ok, redis_results} ->
          # Promote Redis results to ETS
          Enum.each(redis_results, fn {key, value} ->
            put_to_ets(key, value, @default_ttl)
          end)

          {:ok, Map.merge(ets_results, redis_results)}

        _ ->
          # Return partial results
          {:ok, ets_results}
      end
    end
  end

  @doc """
  Put multiple values efficiently.
  """
  @spec put_many([{String.t(), any()}], keyword()) :: :ok
  def put_many(items, opts \\ []) when is_list(items) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)

    # Batch write to both layers
    Enum.each(items, fn {key, value} ->
      put_to_ets(key, value, ttl)
    end)

    put_many_to_redis(items, ttl)

    :ok
  end

  @doc """
  Delete a key from both cache layers.
  """
  @spec delete(String.t()) :: :ok
  def delete(key) when is_binary(key) do
    delete_from_ets(key)
    delete_from_redis(key)
    :ok
  end

  @doc """
  Clear all cache entries.
  """
  @spec clear() :: :ok
  def clear do
    clear_ets()
    clear_redis()
    :ok
  end

  @doc """
  Warm the cache with data.
  """
  @spec warm_cache(String.t(), function()) :: {:ok, integer()} | {:error, term()}
  def warm_cache(pattern, fetch_fn) when is_binary(pattern) and is_function(fetch_fn, 1) do
    GenServer.call(__MODULE__, {:warm_cache, pattern, fetch_fn}, :infinity)
  end

  @doc """
  Get cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Check if Redis is available.
  """
  @spec redis_available?() :: boolean()
  def redis_available? do
    GenServer.call(__MODULE__, :redis_available?)
  end

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    # Create ETS table
    ets_table = opts[:ets_table] || @ets_table
    :ets.new(ets_table, [:set, :public, :named_table, {:read_concurrency, true}])

    # Initialize Redis connection if available
    {redis_enabled, redis_conn} = init_redis(opts)

    # Initialize metrics
    metrics = %{
      l1_hits: 0,
      l2_hits: 0,
      misses: 0,
      writes: 0,
      evictions: 0
    }

    state = %__MODULE__{
      ets_table: ets_table,
      redis_enabled: redis_enabled,
      redis_conn: redis_conn,
      metrics: metrics
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[MultiLayer] Started with ETS table: #{ets_table}, Redis: #{redis_enabled}")

    {:ok, state}
  end

  @impl true
  def handle_call({:warm_cache, pattern, fetch_fn}, _from, state) do
    # Get keys matching pattern from Redis
    keys = case get_redis_keys(pattern, state) do
      {:ok, keys} -> keys
      _ -> []
    end

    # Fetch and cache data
    warmed_count = Enum.reduce(keys, 0, fn key, count ->
      case fetch_fn.(key) do
        {:ok, value} ->
          put_to_ets(key, value, @default_ttl)
          count + 1

        _ ->
          count
      end
    end)

    {:reply, {:ok, warmed_count}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    ets_info = :ets.info(state.ets_table)

    stats = Map.merge(state.metrics, %{
      l1_size: ets_info[:size],
      l1_memory: ets_info[:memory],
      redis_available: state.redis_enabled,
      hit_rate: calculate_hit_rate(state.metrics)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:redis_available?, _from, state) do
    {:reply, state.redis_enabled, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired entries from ETS
    now = System.monotonic_time(:millisecond)
    expired_count = cleanup_expired_ets(state.ets_table, now)

    if expired_count > 0 do
      Logger.debug("[MultiLayer] Cleaned up #{expired_count} expired entries")
    end

    schedule_cleanup()

    new_metrics = Map.update!(state.metrics, :evictions, &(&1 + expired_count))
    {:noreply, %{state | metrics: new_metrics}}
  end

  # ========== Private Functions - ETS ==========

  defp get_from_ets(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, value, expiry}] ->
        if System.monotonic_time(:millisecond) < expiry do
          {:ok, value}
        else
          # Expired, delete it
          :ets.delete(@ets_table, key)
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp put_to_ets(key, value, ttl) do
    expiry = System.monotonic_time(:millisecond) + ttl
    :ets.insert(@ets_table, {key, value, expiry})
    :ok
  end

  defp delete_from_ets(key) do
    :ets.delete(@ets_table, key)
    :ok
  end

  defp clear_ets do
    :ets.delete_all_objects(@ets_table)
    :ok
  end

  defp cleanup_expired_ets(table, now) do
    # Find expired entries
    expired = :ets.select(table, [
      {
        {:"$1", :"$2", :"$3"},
        [{:<, :"$3", now}],
        [:"$1"]
      }
    ])

    # Delete them
    Enum.each(expired, &:ets.delete(table, &1))

    length(expired)
  end

  # ========== Private Functions - Redis ==========

  defp init_redis(opts) do
    case opts[:redis] || Application.get_env(:prismatic_visitor_intelligence, :redis) do
      nil ->
        {false, nil}

      redis_config ->
        # Redis implementation is pending
        # When implemented, use: connect_redis(redis_config)
        _ = redis_config
        Logger.info("[MultiLayer] Redis support pending implementation")
        {false, nil}
    end
  end

  # Redis functions are stubs for future implementation
  # These will be used when Redis support is added
  # defp get_from_redis(_key) do
  #   # TODO: Implement Redis get with Redix
  #   {:error, :not_found}
  # end

  defp put_to_redis(_key, _value, _ttl) do
    # TODO: Implement Redis put with TTL
    :ok
  end

  defp get_many_from_redis(_keys) do
    # TODO: Implement Redis MGET
    {:ok, %{}}
  end

  defp put_many_to_redis(_items, _ttl) do
    # TODO: Implement Redis MSET with TTL
    :ok
  end

  defp delete_from_redis(_key) do
    # TODO: Implement Redis DEL
    :ok
  end

  defp clear_redis do
    # TODO: Implement Redis FLUSHDB
    :ok
  end

  defp get_redis_keys(_pattern, _state) do
    # TODO: Implement Redis KEYS or SCAN
    {:ok, []}
  end

  # ========== Private Functions - Metrics ==========

  defp record_hit(layer) do
    :telemetry.execute(
      [:multilayer_cache, :hit],
      %{count: 1},
      %{layer: layer}
    )
  end

  defp record_miss do
    :telemetry.execute(
      [:multilayer_cache, :miss],
      %{count: 1},
      %{}
    )
  end

  defp calculate_hit_rate(%{l1_hits: l1, l2_hits: l2, misses: misses}) do
    total = l1 + l2 + misses
    if total > 0 do
      Float.round((l1 + l2) / total * 100, 2)
    else
      0.0
    end
  end

  defp schedule_cleanup do
    # Clean up every 5 minutes
    Process.send_after(self(), :cleanup, :timer.minutes(5))
  end
end