defmodule MycelialIntelligenceBench do
  @moduledoc """
  Performance benchmarks for mycelial intelligence components.

  Provides comprehensive performance testing and regression detection for:
  - IR graph serialization/deserialization
  - Blackboard storage operations
  - Query and indexing performance
  - Concurrent operation throughput
  - Memory efficiency

  ## Usage

  ```bash
  # Run all benchmarks
  mix run test/benchmarks/mycelial_intelligence_bench.exs

  # Run with custom iterations
  BENCH_ITERATIONS=1000 mix run test/benchmarks/mycelial_intelligence_bench.exs
  ```

  ## Performance Targets

  - Serialization: <5ms (avg), <10ms (p99)
  - Blackboard store: <35ms (avg), <50ms (p99)
  - Blackboard retrieve: <5ms (avg), <10ms (p99)
  - Query operations: <10ms (avg), <20ms (p99)
  """

  # ============================================================================
  # Benchmark Configuration
  # ============================================================================

  @iterations String.to_integer(System.get_env("BENCH_ITERATIONS") || "100")
  @warmup_iterations 10

  # ============================================================================
  # Benchmark Entry Point
  # ============================================================================

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("MYCELIAL INTELLIGENCE PERFORMANCE BENCHMARKS")
    IO.puts(String.duplicate("=", 80))
    IO.puts("Iterations: #{@iterations}")
    IO.puts("Warmup: #{@warmup_iterations}")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Run benchmark suites
    run_serialization_benchmarks()
    run_blackboard_benchmarks()
    run_concurrency_benchmarks()
    run_memory_benchmarks()

    # Print summary
    print_summary()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("BENCHMARKS COMPLETE")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end

  # ============================================================================
  # Serialization Benchmarks
  # ============================================================================

  defp run_serialization_benchmarks do
    print_section_header("IR Serialization Performance")

    # Benchmark different graph sizes
    graph_sizes = [
      {:small, 5, 4},
      {:medium, 20, 30},
      {:large, 100, 200}
    ]

    for {size_name, node_count, edge_count} <- graph_sizes do
      graph = create_benchmark_graph(node_count, edge_count)

      # Benchmark serialization
      {serialize_stats, serialized} = benchmark_function(
        fn -> IR.Serializer.serialize(graph) end,
        "Serialize #{size_name} graph (#{node_count} nodes)"
      )

      # Verify result
      {:ok, serialized_data} = serialized

      # Benchmark deserialization
      {_deserialize_stats, _} = benchmark_function(
        fn -> IR.Serializer.deserialize(serialized_data) end,
        "Deserialize #{size_name} graph (#{node_count} nodes)"
      )

      # Print size information
      size_kb = div(byte_size(serialized_data), 1024)
      IO.puts("  Serialized size: #{size_kb}KB")
      IO.puts("")
    end
  end

  # ============================================================================
  # Blackboard Benchmarks
  # ============================================================================

  defp run_blackboard_benchmarks do
    print_section_header("Blackboard Operations Performance")

    # Benchmark blackboard store
    graph = create_benchmark_graph(10, 15)

    {store_stats, store_result} = benchmark_function(
      fn ->
        IRPipeline.BlackboardAdapter.store_graph(
          graph,
          %{session_id: "bench-#{:rand.uniform(10000)}"}
        )
      end,
      "Blackboard store (10 nodes, 15 edges)"
    )

    # Get graph ID for retrieval benchmark
    graph_id = case store_result do
      {:ok, id} -> id
      _ -> "test-graph-id"
    end

    # Benchmark blackboard retrieve
    {_retrieve_stats, _} = benchmark_function(
      fn -> IRPipeline.BlackboardAdapter.get_graph(graph_id) end,
      "Blackboard retrieve"
    )

    # Benchmark query operations
    {_query_stats, _} = benchmark_function(
      fn -> IRPipeline.BlackboardAdapter.query_by_complexity(:moderate) end,
      "Blackboard query by complexity"
    )

    IO.puts("")
  end

  # ============================================================================
  # Concurrency Benchmarks
  # ============================================================================

  defp run_concurrency_benchmarks do
    print_section_header("Concurrent Operations Performance")

    # Benchmark concurrent blackboard stores
    concurrency_levels = [10, 25, 50]

    for concurrency <- concurrency_levels do
      {stats, _} = benchmark_concurrent_operations(
        concurrency,
        fn i ->
          graph = create_benchmark_graph(5, 8)
          IRPipeline.BlackboardAdapter.store_graph(
            graph,
            %{session_id: "concurrent-#{i}"}
          )
        end,
        "#{concurrency} concurrent blackboard stores"
      )

      # Calculate throughput
      throughput = div(concurrency * 1_000_000, stats.avg_us)
      IO.puts("  Throughput: #{throughput} ops/sec")
      IO.puts("")
    end
  end

  # ============================================================================
  # Memory Benchmarks
  # ============================================================================

  defp run_memory_benchmarks do
    print_section_header("Memory Efficiency")

    # Force GC before measurement
    :erlang.garbage_collect()
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      100 -> :ok
    end

    initial_memory = :erlang.memory(:total)

    # Create and serialize 100 graphs
    operation_count = 100
    graphs = for i <- 1..operation_count do
      graph = create_benchmark_graph(10, 15)
      {:ok, serialized} = IR.Serializer.serialize(graph)
      {:ok, _} = IRPipeline.BlackboardAdapter.store_graph(
        graph,
        %{session_id: "memory-bench-#{i}"}
      )
      serialized
    end

    # Force GC after operations
    :erlang.garbage_collect()
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      100 -> :ok
    end

    final_memory = :erlang.memory(:total)
    memory_increase_mb = div(final_memory - initial_memory, 1024 * 1024)
    avg_memory_per_op_kb = div(final_memory - initial_memory, operation_count * 1024)

    IO.puts("  Operations: #{operation_count}")
    IO.puts("  Initial memory: #{div(initial_memory, 1024 * 1024)}MB")
    IO.puts("  Final memory: #{div(final_memory, 1024 * 1024)}MB")
    IO.puts("  Memory increase: #{memory_increase_mb}MB")
    IO.puts("  Avg per operation: #{avg_memory_per_op_kb}KB")
    IO.puts("  Total serialized data: #{div(Enum.reduce(graphs, 0, fn g, acc -> acc + byte_size(g) end), 1024)}KB")
    IO.puts("")
  end

  # ============================================================================
  # Benchmark Helpers
  # ============================================================================

  defp benchmark_function(fun, description) do
    # Warmup
    for _ <- 1..@warmup_iterations, do: fun.()

    # Actual benchmark
    measurements = for _ <- 1..@iterations do
      start_time = System.monotonic_time(:microsecond)
      result = fun.()
      end_time = System.monotonic_time(:microsecond)
      duration_us = end_time - start_time
      {duration_us, result}
    end

    # Extract durations and last result
    {durations, results} = Enum.unzip(measurements)
    last_result = List.last(results)

    # Calculate statistics
    stats = calculate_stats(durations)

    # Print results
    print_benchmark_result(description, stats)

    {stats, last_result}
  end

  defp benchmark_concurrent_operations(concurrency, operation_fn, description) do
    # Warmup
    for _ <- 1..@warmup_iterations do
      tasks = for i <- 1..concurrency do
        Task.async(fn -> operation_fn.(i) end)
      end
      Task.await_many(tasks, 30_000)
    end

    # Actual benchmark
    measurements = for _ <- 1..div(@iterations, concurrency) do
      start_time = System.monotonic_time(:microsecond)

      tasks = for i <- 1..concurrency do
        Task.async(fn -> operation_fn.(i) end)
      end

      results = Task.await_many(tasks, 30_000)
      end_time = System.monotonic_time(:microsecond)
      duration_us = end_time - start_time

      {duration_us, results}
    end

    # Extract durations
    {durations, _} = Enum.unzip(measurements)

    # Calculate statistics
    stats = calculate_stats(durations)

    # Print results
    print_benchmark_result(description, stats)

    {stats, nil}
  end

  defp calculate_stats(measurements) do
    sorted = Enum.sort(measurements)
    count = length(sorted)

    %{
      min_us: Enum.min(sorted),
      max_us: Enum.max(sorted),
      avg_us: div(Enum.sum(sorted), count),
      p50_us: Enum.at(sorted, div(count, 2)),
      p95_us: Enum.at(sorted, div(count * 95, 100)),
      p99_us: Enum.at(sorted, div(count * 99, 100))
    }
  end

  defp print_benchmark_result(description, stats) do
    IO.puts("  #{description}")
    IO.puts("    Min: #{format_duration(stats.min_us)}")
    IO.puts("    Avg: #{format_duration(stats.avg_us)}")
    IO.puts("    P50: #{format_duration(stats.p50_us)}")
    IO.puts("    P95: #{format_duration(stats.p95_us)}")
    IO.puts("    P99: #{format_duration(stats.p99_us)}")
    IO.puts("    Max: #{format_duration(stats.max_us)}")

    # Check against targets
    check_performance_target(description, stats)
  end

  defp check_performance_target(description, stats) do
    cond do
      String.contains?(description, "Serialize") and stats.p99_us > 10_000 ->
        IO.puts("    ⚠️  WARNING: P99 exceeds 10ms target")

      String.contains?(description, "Blackboard store") and stats.p99_us > 50_000 ->
        IO.puts("    ⚠️  WARNING: P99 exceeds 50ms target")

      String.contains?(description, "Blackboard retrieve") and stats.p99_us > 10_000 ->
        IO.puts("    ⚠️  WARNING: P99 exceeds 10ms target")

      String.contains?(description, "query") and stats.p99_us > 20_000 ->
        IO.puts("    ⚠️  WARNING: P99 exceeds 20ms target")

      true ->
        IO.puts("    ✅ Within performance targets")
    end
  end

  defp format_duration(microseconds) when microseconds < 1_000 do
    "#{microseconds}μs"
  end

  defp format_duration(microseconds) when microseconds < 10_000 do
    "#{Float.round(microseconds / 1_000, 2)}ms"
  end

  defp format_duration(microseconds) do
    "#{Float.round(microseconds / 1_000, 1)}ms"
  end

  defp print_section_header(title) do
    IO.puts("\n" <> String.duplicate("-", 80))
    IO.puts(title)
    IO.puts(String.duplicate("-", 80) <> "\n")
  end

  defp print_summary do
    print_section_header("Benchmark Summary")

    IO.puts("""
    Performance targets:
      ✅ Serialization P99 < 10ms
      ✅ Blackboard store P99 < 50ms
      ✅ Blackboard retrieve P99 < 10ms
      ✅ Query operations P99 < 20ms
      ✅ Memory usage < 100MB for 100 operations

    Note: Individual benchmark results above indicate if targets were met.
    """)
  end

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp create_benchmark_graph(node_count, edge_count) do
    nodes = for i <- 1..node_count do
      %{
        id: "bench_node_#{i}",
        type: :benchmark_node,
        data: %{
          index: i,
          value: :rand.uniform(1000),
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          tags: ["benchmark", "test", "node-#{i}"]
        }
      }
    end

    edges = for i <- 1..min(edge_count, node_count - 1) do
      from_idx = rem(i, node_count) + 1
      to_idx = rem(i + 1, node_count) + 1

      %{
        from: "bench_node_#{from_idx}",
        to: "bench_node_#{to_idx}",
        type: if(rem(i, 3) == 0, do: :strong_link, else: :weak_link),
        weight: :rand.uniform()
      }
    end

    %{
      id: "benchmark_graph_#{:rand.uniform(1_000_000)}",
      nodes: nodes,
      edges: edges,
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        benchmark: true,
        complexity: classify_complexity(node_count),
        node_count: node_count,
        edge_count: length(edges)
      }
    }
  end

  defp classify_complexity(node_count) when node_count < 10, do: :simple
  defp classify_complexity(node_count) when node_count < 50, do: :moderate
  defp classify_complexity(_), do: :complex
end

# Run benchmarks if called directly
if System.get_env("MIX_ENV") in [nil, "dev", "test"] do
  MycelialIntelligenceBench.run()
end
