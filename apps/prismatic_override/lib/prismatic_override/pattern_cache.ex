defmodule PrismaticOverride.PatternCache do
  @moduledoc """
  High-performance cache for override detection patterns.

  Provides ETS-backed caching for pattern detection results,
  reducing redundant analysis of previously examined patterns.

  ## Features

  - Configurable TTL per entry
  - LRU eviction when capacity reached
  - Thread-safe access
  - Periodic cleanup
  """

  use GenServer
  require Logger

  @type cache_key :: String.t() | atom()
  @type cache_value :: term()

  # ETS table
  @cache_table :prismatic_override_pattern_cache
  @meta_table :prismatic_override_pattern_cache_meta

  # Configuration
  @default_ttl_seconds 1800  # 30 minutes
  @max_entries 5_000
  @cleanup_interval_ms 60_000

  ## Client API

  @doc """
  Starts the PatternCache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Retrieves a value from the cache.
  """
  @spec get(cache_key()) :: {:ok, cache_value()} | nil
  def get(key) do
    ensure_tables_exist()

    case :ets.lookup(@cache_table, key) do
      [{^key, value, inserted_at, ttl}] ->
        if expired?(inserted_at, ttl) do
          delete(key)
          nil
        else
          update_access(key)
          {:ok, value}
        end

      [] ->
        nil
    end
  end

  @doc """
  Stores a value in the cache.
  """
  @spec put(cache_key(), cache_value(), keyword()) :: :ok
  def put(key, value, opts \\ []) do
    ensure_tables_exist()

    ttl = Keyword.get(opts, :ttl, @default_ttl_seconds)
    now = DateTime.utc_now()

    maybe_evict()

    :ets.insert(@cache_table, {key, value, now, ttl})
    :ets.insert(@meta_table, {key, %{inserted_at: now, last_accessed_at: now, access_count: 1}})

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
  Clears all entries.
  """
  @spec clear() :: :ok
  def clear do
    ensure_tables_exist()
    :ets.delete_all_objects(@cache_table)
    :ets.delete_all_objects(@meta_table)
    :ok
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    ensure_tables_exist()

    %{
      entries: :ets.info(@cache_table, :size),
      max_entries: @max_entries,
      memory_bytes: :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize),
      default_ttl_seconds: @default_ttl_seconds
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()

    state = %{
      max_entries: Keyword.get(opts, :max_entries, @max_entries),
      default_ttl: Keyword.get(opts, :default_ttl, @default_ttl_seconds),
      started_at: DateTime.utc_now()
    }

    Process.send_after(self(), :cleanup, @cleanup_interval_ms)

    Logger.info("[PrismaticOverride.PatternCache] Started")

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

  defp expired?(inserted_at, ttl) do
    expiry = DateTime.add(inserted_at, ttl, :second)
    DateTime.compare(DateTime.utc_now(), expiry) == :gt
  end

  defp update_access(key) do
    case :ets.lookup(@meta_table, key) do
      [{^key, meta}] ->
        :ets.insert(@meta_table, {key, %{meta |
          last_accessed_at: DateTime.utc_now(),
          access_count: meta.access_count + 1
        }})

      [] ->
        :ok
    end
  end

  defp maybe_evict do
    if :ets.info(@cache_table, :size) >= @max_entries do
      evict_lru(div(@max_entries, 10))
    end
  end

  defp evict_lru(count) do
    @meta_table
    |> :ets.tab2list()
    |> Enum.sort_by(fn {_k, m} -> m.last_accessed_at end, DateTime)
    |> Enum.take(count)
    |> Enum.each(fn {key, _} -> delete(key) end)
  end

  defp cleanup_expired do
    now = DateTime.utc_now()

    @cache_table
    |> :ets.tab2list()
    |> Enum.filter(fn {_k, _v, inserted_at, ttl} ->
      DateTime.compare(now, DateTime.add(inserted_at, ttl, :second)) == :gt
    end)
    |> Enum.each(fn {key, _, _, _} -> delete(key) end)
  end
end
