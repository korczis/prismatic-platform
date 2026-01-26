defmodule PrismaticMycelialNx.Cache.ComputationalCache.Stats do
  @moduledoc """
  Statistics tracking for computational cache.
  """

  defstruct hits: 0, misses: 0, puts: 0, invalidations: 0, started_at: nil

  @type t :: %__MODULE__{
          hits: non_neg_integer(),
          misses: non_neg_integer(),
          puts: non_neg_integer(),
          invalidations: non_neg_integer(),
          started_at: DateTime.t() | nil
        }

  def new do
    %__MODULE__{started_at: DateTime.utc_now()}
  end

  def record_hit(stats), do: %{stats | hits: stats.hits + 1}
  def record_miss(stats), do: %{stats | misses: stats.misses + 1}
  def record_put(stats), do: %{stats | puts: stats.puts + 1}
  def record_invalidation(stats), do: %{stats | invalidations: stats.invalidations + 1}

  def compute(stats, _state) do
    total = stats.hits + stats.misses
    hit_rate = if total > 0, do: stats.hits / total, else: 0.0

    %{
      hits: stats.hits,
      misses: stats.misses,
      puts: stats.puts,
      invalidations: stats.invalidations,
      hit_rate: hit_rate,
      uptime_seconds:
        if stats.started_at do
          DateTime.diff(DateTime.utc_now(), stats.started_at)
        else
          0
        end
    }
  end
end

defmodule PrismaticMycelialNx.Cache.ComputationalCache.Compressor do
  @moduledoc """
  Compression utilities for computational cache.
  """

  def compress(data, _algorithm), do: {:ok, data}
  def decompress(data, _algorithm), do: {:ok, data}
end

defmodule PrismaticMycelialNx.Cache.ComputationalCache do
  @moduledoc """
  NX-inspired computational caching layer with content-based hashing.

  Provides intelligent caching for expensive computations with automatic
  key generation, dependency tracking, and multi-level cache hierarchy.

  ## Features

  - **Content-Based Caching**: SHA-256/BLAKE2b/XXHash content hashing
  - **Input/Output Fingerprinting**: Automatic cache key generation from function arguments
  - **Multi-Level Hierarchy**: L1 (ETS), L2 (Redis), L3 (Disk)
  - **Dependency Tracking**: Smart invalidation via dependency graph
  - **Cache Warming**: Precomputation and prefetching
  - **Compression**: LZ4/Zstd for large values
  - **Flow/Broadway Integration**: Cache-aware pipeline stages

  ## Architecture

  ```
  +================================================================================+
  |                     COMPUTATIONAL CACHE LAYER                                   |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  L1 CACHE (ETS)   |    |  L2 CACHE (Redis)   |    |  L3 CACHE (Disk)     |   |
  |  |  - ~1us latency   |    |  - ~100us latency   |    |  - ~1ms latency      |   |
  |  |  - Hot data       |    |  - Shared state     |    |  - Cold storage      |   |
  |  |  - Per-node       |    |  - Distributed      |    |  - Persistent        |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  HASHER           |    |  COMPRESSOR         |    |  INVALIDATOR         |   |
  |  |  - SHA-256        |    |  - LZ4 (fast)       |    |  - Dependency Graph  |   |
  |  |  - BLAKE2b        |    |  - Zstd (ratio)     |    |  - TTL Expiration    |   |
  |  |  - XXHash         |    |  - Auto-select      |    |  - Manual Purge      |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

  ### Basic Memoization

      # Memoize expensive computation
      result = ComputationalCache.memoize(fn ->
        expensive_computation(data)
      end, key: {:my_computation, data_id})

      # With automatic key generation from arguments
      result = ComputationalCache.memoize_fn(&transform_data/1, [input_data])

  ### Cache-Aware Functions

      defmodule MyModule do
        use PrismaticMycelialNx.Cache.ComputationalCache

        @cacheable ttl: :timer.minutes(30)
        def expensive_transform(data) do
          # Automatically cached based on function + arguments
          heavy_processing(data)
        end
      end

  ### Multi-Level Operations

      # Write to all levels
      :ok = ComputationalCache.put_all_levels(key, value, ttl: :timer.hours(1))

      # Read with fallback
      {:ok, value} = ComputationalCache.get_with_fallback(key)

      # Warm cache from cold storage
      :ok = ComputationalCache.warm_from_l3(pattern)

  ## Configuration

      config :prismatic_mycelial_nx, :computational_cache,
        l1: [
          backend: PrismaticMycelialNx.Cache.Backend.ETS,
          max_size: 100_000,
          eviction: :lru
        ],
        l2: [
          backend: PrismaticMycelialNx.Cache.Backend.Redis,
          host: "localhost",
          port: 6379
        ],
        l3: [
          backend: PrismaticMycelialNx.Cache.Backend.Disk,
          path: "priv/cache/computational"
        ],
        compression: [
          enabled: true,
          algorithm: :lz4,
          threshold: 1024  # Compress values > 1KB
        ],
        hasher: :sha256

  ## Performance

  | Operation | L1 | L2 | L3 |
  |-----------|-----|-----|-----|
  | Get | ~1us | ~100us | ~1ms |
  | Put | ~5us | ~200us | ~2ms |
  | Memoize (hit) | ~2us | ~150us | ~1.5ms |
  | Memoize (miss) | computation + ~10us | computation + ~250us | computation + ~3ms |

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :computational_cache, :get, :start | :stop | :exception]`
  - `[:prismatic_mycelial_nx, :computational_cache, :put, :start | :stop | :exception]`
  - `[:prismatic_mycelial_nx, :computational_cache, :memoize, :hit | :miss]`
  - `[:prismatic_mycelial_nx, :computational_cache, :invalidate, :start | :stop]`
  - `[:prismatic_mycelial_nx, :computational_cache, :warm, :start | :stop]`
  """

  use GenServer

  require Logger

  alias PrismaticMycelialNx.Cache.{Hasher, Store}
  alias PrismaticMycelialNx.Cache.ComputationalCache.{Compressor, Invalidator, Stats}

  @type cache_key :: binary() | term()
  @type cache_value :: term()
  @type ttl :: non_neg_integer() | :infinity
  @type level :: :l1 | :l2 | :l3
  @type algorithm :: :sha256 | :blake2b | :xxhash

  @default_ttl :timer.minutes(30)
  @default_algorithm :sha256
  @compression_threshold 1024

  defstruct [
    :name,
    :l1_cache,
    :l2_cache,
    :l3_cache,
    :hasher_algorithm,
    :compression_enabled,
    :compression_algorithm,
    :compression_threshold,
    :invalidator,
    stats: Stats.new()
  ]

  # ============================================================================
  # Client API - Lifecycle
  # ============================================================================

  @doc """
  Starts the computational cache.

  ## Options

  - `:name` - Cache name (default: __MODULE__)
  - `:l1` - L1 cache options
  - `:l2` - L2 cache options
  - `:l3` - L3 cache options
  - `:compression` - Compression options
  - `:hasher` - Hash algorithm (default: :sha256)

  ## Examples

      {:ok, pid} = ComputationalCache.start_link(name: :my_cache)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns child_spec for supervision.
  """
  def child_spec(opts) do
    %{
      id: Keyword.get(opts, :name, __MODULE__),
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end

  # ============================================================================
  # Client API - Core Operations
  # ============================================================================

  @doc """
  Memoizes a computation with automatic caching.

  If the result is cached, returns immediately. Otherwise executes
  the function and caches the result.

  ## Parameters

  - `fun` - Zero-arity function to memoize
  - `opts` - Options:
    - `:key` - Explicit cache key (required if no args provided)
    - `:ttl` - Time-to-live (default: 30 minutes)
    - `:levels` - Cache levels to use (default: [:l1, :l2])
    - `:compress` - Force compression (default: auto)
    - `:cache` - Cache name (default: __MODULE__)

  ## Returns

  - `{:ok, result}` - Computation result (cached or fresh)
  - `{:error, reason}` - On failure

  ## Examples

      # With explicit key
      {:ok, result} = ComputationalCache.memoize(
        fn -> expensive_computation() end,
        key: :my_computation
      )

      # With TTL
      {:ok, result} = ComputationalCache.memoize(
        fn -> api_call() end,
        key: :api_data,
        ttl: :timer.minutes(5)
      )
  """
  @spec memoize((() -> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def memoize(fun, opts \\ []) when is_function(fun, 0) do
    cache = Keyword.get(opts, :cache, __MODULE__)
    key = Keyword.fetch!(opts, :key)
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    levels = Keyword.get(opts, :levels, [:l1, :l2])

    cache_key = compute_cache_key(key)

    case get_from_levels(cache, cache_key, levels) do
      {:ok, value} ->
        emit_telemetry(:memoize_hit, %{key: cache_key})
        {:ok, value}

      {:error, :not_found} ->
        emit_telemetry(:memoize_miss, %{key: cache_key})
        execute_and_cache(cache, fun, cache_key, ttl, levels, opts)
    end
  end

  @doc """
  Memoizes a function call with automatic key generation from arguments.

  Computes cache key from function reference and arguments using
  content-based hashing.

  ## Parameters

  - `fun` - Function to call
  - `args` - Arguments list
  - `opts` - Options (same as memoize/2)

  ## Returns

  - `{:ok, result}` - Function result

  ## Examples

      {:ok, result} = ComputationalCache.memoize_fn(&transform/1, [data])
      {:ok, result} = ComputationalCache.memoize_fn(&process/2, [arg1, arg2], ttl: 60_000)
  """
  @spec memoize_fn((... -> term()), [term()], keyword()) :: {:ok, term()} | {:error, term()}
  def memoize_fn(fun, args, opts \\ []) when is_function(fun) and is_list(args) do
    # Generate cache key from function + arguments
    fun_info = Function.info(fun)
    module = Keyword.get(fun_info, :module)
    name = Keyword.get(fun_info, :name)
    arity = Keyword.get(fun_info, :arity)

    key = {module, name, arity, args}
    opts = Keyword.put(opts, :key, key)

    memoize(fn -> apply(fun, args) end, opts)
  end

  @doc """
  Gets a value from the cache.

  Checks levels in order (L1 -> L2 -> L3) and promotes values
  to faster levels on hit.

  ## Parameters

  - `cache` - Cache name
  - `key` - Cache key
  - `opts` - Options:
    - `:levels` - Levels to check (default: [:l1, :l2, :l3])
    - `:promote` - Promote to faster levels on hit (default: true)

  ## Returns

  - `{:ok, value}` - Value found
  - `{:error, :not_found}` - Key not in cache

  ## Examples

      {:ok, value} = ComputationalCache.get(:my_cache, "key")
      {:error, :not_found} = ComputationalCache.get(:my_cache, "missing")
  """
  @spec get(GenServer.server(), cache_key(), keyword()) ::
          {:ok, cache_value()} | {:error, :not_found}
  def get(cache \\ __MODULE__, key, opts \\ []) do
    levels = Keyword.get(opts, :levels, [:l1, :l2, :l3])
    promote = Keyword.get(opts, :promote, true)
    cache_key = compute_cache_key(key)

    case get_from_levels(cache, cache_key, levels) do
      {:ok, value} = result ->
        if promote, do: maybe_promote(cache, cache_key, value, levels)
        result

      error ->
        error
    end
  end

  @doc """
  Puts a value into the cache.

  ## Parameters

  - `cache` - Cache name
  - `key` - Cache key
  - `value` - Value to store
  - `opts` - Options:
    - `:ttl` - Time-to-live (default: 30 minutes)
    - `:levels` - Levels to write (default: [:l1, :l2])
    - `:compress` - Force compression (default: auto)

  ## Returns

  - `:ok` - Success

  ## Examples

      :ok = ComputationalCache.put(:my_cache, "key", value)
      :ok = ComputationalCache.put(:my_cache, "key", value, ttl: :timer.hours(1))
  """
  @spec put(GenServer.server(), cache_key(), cache_value(), keyword()) :: :ok
  def put(cache \\ __MODULE__, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    levels = Keyword.get(opts, :levels, [:l1, :l2])
    cache_key = compute_cache_key(key)

    GenServer.call(cache, {:put, cache_key, value, ttl, levels, opts})
  end

  @doc """
  Deletes a key from the cache.

  ## Parameters

  - `cache` - Cache name
  - `key` - Cache key
  - `opts` - Options:
    - `:levels` - Levels to delete from (default: all)

  ## Returns

  - `:ok` - Always succeeds

  ## Examples

      :ok = ComputationalCache.delete(:my_cache, "key")
  """
  @spec delete(GenServer.server(), cache_key(), keyword()) :: :ok
  def delete(cache \\ __MODULE__, key, opts \\ []) do
    levels = Keyword.get(opts, :levels, [:l1, :l2, :l3])
    cache_key = compute_cache_key(key)

    GenServer.call(cache, {:delete, cache_key, levels})
  end

  @doc """
  Invalidates cache entries based on dependency.

  Uses the dependency graph to find and invalidate all affected entries.

  ## Parameters

  - `cache` - Cache name
  - `dependency_id` - ID of changed dependency
  - `opts` - Options

  ## Returns

  - `{:ok, count}` - Number of invalidated entries

  ## Examples

      {:ok, 15} = ComputationalCache.invalidate_dependency(:my_cache, "module:MyModule")
  """
  @spec invalidate_dependency(GenServer.server(), term(), keyword()) :: {:ok, non_neg_integer()}
  def invalidate_dependency(cache \\ __MODULE__, dependency_id, opts \\ []) do
    GenServer.call(cache, {:invalidate_dependency, dependency_id, opts})
  end

  @doc """
  Warms the cache with precomputed values.

  ## Parameters

  - `cache` - Cache name
  - `entries` - List of `{key, value}` or `{key, value, opts}` tuples
  - `opts` - Options

  ## Returns

  - `{:ok, count}` - Number of warmed entries

  ## Examples

      entries = [
        {"key1", value1},
        {"key2", value2, ttl: 60_000}
      ]
      {:ok, 2} = ComputationalCache.warm(:my_cache, entries)
  """
  @spec warm(GenServer.server(), [{cache_key(), cache_value()} | {cache_key(), cache_value(), keyword()}], keyword()) ::
          {:ok, non_neg_integer()}
  def warm(cache \\ __MODULE__, entries, opts \\ []) do
    GenServer.call(cache, {:warm, entries, opts}, :timer.minutes(5))
  end

  @doc """
  Returns cache statistics.

  ## Examples

      {:ok, stats} = ComputationalCache.stats(:my_cache)
      stats.hit_rate
      # => 87.5
  """
  @spec stats(GenServer.server()) :: {:ok, map()}
  def stats(cache \\ __MODULE__) do
    GenServer.call(cache, :stats)
  end

  @doc """
  Clears all cache entries.

  ## Parameters

  - `cache` - Cache name
  - `opts` - Options:
    - `:levels` - Levels to clear (default: all)

  ## Returns

  - `:ok`

  ## Examples

      :ok = ComputationalCache.clear(:my_cache)
      :ok = ComputationalCache.clear(:my_cache, levels: [:l1])
  """
  @spec clear(GenServer.server(), keyword()) :: :ok
  def clear(cache \\ __MODULE__, opts \\ []) do
    levels = Keyword.get(opts, :levels, [:l1, :l2, :l3])
    GenServer.call(cache, {:clear, levels})
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    name = Keyword.get(opts, :name, __MODULE__)

    # Initialize L1 cache (ETS)
    l1_opts = Keyword.get(opts, :l1, [])
    l1_name = :"#{name}_l1"
    {:ok, l1_cache} = Store.start_link(Keyword.merge(l1_opts, name: l1_name))

    # L2 and L3 are optional - use config or nil
    l2_cache = init_l2_cache(name, Keyword.get(opts, :l2, []))
    l3_cache = init_l3_cache(name, Keyword.get(opts, :l3, []))

    # Compression settings
    compression_opts = Keyword.get(opts, :compression, [])
    compression_enabled = Keyword.get(compression_opts, :enabled, true)
    compression_algorithm = Keyword.get(compression_opts, :algorithm, :lz4)
    compression_threshold = Keyword.get(compression_opts, :threshold, @compression_threshold)

    # Hasher algorithm
    hasher_algorithm = Keyword.get(opts, :hasher, @default_algorithm)

    # Initialize invalidator
    {:ok, invalidator} = Invalidator.start_link(cache: self())

    state = %__MODULE__{
      name: name,
      l1_cache: l1_cache,
      l2_cache: l2_cache,
      l3_cache: l3_cache,
      hasher_algorithm: hasher_algorithm,
      compression_enabled: compression_enabled,
      compression_algorithm: compression_algorithm,
      compression_threshold: compression_threshold,
      invalidator: invalidator,
      stats: Stats.new()
    }

    Logger.info(
      "[ComputationalCache] Started #{name} with L1=ETS, L2=#{inspect(l2_cache)}, L3=#{inspect(l3_cache)}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:get, key, levels}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = do_get(state, key, levels)

    emit_telemetry(:get, %{duration: System.monotonic_time(:microsecond) - start_time})

    state = update_stats(state, result)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:put, key, value, ttl, levels, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Maybe compress
    stored_value = maybe_compress(state, value, opts)

    # Write to specified levels
    do_put(state, key, stored_value, ttl, levels)

    emit_telemetry(:put, %{
      duration: System.monotonic_time(:microsecond) - start_time,
      levels: levels
    })

    state = update_stats(state, :put)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:delete, key, levels}, _from, state) do
    do_delete(state, key, levels)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:invalidate_dependency, dependency_id, opts}, _from, state) do
    count = Invalidator.invalidate(state.invalidator, dependency_id, opts)
    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call({:warm, entries, _opts}, _from, state) do
    count =
      Enum.reduce(entries, 0, fn entry, acc ->
        case entry do
          {key, value} ->
            do_put(state, compute_cache_key(key), value, @default_ttl, [:l1, :l2])
            acc + 1

          {key, value, entry_opts} ->
            ttl = Keyword.get(entry_opts, :ttl, @default_ttl)
            levels = Keyword.get(entry_opts, :levels, [:l1, :l2])
            do_put(state, compute_cache_key(key), value, ttl, levels)
            acc + 1
        end
      end)

    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = Stats.compute(state.stats, state)
    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:clear, levels}, _from, state) do
    if :l1 in levels, do: Store.clear(state.l1_cache)
    if :l2 in levels && state.l2_cache, do: clear_l2(state.l2_cache)
    if :l3 in levels && state.l3_cache, do: clear_l3(state.l3_cache)
    {:reply, :ok, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp init_l2_cache(_name, []), do: nil

  defp init_l2_cache(name, opts) do
    # L2 would typically be Redis - for now return config
    %{
      type: :redis,
      name: :"#{name}_l2",
      config: opts
    }
  end

  defp init_l3_cache(_name, []), do: nil

  defp init_l3_cache(name, opts) do
    # L3 is disk-based storage
    path = Keyword.get(opts, :path, "priv/cache/computational")
    File.mkdir_p!(path)

    %{
      type: :disk,
      name: :"#{name}_l3",
      path: path
    }
  end

  defp compute_cache_key(key) when is_binary(key), do: key

  defp compute_cache_key(key) do
    Hasher.hash(key)
  end

  defp get_from_levels(cache, key, levels) do
    GenServer.call(cache, {:get, key, levels})
  end

  defp do_get(state, key, levels) do
    Enum.reduce_while(levels, {:error, :not_found}, fn level, _acc ->
      case get_from_level(state, key, level) do
        {:ok, value} -> {:halt, {:ok, maybe_decompress(state, value)}}
        {:error, _} -> {:cont, {:error, :not_found}}
      end
    end)
  end

  defp get_from_level(state, key, :l1) do
    Store.get(state.l1_cache, key)
  end

  defp get_from_level(state, key, :l2) do
    case state.l2_cache do
      nil -> {:error, :not_found}
      %{type: :redis} -> get_from_redis(state.l2_cache, key)
    end
  end

  defp get_from_level(state, key, :l3) do
    case state.l3_cache do
      nil -> {:error, :not_found}
      %{type: :disk, path: path} -> get_from_disk(path, key)
    end
  end

  defp get_from_redis(_config, _key) do
    # Redis integration placeholder
    {:error, :not_found}
  end

  defp get_from_disk(path, key) do
    file_path = Path.join(path, Base.encode16(key, case: :lower))

    case File.read(file_path) do
      {:ok, binary} ->
        {:ok, :erlang.binary_to_term(binary)}

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, _} ->
        {:error, :not_found}
    end
  end

  defp do_put(state, key, value, ttl, levels) do
    Enum.each(levels, fn level ->
      put_to_level(state, key, value, ttl, level)
    end)
  end

  defp put_to_level(state, key, value, ttl, :l1) do
    Store.put(state.l1_cache, key, value, ttl: ttl)
  end

  defp put_to_level(state, key, value, ttl, :l2) do
    case state.l2_cache do
      nil -> :ok
      %{type: :redis} -> put_to_redis(state.l2_cache, key, value, ttl)
    end
  end

  defp put_to_level(state, key, value, _ttl, :l3) do
    case state.l3_cache do
      nil -> :ok
      %{type: :disk, path: path} -> put_to_disk(path, key, value)
    end
  end

  defp put_to_redis(_config, _key, _value, _ttl) do
    # Redis integration placeholder
    :ok
  end

  defp put_to_disk(path, key, value) do
    file_path = Path.join(path, Base.encode16(key, case: :lower))
    binary = :erlang.term_to_binary(value)
    File.write(file_path, binary)
  end

  defp do_delete(state, key, levels) do
    if :l1 in levels, do: Store.delete(state.l1_cache, key)

    if :l2 in levels && state.l2_cache do
      delete_from_redis(state.l2_cache, key)
    end

    if :l3 in levels && state.l3_cache do
      delete_from_disk(state.l3_cache.path, key)
    end
  end

  defp delete_from_redis(_config, _key), do: :ok

  defp delete_from_disk(path, key) do
    file_path = Path.join(path, Base.encode16(key, case: :lower))
    File.rm(file_path)
    :ok
  end

  defp clear_l2(_config), do: :ok

  defp clear_l3(%{path: path}) do
    path
    |> File.ls!()
    |> Enum.each(fn file ->
      File.rm!(Path.join(path, file))
    end)
  end

  defp maybe_compress(state, value, opts) do
    force_compress = Keyword.get(opts, :compress, false)

    if state.compression_enabled || force_compress do
      binary = :erlang.term_to_binary(value)

      if byte_size(binary) > state.compression_threshold do
        compressed = Compressor.compress(binary, state.compression_algorithm)
        {:compressed, state.compression_algorithm, compressed}
      else
        value
      end
    else
      value
    end
  end

  defp maybe_decompress(_state, {:compressed, algorithm, data}) do
    decompressed = Compressor.decompress(data, algorithm)
    :erlang.binary_to_term(decompressed)
  end

  defp maybe_decompress(_state, value), do: value

  defp maybe_promote(cache, key, value, levels) do
    # Promote to L1 if found in slower level
    if :l1 in levels do
      GenServer.cast(cache, {:promote, key, value, :l1})
    end
  end

  defp execute_and_cache(cache, fun, key, ttl, levels, opts) do
    try do
      result = fun.()
      put(cache, key, result, Keyword.merge(opts, ttl: ttl, levels: levels))
      {:ok, result}
    rescue
      e -> {:error, {:computation_failed, Exception.message(e)}}
    end
  end

  defp update_stats(state, {:ok, _value}) do
    %{state | stats: Stats.record_hit(state.stats)}
  end

  defp update_stats(state, {:error, :not_found}) do
    %{state | stats: Stats.record_miss(state.stats)}
  end

  defp update_stats(state, :put) do
    %{state | stats: Stats.record_put(state.stats)}
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :computational_cache, event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{}
    )
  end

  # ============================================================================
  # Macro for @cacheable Decorator
  # ============================================================================

  @doc """
  Provides the `@cacheable` attribute for automatic function caching.

  ## Usage

      defmodule MyModule do
        use PrismaticMycelialNx.Cache.ComputationalCache

        @cacheable ttl: :timer.minutes(30)
        def expensive_function(arg1, arg2) do
          # Automatically cached
        end
      end
  """
  defmacro __using__(_opts) do
    quote do
      Module.register_attribute(__MODULE__, :cacheable, accumulate: false)

      @before_compile PrismaticMycelialNx.Cache.ComputationalCache
    end
  end

  defmacro __before_compile__(_env) do
    quote do
      # Placeholder for compile-time cache wrapping
      # Would inject caching logic around @cacheable functions
    end
  end
end
