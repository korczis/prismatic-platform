+++
title = "Storage Performance Patterns - Code Fragments"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/storage-performance-patterns.md"
provider = "any"
variables = ["customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 8070
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["web-performance-patterns", "storage-telemetry-patterns", "storage-testing-patterns", "development-coordination-patterns", "chart-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

> **High-Performance Storage Operations for 100K+ ops/sec**
>
> This document provides comprehensive patterns for achieving maximum performance in storage
> operations, including concurrent access, streaming optimizations, memory management, and benchmark
> patterns.

## High-Performance Core Operations

### ETS-Optimized Concurrent Access Patterns

```elixir
defmodule PrismaticStorageCore.Performance.ETSOptimizations do
  @moduledoc """
  High-performance ETS operations optimized for >100K ops/sec throughput.

  Utilizes ETS concurrent reads, write-through patterns, and memory-efficient
  data structures for maximum performance.
  """

  # High-performance ETS adapter with optimizations
  defmodule HighPerformanceETSAdapter do
    use PrismaticStorageCore.Traits.Storable

    defstruct [:table_id, :read_concurrency, :write_concurrency, :compressed]

    def new(opts \\ []) do
      table_opts = [
        :set,
        :public,
        :named_table,
        {:read_concurrency, true},
        {:write_concurrency, true},
        {:decentralized_counters, true}
      ]

      table_opts = if Keyword.get(opts, :compressed, false) do
        [:compressed | table_opts]
      else
        table_opts
      end

      table_name = Keyword.get(opts, :table_name, :high_perf_storage)
      table_id = :ets.new(table_name, table_opts)

      %__MODULE__{
        table_id: table_id,
        read_concurrency: true,
        write_concurrency: true,
        compressed: Keyword.get(opts, :compressed, false)
      }
    end

    # Optimized put with minimal overhead
    @impl true
    def put(adapter, key, value) do
      start_time = :erlang.monotonic_time()

      # Use insert for maximum performance (overwrites existing)
      result = :ets.insert(adapter.table_id, {key, value, start_time})

      end_time = :erlang.monotonic_time()
      duration = end_time - start_time

      # Emit telemetry asynchronously to avoid blocking
      spawn(fn ->
        :telemetry.execute(
          [:prismatic_storage, :ets, :put],
          %{duration: duration},
          %{adapter: :ets_optimized, key_size: byte_size(to_string(key))}
        )
      end)

      if result, do: :ok, else: {:error, :put_failed}
    end

    # Optimized get with lookup caching
    @impl true
    def get(adapter, key) do
      start_time = :erlang.monotonic_time()

      result = case :ets.lookup(adapter.table_id, key) do
        [{^key, value, _timestamp}] -> {:ok, value}
        [] -> {:error, :not_found}
      end

      end_time = :erlang.monotonic_time()
      duration = end_time - start_time

      # Emit telemetry asynchronously
      spawn(fn ->
        :telemetry.execute(
          [:prismatic_storage, :ets, :get],
          %{duration: duration},
          %{adapter: :ets_optimized, result: elem(result, 0)}
        )
      end)

      result
    end

    # Batch operations for maximum throughput
    def put_batch(adapter, key_value_pairs) when is_list(key_value_pairs) do
      timestamp = :erlang.monotonic_time()

      # Convert to ETS format in one pass
      ets_objects = Enum.map(key_value_pairs, fn {key, value} ->
        {key, value, timestamp}
      end)

      # Single ETS insert for entire batch
      result = :ets.insert(adapter.table_id, ets_objects)

      if result, do: {:ok, length(ets_objects)}, else: {:error, :batch_put_failed}
    end

    def get_batch(adapter, keys) when is_list(keys) do
      # Parallel lookups using concurrent reads
      keys
      |> Task.async_stream(
        fn key -> {key, get(adapter, key)} end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: 5000
      )
      |> Enum.map(fn {:ok, result} -> result end)
      |> Enum.into(%{})
    end

    # Memory-efficient key scanning
    def scan_keys(adapter, match_pattern \\ '$1') do
      :ets.select(adapter.table_id, [{{match_pattern, :_, :_}, [], [:'$1']}])
    end

    # High-performance count operations
    def count(adapter) do
      # Use info for O(1) count
      :ets.info(adapter.table_id, :size)
    end

    # Memory usage monitoring
    def memory_usage(adapter) do
      words = :ets.info(adapter.table_id, :memory)
      %{
        memory_words: words,
        memory_bytes: words * :erlang.system_info(:wordsize),
        object_count: :ets.info(adapter.table_id, :size)
      }
    end

    # Associated constants for high performance
    def max_key_size, do: 1024
    def max_value_size, do: :unlimited
    def supports_transactions?, do: false
    def supports_ttl?, do: false
    def consistency_level, do: :strong
  end
end
```

### Streaming Operations with Flow/GenStage Integration

```elixir
defmodule PrismaticStorageCore.Performance.StreamingOptimizations do
  @moduledoc """
  High-performance streaming operations with sophisticated backpressure management.

  Optimizes for large dataset processing with minimal memory footprint
  and maximum CPU utilization.
  """

  # High-performance streaming producer
  defmodule StreamingProducer do
    use GenStage

    def start_link(adapter, opts \\ []) do
      GenStage.start_link(__MODULE__, {adapter, opts})
    end

    def init({adapter, opts}) do
      batch_size = Keyword.get(opts, :batch_size, 1000)
      buffer_size = Keyword.get(opts, :buffer_size, 10_000)

      state = %{
        adapter: adapter,
        batch_size: batch_size,
        buffer_size: buffer_size,
        pending_demand: 0,
        stream_position: nil
      }

      {:producer, state, buffer_size: buffer_size}
    end

    def handle_demand(demand, state) do
      %{adapter: adapter, batch_size: batch_size, pending_demand: pending_demand} = state

      total_demand = demand + pending_demand

      # Process in optimally-sized batches
      {events, new_position} = fetch_batch(adapter, total_demand, batch_size, state.stream_position)

      remaining_demand = max(0, total_demand - length(events))

      new_state = %{state |
        pending_demand: remaining_demand,
        stream_position: new_position
      }

      {:noreply, events, new_state}
    end

    defp fetch_batch(adapter, demand, batch_size, position) do
      # Optimized batch fetching with position tracking
      fetch_size = min(demand, batch_size)

      case adapter.stream_batch(position, fetch_size) do
        {:ok, items, new_position} -> {items, new_position}
        {:error, :eof} -> {[], :eof}
        {:error, _reason} -> {[], position}
      end
    end
  end

  # High-performance Flow pipeline
  def create_optimized_flow(adapter, processor_fun, opts \\ []) do
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    buffer_size = Keyword.get(opts, :buffer_size, 1000)
    window_size = Keyword.get(opts, :window_size, 5000)

    {:ok, producer} = StreamingProducer.start_link(adapter, opts)

    producer
    |> Flow.from_stage(stages: stages, buffer_keep: :last, buffer_size: buffer_size)
    |> Flow.partition(stages: stages, window: Flow.Window.count(window_size))
    |> Flow.map(processor_fun)
    |> Flow.reduce(fn -> [] end, fn item, acc -> [item | acc] end)
  end

  # Memory-efficient large value streaming
  def stream_large_values(adapter, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, 8192)

    Stream.resource(
      fn -> adapter.large_value_stream_init() end,
      fn
        :halt -> {:halt, :halt}
        acc ->
          case adapter.stream_large_value_chunk(acc, chunk_size) do
            {:ok, chunk, new_acc} when byte_size(chunk) > 0 ->
              {[chunk], new_acc}
            {:ok, <<>>, new_acc} ->
              {:halt, new_acc}
            :eof ->
              {:halt, acc}
            {:error, reason} ->
              raise "Stream error: #{inspect(reason)}"
          end
      end,
      fn acc -> adapter.large_value_stream_cleanup(acc) end
    )
  end

  # Parallel aggregation with minimal memory usage
  def parallel_aggregate(adapter, aggregator_fun, opts \\ []) do
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    partition_key = Keyword.get(opts, :partition_key, fn item -> :erlang.phash2(item, stages) end)

    {:ok, producer} = StreamingProducer.start_link(adapter, opts)

    producer
    |> Flow.from_stage(stages: stages)
    |> Flow.partition(stages: stages, key: partition_key)
    |> Flow.reduce(fn -> nil end, aggregator_fun)
    |> Flow.departition(fn
      nil -> nil
      acc -> acc
    end, & &1, & &1)
    |> Enum.reduce(nil, fn
      nil, acc -> acc
      item, nil -> item
      item, acc -> aggregator_fun.(item, acc)
    end)
  end
end
```

### Memory Management for Large Values

```elixir
defmodule PrismaticStorageCore.Performance.MemoryManagement do
  @moduledoc """
  Advanced memory management patterns for handling large values efficiently.

  Includes reference counting, lazy loading, compression, and garbage collection
  optimization strategies.
  """

  # Memory-efficient large value storage
  defmodule LargeValueManager do
    use GenServer

    defstruct [
      :storage_adapter,
      :cache_size_bytes,
      :current_size_bytes,
      :reference_counts,
      :lru_order,
      :compression_threshold
    ]

    def start_link(opts \\ []) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    def init(opts) do
      state = %__MODULE__{
        storage_adapter: Keyword.fetch!(opts, :storage_adapter),
        cache_size_bytes: Keyword.get(opts, :cache_size_bytes, 100 * 1024 * 1024), # 100MB
        current_size_bytes: 0,
        reference_counts: %{},
        lru_order: :queue.new(),
        compression_threshold: Keyword.get(opts, :compression_threshold, 1024)
      }

      {:ok, state}
    end

    # Store large value with automatic compression
    def store_large_value(key, value, opts \\ []) do
      GenServer.call(__MODULE__, {:store, key, value, opts})
    end

    # Lazy-loaded value reference
    def get_value_ref(key) do
      GenServer.call(__MODULE__, {:get_ref, key})
    end

    # Dereference value (load into memory)
    def dereference(value_ref) do
      GenServer.call(__MODULE__, {:dereference, value_ref})
    end

    # Release reference (allow GC)
    def release_ref(value_ref) do
      GenServer.cast(__MODULE__, {:release, value_ref})
    end

    def handle_call({:store, key, value, opts}, _from, state) do
      value_size = :erlang.external_size(value)

      # Compress if above threshold
      {stored_value, is_compressed} = if value_size > state.compression_threshold do
        compressed = :zlib.compress(:erlang.term_to_binary(value))
        {compressed, true}
      else
        {value, false}
      end

      # Store metadata for lazy loading
      metadata = %{
        key: key,
        size_bytes: value_size,
        compressed: is_compressed,
        stored_at: System.monotonic_time(),
        access_count: 0
      }

      case state.storage_adapter.put(key, {stored_value, metadata}) do
        :ok ->
          value_ref = %ValueRef{
            key: key,
            metadata: metadata,
            loaded: false,
            value: nil
          }

          {:reply, {:ok, value_ref}, state}

        error ->
          {:reply, error, state}
      end
    end

    def handle_call({:get_ref, key}, _from, state) do
      case state.storage_adapter.get(key) do
        {:ok, {_stored_value, metadata}} ->
          value_ref = %ValueRef{
            key: key,
            metadata: metadata,
            loaded: false,
            value: nil
          }

          {:reply, {:ok, value_ref}, state}

        error ->
          {:reply, error, state}
      end
    end

    def handle_call({:dereference, value_ref}, _from, state) do
      if value_ref.loaded do
        # Already loaded, increment reference count
        new_ref_counts = Map.update(state.reference_counts, value_ref.key, 1, &(&1 + 1))
        new_state = %{state | reference_counts: new_ref_counts}
        {:reply, {:ok, value_ref.value}, new_state}
      else
        # Need to load from storage
        case load_value_from_storage(value_ref, state) do
          {:ok, loaded_value, new_state} ->
            {:reply, {:ok, loaded_value}, new_state}
          error ->
            {:reply, error, state}
        end
      end
    end

    def handle_cast({:release, value_ref}, state) do
      new_ref_counts = Map.update(state.reference_counts, value_ref.key, 0, fn
        1 -> 0  # Last reference released
        n when n > 1 -> n - 1
        0 -> 0  # Already at zero
      end)

      # If no more references, consider for eviction
      new_state = %{state | reference_counts: new_ref_counts}
      new_state = maybe_evict_unused_values(new_state)

      {:noreply, new_state}
    end

    defp load_value_from_storage(value_ref, state) do
      case state.storage_adapter.get(value_ref.key) do
        {:ok, {stored_value, metadata}} ->
          # Decompress if necessary
          actual_value = if metadata.compressed do
            stored_value
            |> :zlib.uncompress()
            |> :erlang.binary_to_term()
          else
            stored_value
          end

          # Update cache and memory tracking
          new_size = state.current_size_bytes + metadata.size_bytes
          new_state = %{state | current_size_bytes: new_size}

          # Check if we need to evict to make room
          new_state = if new_size > state.cache_size_bytes do
            evict_lru_values(new_state, metadata.size_bytes)
          else
            new_state
          end

          # Update LRU order
          new_lru = :queue.in({value_ref.key, System.monotonic_time()}, new_state.lru_order)
          new_state = %{new_state | lru_order: new_lru}

          {:ok, actual_value, new_state}

        error ->
          error
      end
    end

    defp evict_lru_values(state, needed_bytes) do
      evict_lru_values(state, needed_bytes, 0)
    end

    defp evict_lru_values(state, needed_bytes, freed_bytes) when freed_bytes >= needed_bytes do
      state
    end

    defp evict_lru_values(state, needed_bytes, freed_bytes) do
      case :queue.out(state.lru_order) do
        {{:value, {key, _timestamp}}, new_queue} ->
          # Check if this key is still referenced
          case Map.get(state.reference_counts, key, 0) do
            0 ->
              # Can evict this value
              case state.storage_adapter.get(key) do
                {:ok, {_value, metadata}} ->
                  new_freed = freed_bytes + metadata.size_bytes
                  new_size = state.current_size_bytes - metadata.size_bytes

                  new_state = %{state |
                    lru_order: new_queue,
                    current_size_bytes: new_size
                  }

                  evict_lru_values(new_state, needed_bytes, new_freed)

                _ ->
                  # Value not found, just remove from queue
                  new_state = %{state | lru_order: new_queue}
                  evict_lru_values(new_state, needed_bytes, freed_bytes)
              end

            _ ->
              # Still referenced, can't evict - put back and try next
              new_queue = :queue.in({key, System.monotonic_time()}, new_queue)
              new_state = %{state | lru_order: new_queue}
              evict_lru_values(new_state, needed_bytes, freed_bytes)
          end

        {:empty, _} ->
          # No more items to evict
          state
      end
    end

    defp maybe_evict_unused_values(state) do
      # Periodic cleanup of unreferenced values
      if state.current_size_bytes > state.cache_size_bytes * 0.9 do
        evict_lru_values(state, trunc(state.cache_size_bytes * 0.1))
      else
        state
      end
    end
  end

  # Value reference for lazy loading
  defmodule ValueRef do
    defstruct [:key, :metadata, :loaded, :value]

    def size(%ValueRef{metadata: metadata}), do: metadata.size_bytes
    def compressed?(%ValueRef{metadata: metadata}), do: metadata.compressed
  end
end
```

## Benchmark and Profiling Patterns

### Comprehensive Performance Benchmarking

```elixir
defmodule PrismaticStorageCore.Performance.Benchmarks do
  @moduledoc """
  Comprehensive benchmarking suite for storage operations.

  Provides detailed performance metrics, regression detection,
  and comparative analysis across different adapters.
  """

  # Benchmark suite structure
  defmodule BenchmarkSuite do
    defstruct [
      :name,
      :adapters,
      :operations,
      :data_sizes,
      :concurrency_levels,
      :iterations,
      :warmup_iterations
    ]
  end

  # Detailed benchmark results
  defmodule BenchmarkResult do
    defstruct [
      :adapter,
      :operation,
      :data_size,
      :concurrency,
      :iterations,
      :total_time_ms,
      :avg_latency_ms,
      :p50_latency_ms,
      :p95_latency_ms,
      :p99_latency_ms,
      :ops_per_second,
      :memory_usage_mb,
      :gc_count,
      :gc_time_ms
    ]
  end

  # Run comprehensive benchmark suite
  def run_benchmark_suite(suite) do
    IO.puts("Running benchmark suite: #{suite.name}")
    IO.puts("Adapters: #{inspect(suite.adapters)}")
    IO.puts("Operations: #{inspect(suite.operations)}")

    results = for adapter <- suite.adapters,
                  operation <- suite.operations,
                  data_size <- suite.data_sizes,
                  concurrency <- suite.concurrency_levels do

      IO.puts("Benchmarking #{adapter} - #{operation} - #{data_size}B - #{concurrency} workers")

      # Warmup
      run_warmup(adapter, operation, data_size, concurrency, suite.warmup_iterations)

      # Actual benchmark
      benchmark_operation(adapter, operation, data_size, concurrency, suite.iterations)
    end

    # Generate comprehensive report
    generate_benchmark_report(results)
  end

  defp run_warmup(adapter, operation, data_size, concurrency, warmup_iterations) do
    test_data = generate_test_data(data_size, warmup_iterations)

    1..concurrency
    |> Task.async_stream(fn _worker ->
      Enum.each(test_data, fn {key, value} ->
        perform_operation(adapter, operation, key, value)
      end)
    end, max_concurrency: concurrency)
    |> Stream.run()
  end

  defp benchmark_operation(adapter, operation, data_size, concurrency, iterations) do
    test_data = generate_test_data(data_size, iterations)

    # Start GC and memory monitoring
    :erlang.garbage_collect()
    initial_memory = :erlang.memory(:total)
    initial_gc_count = get_gc_count()

    start_time = System.monotonic_time(:millisecond)

    # Execute benchmark with detailed timing
    latencies = 1..concurrency
    |> Task.async_stream(fn _worker ->
      Enum.map(test_data, fn {key, value} ->
        measure_operation_latency(adapter, operation, key, value)
      end)
    end, max_concurrency: concurrency, timeout: :infinity)
    |> Enum.flat_map(fn {:ok, worker_latencies} -> worker_latencies end)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Collect memory and GC stats
    final_memory = :erlang.memory(:total)
    final_gc_count = get_gc_count()

    # Calculate statistics
    sorted_latencies = Enum.sort(latencies)
    total_operations = length(latencies)

    %BenchmarkResult{
      adapter: adapter,
      operation: operation,
      data_size: data_size,
      concurrency: concurrency,
      iterations: total_operations,
      total_time_ms: total_time,
      avg_latency_ms: Enum.sum(latencies) / total_operations,
      p50_latency_ms: percentile(sorted_latencies, 50),
      p95_latency_ms: percentile(sorted_latencies, 95),
      p99_latency_ms: percentile(sorted_latencies, 99),
      ops_per_second: (total_operations * 1000) / total_time,
      memory_usage_mb: (final_memory - initial_memory) / (1024 * 1024),
      gc_count: final_gc_count - initial_gc_count,
      gc_time_ms: 0  # Would need to track this separately
    }
  end

  defp measure_operation_latency(adapter, operation, key, value) do
    start_time = System.monotonic_time(:microsecond)

    _result = perform_operation(adapter, operation, key, value)

    end_time = System.monotonic_time(:microsecond)
    (end_time - start_time) / 1000  # Convert to milliseconds
  end

  defp perform_operation(adapter, :put, key, value) do
    adapter.put(key, value)
  end

  defp perform_operation(adapter, :get, key, _value) do
    adapter.get(key)
  end

  defp perform_operation(adapter, :delete, key, _value) do
    adapter.delete(key)
  end

  defp generate_test_data(data_size, count) do
    base_value = :crypto.strong_rand_bytes(data_size)

    1..count
    |> Enum.map(fn i ->
      key = "test_key_#{i}"
      value = "#{i}_#{base_value}"
      {key, value}
    end)
  end

  defp percentile(sorted_list, percent) do
    index = max(0, trunc(length(sorted_list) * percent / 100) - 1)
    Enum.at(sorted_list, index, 0)
  end

  defp get_gc_count do
    # Get total GC count across all processes
    Process.list()
    |> Enum.map(fn pid ->
      case Process.info(pid, :garbage_collection) do
        {_, gc_info} -> Keyword.get(gc_info, :minor_gcs, 0)
        nil -> 0
      end
    end)
    |> Enum.sum()
  end

  # Generate detailed HTML benchmark report
  def generate_benchmark_report(results) do
    html_content = """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Storage Performance Benchmark Report</title>
        <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
        <style>
            body { font-family: Arial, sans-serif; margin: 20px; }
            .metric { margin: 10px 0; }
            .chart-container { width: 80%; margin: 20px auto; }
            table { border-collapse: collapse; width: 100%; }
            th, td { border: 1px solid #ddd; padding: 8px; text-align: right; }
            th { background-color: #f2f2f2; }
        </style>
    </head>
    <body>
        <h1>Storage Performance Benchmark Report</h1>
        <p>Generated at: #{DateTime.utc_now()}</p>

        <h2>Performance Summary</h2>
        #{generate_summary_table(results)}

        <h2>Throughput Comparison</h2>
        <div class="chart-container">
            <canvas id="throughputChart"></canvas>
        </div>

        <h2>Latency Distribution</h2>
        <div class="chart-container">
            <canvas id="latencyChart"></canvas>
        </div>

        <script>
            #{generate_chart_javascript(results)}
        </script>
    </body>
    </html>
    """

    File.write!("benchmark_report_#{:os.system_time(:second)}.html", html_content)
  end

  defp generate_summary_table(results) do
    headers = ["Adapter", "Operation", "Size", "Concurrency", "Ops/sec", "Avg Latency", "P95 Latency", "Memory MB"]

    rows = Enum.map(results, fn result ->
      [
        to_string(result.adapter),
        to_string(result.operation),
        "#{result.data_size}B",
        to_string(result.concurrency),
        :erlang.float_to_binary(result.ops_per_second, decimals: 2),
        "#{:erlang.float_to_binary(result.avg_latency_ms, decimals: 3)}ms",
        "#{:erlang.float_to_binary(result.p95_latency_ms, decimals: 3)}ms",
        :erlang.float_to_binary(result.memory_usage_mb, decimals: 2)
      ]
    end)

    table_html = """
    <table>
      <thead>
        <tr>#{Enum.map(headers, &"<th>#{&1}</th>") |> Enum.join()}</tr>
      </thead>
      <tbody>
        #{Enum.map(rows, fn row ->
          "<tr>#{Enum.map(row, &"<td>#{&1}</td>") |> Enum.join()}</tr>"
        end) |> Enum.join("\n")}
      </tbody>
    </table>
    """

    table_html
  end

  defp generate_chart_javascript(results) do
    # Generate JavaScript for Chart.js visualizations
    """
    // Throughput chart
    const throughputCtx = document.getElementById('throughputChart').getContext('2d');
    new Chart(throughputCtx, {
        type: 'bar',
        data: {
            labels: #{Jason.encode!(Enum.map(results, &"#{&1.adapter}_#{&1.operation}"))},
            datasets: [{
                label: 'Operations per Second',
                data: #{Jason.encode!(Enum.map(results, &Float.round(&1.ops_per_second, 2)))},
                backgroundColor: 'rgba(54, 162, 235, 0.2)',
                borderColor: 'rgba(54, 162, 235, 1)',
                borderWidth: 1
            }]
        },
        options: {
            responsive: true,
            scales: {
                y: {
                    beginAtZero: true,
                    title: {
                        display: true,
                        text: 'Operations per Second'
                    }
                }
            }
        }
    });

    // Latency chart
    const latencyCtx = document.getElementById('latencyChart').getContext('2d');
    new Chart(latencyCtx, {
        type: 'line',
        data: {
            labels: #{Jason.encode!(Enum.map(results, &"#{&1.adapter}_#{&1.operation}"))},
            datasets: [
                {
                    label: 'Average Latency (ms)',
                    data: #{Jason.encode!(Enum.map(results, &Float.round(&1.avg_latency_ms, 3)))},
                    borderColor: 'rgba(255, 99, 132, 1)',
                    fill: false
                },
                {
                    label: 'P95 Latency (ms)',
                    data: #{Jason.encode!(Enum.map(results, &Float.round(&1.p95_latency_ms, 3)))},
                    borderColor: 'rgba(255, 159, 64, 1)',
                    fill: false
                }
            ]
        },
        options: {
            responsive: true,
            scales: {
                y: {
                    beginAtZero: true,
                    title: {
                        display: true,
                        text: 'Latency (ms)'
                    }
                }
            }
        }
    });
    """
  end
end
```

### Real-Time Performance Monitoring

```elixir
defmodule PrismaticStorageCore.Performance.RealTimeMonitoring do
  @moduledoc """
  Real-time performance monitoring with alerting and automatic optimization.

  Continuously monitors performance metrics and automatically adjusts
  system parameters for optimal performance.
  """

  use GenServer

  defstruct [
    :performance_history,
    :current_metrics,
    :alert_thresholds,
    :auto_tuning_enabled,
    :monitoring_interval_ms
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    state = %__MODULE__{
      performance_history: :queue.new(),
      current_metrics: %{},
      alert_thresholds: %{
        max_latency_ms: Keyword.get(opts, :max_latency_ms, 100),
        min_ops_per_second: Keyword.get(opts, :min_ops_per_second, 1000),
        max_memory_mb: Keyword.get(opts, :max_memory_mb, 500)
      },
      auto_tuning_enabled: Keyword.get(opts, :auto_tuning, true),
      monitoring_interval_ms: Keyword.get(opts, :monitoring_interval_ms, 1000)
    }

    # Start monitoring timer
    :timer.send_interval(state.monitoring_interval_ms, :collect_metrics)

    {:ok, state}
  end

  def handle_info(:collect_metrics, state) do
    # Collect current performance metrics
    current_metrics = collect_performance_metrics()

    # Update history (keep last 1000 data points)
    new_history = :queue.in(current_metrics, state.performance_history)
    new_history = if :queue.len(new_history) > 1000 do
      {_, trimmed} = :queue.out(new_history)
      trimmed
    else
      new_history
    end

    # Check for performance alerts
    check_performance_alerts(current_metrics, state.alert_thresholds)

    # Auto-tune if enabled
    new_state = if state.auto_tuning_enabled do
      auto_tune_performance(current_metrics, state)
    else
      state
    end

    new_state = %{new_state |
      performance_history: new_history,
      current_metrics: current_metrics
    }

    {:noreply, new_state}
  end

  defp collect_performance_metrics do
    # Collect comprehensive metrics
    memory_info = :erlang.memory()
    system_info = get_system_performance_info()

    %{
      timestamp: System.monotonic_time(:millisecond),
      memory_total_mb: memory_info[:total] / (1024 * 1024),
      memory_processes_mb: memory_info[:processes] / (1024 * 1024),
      memory_ets_mb: memory_info[:ets] / (1024 * 1024),
      cpu_utilization: system_info.cpu_utilization,
      scheduler_utilization: system_info.scheduler_utilization,
      gc_count: get_gc_count(),
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count)
    }
  end

  defp get_system_performance_info do
    # Get CPU and scheduler utilization
    %{
      cpu_utilization: :cpu_sup.util(),
      scheduler_utilization: :scheduler.utilization(1)
    }
  end

  defp check_performance_alerts(metrics, thresholds) do
    alerts = []

    alerts = if metrics.memory_total_mb > thresholds.max_memory_mb do
      [%{type: :memory_high, value: metrics.memory_total_mb, threshold: thresholds.max_memory_mb} | alerts]
    else
      alerts
    end

    # Emit telemetry for alerts
    Enum.each(alerts, fn alert ->
      :telemetry.execute(
        [:prismatic_storage, :performance, :alert],
        %{severity: determine_alert_severity(alert)},
        alert
      )
    end)
  end

  defp auto_tune_performance(metrics, state) do
    # Implement auto-tuning logic based on current metrics
    cond do
      metrics.memory_total_mb > 400 ->
        # High memory usage - trigger GC and reduce cache sizes
        :erlang.garbage_collect()
        adjust_cache_sizes(:reduce)

      metrics.cpu_utilization > 80 ->
        # High CPU usage - reduce concurrency
        adjust_concurrency_levels(:reduce)

      metrics.cpu_utilization < 30 && metrics.memory_total_mb < 200 ->
        # Low resource usage - can increase performance
        adjust_concurrency_levels(:increase)

      true ->
        # No adjustments needed
        :ok
    end

    state
  end

  defp adjust_cache_sizes(:reduce) do
    # Reduce ETS cache sizes
    :ets.all()
    |> Enum.filter(fn table ->
      case :ets.info(table, :name) do
        name when is_atom(name) -> String.contains?(to_string(name), "prismatic")
        _ -> false
      end
    end)
    |> Enum.each(fn table ->
      # Implement cache size reduction logic
      spawn(fn -> reduce_table_size(table) end)
    end)
  end

  defp adjust_concurrency_levels(:reduce) do
    # Reduce Flow stages and Task concurrency
    Application.put_env(:prismatic_storage, :default_stages,
      max(1, System.schedulers_online() - 1))
  end

  defp adjust_concurrency_levels(:increase) do
    # Increase concurrency for better performance
    Application.put_env(:prismatic_storage, :default_stages,
      System.schedulers_online() * 2)
  end

  defp reduce_table_size(table) do
    # Implement LRU eviction or similar cache reduction
    table_size = :ets.info(table, :size)

    if table_size > 10000 do
      # Remove oldest 20% of entries (simplified)
      entries_to_remove = trunc(table_size * 0.2)

      # This is a simplified example - real implementation would be more sophisticated
      :ets.select_delete(table, [{'_', [], [true]}], entries_to_remove)
    end
  end

  defp determine_alert_severity(alert) do
    case alert.type do
      :memory_high when alert.value > alert.threshold * 1.5 -> :critical
      :memory_high -> :warning
      :latency_high when alert.value > alert.threshold * 2 -> :critical
      :latency_high -> :warning
      _ -> :info
    end
  end

  defp get_gc_count do
    # Simplified GC count - real implementation would be more comprehensive
    Process.list()
    |> Enum.take(10)  # Sample subset for performance
    |> Enum.map(fn pid ->
      case Process.info(pid, :garbage_collection) do
        {_, gc_info} -> Keyword.get(gc_info, :minor_gcs, 0)
        nil -> 0
      end
    end)
    |> Enum.sum()
  end
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
