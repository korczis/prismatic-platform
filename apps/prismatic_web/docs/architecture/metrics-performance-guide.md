# Metrics System Performance Guide

**Optimization Techniques, Benchmarking Methodology, and Scaling Strategies**

---

## Executive Summary

This guide documents the performance characteristics of the Prismatic Metrics System, covering optimization techniques, benchmarking methodology, and strategies for scaling. Use this as a reference when tuning performance or planning capacity.

**Key Performance Characteristics**:
- **Recording**: 50,000+ ops/sec single-threaded
- **Retrieval**: Sub-millisecond for up to 1,000 entries
- **Analysis**: <100ms for trend analysis on 1,000 data points
- **Memory**: ~500 bytes per metric entry average

---

## 1. Performance Architecture

### 1.1 Why It Is Fast

The metrics system achieves high performance through:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Performance Stack                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│  Application Layer                                                           │
│  └── Simple API (record_metric, get_recent_history)                         │
│                                                                              │
│  GenServer Layer                                                             │
│  └── Minimal state, pass-through to ETS                                     │
│  └── No blocking operations in handle_call                                  │
│                                                                              │
│  ETS Layer (PRIMARY)                                                         │
│  └── O(1) insert/lookup with read_concurrency: true                         │
│  └── write_concurrency: true for parallel writes                            │
│  └── In-memory storage with zero serialization                              │
│                                                                              │
│  Analysis Layer (OPTIONAL)                                                   │
│  └── Computed on-demand, not on every write                                 │
│  └── Configurable window sizes for tuning                                   │
│  └── Lazy evaluation patterns                                               │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 1.2 Critical Path Analysis

**Recording Path (Fast)**:
```
record_metric() → GenServer.cast() → ETS.insert()
                      ↓
            Async, non-blocking
            ~10-50 microseconds
```

**Retrieval Path (Moderate)**:
```
get_recent_history() → GenServer.call() → ETS.select() → Sort → Limit
                            ↓
                  Sync, blocking, but fast
                  ~100-500 microseconds for 100 entries
```

**Analysis Path (Slower)**:
```
analyze_trends() → get_recent_history() → Linear Regression → Anomaly Detection → NABLA
                         ↓
               Computational, O(n) or O(n*log(n))
               ~10-100 milliseconds depending on window size
```

---

## 2. Benchmarking Methodology

### 2.1 Benchmark Categories

| Category | What It Measures | Key Metrics |
|----------|------------------|-------------|
| **Recording** | Write throughput | ops/sec, latency |
| **Retrieval** | Read performance | latency by entry count |
| **Analysis** | Computation time | time by window size |
| **Memory** | Resource usage | MB per 1000 entries |
| **Concurrency** | Parallel scaling | throughput vs processes |
| **Stress** | Sustained load | degradation over time |

### 2.2 Running Benchmarks

```bash
# Full benchmark suite
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs

# Individual benchmarks
mix run apps/prismatic_web/benchmarks/metrics_history_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_collector_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_integration_benchmark.exs

# Quick mode (fewer iterations)
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --quick

# Specific suite
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --suite HistoryManager
```

### 2.3 Interpreting Results

```
Name                           ips        average  deviation         median         99th %
single_record              52.34 K       19.11 us    +/-25.1%       18.00 us       35.00 us
record_with_context        48.21 K       20.74 us    +/-28.3%       19.00 us       40.00 us
get_recent_100_limit_10   125.67 K        7.96 us    +/-15.2%        7.50 us       15.00 us
get_recent_1000_all        12.34 K       81.04 us    +/-22.4%       75.00 us      150.00 us
```

**Key Metrics Explained**:
- **ips**: Iterations per second (higher is better)
- **average**: Mean execution time
- **deviation**: Standard deviation (lower means more consistent)
- **median**: Middle value (often more representative than average)
- **99th %**: Worst-case latency for 99% of calls

### 2.4 Performance Targets

```elixir
@targets %{
  # Recording: how fast can we write?
  single_record_ops_per_sec: 10_000,           # MINIMUM acceptable

  # Retrieval: how fast can we read?
  retrieval_100_entries_ms: 10,                # MAXIMUM acceptable latency
  retrieval_1000_entries_ms: 50,

  # Analysis: how fast can we compute?
  analysis_100_points_ms: 50,
  analysis_1000_points_ms: 100,

  # Memory: how much space do we use?
  memory_per_1000_entries_mb: 1.0              # MAXIMUM acceptable
}
```

---

## 3. Optimization Techniques

### 3.1 Recording Optimization

**Use Async Recording for Non-Critical Metrics**:
```elixir
# Sync (default) - blocks caller until recorded
:ok = HistoryManager.record_metric(:critical_metric, value)

# Async - fire and forget, faster for high-volume
Task.start(fn ->
  HistoryManager.record_metric(:non_critical_metric, value)
end)
```

**Batch Recording**:
```elixir
# Instead of N separate calls...
Enum.each(1..1000, fn i ->
  HistoryManager.record_metric(:metric, i)  # 1000 GenServer calls
end)

# Use direct ETS insertion for bulk loads
defmodule BulkRecorder do
  @ets_table :metrics_history

  def record_batch(metric_name, values) do
    now = DateTime.utc_now()

    entries = values
    |> Enum.with_index()
    |> Enum.map(fn {value, i} ->
      ts = DateTime.add(now, -i, :millisecond)
      {
        {metric_name, ts},
        %{timestamp: ts, value: value, context: %{batch: true}}
      }
    end)

    :ets.insert(@ets_table, entries)  # Single ETS call
  end
end
```

**Minimize Context Size**:
```elixir
# Slow: Large context with redundant data
HistoryManager.record_metric(:latency, 150, %{
  full_request: %{headers: headers, body: body},  # Large nested map
  environment: System.get_env()                    # Entire env
})

# Fast: Essential context only
HistoryManager.record_metric(:latency, 150, %{
  endpoint: "/api/users",
  method: "GET",
  status: 200
})
```

### 3.2 Retrieval Optimization

**Use Limits**:
```elixir
# Slow: Retrieves all entries, then processes
{:ok, all} = HistoryManager.get_recent_history(:metric)
recent_10 = Enum.take(all, 10)

# Fast: Limits at query level
{:ok, recent_10} = HistoryManager.get_recent_history(:metric, limit: 10)
```

**Time-Based Filtering**:
```elixir
# Get only last hour instead of all history
since = DateTime.add(DateTime.utc_now(), -3600)
{:ok, recent} = HistoryManager.get_recent_history(:metric, since: since)
```

**Cache Summaries**:
```elixir
defmodule MetricsCache do
  use GenServer

  @cache_ttl 5_000  # 5 seconds

  def get_summary do
    GenServer.call(__MODULE__, :get_summary)
  end

  def handle_call(:get_summary, _from, state) do
    now = System.monotonic_time(:millisecond)

    if now - state.last_fetch > @cache_ttl do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      {:reply, summary, %{state | summary: summary, last_fetch: now}}
    else
      {:reply, state.summary, state}
    end
  end
end
```

### 3.3 Analysis Optimization

**Reduce Window Size**:
```elixir
# Slow: Analyze 1000 points (useful for accuracy)
{:ok, analysis} = HistoryManager.analyze_trends(:metric, window_size: 1000)

# Fast: Analyze 50 points (sufficient for real-time dashboards)
{:ok, analysis} = HistoryManager.analyze_trends(:metric, window_size: 50)
```

**Skip Unnecessary Analysis Types**:
```elixir
# Slow: Full analysis (trend + anomaly + pattern + 3NL + NABLA)
{:ok, analysis} = HistoryManager.analyze_trends(:metric)

# Fast: Trend only
{:ok, analysis} = HistoryManager.analyze_trends(:metric,
  analysis_types: [:trend]
)
```

**Async Analysis**:
```elixir
# Don't block request handling with analysis
def handle_request(conn) do
  start = System.monotonic_time(:microsecond)

  # ... process request ...

  duration = (System.monotonic_time(:microsecond) - start) / 1000

  # Record sync (fast)
  HistoryManager.record_metric(:latency, duration)

  # Analyze async (don't block response)
  Task.start(fn ->
    case HistoryManager.analyze_trends(:latency, window_size: 50) do
      {:ok, %{anomalies: anomalies}} when anomalies != [] ->
        Logger.warning("Latency anomalies detected")
      _ ->
        :ok
    end
  end)

  conn
end
```

### 3.4 Memory Optimization

**Configure Buffer Size**:
```elixir
# Default: 1000 entries per metric
# For high-cardinality metrics, reduce buffer:

config :prismatic_web, PrismaticWeb.Metrics.HistoryManager,
  buffer_size: 100  # Keep only last 100 per metric
```

**Monitor Memory Usage**:
```elixir
def ets_memory_mb do
  case :ets.whereis(:metrics_history) do
    :undefined -> 0
    _ ->
      words = :ets.info(:metrics_history, :memory)
      bytes = words * :erlang.system_info(:wordsize)
      bytes / 1_048_576
    end
end

# In production, alert when memory exceeds threshold
if ets_memory_mb() > 500 do
  Logger.warning("Metrics ETS table exceeds 500MB")
end
```

**Clean Up Old Entries**:
```elixir
# Manual cleanup (can be scheduled)
def cleanup_old_entries(hours_to_keep) do
  cutoff = DateTime.add(DateTime.utc_now(), -hours_to_keep * 3600)

  :ets.foldl(fn {{name, timestamp}, _}, acc ->
    if DateTime.compare(timestamp, cutoff) == :lt do
      :ets.delete(:metrics_history, {name, timestamp})
      acc + 1
    else
      acc
    end
  end, 0, :metrics_history)
end
```

---

## 4. Scaling Strategies

### 4.1 Vertical Scaling

**Current Single-Node Capacity**:

| Metric Type | Estimated Capacity |
|-------------|-------------------|
| Different metric names | ~10,000 |
| Entries per metric | ~10,000 |
| Total entries | ~100,000,000 (RAM limited) |
| Writes per second | ~50,000+ |
| Reads per second | ~100,000+ |

**When to Scale Vertically**:
- Memory usage approaching 50% of available
- Write latency increasing above 100us median
- Read latency increasing above 1ms median

**How to Scale Vertically**:
1. Increase ETS table memory limit
2. Add more RAM to the machine
3. Reduce buffer sizes for non-critical metrics

### 4.2 Horizontal Scaling (Future)

For true horizontal scaling, consider these patterns:

**Pattern 1: Partitioned Metrics**:
```elixir
# Route different metrics to different nodes
def route_metric(metric_name) do
  node_count = length(Node.list()) + 1
  hash = :erlang.phash2(metric_name, node_count)
  Enum.at([node() | Node.list()], hash)
end

def record_metric(name, value, context \\ %{}) do
  target_node = route_metric(name)
  :rpc.call(target_node, HistoryManager, :record_metric, [name, value, context])
end
```

**Pattern 2: Event Streaming**:
```elixir
# Push to Kafka/NATS for distributed processing
def record_metric(name, value, context \\ %{}) do
  event = %{
    metric: name,
    value: value,
    context: context,
    timestamp: DateTime.utc_now()
  }

  :ok = Kafka.produce("metrics", Jason.encode!(event))
end

# Consumers on each node process events
def handle_metric_event(event) do
  HistoryManager.record_metric(event.metric, event.value, event.context)
end
```

**Pattern 3: Time-Series Database**:
```elixir
# For large-scale deployments, use InfluxDB/TimescaleDB
defmodule ScaledStorage do
  def record_metric(name, value, context) do
    # Write to InfluxDB
    point = %{
      measurement: to_string(name),
      fields: %{value: value},
      tags: Map.take(context, [:endpoint, :method]),
      timestamp: DateTime.utc_now()
    }

    Instream.write(point)
  end

  def get_recent_history(name, opts) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since, DateTime.add(DateTime.utc_now(), -3600))

    query = """
    SELECT value, time
    FROM #{name}
    WHERE time > #{DateTime.to_unix(since)}
    ORDER BY time DESC
    LIMIT #{limit}
    """

    Instream.query(query)
  end
end
```

---

## 5. Common Performance Issues

### 5.1 Symptom: Slow Recording

**Possible Causes**:
1. GenServer mailbox backup
2. Large context maps
3. Too many concurrent writers

**Diagnosis**:
```elixir
# Check GenServer mailbox
{:message_queue_len, len} = Process.info(Process.whereis(HistoryManager), :message_queue_len)
IO.puts("Mailbox size: #{len}")  # Should be < 100

# Profile context size
context = %{...}
IO.puts("Context bytes: #{:erlang.external_size(context)}")  # Should be < 1KB
```

**Solutions**:
1. Use `GenServer.cast` instead of `call` for non-critical metrics
2. Minimize context map size
3. Batch writes for bulk operations

### 5.2 Symptom: Slow Retrieval

**Possible Causes**:
1. Large limit values
2. Missing time filters
3. Too many metrics in table

**Diagnosis**:
```elixir
# Check table size
IO.puts("Total entries: #{:ets.info(:metrics_history, :size)}")

# Profile query time
{time_us, result} = :timer.tc(fn ->
  HistoryManager.get_recent_history(:metric, limit: 1000)
end)
IO.puts("Query time: #{time_us / 1000}ms")
```

**Solutions**:
1. Use smaller limits
2. Add time-based filtering
3. Clean up old entries
4. Consider partitioning metrics

### 5.3 Symptom: Memory Growth

**Possible Causes**:
1. Buffer size too large
2. No cleanup running
3. High-cardinality metric names

**Diagnosis**:
```elixir
# Check memory
IO.puts("ETS memory: #{:ets.info(:metrics_history, :memory) * 8 / 1_048_576}MB")

# Check unique metric count
metrics = :ets.foldl(fn {{name, _}, _}, acc -> MapSet.put(acc, name) end, MapSet.new(), :metrics_history)
IO.puts("Unique metrics: #{MapSet.size(metrics)}")
```

**Solutions**:
1. Reduce buffer_size in configuration
2. Schedule regular cleanup
3. Avoid dynamic metric names (use tags instead)

---

## 6. Performance Testing Patterns

### 6.1 Micro-Benchmarks

```elixir
# Benchmark single operation
{time_us, _} = :timer.tc(fn ->
  HistoryManager.record_metric(:bench, 1.0)
end)
IO.puts("Single record: #{time_us}us")
```

### 6.2 Throughput Testing

```elixir
# Measure sustained throughput
def benchmark_throughput(duration_seconds) do
  start = System.monotonic_time(:second)
  count = Stream.repeatedly(fn ->
    HistoryManager.record_metric(:throughput_test, :rand.uniform())
  end)
  |> Stream.take_while(fn _ ->
    System.monotonic_time(:second) - start < duration_seconds
  end)
  |> Enum.count()

  ops_per_sec = count / duration_seconds
  IO.puts("Throughput: #{ops_per_sec} ops/sec")
end
```

### 6.3 Concurrency Testing

```elixir
# Test scaling with concurrent processes
def benchmark_concurrent(num_processes, ops_per_process) do
  {time_us, _} = :timer.tc(fn ->
    1..num_processes
    |> Enum.map(fn i ->
      Task.async(fn ->
        Enum.each(1..ops_per_process, fn j ->
          HistoryManager.record_metric(:"concurrent_#{i}", j)
        end)
      end)
    end)
    |> Task.await_many(30_000)
  end)

  total_ops = num_processes * ops_per_process
  ops_per_sec = total_ops / (time_us / 1_000_000)
  IO.puts("Concurrent throughput: #{ops_per_sec} ops/sec")
end
```

### 6.4 Memory Profiling

```elixir
# Profile memory usage over time
def profile_memory(entries_to_add) do
  :erlang.garbage_collect()
  initial = :erlang.memory(:total)

  Enum.each(1..entries_to_add, fn i ->
    HistoryManager.record_metric(:memory_profile, i)
  end)

  :erlang.garbage_collect()
  final = :erlang.memory(:total)

  growth_mb = (final - initial) / 1_048_576
  per_entry_bytes = (final - initial) / entries_to_add

  IO.puts("Memory growth: #{Float.round(growth_mb, 2)}MB")
  IO.puts("Per entry: #{Float.round(per_entry_bytes, 2)} bytes")
end
```

---

## 7. Summary

The Prismatic Metrics System is designed for high performance with sensible defaults. Key optimization strategies:

1. **Recording**: Use async for non-critical, minimize context size
2. **Retrieval**: Always use limits, add time filters
3. **Analysis**: Reduce window size, skip unnecessary analysis types
4. **Memory**: Configure buffer sizes, schedule cleanup
5. **Scaling**: Partition by metric name, consider time-series DB for large scale

Run benchmarks regularly to detect regressions and validate performance targets.

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-28
**AIAD Compliant**: YES
**NO MERCY / NO DOUBTS**: ENFORCED

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
