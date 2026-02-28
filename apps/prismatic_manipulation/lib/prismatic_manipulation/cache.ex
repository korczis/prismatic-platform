defmodule PrismaticManipulation.Cache do
  @moduledoc """
  Caching layer for manipulation detection.

  Caches:
  - Pattern compilations
  - Detection results (content-hash based)
  - Technique lookups
  """

  use GenServer
  require Logger

  @cache_tables [:patterns, :detections, :techniques]

  # ============================================================================
  # Client API
  # ============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a cached value or compute and cache it.
  """
  @spec fetch(cache :: atom(), key :: term(), compute :: (-> {:ok, term()} | {:error, term()})) ::
          {:ok, term()} | {:error, term()}
  def fetch(cache, key, compute) when cache in @cache_tables do
    case get(cache, key) do
      {:ok, value} ->
        {:ok, value}

      :miss ->
        case compute.() do
          {:ok, value} ->
            put(cache, key, value)
            {:ok, value}

          error ->
            error
        end
    end
  end

  @doc """
  Get a value from cache.
  """
  @spec get(cache :: atom(), key :: term()) :: {:ok, term()} | :miss
  def get(cache, key) when cache in @cache_tables do
    case :ets.lookup(cache, key) do
      [{^key, value, expiry}] ->
        if expiry > System.monotonic_time(:second) do
          {:ok, value}
        else
          :ets.delete(cache, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  @doc """
  Put a value in cache.
  """
  @spec put(cache :: atom(), key :: term(), value :: term(), ttl_seconds :: pos_integer()) :: :ok
  def put(cache, key, value, ttl_seconds \\ 300) when cache in @cache_tables do
    expiry = System.monotonic_time(:second) + ttl_seconds
    :ets.insert(cache, {key, value, expiry})
    :ok
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(cache :: atom(), key :: term()) :: :ok
  def delete(cache, key) when cache in @cache_tables do
    :ets.delete(cache, key)
    :ok
  end

  @doc """
  Clear all caches.
  """
  @spec clear_all() :: :ok
  def clear_all do
    for table <- @cache_tables do
      :ets.delete_all_objects(table)
    end

    :ok
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[Cache] Initializing manipulation cache")

    # Create ETS tables
    for table <- @cache_tables do
      :ets.new(table, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])
    end

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, %{}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired()
    schedule_cleanup()
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp schedule_cleanup do
    # Cleanup every 5 minutes
    Process.send_after(self(), :cleanup, 5 * 60 * 1000)
  end

  defp cleanup_expired do
    now = System.monotonic_time(:second)

    for table <- @cache_tables do
      :ets.select_delete(table, [
        {{:_, :_, :"$1"}, [{:<, :"$1", now}], [true]}
      ])
    end
  end
end
