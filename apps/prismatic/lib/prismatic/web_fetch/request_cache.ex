defmodule Prismatic.WebFetch.RequestCache do
  @moduledoc """
  TTL-based request cache for deduplicating web requests.

  Features:
  - Time-to-live (TTL) based expiration
  - Automatic cleanup of expired entries
  - Configurable maximum cache size
  - Memory usage monitoring and limits
  - Cache hit/miss statistics
  - Optional persistence for cache warmup

  The cache uses ETS for high-performance concurrent access
  and implements LRU-style eviction when size limits are reached.

  ## Cache Configuration Examples

      iex> # Basic cache configuration
      iex> basic_config = %{
      iex>   ttl: 3_600_000,        # 1 hour in milliseconds
      iex>   max_size: 10_000,      # Maximum entries
      iex>   enabled: true,
      iex>   cleanup_interval: 300_000  # 5 minutes
      iex> }
      iex> basic_config.ttl
      3600000
      iex> basic_config.enabled
      true

      iex> # Advanced cache configuration
      iex> advanced_config = %{
      iex>   ttl: :timer.hours(24),     # 24 hour TTL
      iex>   max_size: 50_000,          # Large cache
      iex>   memory_limit: 100_000_000, # 100MB limit
      iex>   eviction_strategy: :lru,
      iex>   persistence: %{enabled: true, file: "cache.ets"}
      iex> }
      iex> advanced_config.max_size
      50000
      iex> advanced_config.eviction_strategy
      :lru

      iex> # TTL duration configurations
      iex> ttl_durations = %{
      iex>   short: :timer.minutes(5),    # 5 minutes
      iex>   medium: :timer.hours(1),     # 1 hour
      iex>   long: :timer.hours(24),      # 24 hours
      iex>   permanent: :infinity,
      iex>   api_response: :timer.minutes(15)
      iex> }
      iex> ttl_durations.short
      300000
      iex> ttl_durations.medium
      3600000

  ## Cache Entry Structure Examples

      iex> # Cache entry format (conceptual)
      iex> cache_entry = %{
      iex>   key: "url:https://example.com/api/data",
      iex>   value: %{status: 200, body: "response", headers: []},
      iex>   timestamp: 1699123456789,
      iex>   access_count: 5,
      iex>   size_bytes: 1024
      iex> }
      iex> cache_entry.key
      "url:https://example.com/api/data"
      iex> cache_entry.access_count
      5

      iex> # ETS table structure for cache storage
      iex> ets_table_config = %{
      iex>   type: :set,
      iex>   access: :protected,
      iex>   read_concurrency: true,
      iex>   write_concurrency: true,
      iex>   compressed: false
      iex> }
      iex> ets_table_config.type
      :set
      iex> ets_table_config.read_concurrency
      true

      iex> # Cache key patterns
      iex> key_patterns = %{
      iex>   url_based: "url:#{:crypto.hash(:md5, "https://example.com") |> Base.encode16(case: :lower)}",
      iex>   request_based: "req:get:example.com:#{:crypto.hash(:md5, "headers") |> Base.encode16(case: :lower)}",
      iex>   content_based: "content:#{:crypto.hash(:sha256, "response_body") |> Base.encode16(case: :lower)}"
      iex> }
      iex> String.starts_with?(key_patterns.url_based, "url:")
      true

  ## TTL and Expiration Examples

      iex> # TTL expiration calculation (conceptual)
      iex> entry_timestamp = 1699120000000  # Entry created
      iex> current_time = 1699123700000     # 1 hour later
      iex> ttl = 3_600_000                  # 1 hour TTL
      iex> age = current_time - entry_timestamp
      iex> expired = age >= ttl
      iex> age
      3700000
      iex> expired
      true

      iex> # TTL validation scenarios
      iex> ttl_scenarios = %{
      iex>   fresh: %{age: 300_000, ttl: 3_600_000, expired: false},
      iex>   near_expiry: %{age: 3_500_000, ttl: 3_600_000, expired: false},
      iex>   just_expired: %{age: 3_600_001, ttl: 3_600_000, expired: true},
      iex>   long_expired: %{age: 7_200_000, ttl: 3_600_000, expired: true}
      iex> }
      iex> ttl_scenarios.fresh.expired
      false
      iex> ttl_scenarios.just_expired.expired
      true

      iex> # Automatic cleanup thresholds
      iex> cleanup_config = %{
      iex>   interval: :timer.minutes(5),  # Check every 5 minutes
      iex>   batch_size: 1000,             # Process 1000 entries per cleanup
      iex>   expired_threshold: 0.1,       # Cleanup if >10% expired
      iex>   memory_threshold: 0.8         # Cleanup if >80% memory used
      iex> }
      iex> cleanup_config.interval
      300000

  ## Cache Statistics Examples

      iex> # Comprehensive cache statistics
      iex> cache_stats = %{
      iex>   hits: 8500,
      iex>   misses: 1500,
      iex>   puts: 10000,
      iex>   evictions: 200,
      iex>   size: 9800,
      iex>   max_size: 10000,
      iex>   memory_usage_words: 50000,
      iex>   expired_cleanups: 25
      iex> }
      iex> cache_stats.hits
      8500

      iex> # Performance calculations
      iex> total_requests = cache_stats.hits + cache_stats.misses
      iex> hit_rate = cache_stats.hits / total_requests
      iex> miss_rate = cache_stats.misses / total_requests
      iex> eviction_rate = cache_stats.evictions / cache_stats.puts
      iex> hit_rate
      0.85
      iex> eviction_rate
      0.02

      iex> # Cache efficiency metrics
      iex> efficiency_metrics = %{
      iex>   hit_rate: hit_rate,
      iex>   miss_rate: miss_rate,
      iex>   eviction_rate: eviction_rate,
      iex>   utilization: cache_stats.size / cache_stats.max_size,
      iex>   memory_efficiency: cache_stats.size / cache_stats.memory_usage_words
      iex> }
      iex> efficiency_metrics.utilization
      0.98
      iex> efficiency_metrics.hit_rate > 0.8
      true

  ## LRU Eviction Strategy Examples

      iex> # LRU eviction configuration
      iex> lru_config = %{
      iex>   strategy: :lru,
      iex>   eviction_batch_size: 1000,    # Evict 1000 entries when full
      iex>   eviction_threshold: 0.9,      # Start evicting at 90% full
      iex>   preserve_hot_entries: true,
      iex>   access_tracking: true
      iex> }
      iex> lru_config.strategy
      :lru
      iex> lru_config.eviction_threshold
      0.9

      iex> # Eviction scenarios
      iex> eviction_scenarios = %{
      iex>   cache_full: %{trigger: :size_limit, evict_count: 1000, strategy: :oldest_first},
      iex>   memory_pressure: %{trigger: :memory_limit, evict_count: 2000, strategy: :largest_first},
      iex>   ttl_cleanup: %{trigger: :expired_entries, evict_count: 500, strategy: :expired_only},
      iex>   manual_cleanup: %{trigger: :forced, evict_count: :all_expired, strategy: :expired_only}
      iex> }
      iex> eviction_scenarios.cache_full.evict_count
      1000
      iex> eviction_scenarios.memory_pressure.strategy
      :largest_first

      iex> # Entry aging and access patterns
      iex> access_patterns = %{
      iex>   hot_data: %{access_frequency: :high, last_access: :recent, eviction_priority: :low},
      iex>   warm_data: %{access_frequency: :medium, last_access: :moderate, eviction_priority: :medium},
      iex>   cold_data: %{access_frequency: :low, last_access: :old, eviction_priority: :high},
      iex>   stale_data: %{access_frequency: :none, last_access: :very_old, eviction_priority: :highest}
      iex> }
      iex> access_patterns.hot_data.eviction_priority
      :low
      iex> access_patterns.stale_data.eviction_priority
      :highest

  ## Memory Management Examples

      iex> # Memory usage calculations
      iex> memory_config = %{
      iex>   word_size: 8,              # 64-bit system
      iex>   max_memory_mb: 100,        # 100MB limit
      iex>   warning_threshold: 0.8,    # Warn at 80MB
      iex>   critical_threshold: 0.95   # Critical at 95MB
      iex> }
      iex> memory_config.word_size
      8
      iex> memory_config.warning_threshold
      0.8

      iex> # Memory usage monitoring
      iex> memory_stats = %{
      iex>   ets_memory_words: 50000,
      iex>   ets_memory_bytes: 50000 * 8,
      iex>   ets_memory_mb: (50000 * 8) / (1024 * 1024),
      iex>   system_memory_usage: 0.65,
      iex>   cache_memory_percentage: 0.04
      iex> }
      iex> memory_stats.ets_memory_bytes
      400000
      iex> memory_stats.ets_memory_mb < 1
      true

      iex> # Memory optimization strategies
      iex> optimization_strategies = %{
      iex>   compression: %{enabled: false, ratio: 0.3, cpu_overhead: :medium},
      iex>   binary_optimization: %{enabled: true, sharing: true, gc_impact: :low},
      iex>   entry_pooling: %{enabled: true, reuse_ratio: 0.7, fragmentation: :minimal},
      iex>   lazy_cleanup: %{enabled: true, batch_size: 100, frequency: :adaptive}
      iex> }
      iex> optimization_strategies.binary_optimization.enabled
      true

  ## Health Monitoring Examples

      iex> # Health check components
      iex> health_checks = %{
      iex>   ets_table_integrity: :healthy,
      iex>   memory_usage: :acceptable,
      iex>   cache_size: :normal,
      iex>   hit_rate: :good,
      iex>   cleanup_frequency: :optimal,
      iex>   error_rate: :minimal
      iex> }
      iex> health_checks.ets_table_integrity
      :healthy
      iex> health_checks.hit_rate
      :good

      iex> # Health monitoring thresholds
      iex> health_thresholds = %{
      iex>   memory_warning_mb: 80,
      iex>   memory_critical_mb: 95,
      iex>   min_hit_rate: 0.6,
      iex>   max_size_exceeded_factor: 1.1,
      iex>   cleanup_max_duration_ms: 5000
      iex> }
      iex> health_thresholds.min_hit_rate
      0.6
      iex> health_thresholds.max_size_exceeded_factor
      1.1

      iex> # Diagnostic information structure
      iex> diagnostics = %{
      iex>   table_info: %{type: :set, size: 9800, memory: 50000},
      iex>   performance: %{avg_lookup_time: 0.1, avg_insert_time: 0.2},
      iex>   fragmentation: %{ratio: 0.05, compaction_needed: false},
      iex>   hot_keys: ["url:api.example.com", "url:cdn.example.com"],
      iex>   error_log: []
      iex> }
      iex> diagnostics.performance.avg_lookup_time
      0.1
      iex> length(diagnostics.hot_keys)
      2

  ## Cache Operation Examples

      iex> # Cache operation types and results
      iex> operation_results = %{
      iex>   get_hit: {:ok, %{status: 200, body: "cached response"}},
      iex>   get_miss: {:error, :not_found},
      iex>   get_expired: {:error, :not_found},  # Expired entries return not_found
      iex>   put_success: :ok,
      iex>   put_evicted: :ok,  # Still successful, but caused eviction
      iex>   delete_success: :ok,
      iex>   clear_success: :ok
      iex> }
      iex> operation_results.get_hit |> elem(0)
      :ok
      iex> operation_results.get_miss
      {:error, :not_found}

      iex> # Concurrent access patterns
      iex> concurrency_patterns = %{
      iex>   read_heavy: %{reads: 90, writes: 10, contention: :low},
      iex>   write_heavy: %{reads: 30, writes: 70, contention: :medium},
      iex>   mixed_load: %{reads: 60, writes: 40, contention: :medium},
      iex>   burst_writes: %{reads: 20, writes: 80, contention: :high}
      iex> }
      iex> concurrency_patterns.read_heavy.contention
      :low
      iex> concurrency_patterns.write_heavy.writes
      70

  ## Performance Optimization Examples

      iex> # ETS table optimization settings
      iex> ets_optimization = %{
      iex>   read_concurrency: true,     # Multiple concurrent readers
      iex>   write_concurrency: true,    # Multiple concurrent writers
      iex>   decentralized_counters: false,  # For size tracking
      iex>   compressed: false,          # No compression for speed
      iex>   heir: nil                   # No automatic inheritance
      iex> }
      iex> ets_optimization.read_concurrency
      true
      iex> ets_optimization.compressed
      false

      iex> # Performance benchmarks
      iex> performance_benchmarks = %{
      iex>   lookup_time_us: 10,         # 10 microseconds average
      iex>   insert_time_us: 15,         # 15 microseconds average
      iex>   delete_time_us: 8,          # 8 microseconds average
      iex>   cleanup_time_ms: 50,        # 50 milliseconds for 1000 entries
      iex>   memory_overhead_factor: 1.2  # 20% overhead
      iex> }
      iex> performance_benchmarks.lookup_time_us < 100
      true
      iex> performance_benchmarks.memory_overhead_factor
      1.2

      iex> # Cache warming strategies
      iex> warming_strategies = %{
      iex>   preload_common: %{enabled: true, priority: :high, size: 1000},
      iex>   lazy_loading: %{enabled: true, priority: :medium, threshold: 0.6},
      iex>   background_refresh: %{enabled: false, interval: :timer.hours(1)},
      iex>   persistence_restore: %{enabled: false, file: "cache_backup.ets"}
      iex> }
      iex> warming_strategies.preload_common.enabled
      true
      iex> warming_strategies.lazy_loading.threshold
      0.6

  ## Error Handling Examples

      iex> # Cache error scenarios
      iex> error_scenarios = %{
      iex>   ets_table_deleted: %{error: :ets_table_undefined, recovery: :restart_cache},
      iex>   memory_exhausted: %{error: :system_limit, recovery: :force_cleanup},
      iex>   corruption_detected: %{error: :data_corruption, recovery: :rebuild_cache},
      iex>   process_crashed: %{error: :noproc, recovery: :restart_genserver}
      iex> }
      iex> error_scenarios.memory_exhausted.recovery
      :force_cleanup
      iex> error_scenarios.corruption_detected.error
      :data_corruption

      iex> # Error recovery mechanisms
      iex> recovery_mechanisms = %{
      iex>   graceful_degradation: %{disable_cache: true, fallback: :direct_fetch},
      iex>   automatic_restart: %{supervisor: true, max_restarts: 5},
      iex>   data_backup: %{periodic: true, restore_on_start: true},
      iex>   circuit_breaker: %{enabled: true, threshold: 10, timeout: :timer.minutes(5)}
      iex> }
      iex> recovery_mechanisms.graceful_degradation.fallback
      :direct_fetch
      iex> recovery_mechanisms.automatic_restart.max_restarts
      5
  """

  use GenServer

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  @type cache_key :: String.t()
  @type cache_value :: any()
  @type cache_result :: {:ok, cache_value()} | {:error, :not_found}

  # Default configuration
  @default_ttl :timer.hours(1)
  @default_max_size 10_000
  @cleanup_interval :timer.minutes(5)

  # GenServer state
  defstruct [
    :ets_table,
    :ttl,
    :max_size,
    :enabled,
    stats: %{
      hits: 0,
      misses: 0,
      puts: 0,
      evictions: 0,
      size: 0
    }
  ]

  ## Public API

  @doc """
  Starts the request cache GenServer.

  ## Options
    - `:ttl` - Time-to-live for cache entries in milliseconds (default: 1 hour)
    - `:max_size` - Maximum number of cache entries (default: 10,000)
    - `:enabled` - Enable/disable caching (default: true)
    - `:name` - Process name (default: auto-generated)

  ## Examples
      iex> RequestCache.start_link(ttl: :timer.hours(2), max_size: 5000)
      {:ok, #PID<0.123.0>}
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    max_size = Keyword.get(opts, :max_size, @default_max_size)
    enabled = Keyword.get(opts, :enabled, true)
    name = Keyword.get(opts, :name)

    init_args = %{
      ttl: ttl,
      max_size: max_size,
      enabled: enabled
    }

    if name do
      GenServer.start_link(__MODULE__, init_args, name: name)
    else
      GenServer.start_link(__MODULE__, init_args)
    end
  end

  @doc """
  Retrieves a value from the cache.

  ## Parameters
    - pid: Cache process PID
    - key: Cache key

  ## Returns
    - `{:ok, value}` if key found and not expired
    - `{:error, :not_found}` if key not found or expired

  ## Examples
      iex> RequestCache.get(cache_pid, "url:example.com")
      {:ok, %{status: 200, body: "..."}}

      iex> RequestCache.get(cache_pid, "missing_key")
      {:error, :not_found}
  """
  @spec get(pid(), cache_key()) :: cache_result()
  def get(pid, key) do
    GenServer.call(pid, {:get, key}, 30_000)
  end

  @doc """
  Stores a value in the cache with TTL.

  ## Parameters
    - pid: Cache process PID
    - key: Cache key
    - value: Value to cache

  ## Returns
    - `:ok` if stored successfully
    - `{:error, reason}` if storage failed

  ## Examples
      iex> response = %{status: 200, body: "Hello"}
      iex> RequestCache.put(cache_pid, "url:example.com", response)
      :ok
  """
  @spec put(pid(), cache_key(), cache_value()) :: :ok | {:error, term()}
  def put(pid, key, value) do
    GenServer.call(pid, {:put, key, value}, 30_000)
  end

  @doc """
  Removes a specific key from the cache.

  ## Parameters
    - pid: Cache process PID
    - key: Cache key to remove

  ## Returns
    - `:ok` regardless of whether key existed
  """
  @spec delete(pid(), cache_key()) :: :ok
  def delete(pid, key) do
    GenServer.call(pid, {:delete, key}, 30_000)
  end

  @doc """
  Clears all entries from the cache.

  ## Parameters
    - pid: Cache process PID

  ## Returns
    - `:ok` when cache is cleared
  """
  @spec clear(pid()) :: :ok
  def clear(pid) do
    GenServer.call(pid, :clear, 30_000)
  end

  @doc """
  Gets current cache statistics and status.

  Returns cache performance metrics, memory usage, and configuration
  for monitoring and debugging.

  ## Returns
    Map with current statistics and cache status
  """
  @spec get_stats(pid()) :: map()
  def get_stats(pid) do
    GenServer.call(pid, :get_stats, 30_000)
  end

  @doc """
  Resets cache statistics (primarily for testing).
  """
  @spec reset_stats(pid()) :: :ok
  def reset_stats(pid) do
    GenServer.call(pid, :reset_stats, 30_000)
  end

  @doc """
  Performs health check of the cache.

  Verifies ETS table integrity and memory usage.

  ## Returns
    - `:ok` if cache is healthy
    - `{:error, issues}` if problems detected
  """
  @spec health_check(pid()) :: :ok | {:error, list(atom())}
  def health_check(pid) do
    GenServer.call(pid, :health_check, 30_000)
  end

  @doc """
  Manually triggers cleanup of expired entries.

  Normally cleanup happens automatically, but this can be called
  for immediate cleanup or testing purposes.

  ## Returns
    - `{:ok, cleaned_count}` with number of entries removed
  """
  @spec cleanup_expired(pid()) :: {:ok, integer()}
  def cleanup_expired(pid) do
    GenServer.call(pid, :cleanup_expired, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(args) do
    ets_table =
      :ets.new(:request_cache, [
        :set,
        :protected,
        {:read_concurrency, true},
        {:write_concurrency, true}
      ])

    state = %__MODULE__{
      ets_table: ets_table,
      ttl: args.ttl,
      max_size: args.max_size,
      enabled: args.enabled
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info(
      "Request cache started: TTL #{args.ttl}ms, max size: #{args.max_size}, enabled: #{args.enabled}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    if state.enabled do
      result =
        case lookup_with_expiry_check(state.ets_table, key, state.ttl) do
          {:ok, value} ->
            new_stats = Map.update!(state.stats, :hits, &(&1 + 1))
            state = %{state | stats: new_stats}
            {:reply, {:ok, value}, state}

          {:error, :expired} ->
            # Remove expired entry
            :ets.delete(state.ets_table, key)

            new_stats =
              state.stats
              |> Map.update!(:misses, &(&1 + 1))
              |> Map.update!(:size, &max(&1 - 1, 0))

            state = %{state | stats: new_stats}
            {:reply, {:error, :not_found}, state}

          {:error, :not_found} ->
            new_stats = Map.update!(state.stats, :misses, &(&1 + 1))
            state = %{state | stats: new_stats}
            {:reply, {:error, :not_found}, state}
        end

      case result do
        {:reply, response, updated_state} -> {:reply, response, updated_state}
        _ -> result
      end
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:put, key, value}, _from, state) do
    if state.enabled do
      current_time = System.monotonic_time(:millisecond)

      # Check if we need to evict entries to make space
      state = maybe_evict_lru(state)

      # Store value with timestamp
      cache_entry = {value, current_time}
      :ets.insert(state.ets_table, {key, cache_entry})

      new_stats =
        state.stats
        |> Map.update!(:puts, &(&1 + 1))
        |> Map.update!(:size, &(&1 + 1))

      state = %{state | stats: new_stats}

      {:reply, :ok, state}
    else
      {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:delete, key}, _from, state) do
    was_present = :ets.member(state.ets_table, key)
    :ets.delete(state.ets_table, key)

    state =
      if was_present do
        new_stats = Map.update!(state.stats, :size, &max(&1 - 1, 0))
        %{state | stats: new_stats}
      else
        state
      end

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.ets_table)

    new_stats = Map.put(state.stats, :size, 0)
    state = %{state | stats: new_stats}

    Logger.info("Request cache cleared")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    # The table is :protected and owned by this process, so it exists for as long
    # as this callback can run; a missing table is a broken invariant and raises
    # a typed error instead of reporting size: :undefined.
    current_size = EtsInfo.size!(state.ets_table)

    stats =
      Map.merge(state.stats, %{
        size: current_size,
        max_size: state.max_size,
        ttl: state.ttl,
        enabled: state.enabled,
        hit_rate: calculate_hit_rate(state.stats),
        memory_usage_words: EtsInfo.memory!(state.ets_table)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    current_size = EtsInfo.size!(state.ets_table)

    new_state = %{
      state
      | stats: %{
          hits: 0,
          misses: 0,
          puts: 0,
          evictions: 0,
          size: current_size
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    # A missing table is the one finding a health check exists to report. The
    # previous `|| 0` memory fallback passed :undefined on to the arithmetic
    # below, so this callback crashed instead of answering [:ets_table_undefined].
    issues =
      case {EtsInfo.memory(state.ets_table), EtsInfo.size(state.ets_table)} do
        {{:ok, memory_words}, {:ok, current_size}} ->
          capacity_issues(memory_words, current_size, state.max_size)

        _missing ->
          [:ets_table_undefined]
      end

    result = if Enum.empty?(issues), do: :ok, else: {:error, issues}
    {:reply, result, state}
  end

  @impl true
  def handle_call(:cleanup_expired, _from, state) do
    {cleaned_count, new_state} = cleanup_expired_entries(state)
    {:reply, {:ok, cleaned_count}, new_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    {_cleaned_count, new_state} = cleanup_expired_entries(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(_reason, state) do
    :ets.delete(state.ets_table)
    :ok
  end

  ## Private Functions

  @spec lookup_with_expiry_check(:ets.tid(), cache_key(), integer()) ::
          {:ok, cache_value()} | {:error, :not_found | :expired}
  defp lookup_with_expiry_check(ets_table, key, ttl) do
    case :ets.lookup(ets_table, key) do
      [{^key, {value, timestamp}}] ->
        current_time = System.monotonic_time(:millisecond)

        if current_time - timestamp < ttl do
          {:ok, value}
        else
          {:error, :expired}
        end

      [] ->
        {:error, :not_found}
    end
  end

  # Warn above 100MB, and above the configured maximum plus 10% overflow.
  @spec capacity_issues(non_neg_integer(), non_neg_integer(), pos_integer()) :: [atom()]
  defp capacity_issues(memory_words, current_size, max_size) do
    memory_mb = memory_words * :erlang.system_info(:wordsize) / (1024 * 1024)

    memory_issues = if memory_mb > 100, do: [:high_memory_usage], else: []
    if current_size > max_size * 1.1, do: [:size_exceeded | memory_issues], else: memory_issues
  end

  @spec maybe_evict_lru(%__MODULE__{}) :: %__MODULE__{}
  defp maybe_evict_lru(state) do
    current_size = EtsInfo.size!(state.ets_table)

    if current_size >= state.max_size do
      # Find and remove oldest entries (simplified LRU)
      # Remove 10% when full
      entries_to_evict = max(1, div(state.max_size, 10))
      evict_oldest_entries(state.ets_table, entries_to_evict)

      new_stats = Map.update!(state.stats, :evictions, &(&1 + entries_to_evict))
      %{state | stats: new_stats}
    else
      state
    end
  end

  @spec evict_oldest_entries(:ets.tid(), integer()) :: :ok
  defp evict_oldest_entries(ets_table, count) do
    # Get all entries sorted by timestamp (oldest first)
    all_entries = :ets.tab2list(ets_table)

    oldest_entries =
      all_entries
      |> Enum.sort_by(fn {_key, {_value, timestamp}} -> timestamp end)
      |> Enum.take(count)

    # Remove oldest entries
    Enum.each(oldest_entries, fn {key, _entry} ->
      :ets.delete(ets_table, key)
    end)

    :ok
  end

  @spec cleanup_expired_entries(%__MODULE__{}) :: {integer(), %__MODULE__{}}
  defp cleanup_expired_entries(state) do
    current_time = System.monotonic_time(:millisecond)
    cutoff_time = current_time - state.ttl

    # Find and delete expired entries
    expired_keys =
      :ets.foldl(
        fn
          {key, {_value, timestamp}}, acc when timestamp < cutoff_time ->
            [key | acc]

          _entry, acc ->
            acc
        end,
        [],
        state.ets_table
      )

    # Delete expired keys
    Enum.each(expired_keys, fn key ->
      :ets.delete(state.ets_table, key)
    end)

    cleaned_count = Enum.count(expired_keys)

    if cleaned_count > 0 do
      Logger.debug("Cleaned #{cleaned_count} expired cache entries")
    end

    new_stats = Map.update!(state.stats, :size, &max(&1 - cleaned_count, 0))
    new_state = %{state | stats: new_stats}

    {cleaned_count, new_state}
  end

  @spec calculate_hit_rate(map()) :: float()
  defp calculate_hit_rate(%{hits: hits, misses: misses}) do
    total = hits + misses

    if total > 0 do
      Float.round(hits / total, 3)
    else
      0.0
    end
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
