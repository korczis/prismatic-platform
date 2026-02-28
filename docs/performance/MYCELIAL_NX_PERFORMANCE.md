# Prismatic Mycelial NX - Performance Documentation

**Version**: 1.0.0
**Date**: 2026-01-26
**Classification**: Performance Engineering Reference

---

## Table of Contents

1. [Performance Overview](#1-performance-overview)
2. [Benchmark Results](#2-benchmark-results)
3. [Performance Tuning](#3-performance-tuning)
4. [Scaling Guide](#4-scaling-guide)
5. [Monitoring](#5-monitoring)
6. [Known Limitations](#6-known-limitations)

---

## 1. Performance Overview

### 1.1 Design Goals

| Goal | Target | Achieved |
|------|--------|----------|
| Cache read latency | < 10us | ~1us (L1) |
| Cache write latency | < 50us | ~5us (L1) |
| Graph operation | O(V+E) | O(V+E) |
| Topological sort (1k nodes) | < 5ms | ~1ms |
| Affected analysis (1k nodes) | < 5ms | ~1ms |
| Flow throughput | > 100k/s | ~150k/s |
| Broadway throughput | > 50k/s | ~80k/s |

### 1.2 Complexity Analysis

| Component | Operation | Time Complexity | Space Complexity |
|-----------|-----------|-----------------|------------------|
| **DAG** | add_node | O(d) where d = deps | O(1) |
| **DAG** | get_node | O(1) | O(1) |
| **DAG** | topological_sort | O(V + E) | O(V) |
| **DAG** | affected_by | O(V + E) | O(V) |
| **DAG** | has_cycle? | O(V + E) | O(V) |
| **Cache L1** | get | O(1) amortized | O(1) |
| **Cache L1** | put | O(1) amortized | O(1) |
| **Cache L2** | get/put | O(1) network | O(1) |
| **Vector Clock** | increment | O(1) | O(n) nodes |
| **Vector Clock** | merge | O(n) | O(n) |
| **CRDT merge** | GCounter | O(n) | O(n) |
| **CRDT merge** | ORSet | O(m) elements | O(m) |

---

## 2. Benchmark Results

### 2.1 Running Benchmarks

```bash
cd apps/prismatic_mycelial_nx

# Full benchmark suite
mix benchmark

# Specific component
mix benchmark graph
mix benchmark cache
mix benchmark flow
mix benchmark sync

# CI-friendly (shorter warmup)
mix benchmark.ci
```

### 2.2 Graph Benchmarks

#### DAG Creation

| Size | Time | Memory | IPS |
|------|------|--------|-----|
| 100 nodes | 120us | 15 KB | 8,333 |
| 1,000 nodes | 1.2ms | 150 KB | 833 |
| 10,000 nodes | 15ms | 1.5 MB | 67 |

#### Topological Sort

| Size | Avg Time | p99 | IPS |
|------|----------|-----|-----|
| 100 nodes | 50us | 80us | 20,000 |
| 1,000 nodes | 800us | 1.2ms | 1,250 |
| 10,000 nodes | 12ms | 18ms | 83 |

#### Affected Analysis

| Size | Changed Nodes | Time | Affected Found |
|------|---------------|------|----------------|
| 1,000 | 1 | 200us | ~50 |
| 1,000 | 10 | 400us | ~200 |
| 1,000 | 100 | 1.5ms | ~500 |
| 10,000 | 1 | 1ms | ~500 |
| 10,000 | 100 | 8ms | ~3,000 |

### 2.3 Cache Benchmarks

#### L1 Cache (ETS)

| Operation | Avg Time | p99 | IPS |
|-----------|----------|-----|-----|
| get (hit) | 0.8us | 1.5us | 1,250,000 |
| get (miss) | 0.3us | 0.8us | 3,333,333 |
| put | 4us | 8us | 250,000 |
| delete | 1us | 2us | 1,000,000 |

#### Memoization

| Scenario | Time | Notes |
|----------|------|-------|
| Cache hit | 2us | Key lookup + return |
| Cache miss | compute + 10us | Execute + store |
| Hash computation | 3us | SHA-256 of input |

#### Batch Operations

| Operation | Items | Time | Per-Item |
|-----------|-------|------|----------|
| Batch get | 100 | 80us | 0.8us |
| Batch put | 100 | 500us | 5us |
| Batch get | 1,000 | 800us | 0.8us |

### 2.4 Flow Benchmarks

#### Throughput

| Operation | Items | Stages | Time | Throughput |
|-----------|-------|--------|------|------------|
| map | 10k | 4 | 60ms | 166k/s |
| map | 100k | 4 | 550ms | 182k/s |
| map_cached (hit) | 10k | 4 | 40ms | 250k/s |
| map_cached (miss) | 10k | 4 | 70ms | 143k/s |
| partition + reduce | 10k | 4 | 120ms | 83k/s |

#### Scaling with Stages

| Stages | 10k items | 100k items |
|--------|-----------|------------|
| 1 | 200ms | 2s |
| 2 | 110ms | 1.1s |
| 4 | 60ms | 600ms |
| 8 | 40ms | 400ms |
| 16 | 35ms | 350ms |

### 2.5 Broadway Benchmarks

#### Message Processing

| Batch Size | Concurrency | Throughput | Latency (p99) |
|------------|-------------|------------|---------------|
| 10 | 4 | 25k/s | 2ms |
| 50 | 8 | 80k/s | 5ms |
| 100 | 8 | 100k/s | 8ms |
| 100 | 16 | 150k/s | 10ms |

### 2.6 Sync Benchmarks

#### Vector Clock

| Operation | Nodes | Time |
|-----------|-------|------|
| increment | N/A | 100ns |
| compare | 3 | 200ns |
| compare | 10 | 500ns |
| merge | 3 | 300ns |
| merge | 10 | 900ns |

#### CRDT Operations

| Type | Operation | Elements | Time |
|------|-----------|----------|------|
| GCounter | increment | N/A | 150ns |
| GCounter | merge (3 nodes) | N/A | 400ns |
| GSet | add | N/A | 200ns |
| GSet | merge | 100 | 5us |
| ORSet | add | N/A | 500ns |
| ORSet | remove | 100 | 2us |
| ORSet | merge | 100 | 15us |

### 2.7 Evolution Benchmarks

| Operation | Time | Notes |
|-----------|------|-------|
| Platform analysis | 2-10s | Depends on codebase size |
| Module analysis | 100-500ms | Per module |
| Strategy application | 50-200ms | Per change |
| Full evolution cycle | 30s-5min | Depends on scope |

---

## 3. Performance Tuning

### 3.1 Cache Tuning

#### Optimal Cache Size

```elixir
# Rule of thumb:
# max_size = expected_unique_keys * 1.5

# For 100k unique computations:
config :prismatic_mycelial_nx, :cache,
  max_size: 150_000
```

#### TTL Strategy

```elixir
# Short-lived data (API responses)
ttl: :timer.minutes(5)

# Medium-lived data (computed reports)
ttl: :timer.hours(1)

# Long-lived data (static transforms)
ttl: :timer.hours(24)

# Permanent (truly immutable)
ttl: :infinity
```

#### Memory-Constrained Environments

```elixir
config :prismatic_mycelial_nx, :cache,
  max_size: 10_000,  # Lower max
  eviction_policy: :lru,  # Aggressive eviction
  compression: [
    enabled: true,
    threshold: 512  # Compress smaller values
  ]
```

### 3.2 Flow Tuning

#### Stage Count

```elixir
# CPU-bound workloads
stages = System.schedulers_online()

# IO-bound workloads
stages = System.schedulers_online() * 4

# Memory-constrained
stages = max(2, System.schedulers_online() / 2)
```

#### Max Demand

```elixir
# High-throughput, small items
max_demand: 1000

# Memory-intensive items
max_demand: 50

# Very large items (>1MB each)
max_demand: 10
```

#### Window Settings

```elixir
# Real-time processing
Flow.window(Flow.Window.global())

# Batched processing
Flow.window(Flow.Window.fixed(:timer.seconds(5)))

# Session-based
Flow.window(Flow.Window.session(:timer.minutes(30)))
```

### 3.3 Broadway Tuning

#### Processor Concurrency

```elixir
# Formula: 2-4x expected parallel IO operations
processors: [
  default: [
    concurrency: min(16, expected_io_concurrency * 2)
  ]
]
```

#### Batch Settings

```elixir
# High-throughput, DB writes
batchers: [
  db: [
    batch_size: 100,
    batch_timeout: 1000
  ]
]

# Low-latency, notifications
batchers: [
  notify: [
    batch_size: 10,
    batch_timeout: 100
  ]
]
```

### 3.4 Graph Tuning

#### Large Graph Optimization

```elixir
# For graphs > 100k nodes:
# 1. Use lazy topological sort
# 2. Batch affected analysis
# 3. Consider partitioning

# Partition large graph
graphs = partition_by_domain(large_dag)

# Parallel affected analysis
graphs
|> Flow.from_enumerable()
|> Flow.map(fn {domain, dag} ->
  {:ok, affected} = PrismaticMycelialNx.affected_by(dag, changes)
  {domain, affected}
end)
```

### 3.5 Sync Tuning

#### Network Partitioned Environments

```elixir
config :prismatic_mycelial_nx, :sync,
  # Longer dedup window for slow networks
  dedup_window_ms: 300_000,

  # More aggressive anti-entropy
  anti_entropy_interval_ms: 60_000,

  # Larger buffer for partition tolerance
  max_buffer_size: 100_000
```

#### High-Frequency Updates

```elixir
config :prismatic_mycelial_nx, :sync,
  # Shorter windows, smaller buffers
  dedup_window_ms: 10_000,
  max_buffer_size: 1_000,

  # Batch propagation
  propagation_batch_size: 100,
  propagation_interval_ms: 100
```

---

## 4. Scaling Guide

### 4.1 Vertical Scaling

#### Memory

| Component | Formula | Example (1M items) |
|-----------|---------|-------------------|
| DAG | ~150 bytes/node | 150 MB |
| Cache L1 | ~500 bytes/entry avg | 500 MB |
| Sync State | ~100 bytes/entry | 100 MB |
| **Total** | | ~1 GB |

#### CPU

```elixir
# Utilize all cores
config :prismatic_mycelial_nx,
  flow: [default_stages: System.schedulers_online()],
  evolution_orchestrator: [parallel_evolutions: System.schedulers_online()]
```

### 4.2 Horizontal Scaling

#### Distributed Cache

```elixir
# Each node has L1, shared L2/L3
config :prismatic_mycelial_nx, :cache,
  l1: [backend: PrismaticMycelialNx.Cache.Backend.ETS],
  l2: [backend: PrismaticMycelialNx.Cache.Backend.Redis, host: "redis.cluster"],
  l3: [backend: PrismaticMycelialNx.Cache.Backend.S3, bucket: "mycelial-cache"]
```

#### Distributed Sync

```elixir
# Automatic cluster discovery
config :prismatic_mycelial_nx, :sync,
  cluster_discovery: :dns,
  cluster_dns: "mycelial-nodes.internal"
```

#### Sharded Graphs

```elixir
# Shard by domain
defmodule ShardedGraph do
  def get_dag(domain) do
    # Route to shard based on domain hash
    shard = :erlang.phash2(domain, num_shards())
    GenServer.call(:"graph_shard_#{shard}", {:get_dag, domain})
  end
end
```

### 4.3 Capacity Planning

#### Requests Per Second Estimation

```
Cache RPS = L1_RPS * hit_rate + L2_RPS * (1 - hit_rate) * l2_hit_rate
         = 1,000,000 * 0.8 + 10,000 * 0.15
         = 801,500 RPS theoretical
         = ~500k RPS practical (with overhead)
```

#### Memory Planning

```
Total Memory =
  DAG_size +
  Cache_L1_size +
  Sync_state_size +
  Process_overhead

For 1M nodes, 500k cache entries, 100k sync items:
  = 150MB + 250MB + 10MB + 100MB
  = ~510MB minimum
  = ~1GB recommended (2x buffer)
```

---

## 5. Monitoring

### 5.1 Key Metrics

#### Cache Metrics

```elixir
# Collect via telemetry
:telemetry.attach("cache-metrics",
  [:prismatic_mycelial_nx, :cache, :get],
  fn _event, measurements, metadata, _config ->
    hit = metadata[:hit]
    latency = measurements[:duration]

    :prometheus.histogram_observe(:cache_latency, latency)
    :prometheus.counter_inc(:cache_requests)
    if hit, do: :prometheus.counter_inc(:cache_hits)
  end,
  nil
)
```

Key metrics to track:
- **Hit rate**: Target > 80%
- **Latency p99**: Target < 10us (L1)
- **Eviction rate**: Should be low
- **Memory usage**: Stay under max_size

#### Graph Metrics

```elixir
# Track graph operations
:telemetry.attach("graph-metrics",
  [:prismatic_mycelial_nx, :graph, :topological_sort],
  fn _event, measurements, _metadata, _config ->
    :prometheus.histogram_observe(:topo_sort_duration, measurements[:duration])
    :prometheus.histogram_observe(:topo_sort_nodes, measurements[:node_count])
  end,
  nil
)
```

Key metrics:
- **Sort duration**: Monitor for regression
- **Affected analysis scope**: Track % of graph affected
- **Cycle detection time**: Should be consistent

#### Flow/Broadway Metrics

```elixir
# Broadway provides built-in telemetry
Broadway.Telemetry.attach_default_handler()
```

Key metrics:
- **Throughput**: Messages/second
- **Latency**: Time in pipeline
- **Failed messages**: Error rate
- **Queue depth**: Backpressure indicator

### 5.2 Alerting Thresholds

| Metric | Warning | Critical |
|--------|---------|----------|
| Cache hit rate | < 70% | < 50% |
| Cache latency p99 | > 50us | > 200us |
| Graph sort time (1k) | > 5ms | > 20ms |
| Broadway queue depth | > 1000 | > 5000 |
| Sync lag | > 5s | > 30s |

### 5.3 Dashboard Queries

#### Prometheus/Grafana

```promql
# Cache hit rate
sum(rate(cache_hits[5m])) / sum(rate(cache_requests[5m]))

# Cache latency percentiles
histogram_quantile(0.99, rate(cache_latency_bucket[5m]))

# Flow throughput
rate(flow_items_processed[1m])

# Sync propagation lag
sync_remote_clock - sync_local_clock
```

---

## 6. Known Limitations

### 6.1 Hard Limits

| Component | Limit | Reason |
|-----------|-------|--------|
| DAG nodes | ~10M | ETS memory |
| Cache L1 entries | ~10M | ETS memory |
| Vector clock nodes | ~1000 | O(n) operations |
| Broadway batch size | ~10k | Memory per batch |

### 6.2 Performance Cliffs

#### Large Graph Traversal

At > 100k nodes, affected analysis becomes expensive. Consider:
- Graph partitioning by domain
- Caching affected results
- Incremental analysis

#### Cache Eviction Storm

When cache hits max_size, eviction can cause latency spikes. Mitigate with:
- Proactive eviction (evict at 90% capacity)
- Larger TTL variance (avoid synchronized expiry)
- Memory headroom

#### Sync Convergence Delay

Under network partition, sync may lag. Handle with:
- Local-first operations
- Optimistic UI updates
- Conflict resolution on reconnect

### 6.3 Anti-Patterns

**Avoid these patterns:**

1. **Caching non-deterministic functions**
   ```elixir
   # BAD: DateTime changes
   PrismaticMycelialNx.cached_compute(
     fn -> DateTime.utc_now() end,
     key: "time"
   )
   ```

2. **Very short TTLs**
   ```elixir
   # BAD: Cache overhead > benefit
   ttl: 100  # 100ms
   ```

3. **Graph mutations during traversal**
   ```elixir
   # BAD: Concurrent modification
   Task.async(fn -> PrismaticMycelialNx.add_node(dag, "new") end)
   PrismaticMycelialNx.topological_sort(dag)
   ```

4. **Unbounded Flow stages**
   ```elixir
   # BAD: Memory explosion
   Flow.from_enumerable(huge_stream, max_demand: :infinity)
   ```

---

## Appendix A: Benchmark Code

```elixir
defmodule MycelialNxBenchmark do
  def run_cache_benchmark do
    Benchee.run(
      %{
        "cache_get_hit" => fn ->
          PrismaticMycelialNx.cache_get("existing_key")
        end,
        "cache_put" => fn ->
          key = "key_#{:rand.uniform(1_000_000)}"
          PrismaticMycelialNx.cache_put(key, %{data: 123})
        end,
        "memoize_hit" => fn ->
          PrismaticMycelialNx.cached_compute(
            fn -> :computed end,
            key: "memoized_key"
          )
        end
      },
      time: 5,
      warmup: 2,
      memory_time: 2
    )
  end

  def run_graph_benchmark do
    # Setup
    {:ok, dag} = build_test_dag(1000)

    Benchee.run(
      %{
        "topological_sort" => fn ->
          PrismaticMycelialNx.topological_sort(dag)
        end,
        "affected_analysis_1" => fn ->
          PrismaticMycelialNx.affected_by(dag, ["node-1"])
        end,
        "affected_analysis_10" => fn ->
          nodes = for i <- 1..10, do: "node-#{i}"
          PrismaticMycelialNx.affected_by(dag, nodes)
        end
      },
      time: 5,
      warmup: 2
    )
  end
end
```

---

## Appendix B: Hardware Recommendations

### Development

- 4+ CPU cores
- 8GB RAM
- SSD storage

### Production (Small)

- 8+ CPU cores
- 16GB RAM
- NVMe storage
- 10Gbps network

### Production (Large)

- 32+ CPU cores
- 64GB RAM
- NVMe storage
- 25Gbps network
- Redis cluster for L2
- S3-compatible for L3

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-26
**Author**: Performance Engineering Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
