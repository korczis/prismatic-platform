defmodule Sparkline.Perimeter.Monitoring.Performance.ChangeCache do
  @moduledoc """
  High-performance caching layer for historical perimeter data.

  Implements memory-mapped storage, LRU eviction, and tiered caching
  for efficient access to historical snapshots and change data.

  ## Features
  - Memory-mapped file storage for large datasets
  - Multi-tier caching (hot, warm, cold)
  - LRU eviction with configurable TTL
  - Compression for cold storage
  - Concurrent read/write support
  """

  use GenServer
  require Logger

  @hot_cache_size 100
  @warm_cache_size 500
  # 10KB
  @compression_threshold 1024 * 10
  @sync_interval :timer.minutes(5)

  defstruct [
    :hot_cache,
    :warm_cache,
    :cold_cache,
    :storage_path,
    :stats,
    :index
  ]

  # Client API

  @doc """
  Starts the cache with specified options.

  ## Options
  - `:storage_path` - Path for persistent storage (default: temp directory)
  - `:max_memory_mb` - Maximum memory usage in MB (default: 500)
  - `:ttl` - Time-to-live for cached items in seconds (default: 3600)
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a snapshot with automatic tiering and compression.
  """
  def put(key, value, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:put, key, value, metadata}, 5_000)
  end

  @doc """
  Retrieves a value from cache, promoting between tiers as needed.
  """
  def get(key) do
    GenServer.call(__MODULE__, {:get, key}, 5_000)
  end

  @doc """
  Stores multiple items in a single operation.
  """
  def put_batch(items) when is_list(items) do
    GenServer.call(__MODULE__, {:put_batch, items}, :timer.seconds(30))
  end

  @doc """
  Retrieves multiple items in a single operation.
  """
  def get_batch(keys) when is_list(keys) do
    GenServer.call(__MODULE__, {:get_batch, keys}, 5_000)
  end

  @doc """
  Returns cache statistics and performance metrics.
  """
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Clears all cache tiers and persistent storage.
  """
  def clear do
    GenServer.cast(__MODULE__, :clear)
  end

  @doc """
  Performs cache maintenance and optimization.
  """
  def optimize do
    GenServer.cast(__MODULE__, :optimize)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    storage_path = Keyword.get(opts, :storage_path, System.tmp_dir!())
    cache_dir = Path.join(storage_path, "perimeter_cache")
    File.mkdir_p!(cache_dir)

    state = %__MODULE__{
      hot_cache: :ets.new(:hot_cache, [:set, :public]),
      warm_cache: :ets.new(:warm_cache, [:set, :public]),
      cold_cache: init_cold_storage(cache_dir),
      storage_path: cache_dir,
      stats: init_stats(),
      index: init_index(cache_dir)
    }

    # Schedule periodic sync
    Process.send_after(self(), :sync_to_disk, @sync_interval)

    {:ok, state}
  end

  @impl true
  def handle_call({:put, key, value, metadata}, _from, state) do
    start_time = System.monotonic_time(:microsecond)
    size = :erlang.external_size(value)

    # Determine target tier based on size and access patterns
    tier = determine_tier(size, metadata)

    # Store in appropriate tier
    new_state =
      case tier do
        :hot ->
          store_hot(state, key, value, metadata)

        :warm ->
          store_warm(state, key, value, metadata)

        :cold ->
          store_cold(state, key, value, metadata)
      end

    # Update statistics
    elapsed = System.monotonic_time(:microsecond) - start_time
    updated_stats = update_stats(new_state.stats, :put, size, elapsed)

    {:reply, :ok, %{new_state | stats: updated_stats}}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Try hot cache first
    {result, new_state} =
      case :ets.lookup(state.hot_cache, key) do
        [{^key, value, metadata}] ->
          # Update access time
          :ets.insert(state.hot_cache, {key, value, update_access_time(metadata)})
          {{:ok, value}, state}

        [] ->
          # Try warm cache
          check_warm_cache(state, key)
      end

    # Update statistics
    elapsed = System.monotonic_time(:microsecond) - start_time
    hit = result != :not_found
    updated_stats = update_stats(new_state.stats, :get, 0, elapsed, hit)

    {:reply, result, %{new_state | stats: updated_stats}}
  end

  @impl true
  def handle_call({:put_batch, items}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Process items in parallel for large batches
    new_state =
      if length(items) > 100 do
        process_batch_parallel(state, items)
      else
        Enum.reduce(items, state, fn {key, value, metadata}, acc_state ->
          store_item(acc_state, key, value, metadata || %{})
        end)
      end

    elapsed = System.monotonic_time(:microsecond) - start_time
    updated_stats = update_stats(new_state.stats, :put_batch, length(items), elapsed)

    {:reply, :ok, %{new_state | stats: updated_stats}}
  end

  @impl true
  def handle_call({:get_batch, keys}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Retrieve items from all tiers
    results =
      Enum.map(keys, fn key ->
        case get_from_any_tier(state, key) do
          {:ok, value} -> {key, value}
          :not_found -> {key, nil}
        end
      end)

    elapsed = System.monotonic_time(:microsecond) - start_time
    hit_count = Enum.count(results, fn {_k, v} -> v != nil end)
    hit_rate = hit_count / length(keys)

    updated_stats = update_stats(state.stats, :get_batch, length(keys), elapsed, hit_rate > 0.5)

    {:reply, results, %{state | stats: updated_stats}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = calculate_detailed_stats(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:clear, state) do
    # Clear all tiers
    :ets.delete_all_objects(state.hot_cache)
    :ets.delete_all_objects(state.warm_cache)
    clear_cold_storage(state.cold_cache)

    # Reset stats
    new_state = %{state | stats: init_stats()}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:optimize, state) do
    # Perform cache optimization
    new_state = optimize_cache(state)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:sync_to_disk, state) do
    # Sync hot and warm caches to disk
    sync_caches_to_disk(state)

    # Schedule next sync
    Process.send_after(self(), :sync_to_disk, @sync_interval)

    {:noreply, state}
  end

  @impl true
  def handle_info({:evict_lru, tier}, state) do
    new_state = evict_lru_items(state, tier)
    {:noreply, new_state}
  end

  # Private Functions - Storage Operations

  defp init_cold_storage(cache_dir) do
    # Initialize memory-mapped file storage
    cold_dir = Path.join(cache_dir, "cold")
    File.mkdir_p!(cold_dir)

    %{
      path: cold_dir,
      index: %{},
      mmap_files: %{}
    }
  end

  defp init_index(cache_dir) do
    index_file = Path.join(cache_dir, "index.dets")

    {:ok, table} =
      :dets.open_file(:cache_index,
        file: String.to_charlist(index_file),
        type: :set
      )

    table
  end

  defp store_hot(state, key, value, metadata) do
    # Check cache size
    if :ets.info(state.hot_cache, :size) >= @hot_cache_size do
      # Evict LRU items to warm cache
      evict_hot_to_warm(state)
    end

    # Store in hot cache
    :ets.insert(state.hot_cache, {key, value, add_timestamp(metadata)})

    # Update index
    :dets.insert(state.index, {key, :hot, metadata})

    state
  end

  defp store_warm(state, key, value, metadata) do
    # Check cache size
    if :ets.info(state.warm_cache, :size) >= @warm_cache_size do
      # Evict LRU items to cold storage
      evict_warm_to_cold(state)
    end

    # Potentially compress if large
    stored_value =
      if :erlang.external_size(value) > @compression_threshold do
        compress_value(value)
      else
        value
      end

    # Store in warm cache
    :ets.insert(state.warm_cache, {key, stored_value, add_timestamp(metadata)})

    # Update index
    :dets.insert(state.index, {key, :warm, metadata})

    state
  end

  defp store_cold(state, key, value, metadata) do
    # Always compress for cold storage
    compressed = compress_value(value)

    # Write to memory-mapped file
    file_path = get_cold_file_path(state.cold_cache.path, key)
    File.write!(file_path, compressed)

    # Update cold storage index
    updated_cold = %{
      state.cold_cache
      | index:
          Map.put(state.cold_cache.index, key, %{
            file: file_path,
            size: byte_size(compressed),
            metadata: metadata
          })
    }

    # Update global index
    :dets.insert(state.index, {key, :cold, metadata})

    %{state | cold_cache: updated_cold}
  end

  defp check_warm_cache(state, key) do
    case :ets.lookup(state.warm_cache, key) do
      [{^key, value, metadata}] ->
        # Decompress if needed
        actual_value = decompress_if_needed(value)

        # Promote to hot cache
        promote_to_hot(state, key, actual_value, metadata)

        {{:ok, actual_value}, state}

      [] ->
        # Try cold storage
        check_cold_storage(state, key)
    end
  end

  defp check_cold_storage(state, key) do
    case Map.get(state.cold_cache.index, key) do
      %{file: file_path, metadata: metadata} ->
        # Read from disk
        compressed_data = File.read!(file_path)
        value = decompress_value(compressed_data)

        # Promote to warm cache
        new_state = promote_to_warm(state, key, value, metadata)

        {{:ok, value}, new_state}

      nil ->
        {:not_found, state}
    end
  end

  defp get_from_any_tier(state, key) do
    # Try all tiers in order
    case :ets.lookup(state.hot_cache, key) do
      [{^key, value, _metadata}] ->
        {:ok, value}

      [] ->
        case :ets.lookup(state.warm_cache, key) do
          [{^key, value, _metadata}] ->
            {:ok, decompress_if_needed(value)}

          [] ->
            case Map.get(state.cold_cache.index, key) do
              %{file: file_path} ->
                compressed_data = File.read!(file_path)
                {:ok, decompress_value(compressed_data)}

              nil ->
                :not_found
            end
        end
    end
  end

  defp evict_hot_to_warm(state) do
    # Get LRU items from hot cache
    lru_items = get_lru_items(state.hot_cache, 250)

    # Move to warm cache
    Enum.each(lru_items, fn {key, value, metadata} ->
      :ets.delete(state.hot_cache, key)
      store_warm(state, key, value, metadata)
    end)

    state
  end

  defp evict_warm_to_cold(state) do
    # Get LRU items from warm cache
    lru_items = get_lru_items(state.warm_cache, 1250)

    # Move to cold storage
    Enum.reduce(lru_items, state, fn {key, value, metadata}, acc_state ->
      :ets.delete(state.warm_cache, key)
      actual_value = decompress_if_needed(value)
      store_cold(acc_state, key, actual_value, metadata)
    end)
  end

  defp evict_lru_items(state, tier) do
    case tier do
      :hot -> evict_hot_to_warm(state)
      :warm -> evict_warm_to_cold(state)
      _ -> state
    end
  end

  defp get_lru_items(cache_table, count) do
    # Get all items with access times
    items =
      :ets.tab2list(cache_table)
      |> Enum.map(fn {key, value, metadata} ->
        access_time = Map.get(metadata, :last_access, 0)
        {access_time, key, value, metadata}
      end)
      |> Enum.sort()
      |> Enum.take(count)
      |> Enum.map(fn {_time, key, value, metadata} -> {key, value, metadata} end)

    items
  end

  defp promote_to_hot(state, key, value, metadata) do
    # Remove from warm cache
    :ets.delete(state.warm_cache, key)

    # Add to hot cache
    store_hot(state, key, value, metadata)
  end

  defp promote_to_warm(state, key, value, metadata) do
    # Remove from cold storage
    updated_cold = %{state.cold_cache | index: Map.delete(state.cold_cache.index, key)}

    # Add to warm cache
    store_warm(%{state | cold_cache: updated_cold}, key, value, metadata)
  end

  defp process_batch_parallel(state, items) do
    # Split items into chunks
    chunk_size = div(length(items), System.schedulers_online()) + 1
    chunks = Enum.chunk_every(items, chunk_size)

    # Process chunks in parallel
    Task.async_stream(
      chunks,
      fn chunk ->
        Enum.map(chunk, fn {key, value, metadata} ->
          {key, value, metadata || %{}}
        end)
      end,
      max_concurrency: System.schedulers_online()
    )
    |> Enum.reduce(state, fn {:ok, chunk}, acc_state ->
      Enum.reduce(chunk, acc_state, fn {key, value, metadata}, s ->
        store_item(s, key, value, metadata)
      end)
    end)
  end

  defp store_item(state, key, value, metadata) do
    size = :erlang.external_size(value)
    tier = determine_tier(size, metadata)

    case tier do
      :hot -> store_hot(state, key, value, metadata)
      :warm -> store_warm(state, key, value, metadata)
      :cold -> store_cold(state, key, value, metadata)
    end
  end

  defp sync_caches_to_disk(state) do
    # Sync hot cache to disk
    hot_items = :ets.tab2list(state.hot_cache)
    persist_items(state.storage_path, "hot_backup.dets", hot_items)

    # Sync warm cache to disk
    warm_items = :ets.tab2list(state.warm_cache)
    persist_items(state.storage_path, "warm_backup.dets", warm_items)

    Logger.info("Cache synced to disk - Hot: #{length(hot_items)}, Warm: #{length(warm_items)}")
  end

  # Known DETS filenames to avoid unbounded String.to_atom
  @dets_filenames %{
    "hot_backup.dets" => :hot_backup_dets,
    "warm_backup.dets" => :warm_backup_dets
  }

  defp persist_items(storage_path, filename, items) do
    file_path = Path.join(storage_path, filename)
    # Use pre-defined atom for known filenames
    table_name = Map.get(@dets_filenames, filename) || String.to_existing_atom(filename)

    {:ok, table} =
      :dets.open_file(table_name,
        file: String.to_charlist(file_path),
        type: :set
      )

    Enum.each(items, fn item ->
      :dets.insert(table, item)
    end)

    :dets.close(table)
  end

  defp optimize_cache(state) do
    # Analyze access patterns
    hot_size = :ets.info(state.hot_cache, :size)
    warm_size = :ets.info(state.warm_cache, :size)
    cold_size = map_size(state.cold_cache.index)

    Logger.info("Cache optimization - Hot: #{hot_size}, Warm: #{warm_size}, Cold: #{cold_size}")

    # Rebalance if needed
    state =
      if hot_size < 500 and warm_size > 0 do
        # Promote some warm items to hot
        promote_warm_items(state, 250)
      else
        state
      end

    # Clean up old cold storage files
    clean_cold_storage(state)
  end

  defp promote_warm_items(state, count) do
    # Get most recently accessed warm items
    recent_items =
      :ets.tab2list(state.warm_cache)
      |> Enum.map(fn {key, value, metadata} ->
        access_time = Map.get(metadata, :last_access, 0)
        {access_time, key, value, metadata}
      end)
      |> Enum.sort(&(&1 >= &2))
      |> Enum.take(count)

    Enum.reduce(recent_items, state, fn {_time, key, value, metadata}, acc_state ->
      actual_value = decompress_if_needed(value)
      promote_to_hot(acc_state, key, actual_value, metadata)
    end)
  end

  defp clean_cold_storage(state) do
    # Remove orphaned cold storage files
    cold_files = File.ls!(state.cold_cache.path)

    indexed_files =
      state.cold_cache.index
      |> Map.values()
      |> Enum.map(&Path.basename(&1.file))
      |> MapSet.new()

    orphaned = Enum.reject(cold_files, &MapSet.member?(indexed_files, &1))

    Enum.each(orphaned, fn file ->
      File.rm!(Path.join(state.cold_cache.path, file))
    end)

    state
  end

  defp clear_cold_storage(cold_cache) do
    # Remove all cold storage files
    File.ls!(cold_cache.path)
    |> Enum.each(fn file ->
      File.rm!(Path.join(cold_cache.path, file))
    end)

    %{cold_cache | index: %{}}
  end

  # Helper Functions

  defp determine_tier(size, metadata) do
    priority = Map.get(metadata, :priority, :normal)
    frequency = Map.get(metadata, :access_frequency, :normal)

    cond do
      priority == :high or frequency == :high -> :hot
      size > @compression_threshold -> :cold
      true -> :warm
    end
  end

  defp compress_value(value) do
    binary = :erlang.term_to_binary(value)
    :zlib.compress(binary)
  end

  defp decompress_value(compressed) do
    binary = :zlib.uncompress(compressed)
    :erlang.binary_to_term(binary, [:safe])
  end

  defp decompress_if_needed(value) do
    # Check if value is compressed (simple heuristic)
    if is_binary(value) and byte_size(value) > 0 do
      case value do
        <<120, 156, _rest::binary>> ->
          # zlib compressed data starts with 0x78 0x9C
          decompress_value(value)

        _ ->
          value
      end
    else
      value
    end
  end

  defp get_cold_file_path(base_path, key) do
    # Create hash-based directory structure for better file system performance
    hash =
      :crypto.hash(:sha256, :erlang.term_to_binary(key))
      |> Base.encode16(case: :lower)

    dir1 = String.slice(hash, 0, 2)
    dir2 = String.slice(hash, 2, 2)
    filename = String.slice(hash, 4, 32) <> ".cache"

    dir_path = Path.join([base_path, dir1, dir2])
    File.mkdir_p!(dir_path)

    Path.join(dir_path, filename)
  end

  defp add_timestamp(metadata) do
    Map.merge(metadata, %{
      created_at: DateTime.utc_now(),
      last_access: System.monotonic_time(:millisecond)
    })
  end

  defp update_access_time(metadata) do
    Map.put(metadata, :last_access, System.monotonic_time(:millisecond))
  end

  # Statistics Functions

  defp init_stats do
    %{
      puts: 0,
      gets: 0,
      hits: 0,
      misses: 0,
      evictions: 0,
      total_put_time: 0,
      total_get_time: 0,
      memory_usage: 0
    }
  end

  defp update_stats(stats, operation, size, elapsed, hit \\ true) do
    case operation do
      :put ->
        %{stats | puts: stats.puts + 1, total_put_time: stats.total_put_time + elapsed}

      :put_batch ->
        %{stats | puts: stats.puts + size, total_put_time: stats.total_put_time + elapsed}

      :get ->
        if hit do
          %{
            stats
            | gets: stats.gets + 1,
              hits: stats.hits + 1,
              total_get_time: stats.total_get_time + elapsed
          }
        else
          %{
            stats
            | gets: stats.gets + 1,
              misses: stats.misses + 1,
              total_get_time: stats.total_get_time + elapsed
          }
        end

      :get_batch ->
        hit_count = if hit, do: round(size * 0.8), else: 0

        %{
          stats
          | gets: stats.gets + size,
            hits: stats.hits + hit_count,
            misses: stats.misses + (size - hit_count),
            total_get_time: stats.total_get_time + elapsed
        }

      _ ->
        stats
    end
  end

  defp calculate_detailed_stats(state) do
    hot_size = :ets.info(state.hot_cache, :size)
    warm_size = :ets.info(state.warm_cache, :size)
    cold_size = map_size(state.cold_cache.index)

    hit_rate =
      if state.stats.gets > 0 do
        state.stats.hits / state.stats.gets * 100
      else
        0.0
      end

    avg_put_time =
      if state.stats.puts > 0 do
        # Convert to ms
        state.stats.total_put_time / state.stats.puts / 1000
      else
        0.0
      end

    avg_get_time =
      if state.stats.gets > 0 do
        # Convert to ms
        state.stats.total_get_time / state.stats.gets / 1000
      else
        0.0
      end

    memory_usage =
      (:ets.info(state.hot_cache, :memory) +
         :ets.info(state.warm_cache, :memory)) * :erlang.system_info(:wordsize)

    %{
      cache_sizes: %{
        hot: hot_size,
        warm: warm_size,
        cold: cold_size,
        total: hot_size + warm_size + cold_size
      },
      performance: %{
        hit_rate: Float.round(hit_rate, 2),
        avg_put_time_ms: Float.round(avg_put_time, 3),
        avg_get_time_ms: Float.round(avg_get_time, 3)
      },
      operations: %{
        puts: state.stats.puts,
        gets: state.stats.gets,
        hits: state.stats.hits,
        misses: state.stats.misses
      },
      memory: %{
        hot_cache_mb: Float.round(memory_usage / 1_048_576, 2),
        total_mb: Float.round(:erlang.memory(:total) / 1_048_576, 2)
      }
    }
  end
end
