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
  """

  use GenServer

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
    GenServer.call(pid, {:get, key})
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
    GenServer.call(pid, {:put, key, value})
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
    GenServer.call(pid, {:delete, key})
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
    GenServer.call(pid, :clear)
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
    GenServer.call(pid, :get_stats)
  end

  @doc """
  Resets cache statistics (primarily for testing).
  """
  @spec reset_stats(pid()) :: :ok
  def reset_stats(pid) do
    GenServer.call(pid, :reset_stats)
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
    GenServer.call(pid, :health_check)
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
    GenServer.call(pid, :cleanup_expired)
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
    current_size = :ets.info(state.ets_table, :size) || 0

    stats =
      Map.merge(state.stats, %{
        size: current_size,
        max_size: state.max_size,
        ttl: state.ttl,
        enabled: state.enabled,
        hit_rate: calculate_hit_rate(state.stats),
        memory_usage_words: :ets.info(state.ets_table, :memory) || 0
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    current_size = :ets.info(state.ets_table, :size) || 0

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
    issues = []

    # Check ETS table existence and integrity
    issues =
      case :ets.info(state.ets_table) do
        :undefined -> [:ets_table_undefined | issues]
        _ -> issues
      end

    # Check memory usage (warn if > 100MB)
    memory_words = :ets.info(state.ets_table, :memory) || 0
    memory_mb = memory_words * :erlang.system_info(:wordsize) / (1024 * 1024)

    issues =
      if memory_mb > 100 do
        [:high_memory_usage | issues]
      else
        issues
      end

    # Check size against configured maximum
    current_size = :ets.info(state.ets_table, :size) || 0
    # Allow 10% overflow
    issues =
      if current_size > state.max_size * 1.1 do
        [:size_exceeded | issues]
      else
        issues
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

  @spec maybe_evict_lru(%__MODULE__{}) :: %__MODULE__{}
  defp maybe_evict_lru(state) do
    current_size = :ets.info(state.ets_table, :size) || 0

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

    cleaned_count = length(expired_keys)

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
