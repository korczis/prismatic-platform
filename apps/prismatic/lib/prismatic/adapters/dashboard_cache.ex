defmodule Prismatic.Adapters.DashboardCache do
  @moduledoc """
  High-performance ETS-based caching for dashboard data.

  Provides intelligent caching for:
  - Dashboard statistics (30s TTL)
  - Adapter lists (60s TTL)
  - System health metrics (30s TTL)

  Cache is automatically invalidated when adapters are modified.
  """

  use GenServer
  require Logger

  @cache_table :prismatic_dashboard_cache
  @stats_key :dashboard_stats
  @adapters_key :adapter_list
  # @health_key :system_health  # Reserved for future health caching implementation

  # Cache TTLs in milliseconds
  # 30 seconds
  @stats_ttl 30_000
  # 60 seconds
  @adapters_ttl 60_000
  # @health_ttl 30_000   # 30 seconds (for future use)

  # Note: @health_key and @health_ttl are reserved for future health caching implementation

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get cached dashboard stats or fetch fresh if expired.
  """
  @spec get_dashboard_stats() :: map()
  def get_dashboard_stats do
    case get_cached(@stats_key) do
      {:hit, stats} ->
        Logger.debug("Dashboard cache hit for stats")
        stats

      :miss ->
        Logger.debug("Dashboard cache miss for stats, fetching fresh")
        stats = Prismatic.Adapters.get_dashboard_stats_uncached()
        put_cached(@stats_key, stats, @stats_ttl)
        stats
    end
  end

  @doc """
  Get cached adapter list or fetch fresh if expired.
  """
  @spec get_adapter_list() :: [map()]
  def get_adapter_list do
    case get_cached(@adapters_key) do
      {:hit, adapters} ->
        Logger.debug("Dashboard cache hit for adapter list")
        adapters

      :miss ->
        Logger.debug("Dashboard cache miss for adapter list, fetching fresh")
        adapters = Prismatic.Adapters.list_adapters()

        # Transform adapters for dashboard display
        adapter_data =
          Enum.map(adapters, fn adapter ->
            %{
              id: adapter.id,
              name: adapter.name,
              type: adapter.type,
              healthy: adapter.healthy,
              operations: adapter.operations_per_second,
              latency: adapter.average_latency_ms,
              status: adapter.status,
              description: adapter.description,
              total_operations: adapter.total_operations,
              error_count: adapter.error_count,
              last_health_check: adapter.last_health_check
            }
          end)
          |> Enum.sort_by(& &1.name)

        put_cached(@adapters_key, adapter_data, @adapters_ttl)
        adapter_data
    end
  end

  @doc """
  Invalidate cache when adapters are modified.
  """
  @spec invalidate_adapter_cache() :: :ok
  def invalidate_adapter_cache do
    GenServer.cast(__MODULE__, :invalidate_adapters)
  end

  @doc """
  Invalidate all cached dashboard data.
  """
  @spec invalidate_all() :: :ok
  def invalidate_all do
    GenServer.cast(__MODULE__, :invalidate_all)
  end

  @doc """
  Get cache statistics for monitoring.
  """
  @spec get_cache_stats() :: map()
  def get_cache_stats do
    GenServer.call(__MODULE__, :get_cache_stats, 5_000)
  end

  ## Private Functions

  defp get_cached(key) do
    case :ets.lookup(@cache_table, key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:hit, value}
        else
          # Expired, clean up
          :ets.delete(@cache_table, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_cached(key, value, ttl_ms) do
    expires_at = System.monotonic_time(:millisecond) + ttl_ms
    :ets.insert(@cache_table, {key, value, expires_at})
    :ok
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS table for caching
    @cache_table =
      :ets.new(@cache_table, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: false
      ])

    # Schedule periodic cleanup of expired entries
    schedule_cleanup()

    Logger.info("Dashboard cache initialized with table: #{@cache_table}")

    {:ok,
     %{
       hit_count: 0,
       miss_count: 0,
       invalidation_count: 0,
       last_cleanup: System.monotonic_time(:millisecond)
     }}
  end

  @impl true
  def handle_cast(:invalidate_adapters, state) do
    :ets.delete(@cache_table, @adapters_key)
    # Stats depend on adapter data
    :ets.delete(@cache_table, @stats_key)

    Logger.debug("Invalidated adapter cache")

    {:noreply, %{state | invalidation_count: state.invalidation_count + 1}}
  end

  @impl true
  def handle_cast(:invalidate_all, state) do
    :ets.delete_all_objects(@cache_table)

    Logger.debug("Invalidated all dashboard cache")

    {:noreply, %{state | invalidation_count: state.invalidation_count + 1}}
  end

  @impl true
  def handle_call(:get_cache_stats, _from, state) do
    table_info = :ets.info(@cache_table)

    stats = %{
      hits: state.hit_count,
      misses: state.miss_count,
      invalidations: state.invalidation_count,
      entries: Map.get(table_info, :size),
      memory_words: Map.get(table_info, :memory),
      last_cleanup: state.last_cleanup
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleanup_expired_entries()
    schedule_cleanup()

    {:noreply, %{state | last_cleanup: System.monotonic_time(:millisecond)}}
  end

  ## Private Helpers

  defp schedule_cleanup do
    # Clean up expired entries every 60 seconds
    Process.send_after(self(), :cleanup_expired, 60_000)
  end

  defp cleanup_expired_entries do
    now = System.monotonic_time(:millisecond)

    # Find and delete expired entries using correct match specification
    expired_count =
      :ets.select_delete(@cache_table, [
        {{:"$1", :"$2", :"$3"}, [{:<, :"$3", now}], [true]}
      ])

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired cache entries")
    end
  end

  # Helper function for testing
  @doc false
  def cleanup_expired_entries_test do
    cleanup_expired_entries()
    :ok
  end
end
