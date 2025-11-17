# Blackboard & NanoPubSub Comprehensive Performance Benchmark
#
# Benchmarks the high-performance in-memory coordination infrastructure:
# - ETS-based blackboard (shared state)
# - NanoPubSub (ultra-fast pub/sub)
# - Concurrent operations under load
#
# Run with: mix run benchmarks/infrastructure/blackboard_benchmark.exs
#
# Performance Targets:
# - Blackboard PUT: <0.05ms (>20,000 ops/sec)
# - Blackboard GET: <0.01ms (>100,000 ops/sec)
# - NanoPubSub publish: <0.1ms (>10,000 msgs/sec)
# - NanoPubSub subscribe: <0.05ms
# - Concurrent operations: Linear scalability to 8 cores

Code.require_file("../helpers/data_generator.ex", __DIR__)

alias Benchmarks.Helpers.DataGenerator

# Benchmark configuration
config = %{
  time: 10,
  memory_time: 2,
  warmup: 2,
  parallel: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmarks/results/blackboard_nanopubsub.html"}
  ],
  print: %{
    benchmarking: true,
    configuration: true,
    fast_warning: false
  }
}

IO.puts("""
╔════════════════════════════════════════════════════════════════════════════╗
║                                                                            ║
║  BLACKBOARD & NANOPUBSUB PERFORMANCE BENCHMARK                             ║
║  High-Performance In-Memory Coordination Infrastructure                    ║
║                                                                            ║
╚════════════════════════════════════════════════════════════════════════════╝
""")

# Generate test data
small_payload = DataGenerator.generate_entity(size: :small)
medium_payload = DataGenerator.generate_entity(size: :medium)
large_payload = DataGenerator.generate_entity(size: :large)

# Helper to safely run operations
safe_run = fn fun ->
  try do
    fun.()
  rescue
    error ->
      IO.puts("⚠️  Operation failed: #{inspect(error)}")
      {:error, error}
  end
end

# Ensure blackboard is started
safe_run.(fn ->
  Application.ensure_all_started(:prismatic_blackboard)
end)

Benchee.run(
  %{
    # ===== BLACKBOARD WRITE OPERATIONS =====
    "[Blackboard] PUT - Small Payload (1KB)" => fn ->
      safe_run.(fn ->
        key = "bench_small_#{:rand.uniform(10000)}"
        PrismaticBlackboard.put(key, small_payload)
      end)
    end,
    "[Blackboard] PUT - Medium Payload (5KB)" => fn ->
      safe_run.(fn ->
        key = "bench_medium_#{:rand.uniform(10000)}"
        PrismaticBlackboard.put(key, medium_payload)
      end)
    end,
    "[Blackboard] PUT - Large Payload (20KB)" => fn ->
      safe_run.(fn ->
        key = "bench_large_#{:rand.uniform(10000)}"
        PrismaticBlackboard.put(key, large_payload)
      end)
    end,
    "[Blackboard] PUT with TTL - Small Payload" => fn ->
      safe_run.(fn ->
        key = "bench_ttl_#{:rand.uniform(10000)}"
        PrismaticBlackboard.put(key, small_payload, ttl: 60_000)
      end)
    end,

    # ===== BLACKBOARD READ OPERATIONS =====
    "[Blackboard] GET - Existing Key" => fn ->
      key = "bench_cached"
      PrismaticBlackboard.put(key, small_payload)

      safe_run.(fn ->
        PrismaticBlackboard.get(key)
      end)
    end,
    "[Blackboard] GET - Missing Key" => fn ->
      safe_run.(fn ->
        PrismaticBlackboard.get("nonexistent_#{:rand.uniform(10000)}")
      end)
    end,
    "[Blackboard] GET - Hot Key (frequent access)" => fn ->
      # Simulate hot key scenario
      key = "hot_key"
      PrismaticBlackboard.put(key, small_payload)

      safe_run.(fn ->
        PrismaticBlackboard.get(key)
      end)
    end,

    # ===== BLACKBOARD QUERY OPERATIONS =====
    "[Blackboard] QUERY - Pattern Match (10 keys)" => fn ->
      # Pre-populate keys
      Enum.each(1..10, fn i ->
        PrismaticBlackboard.put("query_test_#{i}", small_payload)
      end)

      safe_run.(fn ->
        PrismaticBlackboard.query(pattern: "query_test_*")
      end)
    end,
    "[Blackboard] QUERY - Pattern Match (100 keys)" => fn ->
      # Pre-populate keys
      Enum.each(1..100, fn i ->
        PrismaticBlackboard.put("query_large_#{i}", small_payload)
      end)

      safe_run.(fn ->
        PrismaticBlackboard.query(pattern: "query_large_*")
      end)
    end,

    # ===== BLACKBOARD BATCH OPERATIONS =====
    "[Blackboard] BATCH PUT - 10 Items" => fn ->
      safe_run.(fn ->
        items =
          Enum.map(1..10, fn i ->
            {"batch_10_#{i}", small_payload}
          end)

        PrismaticBlackboard.batch_put(items)
      end)
    end,
    "[Blackboard] BATCH PUT - 100 Items" => fn ->
      safe_run.(fn ->
        items =
          Enum.map(1..100, fn i ->
            {"batch_100_#{i}", small_payload}
          end)

        PrismaticBlackboard.batch_put(items)
      end)
    end,
    "[Blackboard] BATCH GET - 10 Keys" => fn ->
      keys = Enum.map(1..10, fn i -> "batch_get_#{i}" end)

      # Pre-populate
      Enum.each(keys, fn key ->
        PrismaticBlackboard.put(key, small_payload)
      end)

      safe_run.(fn ->
        PrismaticBlackboard.batch_get(keys)
      end)
    end,

    # ===== BLACKBOARD DELETE OPERATIONS =====
    "[Blackboard] DELETE - Single Key" => fn ->
      key = "delete_test_#{:rand.uniform(10000)}"
      PrismaticBlackboard.put(key, small_payload)

      safe_run.(fn ->
        PrismaticBlackboard.delete(key)
      end)
    end,
    "[Blackboard] DELETE - Pattern Match (10 keys)" => fn ->
      pattern = "delete_pattern_#{:rand.uniform(1000)}"

      Enum.each(1..10, fn i ->
        PrismaticBlackboard.put("#{pattern}_#{i}", small_payload)
      end)

      safe_run.(fn ->
        PrismaticBlackboard.delete_pattern("#{pattern}_*")
      end)
    end,

    # ===== NANOPUBSUB OPERATIONS =====
    "[NanoPubSub] PUBLISH - Small Message" => fn ->
      safe_run.(fn ->
        NanoPubSub.publish("benchmark.topic", {:test, small_payload})
      end)
    end,
    "[NanoPubSub] PUBLISH - Medium Message" => fn ->
      safe_run.(fn ->
        NanoPubSub.publish("benchmark.topic", {:test, medium_payload})
      end)
    end,
    "[NanoPubSub] SUBSCRIBE - New Topic" => fn ->
      topic = "benchmark.subscribe.#{:rand.uniform(10000)}"

      safe_run.(fn ->
        NanoPubSub.subscribe(topic)
      end)
    end,
    "[NanoPubSub] UNSUBSCRIBE - Existing Topic" => fn ->
      topic = "benchmark.unsubscribe.#{:rand.uniform(10000)}"
      NanoPubSub.subscribe(topic)

      safe_run.(fn ->
        NanoPubSub.unsubscribe(topic)
      end)
    end,
    "[NanoPubSub] BROADCAST - 10 Subscribers" => fn ->
      topic = "benchmark.broadcast"

      # Create 10 subscribers
      Enum.each(1..10, fn _ ->
        NanoPubSub.subscribe(topic)
      end)

      safe_run.(fn ->
        NanoPubSub.publish(topic, {:broadcast, small_payload})
      end)
    end,

    # ===== CONCURRENT OPERATIONS =====
    "[Concurrent] 10 Parallel PUTs" => fn ->
      safe_run.(fn ->
        1..10
        |> Task.async_stream(
          fn i ->
            PrismaticBlackboard.put("concurrent_#{i}_#{:rand.uniform(1000)}", small_payload)
          end,
          max_concurrency: 10
        )
        |> Enum.to_list()
      end)
    end,
    "[Concurrent] 100 Parallel GETs" => fn ->
      # Pre-populate
      Enum.each(1..100, fn i ->
        PrismaticBlackboard.put("concurrent_get_#{i}", small_payload)
      end)

      safe_run.(fn ->
        1..100
        |> Task.async_stream(
          fn i ->
            PrismaticBlackboard.get("concurrent_get_#{i}")
          end,
          max_concurrency: 10
        )
        |> Enum.to_list()
      end)
    end
  },
  config
)

IO.puts("""

╔════════════════════════════════════════════════════════════════════════════╗
║  BLACKBOARD & NANOPUBSUB BENCHMARK COMPLETE                                ║
╚════════════════════════════════════════════════════════════════════════════╝

Results saved to: benchmarks/results/blackboard_nanopubsub.html

PERFORMANCE TARGETS:
- Blackboard PUT:        <0.05ms (>20,000 ops/sec)
- Blackboard GET:        <0.01ms (>100,000 ops/sec)
- Blackboard QUERY:      <1ms for 100 keys
- NanoPubSub PUBLISH:    <0.1ms (>10,000 msgs/sec)
- NanoPubSub SUBSCRIBE:  <0.05ms
- Concurrent Ops:        Linear scalability

KEY METRICS:
- Throughput: Operations per second
- Latency: P50, P95, P99 percentiles
- Memory: Allocations per operation
- Concurrency: Scalability factor

OPTIMIZATION OPPORTUNITIES:
- Use read_concurrency for hot keys
- Batch operations where possible
- Consider TTL for memory management
- Monitor ETS table fragmentation
═════════════════════════════════════════════════════════════════════════════
""")
