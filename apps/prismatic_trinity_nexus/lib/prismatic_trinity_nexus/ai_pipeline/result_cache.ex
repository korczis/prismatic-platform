defmodule PrismaticTrinityNexus.AIPipeline.ResultCache do
  @moduledoc """
  ETS-backed analysis result cache for the AI Pipeline.

  Caches AI analysis results to avoid redundant API calls when
  the same data is analyzed by the same model within a time window.

  Features:
  - Content-addressed cache keys (SHA-256 of model + prompt + data)
  - Configurable TTL per cache entry (default 30 minutes)
  - LRU eviction when cache exceeds max entries
  - Hit/miss statistics for cost optimization
  - Per-investigation cache isolation
  """

  use GenServer
  require Logger

  @default_ttl_ms 30 * 60_000
  @max_entries 5_000
  @eviction_batch_size 500
  @stats_report_interval 300_000

  defstruct [
    :table,
    :stats,
    :config
  ]

  # --- Public API ---

  @doc """
  Looks up a cached analysis result.

  Returns `{:ok, cached_result}` on cache hit, `:miss` otherwise.
  """
  @spec get(atom(), String.t(), map()) :: {:ok, map()} | :miss
  def get(model, prompt_hash, data) do
    GenServer.call(__MODULE__, {:get, build_cache_key(model, prompt_hash, data)})
  end

  @doc """
  Stores an analysis result in the cache.

  ## Options

  - `:ttl_ms` - time-to-live in milliseconds (default: 30 minutes)
  """
  @spec put(atom(), String.t(), map(), map(), keyword()) :: :ok
  def put(model, prompt_hash, data, result, opts \\ []) do
    ttl_ms = Keyword.get(opts, :ttl_ms, @default_ttl_ms)
    GenServer.cast(__MODULE__, {:put, build_cache_key(model, prompt_hash, data), result, ttl_ms})
  end

  @doc """
  Invalidates all cache entries for a specific investigation.
  """
  @spec invalidate_investigation(String.t()) :: :ok
  def invalidate_investigation(investigation_id) do
    GenServer.cast(__MODULE__, {:invalidate_investigation, investigation_id})
  end

  @doc """
  Clears the entire cache.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  @doc """
  Returns cache statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Returns the number of entries currently in the cache.
  """
  @spec size() :: non_neg_integer()
  def size do
    GenServer.call(__MODULE__, :size)
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    table = :ets.new(:ai_pipeline_result_cache, [:set, :private])

    state = %__MODULE__{
      table: table,
      stats: %{
        hits: 0,
        misses: 0,
        puts: 0,
        evictions: 0,
        invalidations: 0,
        expired_cleanups: 0
      },
      config: %{
        default_ttl_ms: @default_ttl_ms,
        max_entries: @max_entries,
        eviction_batch_size: @eviction_batch_size
      }
    }

    schedule_stats_report()
    schedule_expiry_cleanup()

    Logger.info("ResultCache initialized: max_entries=#{@max_entries} ttl=#{@default_ttl_ms}ms")
    {:ok, state}
  end

  @impl true
  def handle_call({:get, cache_key}, _from, state) do
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(state.table, cache_key) do
      [{^cache_key, entry}] ->
        if now <= entry.expires_at do
          # Update last accessed time for LRU
          updated_entry = %{entry | last_accessed: now, access_count: entry.access_count + 1}
          :ets.insert(state.table, {cache_key, updated_entry})

          new_stats = %{state.stats | hits: state.stats.hits + 1}
          {:reply, {:ok, entry.result}, %{state | stats: new_stats}}
        else
          # Expired entry -- remove it
          :ets.delete(state.table, cache_key)
          new_stats = %{state.stats | misses: state.stats.misses + 1, expired_cleanups: state.stats.expired_cleanups + 1}
          {:reply, :miss, %{state | stats: new_stats}}
        end

      [] ->
        new_stats = %{state.stats | misses: state.stats.misses + 1}
        {:reply, :miss, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.table)
    Logger.info("ResultCache cleared")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    total_requests = state.stats.hits + state.stats.misses
    hit_rate = if total_requests > 0, do: state.stats.hits / total_requests * 100, else: 0.0

    stats = %{
      hits: state.stats.hits,
      misses: state.stats.misses,
      hit_rate_pct: Float.round(hit_rate, 1),
      total_requests: total_requests,
      puts: state.stats.puts,
      evictions: state.stats.evictions,
      invalidations: state.stats.invalidations,
      expired_cleanups: state.stats.expired_cleanups,
      current_entries: :ets.info(state.table, :size),
      max_entries: @max_entries,
      memory_bytes: :ets.info(state.table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:size, _from, state) do
    {:reply, :ets.info(state.table, :size), state}
  end

  @impl true
  def handle_cast({:put, cache_key, result, ttl_ms}, state) do
    now = System.monotonic_time(:millisecond)

    entry = %{
      result: result,
      created_at: now,
      expires_at: now + ttl_ms,
      last_accessed: now,
      access_count: 0,
      investigation_id: Map.get(result, :investigation_id)
    }

    # Evict if at capacity
    new_state =
      if :ets.info(state.table, :size) >= @max_entries do
        evict_lru_entries(state)
      else
        state
      end

    :ets.insert(new_state.table, {cache_key, entry})
    new_stats = %{new_state.stats | puts: new_state.stats.puts + 1}

    {:noreply, %{new_state | stats: new_stats}}
  end

  @impl true
  def handle_cast({:invalidate_investigation, investigation_id}, state) do
    invalidated_count = invalidate_by_investigation(state.table, investigation_id)
    new_stats = %{state.stats | invalidations: state.stats.invalidations + invalidated_count}

    if invalidated_count > 0 do
      Logger.debug("Invalidated #{invalidated_count} cache entries for investigation #{investigation_id}")
    end

    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleaned = cleanup_expired_entries(state.table)
    new_stats = %{state.stats | expired_cleanups: state.stats.expired_cleanups + cleaned}

    schedule_expiry_cleanup()
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_info(:report_stats, state) do
    total_requests = state.stats.hits + state.stats.misses

    if total_requests > 0 do
      hit_rate = state.stats.hits / total_requests * 100

      Logger.info(
        "ResultCache stats: entries=#{:ets.info(state.table, :size)} " <>
          "hit_rate=#{Float.round(hit_rate, 1)}% " <>
          "hits=#{state.stats.hits} misses=#{state.stats.misses} " <>
          "evictions=#{state.stats.evictions}"
      )
    end

    schedule_stats_report()
    {:noreply, state}
  end

  # --- Private helpers ---

  @spec build_cache_key(atom(), String.t(), map()) :: binary()
  defp build_cache_key(model, prompt_hash, data) do
    data_hash =
      data
      |> :erlang.term_to_binary()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)
      |> binary_part(0, 16)

    "#{model}:#{prompt_hash}:#{data_hash}"
  end

  defp evict_lru_entries(state) do
    entries =
      :ets.tab2list(state.table)
      |> Enum.sort_by(fn {_key, entry} -> entry.last_accessed end, :asc)
      |> Enum.take(@eviction_batch_size)

    Enum.each(entries, fn {key, _entry} ->
      :ets.delete(state.table, key)
    end)

    evicted = length(entries)
    new_stats = %{state.stats | evictions: state.stats.evictions + evicted}

    Logger.debug("Evicted #{evicted} LRU cache entries")

    %{state | stats: new_stats}
  end

  defp invalidate_by_investigation(table, investigation_id) do
    entries_to_delete =
      :ets.tab2list(table)
      |> Enum.filter(fn {_key, entry} -> entry.investigation_id == investigation_id end)

    Enum.each(entries_to_delete, fn {key, _entry} ->
      :ets.delete(table, key)
    end)

    length(entries_to_delete)
  end

  defp cleanup_expired_entries(table) do
    now = System.monotonic_time(:millisecond)

    expired =
      :ets.tab2list(table)
      |> Enum.filter(fn {_key, entry} -> now > entry.expires_at end)

    Enum.each(expired, fn {key, _entry} ->
      :ets.delete(table, key)
    end)

    length(expired)
  end

  defp schedule_stats_report do
    Process.send_after(self(), :report_stats, @stats_report_interval)
  end

  defp schedule_expiry_cleanup do
    Process.send_after(self(), :cleanup_expired, 60_000)
  end
end
