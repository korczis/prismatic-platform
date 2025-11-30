defmodule PrismaticCer.Cache do
  @moduledoc """
  ETS-based caching for CER compliance data.

  Provides high-performance caching with configurable TTL:
  - Screening results (1 hour TTL)
  - Vetting results (6 hours TTL)
  - Risk assessments (30 minutes TTL)
  - Monitoring state (persistent)

  ## Cache Tables

  - `:cer_cache` - General purpose cache
  - `:cer_screening` - Employee screening results
  - `:cer_vetting` - Supplier vetting results
  - `:cer_risk` - Risk assessments
  - `:cer_monitoring` - Monitoring state

  ## Usage

      # Store value
      Cache.put(:cer_cache, "key", value, ttl: 3600)

      # Retrieve value
      {:ok, value} = Cache.get(:cer_cache, "key")

      # Delete value
      :ok = Cache.delete(:cer_cache, "key")
  """

  use GenServer

  require Logger

  @tables [
    {:cer_cache, 3600},
    {:cer_screening, 3600},
    {:cer_vetting, 21_600},
    {:cer_risk, 1800},
    {:cer_monitoring, :infinity}
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the cache manager.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a value from cache.

  Returns `{:ok, value}` if found and not expired, `:miss` otherwise.
  """
  @spec get(atom(), term()) :: {:ok, term()} | :miss
  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value, expires_at}] ->
        if expires_at == :infinity or expires_at > System.monotonic_time(:second) do
          {:ok, value}
        else
          :ets.delete(table, key)
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      :miss
  end

  @doc """
  Puts a value into cache with optional TTL.

  ## Options

  - `:ttl` - Time to live in seconds (default: table default)
  """
  @spec put(atom(), term(), term(), keyword()) :: :ok
  def put(table, key, value, opts \\ []) do
    default_ttl = get_default_ttl(table)
    ttl = Keyword.get(opts, :ttl, default_ttl)

    expires_at =
      case ttl do
        :infinity -> :infinity
        seconds -> System.monotonic_time(:second) + seconds
      end

    :ets.insert(table, {key, value, expires_at})
    :ok
  rescue
    ArgumentError ->
      Logger.warning("Cache table #{table} not found, creating...")
      ensure_table(table)
      :ets.insert(table, {key, value, System.monotonic_time(:second) + 3600})
      :ok
  end

  @doc """
  Deletes a value from cache.
  """
  @spec delete(atom(), term()) :: :ok
  def delete(table, key) do
    :ets.delete(table, key)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Clears all entries from a cache table.
  """
  @spec clear(atom()) :: :ok
  def clear(table) do
    :ets.delete_all_objects(table)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Gets cache statistics.
  """
  @spec stats() :: map()
  def stats do
    @tables
    |> Enum.map(fn {table, _ttl} ->
      size =
        case :ets.info(table, :size) do
          :undefined -> 0
          n -> n
        end

      {table, %{size: size}}
    end)
    |> Map.new()
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    # Create all cache tables
    Enum.each(@tables, fn {table, _ttl} ->
      ensure_table(table)
    end)

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("CER Cache initialized with #{length(@tables)} tables")

    {:ok, %{tables: @tables}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp ensure_table(table) do
    case :ets.whereis(table) do
      :undefined ->
        :ets.new(table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end
  end

  defp get_default_ttl(table) do
    case List.keyfind(@tables, table, 0) do
      {_, ttl} -> ttl
      nil -> 3600
    end
  end

  defp schedule_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup, 5 * 60 * 1000)
  end

  defp cleanup_expired do
    now = System.monotonic_time(:second)

    Enum.each(@tables, fn {table, _ttl} ->
      try do
        # Select and delete expired entries
        expired =
          :ets.select(table, [
            {{:"$1", :_, :"$2"},
             [{:andalso, {:"/=", :"$2", :infinity}, {:<, :"$2", now}}], [:"$1"]}
          ])

        Enum.each(expired, fn key ->
          :ets.delete(table, key)
        end)

        if length(expired) > 0 do
          Logger.debug("Cleaned up #{length(expired)} expired entries from #{table}")
        end
      rescue
        ArgumentError -> :ok
      end
    end)
  end
end
