defmodule Sparkline.Perimeter.Monitoring.Performance.ChangeDetector do
  @moduledoc """
  High-performance change detection engine for enterprise-scale continuous monitoring.

  Implements O(n log n) complexity algorithms with parallel processing,
  Merkle trees, and Bloom filters for efficient change detection across
  thousands of monitored assets.

  ## Performance Targets
  - Large perimeter (1000+ assets): <5 minutes full scan
  - Incremental scans: <30 seconds
  - Memory usage: <500MB for typical enterprise
  - Concurrent monitoring: 100+ domains
  - Alert latency: <60 seconds
  """

  use GenServer
  require Logger
  alias Sparkline.Perimeter.Monitoring.Performance.{MerkleTree, BloomFilter, DiffEngine}
  # ChangeCache module for caching change detection results
  # alias Sparkline.Perimeter.Monitoring.Performance.ChangeCache

  @max_workers System.schedulers_online() * 2
  @chunk_size 100
  @bloom_filter_size 10_000_000
  @bloom_error_rate 0.001
  @cache_ttl :timer.hours(24)

  # Client API

  @doc """
  Starts the change detector with performance monitoring.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs a full scan of the perimeter with parallel processing.
  Returns changes detected with performance metrics.
  """
  def full_scan(perimeter_data, opts \\ []) do
    GenServer.call(__MODULE__, {:full_scan, perimeter_data, opts}, :timer.minutes(10))
  end

  @doc """
  Performs an incremental scan for rapid change detection.
  Uses Merkle trees and caching for efficiency.
  """
  def incremental_scan(perimeter_data, opts \\ []) do
    GenServer.call(__MODULE__, {:incremental_scan, perimeter_data, opts}, :timer.seconds(60))
  end

  @doc """
  Detects changes between two snapshots using optimized diff algorithms.
  """
  def detect_changes(old_snapshot, new_snapshot, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:detect_changes, old_snapshot, new_snapshot, opts},
      :timer.minutes(5)
    )
  end

  @doc """
  Returns current performance metrics and bottleneck analysis.
  """
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Clears the cache and resets performance counters.
  """
  def reset do
    GenServer.cast(__MODULE__, :reset)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      bloom_filter: BloomFilter.new(@bloom_filter_size, @bloom_error_rate),
      merkle_trees: %{},
      cache: %{},
      metrics: init_metrics(),
      worker_pool: init_worker_pool()
    }

    # Schedule periodic cache cleanup
    Process.send_after(self(), :cleanup_cache, :timer.minutes(15))

    {:ok, state}
  end

  @impl true
  def handle_call({:full_scan, perimeter_data, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Partition data for parallel processing
    chunks = partition_data(perimeter_data, @chunk_size)

    # Process chunks in parallel
    changes =
      chunks
      |> Task.async_stream(
        fn chunk -> process_chunk(chunk, state, opts) end,
        max_concurrency: @max_workers,
        timeout: :timer.minutes(2)
      )
      |> Enum.reduce([], fn
        {:ok, chunk_changes}, acc ->
          acc ++ chunk_changes

        {:exit, reason}, acc ->
          Logger.error("Worker failed: #{inspect(reason)}")
          acc
      end)

    # Update Merkle trees for next incremental scan
    new_merkle_trees = build_merkle_trees(perimeter_data)

    # Calculate performance metrics
    elapsed = System.monotonic_time(:microsecond) - start_time
    metrics = update_metrics(state.metrics, :full_scan, elapsed, length(perimeter_data))

    # Score and prioritize changes
    scored_changes = score_changes(changes)

    result = %{
      changes: scored_changes,
      total_assets: length(perimeter_data),
      scan_time_ms: div(elapsed, 1000),
      changes_detected: length(scored_changes),
      memory_usage_mb: :erlang.memory(:total) / 1_048_576
    }

    new_state = %{
      state
      | merkle_trees: new_merkle_trees,
        metrics: metrics,
        cache: update_cache(state.cache, perimeter_data)
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:incremental_scan, perimeter_data, _opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Use Bloom filter for rapid pre-filtering
    potential_changes =
      perimeter_data
      |> Enum.filter(fn asset ->
        hash = compute_asset_hash(asset)
        not BloomFilter.member?(state.bloom_filter, hash)
      end)

    # Check against Merkle trees for actual changes
    changes =
      if map_size(state.merkle_trees) > 0 do
        detect_merkle_changes(potential_changes, state.merkle_trees)
      else
        # First run, treat all as new
        Enum.map(potential_changes, &{:new, &1})
      end

    # Update Bloom filter with new hashes
    new_bloom = update_bloom_filter(state.bloom_filter, perimeter_data)

    # Update partial Merkle trees
    updated_merkles = update_merkle_trees(state.merkle_trees, changes)

    elapsed = System.monotonic_time(:microsecond) - start_time
    metrics = update_metrics(state.metrics, :incremental_scan, elapsed, length(perimeter_data))

    result = %{
      changes: changes,
      scan_time_ms: div(elapsed, 1000),
      changes_detected: length(changes),
      optimization: "bloom_filter"
    }

    new_state = %{
      state
      | bloom_filter: new_bloom,
        merkle_trees: updated_merkles,
        metrics: metrics
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:detect_changes, old_snapshot, new_snapshot, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Use optimized diff algorithm
    changes = DiffEngine.compute_diff(old_snapshot, new_snapshot, opts)

    # Apply weighted scoring
    scored_changes = score_changes(changes)

    elapsed = System.monotonic_time(:microsecond) - start_time
    metrics = update_metrics(state.metrics, :diff, elapsed, length(new_snapshot))

    result = %{
      changes: scored_changes,
      diff_time_ms: div(elapsed, 1000),
      total_changes: length(scored_changes)
    }

    {:reply, {:ok, result}, %{state | metrics: metrics}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics =
      Map.merge(state.metrics, %{
        cache_size: map_size(state.cache),
        bloom_filter_capacity: BloomFilter.capacity(state.bloom_filter),
        merkle_tree_count: map_size(state.merkle_trees),
        memory_usage_mb: :erlang.memory(:total) / 1_048_576,
        worker_pool_size: @max_workers
      })

    {:reply, metrics, state}
  end

  @impl true
  def handle_cast(:reset, _state) do
    new_state = %{
      bloom_filter: BloomFilter.new(@bloom_filter_size, @bloom_error_rate),
      merkle_trees: %{},
      cache: %{},
      metrics: init_metrics(),
      worker_pool: init_worker_pool()
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_cache, state) do
    now = System.monotonic_time(:millisecond)

    cleaned_cache =
      state.cache
      |> Enum.filter(fn {_key, {_value, timestamp}} ->
        now - timestamp < @cache_ttl
      end)
      |> Enum.into(%{})

    Process.send_after(self(), :cleanup_cache, :timer.minutes(15))

    {:noreply, %{state | cache: cleaned_cache}}
  end

  # Private Functions

  defp init_metrics do
    %{
      full_scans: 0,
      incremental_scans: 0,
      total_scan_time: 0,
      total_assets_processed: 0,
      avg_scan_time_ms: 0,
      peak_memory_mb: 0,
      bottlenecks: []
    }
  end

  defp init_worker_pool do
    # Initialize worker pool for parallel processing
    1..@max_workers
    |> Enum.map(fn id ->
      {:ok, pid} = Task.start_link(fn -> worker_loop(id) end)
      {id, pid}
    end)
    |> Enum.into(%{})
  end

  defp worker_loop(id) do
    receive do
      {:process, chunk, reply_to} ->
        result = process_chunk_worker(chunk)
        send(reply_to, {:result, id, result})
        worker_loop(id)
    end
  end

  defp partition_data(data, chunk_size) do
    Enum.chunk_every(data, chunk_size)
  end

  defp process_chunk(chunk, state, _opts) do
    chunk
    |> Enum.map(fn asset ->
      cached_hash = get_cached_hash(state.cache, Map.get(asset, :id))
      current_hash = compute_asset_hash(asset)

      if cached_hash != current_hash do
        {:changed, asset,
         %{
           old_hash: cached_hash,
           new_hash: current_hash,
           timestamp: DateTime.utc_now()
         }}
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp process_chunk_worker(chunk) do
    # Worker process for parallel chunk processing
    Enum.map(chunk, &compute_asset_hash/1)
  end

  defp build_merkle_trees(perimeter_data) do
    # Group assets by domain for efficient tree construction
    perimeter_data
    |> Enum.group_by(&(&1[:domain] || "default"))
    |> Enum.map(fn {domain, assets} ->
      tree = MerkleTree.build(Enum.map(assets, &compute_asset_hash/1))
      {domain, tree}
    end)
    |> Enum.into(%{})
  end

  defp detect_merkle_changes(assets, merkle_trees) do
    assets
    |> Enum.map(fn asset ->
      domain = asset[:domain] || "default"
      tree = Map.get(merkle_trees, domain)

      if tree do
        hash = compute_asset_hash(asset)

        if not MerkleTree.verify_leaf(tree, hash) do
          {:changed, asset}
        end
      else
        {:new, asset}
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp update_bloom_filter(bloom, perimeter_data) do
    Enum.reduce(perimeter_data, bloom, fn asset, acc_bloom ->
      hash = compute_asset_hash(asset)
      BloomFilter.add(acc_bloom, hash)
    end)
  end

  defp update_merkle_trees(trees, changes) do
    # Incrementally update affected Merkle tree branches
    changes
    |> Enum.group_by(fn
      {:changed, asset} -> asset[:domain] || "default"
      {:new, asset} -> asset[:domain] || "default"
      _ -> "default"
    end)
    |> Enum.reduce(trees, fn {domain, domain_changes}, acc_trees ->
      hashes =
        Enum.map(domain_changes, fn
          {:changed, asset} -> compute_asset_hash(asset)
          {:new, asset} -> compute_asset_hash(asset)
        end)

      updated_tree =
        case Map.get(acc_trees, domain) do
          nil -> MerkleTree.build(hashes)
          tree -> MerkleTree.update(tree, hashes)
        end

      Map.put(acc_trees, domain, updated_tree)
    end)
  end

  defp compute_asset_hash(asset) do
    # Fast hashing using xxHash or similar
    data = :erlang.term_to_binary(asset)

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end

  defp score_changes(changes) do
    # Apply weighted scoring based on change impact
    changes
    |> Enum.map(fn change ->
      score = calculate_change_score(change)

      case change do
        {:changed, asset, metadata} ->
          %{
            type: :changed,
            asset: asset,
            score: score,
            metadata: metadata,
            priority: determine_priority(score)
          }

        {:new, asset} ->
          %{
            type: :new,
            asset: asset,
            # New assets have higher priority
            score: score * 1.5,
            priority: :high
          }

        _ ->
          change
      end
    end)
    |> Enum.sort_by(& &1[:score], :desc)
  end

  defp calculate_change_score(change) do
    base_score = 1.0

    # Adjust score based on asset type and criticality
    case change do
      {:changed, asset, _} ->
        type_multiplier =
          case Map.get(asset, :type) do
            "critical" -> 3.0
            "high" -> 2.0
            "medium" -> 1.5
            _ -> 1.0
          end

        recency_multiplier =
          if Map.get(asset, :last_seen) do
            # Recent changes score higher
            hours_ago = DateTime.diff(DateTime.utc_now(), Map.get(asset, :last_seen), :hour)
            max(0.5, 2.0 - hours_ago / 24)
          else
            1.0
          end

        base_score * type_multiplier * recency_multiplier

      {:new, _} ->
        base_score * 2.0

      _ ->
        base_score
    end
  end

  defp determine_priority(score) when score >= 5.0, do: :critical
  defp determine_priority(score) when score >= 3.0, do: :high
  defp determine_priority(score) when score >= 1.5, do: :medium
  defp determine_priority(_), do: :low

  defp update_cache(cache, perimeter_data) do
    now = System.monotonic_time(:millisecond)

    Enum.reduce(perimeter_data, cache, fn asset, acc ->
      key = Map.get(asset, :id, :erlang).phash2(asset)
      hash = compute_asset_hash(asset)
      Map.put(acc, key, {hash, now})
    end)
  end

  defp get_cached_hash(cache, asset_id) do
    case Map.get(cache, asset_id) do
      {hash, _timestamp} -> hash
      nil -> nil
    end
  end

  defp update_metrics(metrics, operation, elapsed_us, asset_count) do
    elapsed_ms = div(elapsed_us, 1000)

    updated =
      case operation do
        :full_scan ->
          %{
            metrics
            | full_scans: metrics.full_scans + 1,
              total_scan_time: metrics.total_scan_time + elapsed_ms,
              total_assets_processed: metrics.total_assets_processed + asset_count
          }

        :incremental_scan ->
          %{
            metrics
            | incremental_scans: metrics.incremental_scans + 1,
              total_scan_time: metrics.total_scan_time + elapsed_ms,
              total_assets_processed: metrics.total_assets_processed + asset_count
          }

        _ ->
          metrics
      end

    # Update average scan time
    total_scans = updated.full_scans + updated.incremental_scans

    avg_time =
      if total_scans > 0 do
        div(updated.total_scan_time, total_scans)
      else
        0
      end

    # Track peak memory
    current_memory_mb = :erlang.memory(:total) / 1_048_576
    peak_memory = max(updated.peak_memory_mb, current_memory_mb)

    # Identify bottlenecks
    bottlenecks = identify_bottlenecks(elapsed_ms, asset_count)

    %{updated | avg_scan_time_ms: avg_time, peak_memory_mb: peak_memory, bottlenecks: bottlenecks}
  end

  defp identify_bottlenecks(elapsed_ms, asset_count) do
    bottlenecks = []

    # Check if scan time exceeds threshold
    ms_per_asset = if asset_count > 0, do: elapsed_ms / asset_count, else: 0

    bottlenecks =
      if ms_per_asset > 5 do
        ["High per-asset processing time: #{Float.round(ms_per_asset, 2)}ms" | bottlenecks]
      else
        bottlenecks
      end

    # Check memory usage
    memory_mb = :erlang.memory(:total) / 1_048_576

    bottlenecks =
      if memory_mb > 500 do
        ["Memory usage exceeds 500MB: #{Float.round(memory_mb, 1)}MB" | bottlenecks]
      else
        bottlenecks
      end

    bottlenecks
  end
end
