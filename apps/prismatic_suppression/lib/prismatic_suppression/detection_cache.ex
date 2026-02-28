defmodule PrismaticSuppression.DetectionCache do
  @moduledoc """
  High-performance cache for suppression detection results.

  Implements an ETS-backed cache with TTL expiration and LRU eviction
  for storing detection results. This reduces redundant analysis of
  previously examined content.

  ## Features

  - Configurable TTL per entry
  - LRU eviction when capacity reached
  - Atomic get/put operations
  - Statistics tracking for cache performance
  - Automatic periodic cleanup

  ## Architecture

  Uses two ETS tables:
  - Main cache table for key-value storage
  - Metadata table for TTL and access tracking
  """

  use GenServer
  require Logger

  @type cache_key :: String.t() | atom()
  @type cache_value :: term()
  @type cache_entry :: %{
          key: cache_key(),
          value: cache_value(),
          inserted_at: DateTime.t(),
          last_accessed_at: DateTime.t(),
          ttl_seconds: non_neg_integer(),
          access_count: non_neg_integer()
        }

  # ETS tables
  @cache_table :prismatic_suppression_detection_cache
  @meta_table :prismatic_suppression_detection_cache_meta

  # Default configuration
  @default_ttl_seconds 3600  # 1 hour
  @max_entries 10_000
  @cleanup_interval_ms 60_000  # 1 minute

  ## Client API

  @doc """
  Starts the DetectionCache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Retrieves a value from the cache.

  Returns `{:ok, value}` if found and not expired, `nil` otherwise.
  Updates access time and count on successful retrieval.

  ## Parameters

  - `key` - The cache key to retrieve
  """
  @spec get(cache_key()) :: {:ok, cache_value()} | nil
  def get(key) do
    ensure_tables_exist()

    case :ets.lookup(@cache_table, key) do
      [{^key, value, inserted_at, ttl_seconds}] ->
        if expired?(inserted_at, ttl_seconds) do
          delete(key)
          nil
        else
          update_access_metadata(key)
          {:ok, value}
        end

      [] ->
        nil
    end
  end

  @doc """
  Stores a value in the cache.

  ## Parameters

  - `key` - The cache key
  - `value` - The value to store
  - `opts` - Optional keyword list:
    - `:ttl` - TTL in seconds (default: #{@default_ttl_seconds})
  """
  @spec put(cache_key(), cache_value(), keyword()) :: :ok
  def put(key, value, opts \\ []) do
    ensure_tables_exist()

    ttl = Keyword.get(opts, :ttl, @default_ttl_seconds)
    now = DateTime.utc_now()

    # Check capacity and evict if needed
    maybe_evict()

    # Store the value
    :ets.insert(@cache_table, {key, value, now, ttl})

    # Store metadata
    :ets.insert(@meta_table, {key, %{
      inserted_at: now,
      last_accessed_at: now,
      access_count: 1
    }})

    :ok
  end

  @doc """
  Deletes a key from the cache.
  """
  @spec delete(cache_key()) :: :ok
  def delete(key) do
    ensure_tables_exist()
    :ets.delete(@cache_table, key)
    :ets.delete(@meta_table, key)
    :ok
  end

  @doc """
  Clears all entries from the cache.
  """
  @spec clear() :: :ok
  def clear do
    ensure_tables_exist()
    :ets.delete_all_objects(@cache_table)
    :ets.delete_all_objects(@meta_table)
    Logger.info("[PrismaticSuppression.DetectionCache] Cache cleared")
    :ok
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    ensure_tables_exist()

    cache_size = :ets.info(@cache_table, :size)
    memory_bytes = :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize)

    meta_entries = :ets.tab2list(@meta_table)

    total_accesses =
      meta_entries
      |> Enum.map(fn {_key, meta} -> meta.access_count end)
      |> Enum.sum()

    %{
      entries: cache_size,
      max_entries: @max_entries,
      memory_bytes: memory_bytes,
      memory_mb: Float.round(memory_bytes / 1_048_576, 2),
      total_accesses: total_accesses,
      hit_rate: calculate_hit_rate(),
      default_ttl_seconds: @default_ttl_seconds
    }
  end

  @doc """
  Checks if a key exists and is not expired.
  """
  @spec exists?(cache_key()) :: boolean()
  def exists?(key) do
    case get(key) do
      {:ok, _} -> true
      nil -> false
    end
  end

  @doc """
  Gets or computes a value, storing the result if computed.

  ## Parameters

  - `key` - The cache key
  - `compute_fn` - Function that computes the value if not cached
  - `opts` - Options passed to `put/3`
  """
  @spec fetch(cache_key(), (-> cache_value()), keyword()) :: cache_value()
  def fetch(key, compute_fn, opts \\ []) do
    case get(key) do
      {:ok, value} ->
        value

      nil ->
        value = compute_fn.()
        put(key, value, opts)
        value
    end
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()

    state = %{
      max_entries: Keyword.get(opts, :max_entries, @max_entries),
      default_ttl: Keyword.get(opts, :default_ttl, @default_ttl_seconds),
      hits: 0,
      misses: 0,
      started_at: DateTime.utc_now()
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval_ms)

    Logger.info("[PrismaticSuppression.DetectionCache] Started with max_entries=#{state.max_entries}")

    {:ok, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired()
    Process.send_after(self(), :cleanup, @cleanup_interval_ms)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_tables_exist do
    if :ets.whereis(@cache_table) == :undefined do
      :ets.new(@cache_table, [:named_table, :public, :set])
    end

    if :ets.whereis(@meta_table) == :undefined do
      :ets.new(@meta_table, [:named_table, :public, :set])
    end

    :ok
  end

  defp expired?(inserted_at, ttl_seconds) do
    expiry = DateTime.add(inserted_at, ttl_seconds, :second)
    DateTime.compare(DateTime.utc_now(), expiry) == :gt
  end

  defp update_access_metadata(key) do
    case :ets.lookup(@meta_table, key) do
      [{^key, meta}] ->
        updated_meta = %{meta |
          last_accessed_at: DateTime.utc_now(),
          access_count: meta.access_count + 1
        }
        :ets.insert(@meta_table, {key, updated_meta})

      [] ->
        :ok
    end
  end

  defp maybe_evict do
    current_size = :ets.info(@cache_table, :size)

    if current_size >= @max_entries do
      evict_lru(div(@max_entries, 10))  # Evict 10% of entries
    end
  end

  defp evict_lru(count) do
    # Get entries sorted by last access time (oldest first)
    entries_to_evict =
      @meta_table
      |> :ets.tab2list()
      |> Enum.sort_by(fn {_key, meta} -> meta.last_accessed_at end, DateTime)
      |> Enum.take(count)

    Enum.each(entries_to_evict, fn {key, _meta} ->
      delete(key)
    end)

    Logger.debug("[PrismaticSuppression.DetectionCache] Evicted #{count} LRU entries")
  end

  defp cleanup_expired do
    now = DateTime.utc_now()

    expired_keys =
      @cache_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_key, _value, inserted_at, ttl} ->
        expiry = DateTime.add(inserted_at, ttl, :second)
        DateTime.compare(now, expiry) == :gt
      end)
      |> Enum.map(fn {key, _, _, _} -> key end)

    Enum.each(expired_keys, &delete/1)

    if length(expired_keys) > 0 do
      Logger.debug("[PrismaticSuppression.DetectionCache] Cleaned up #{length(expired_keys)} expired entries")
    end
  end

  defp calculate_hit_rate do
    # Simple approximation based on access counts vs entries
    meta_entries = :ets.tab2list(@meta_table)

    case length(meta_entries) do
      0 -> 0.0
      count ->
        total_accesses = Enum.sum(Enum.map(meta_entries, fn {_, m} -> m.access_count end))
        Float.round((total_accesses - count) / max(total_accesses, 1) * 100, 2)
    end
  end
end
