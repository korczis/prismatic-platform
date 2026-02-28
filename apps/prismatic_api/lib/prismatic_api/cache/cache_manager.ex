defmodule PrismaticApi.Cache.CacheManager do
  @moduledoc """
  Multi-level caching coordinator for the Prismatic API.

  Implements a 3-tier caching strategy:
  - **L1 (Hot)**: Process-local cache using process dictionary (fastest, per-request)
  - **L2 (Warm)**: ETS cache with TTL and LRU eviction (shared, in-memory)
  - **L3 (Cold)**: Optional Redis cache for distributed deployments

  ## Architecture

  ```
  Request
     |
     v
  +------------------+
  | L1: Process Dict |  <- Fastest (process-local, ~100ns)
  +------------------+
     | miss
     v
  +------------------+
  | L2: ETS Cache    |  <- Fast (shared memory, ~1us)
  +------------------+
     | miss
     v
  +------------------+
  | L3: Redis Cache  |  <- Slow (network, ~1ms)
  +------------------+
     | miss
     v
  +------------------+
  | Origin Function  |  <- Compute
  +------------------+
  ```

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Cache.CacheManager,
    l1_enabled: true,
    l2_enabled: true,
    l3_enabled: false,
    l2_max_size: 10_000,
    l2_ttl_seconds: 3600,
    l3_redis_url: "redis://localhost:6379/0",
    compression_threshold: 1024  # Compress values > 1KB
  ```

  ## Telemetry Events

  - `[:prismatic_api, :cache, :hit]` - Cache hit (includes level, key, duration)
  - `[:prismatic_api, :cache, :miss]` - Cache miss (includes key, duration)
  - `[:prismatic_api, :cache, :write]` - Cache write (includes level, key, size)
  - `[:prismatic_api, :cache, :evict]` - Cache eviction (includes level, count)
  """

  use GenServer

  require Logger

  @l1_key :prismatic_api_l1_cache
  @l2_table :prismatic_api_l2_cache
  @l2_meta_table :prismatic_api_l2_cache_meta

  @type cache_key :: term()
  @type cache_value :: term()
  @type cache_opts :: [
          ttl: non_neg_integer(),
          compress: boolean(),
          namespace: atom()
        ]

  # Client API

  @doc """
  Starts the CacheManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a value from the cache, checking all levels.

  Returns `{:ok, value}` on hit, `:miss` on miss.

  ## Options

  - `:namespace` - Namespace for the key (default: `:default`)
  """
  @spec get(cache_key(), cache_opts()) :: {:ok, cache_value()} | :miss
  def get(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, :default)
    full_key = {namespace, key}
    start_time = System.monotonic_time(:microsecond)

    case get_l1(full_key) do
      {:ok, value} ->
        emit_hit(:l1, full_key, start_time)
        {:ok, value}

      :miss ->
        case get_l2(full_key) do
          {:ok, value} ->
            # Promote to L1
            put_l1(full_key, value)
            emit_hit(:l2, full_key, start_time)
            {:ok, value}

          :miss ->
            # L3 (Redis) integration placeholder - currently disabled
            # When Redis is configured, uncomment the L3 cache lookup:
            # case get_l3(full_key) do
            #   {:ok, value} ->
            #     put_l1(full_key, value)
            #     put_l2(full_key, value, opts)
            #     emit_hit(:l3, full_key, start_time)
            #     {:ok, value}
            #   :miss ->
            #     emit_miss(full_key, start_time)
            #     :miss
            # end
            emit_miss(full_key, start_time)
            :miss
        end
    end
  end

  @doc """
  Puts a value into all enabled cache levels.

  ## Options

  - `:ttl` - Time-to-live in seconds (default: 3600)
  - `:compress` - Whether to compress the value (default: auto)
  - `:namespace` - Namespace for the key (default: `:default`)
  """
  @spec put(cache_key(), cache_value(), cache_opts()) :: :ok
  def put(key, value, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, :default)
    full_key = {namespace, key}

    put_l1(full_key, value)
    put_l2(full_key, value, opts)
    put_l3(full_key, value, opts)

    :ok
  end

  @doc """
  Fetches a value from cache or computes it using the provided function.

  This is the primary API for cache-aside pattern usage.

  ## Example

      CacheManager.fetch(:user_endpoints, fn ->
        expensive_computation()
      end, ttl: 300)
  """
  @spec fetch(cache_key(), (-> cache_value()), cache_opts()) :: cache_value()
  def fetch(key, compute_fn, opts \\ []) when is_function(compute_fn, 0) do
    case get(key, opts) do
      {:ok, value} ->
        value

      :miss ->
        value = compute_fn.()
        put(key, value, opts)
        value
    end
  end

  @doc """
  Invalidates a specific key across all cache levels.
  """
  @spec invalidate(cache_key(), cache_opts()) :: :ok
  def invalidate(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, :default)
    full_key = {namespace, key}

    delete_l1(full_key)
    delete_l2(full_key)
    delete_l3(full_key)

    :ok
  end

  @doc """
  Invalidates all keys in a namespace.
  """
  @spec invalidate_namespace(atom()) :: :ok
  def invalidate_namespace(namespace) do
    GenServer.cast(__MODULE__, {:invalidate_namespace, namespace})
  end

  @doc """
  Clears all cache levels completely.
  """
  @spec clear_all() :: :ok
  def clear_all do
    clear_l1()
    GenServer.call(__MODULE__, :clear_l2)
    clear_l3()
    :ok
  end

  @doc """
  Returns cache statistics for monitoring.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Warms the cache with initial data.

  Called during application startup to pre-populate frequently accessed data.
  """
  @spec warm(keyword()) :: :ok
  def warm(opts \\ []) do
    GenServer.cast(__MODULE__, {:warm, opts})
  end

  # Server callbacks

  @impl true
  def init(opts) do
    # Create L2 ETS tables
    l2_table =
      ensure_ets_table(@l2_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    l2_meta =
      ensure_ets_table(@l2_meta_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    config = %{
      l1_enabled: Keyword.get(opts, :l1_enabled, true),
      l2_enabled: Keyword.get(opts, :l2_enabled, true),
      l3_enabled: Keyword.get(opts, :l3_enabled, false),
      l2_max_size: Keyword.get(opts, :l2_max_size, 10_000),
      l2_ttl_seconds: Keyword.get(opts, :l2_ttl_seconds, 3600),
      compression_threshold: Keyword.get(opts, :compression_threshold, 1024),
      l3_redis_url: Keyword.get(opts, :l3_redis_url)
    }

    state = %{
      l2_table: l2_table,
      l2_meta: l2_meta,
      config: config,
      stats: %{
        l1_hits: 0,
        l2_hits: 0,
        l3_hits: 0,
        misses: 0,
        writes: 0,
        evictions: 0
      }
    }

    # Schedule periodic TTL cleanup
    schedule_ttl_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    l2_size = :ets.info(@l2_table, :size)

    stats =
      state.stats
      |> Map.put(:l2_size, l2_size)
      |> Map.put(:l2_max_size, state.config.l2_max_size)
      |> Map.put(:l2_memory_bytes, :ets.info(@l2_table, :memory) * :erlang.system_info(:wordsize))

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear_l2, _from, state) do
    :ets.delete_all_objects(@l2_table)
    :ets.delete_all_objects(@l2_meta_table)
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:invalidate_namespace, namespace}, state) do
    # Delete all keys with matching namespace from L2
    # L2 table format: {{namespace, key}, value, compressed}
    # L2 meta format: {{namespace, key}, expires_at}
    match_spec_l2 = [{{{namespace, :_}, :_, :_}, [], [true]}]
    match_spec_meta = [{{{namespace, :_}, :_}, [], [true]}]

    :ets.select_delete(@l2_table, match_spec_l2)
    :ets.select_delete(@l2_meta_table, match_spec_meta)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:warm, opts}, state) do
    Logger.info("Starting cache warm-up", opts)

    # Warm registry cache
    warm_registry_cache()

    # Warm type cache
    warm_type_cache()

    Logger.info("Cache warm-up completed")
    {:noreply, state}
  end

  @impl true
  def handle_info(:ttl_cleanup, state) do
    cleaned = cleanup_expired_entries()

    if cleaned > 0 do
      emit_eviction(:l2, cleaned)
    end

    schedule_ttl_cleanup()
    {:noreply, state}
  end

  # L1: Process dictionary (per-request, fastest)

  defp get_l1(key) do
    case Process.get({@l1_key, key}) do
      nil -> :miss
      value -> {:ok, value}
    end
  end

  defp put_l1(key, value) do
    Process.put({@l1_key, key}, value)
    :ok
  end

  defp delete_l1(key) do
    Process.delete({@l1_key, key})
    :ok
  end

  defp clear_l1 do
    Process.get_keys()
    |> Enum.filter(fn
      {@l1_key, _} -> true
      _ -> false
    end)
    |> Enum.each(&Process.delete/1)

    :ok
  end

  # L2: ETS cache (shared, in-memory)

  defp get_l2(key) do
    case :ets.lookup(@l2_table, key) do
      [{^key, value, compressed}] ->
        # Check if entry has expired
        case :ets.lookup(@l2_meta_table, key) do
          [{^key, expires_at}] ->
            now = System.monotonic_time(:second)

            if now < expires_at do
              {:ok, maybe_decompress(value, compressed)}
            else
              # Entry expired - delete it
              delete_l2(key)
              :miss
            end

          [] ->
            # No TTL metadata, return value
            {:ok, maybe_decompress(value, compressed)}
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError -> :miss
  end

  defp put_l2(key, value, opts) do
    ttl = Keyword.get(opts, :ttl, 3600)
    {stored_value, compressed} = maybe_compress(value, opts)

    :ets.insert(@l2_table, {key, stored_value, compressed})

    # Store metadata for TTL
    expires_at = System.monotonic_time(:second) + ttl
    :ets.insert(@l2_meta_table, {key, expires_at})

    # Check if we need to evict (LRU-style)
    maybe_evict_l2()

    :ok
  rescue
    ArgumentError -> :ok
  end

  defp delete_l2(key) do
    :ets.delete(@l2_table, key)
    :ets.delete(@l2_meta_table, key)
    :ok
  rescue
    ArgumentError -> :ok
  end

  defp maybe_evict_l2 do
    current_size = :ets.info(@l2_table, :size)
    max_size = get_config(:l2_max_size, 10_000)

    if current_size > max_size do
      # Evict oldest 10% of entries
      evict_count = div(max_size, 10)
      evict_oldest_l2(evict_count)
    end
  rescue
    _ -> :ok
  end

  defp evict_oldest_l2(count) do
    # Get oldest entries by expiry time
    entries =
      :ets.tab2list(@l2_meta_table)
      |> Enum.sort_by(fn {_, expires_at} -> expires_at end)
      |> Enum.take(count)

    Enum.each(entries, fn {key, _} ->
      :ets.delete(@l2_table, key)
      :ets.delete(@l2_meta_table, key)
    end)

    emit_eviction(:l2, length(entries))
  rescue
    _ -> :ok
  end

  defp cleanup_expired_entries do
    now = System.monotonic_time(:second)

    expired =
      :ets.select(@l2_meta_table, [{{:"$1", :"$2"}, [{:<, :"$2", now}], [:"$1"]}])

    Enum.each(expired, fn key ->
      :ets.delete(@l2_table, key)
      :ets.delete(@l2_meta_table, key)
    end)

    length(expired)
  rescue
    _ -> 0
  end

  # L3: Redis cache (optional, distributed)

  # L3 Redis cache functions - reserved for future Redis integration
  # @spec get_l3(String.t()) :: {:ok, term()} | :miss
  # defp get_l3(_key) do
  #   # Redis integration placeholder
  #   :miss
  # end

  defp put_l3(_key, _value, _opts) do
    # Redis integration placeholder
    :ok
  end

  defp delete_l3(_key) do
    # Redis integration placeholder
    :ok
  end

  defp clear_l3 do
    # Redis integration placeholder
    :ok
  end

  # Compression helpers

  defp maybe_compress(value, opts) do
    compress = Keyword.get(opts, :compress)
    threshold = get_config(:compression_threshold, 1024)

    binary = :erlang.term_to_binary(value)

    cond do
      compress == false ->
        {value, false}

      compress == true or byte_size(binary) > threshold ->
        {:zlib.compress(binary), true}

      true ->
        {value, false}
    end
  end

  defp maybe_decompress(value, true) do
    value
    |> :zlib.uncompress()
    |> :erlang.binary_to_term()
  end

  defp maybe_decompress(value, false), do: value

  # Cache warming

  defp warm_registry_cache do
    # Pre-populate with registry endpoint data
    endpoints = PrismaticApi.Discovery.Registry.all_endpoints()

    Enum.each(endpoints, fn endpoint ->
      key = {:endpoint_lookup, endpoint.app_name, endpoint.action_name}
      put_l2(key, endpoint, ttl: 86400)
    end)

    Logger.debug("Warmed #{length(endpoints)} registry entries")
  rescue
    _ -> :ok
  end

  defp warm_type_cache do
    # Type cache is already ETS-backed, just ensure it's populated
    :ok
  end

  # Telemetry

  defp emit_hit(level, key, start_time) do
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :cache, :hit],
      %{duration: duration},
      %{level: level, key: key}
    )
  end

  defp emit_miss(key, start_time) do
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :cache, :miss],
      %{duration: duration},
      %{key: key}
    )
  end

  defp emit_eviction(level, count) do
    :telemetry.execute(
      [:prismatic_api, :cache, :evict],
      %{count: count},
      %{level: level}
    )
  end

  # Helpers

  defp schedule_ttl_cleanup do
    # Run TTL cleanup every 60 seconds
    Process.send_after(self(), :ttl_cleanup, 60_000)
  end

  defp get_config(key, default) do
    Application.get_env(:prismatic_api, __MODULE__, [])
    |> Keyword.get(key, default)
  end

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        try do
          :ets.new(name, opts)
        rescue
          ArgumentError -> name
        end

      _ref ->
        name
    end
  end
end
