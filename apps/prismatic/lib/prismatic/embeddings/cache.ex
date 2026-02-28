defmodule Prismatic.Embeddings.Cache do
  @moduledoc """
  ETS-based caching layer for embedding vectors with TTL support.

  Provides multi-tier caching strategy:
  - L1: ETS in-memory cache (fast, volatile)
  - L2: PostgreSQL persistent cache (slower, permanent)

  ## Features
  - Content-based fingerprinting (BLAKE2 hash)
  - TTL-based expiration with automatic cleanup
  - LRU eviction for memory management
  - Cache statistics and monitoring
  - Concurrent access support

  ## Configuration

      config :prismatic, Prismatic.Embeddings,
        cache: %{
          embedding_ttl_hours: 24,
          query_cache_size: 1000
        }

  ## Examples

      # Store embedding
      Cache.put("semantic query", [0.123, -0.456, ...])

      # Retrieve embedding
      {:ok, embedding} = Cache.get("semantic query")

      # Clear cache
      Cache.clear()

      # Get statistics
      stats = Cache.stats()
  """

  use GenServer
  require Logger

  @table_name :embeddings_cache
  @stats_table :embeddings_cache_stats
  @cleanup_interval :timer.minutes(5)
  @default_ttl_hours 24
  @max_cache_size 10_000

  # Client API

  @doc """
  Starts the cache GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Retrieves embedding from cache.

  Returns `{:ok, embedding}` if found and not expired, `{:error, :not_found}` otherwise.
  """
  @spec get(String.t()) :: {:ok, [float()]} | {:error, :not_found}
  def get(text) when is_binary(text) do
    fingerprint = content_fingerprint(text)

    case :ets.lookup(@table_name, fingerprint) do
      [{^fingerprint, embedding, expires_at, _inserted_at}] ->
        if DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expires_at) == :lt do
          increment_stat(:hits)
          update_access_time(fingerprint)
          {:ok, embedding}
        else
          # Expired
          :ets.delete(@table_name, fingerprint)
          increment_stat(:misses)
          {:error, :not_found}
        end

      [] ->
        increment_stat(:misses)
        {:error, :not_found}
    end
  end

  @doc """
  Stores embedding in cache with TTL.

  ## Options
  - `:ttl_hours` - Override default TTL (default: 24 hours)
  """
  @spec put(String.t(), [float()], keyword()) :: :ok
  def put(text, embedding, opts \\ []) when is_binary(text) and is_list(embedding) do
    fingerprint = content_fingerprint(text)
    ttl_hours = Keyword.get(opts, :ttl_hours, @default_ttl_hours)

    expires_at =
      DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), ttl_hours * 3600, :second)

    inserted_at = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check cache size and evict if necessary
    maybe_evict_lru()

    :ets.insert(@table_name, {fingerprint, embedding, expires_at, inserted_at})
    increment_stat(:writes)

    emit_telemetry(:cache_write, %{
      text_length: String.length(text),
      embedding_dim: length(embedding),
      ttl_hours: ttl_hours
    })

    :ok
  end

  @doc """
  Clears all entries from cache.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 30_000)
  end

  @doc """
  Returns cache statistics.

  ## Returns
  - `:size` - Number of entries
  - `:hits` - Cache hits
  - `:misses` - Cache misses
  - `:writes` - Cache writes
  - `:evictions` - LRU evictions
  - `:hit_rate` - Hit rate percentage
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Returns detailed cache information for monitoring.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@stats_table, [:named_table, :set, :public])

    # Initialize stats
    :ets.insert(@stats_table, [
      {:hits, 0},
      {:misses, 0},
      {:writes, 0},
      {:evictions, 0}
    ])

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[Embeddings.Cache] Cache initialized")

    {:ok, %{started_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    count = :ets.info(@table_name, :size)
    :ets.delete_all_objects(@table_name)

    Logger.info("[Embeddings.Cache] Cleared #{count} entries")

    emit_telemetry(:cache_clear, %{entries_cleared: count})

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    hits = get_stat(:hits)
    misses = get_stat(:misses)
    writes = get_stat(:writes)
    evictions = get_stat(:evictions)
    size = :ets.info(@table_name, :size)

    total_requests = hits + misses

    hit_rate =
      if total_requests > 0, do: (hits / total_requests * 100) |> Float.round(2), else: 0.0

    stats = %{
      size: size,
      hits: hits,
      misses: misses,
      writes: writes,
      evictions: evictions,
      hit_rate: hit_rate,
      total_requests: total_requests
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    stats = stats()
    memory_bytes = :ets.info(@table_name, :memory) * :erlang.system_info(:wordsize)
    memory_mb = (memory_bytes / 1_024 / 1_024) |> Float.round(2)

    info = %{
      stats: stats,
      memory_mb: memory_mb,
      max_size: @max_cache_size,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
    }

    {:reply, info, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    removed_count = cleanup_expired()

    if removed_count > 0 do
      Logger.debug("[Embeddings.Cache] Cleaned up #{removed_count} expired entries")
      emit_telemetry(:cleanup, %{removed_count: removed_count})
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # Private Functions

  defp content_fingerprint(text) do
    :crypto.hash(:blake2b, text) |> Base.encode16(case: :lower)
  end

  defp update_access_time(fingerprint) do
    case :ets.lookup(@table_name, fingerprint) do
      [{^fingerprint, embedding, expires_at, _old_inserted_at}] ->
        :ets.insert(
          @table_name,
          {fingerprint, embedding, expires_at, DateTime.utc_now() |> DateTime.truncate(:second)}
        )

      [] ->
        :ok
    end
  end

  defp maybe_evict_lru do
    current_size = :ets.info(@table_name, :size)

    if current_size >= @max_cache_size do
      # Find oldest entry (LRU)
      oldest =
        :ets.foldl(
          fn {fingerprint, _embedding, _expires_at, inserted_at}, acc ->
            if acc == nil or DateTime.compare(inserted_at, elem(acc, 1)) == :lt do
              {fingerprint, inserted_at}
            else
              acc
            end
          end,
          nil,
          @table_name
        )

      case oldest do
        {fingerprint, _inserted_at} ->
          :ets.delete(@table_name, fingerprint)
          increment_stat(:evictions)
          emit_telemetry(:eviction, %{reason: :lru})

        nil ->
          :ok
      end
    end
  end

  defp cleanup_expired do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    expired =
      :ets.foldl(
        fn {fingerprint, _embedding, expires_at, _inserted_at}, acc ->
          if DateTime.compare(now, expires_at) == :gt do
            [fingerprint | acc]
          else
            acc
          end
        end,
        [],
        @table_name
      )

    Enum.each(expired, fn fingerprint ->
      :ets.delete(@table_name, fingerprint)
    end)

    length(expired)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  # Statistics Helpers

  defp increment_stat(key) do
    :ets.update_counter(@stats_table, key, {2, 1}, {key, 0})
  end

  defp get_stat(key) do
    case :ets.lookup(@stats_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  # Telemetry

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :embeddings, :cache, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
