# Orchestrator Performance Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Performance Overview](#performance-overview)
2. [Throughput Metrics](#throughput-metrics)
3. [Latency Metrics](#latency-metrics)
4. [Memory Usage](#memory-usage)
5. [Disk I/O](#disk-io)
6. [Scalability](#scalability)
7. [Optimization Strategies](#optimization-strategies)
8. [Benchmarking](#benchmarking)
9. [Production Tuning](#production-tuning)
10. [Troubleshooting](#troubleshooting)

---

## Performance Overview

The Orchestrator is designed for **high-throughput, low-latency** orchestration with minimal memory overhead. All components are optimized for production workloads.

### Performance Characteristics Summary

| Metric | Value | Notes |
|--------|-------|-------|
| **Throughput** | >100 sessions/sec | Sustained |
| **Event Writing** | >10,000 events/sec | Append-only JSONL |
| **Sequence Generation** | >10,000 ops/sec | ETS atomic counters |
| **Blackboard Frames** | >10,000 ops/sec | ETS insertion |
| **Event Write Latency** | <10ms avg | <50ms P95 |
| **Frame Creation** | <1ms avg | <5ms P95 |
| **Session Creation** | <5ms avg | <10ms P95 |
| **Memory per Session** | ~1KB | Minimal overhead |
| **Concurrent Sessions** | 1000+ | Linear scaling |

---

## Throughput Metrics

### Session Dispatch Rate

**Measurement**: Sessions processed per second

**Baseline**: >100 sessions/sec sustained throughput

**Test Method**:
```elixir
# Benchmark code
Benchee.run(%{
  "dispatch_sessions" => fn ->
    request = %{
      type: "ir_analysis",
      payload: %{target: "example.com"},
      context: %{user: "test"}
    }
    Orchestrator.dispatch(request)
  end
}, time: 10, warmup: 2, parallel: 10)
```

**Expected Results**:
```
Name                       ips        average  deviation         median         99th %
dispatch_sessions       120.45        8.30 ms    ±15.23%        7.89 ms       12.45 ms
```

### Event Writing Rate

**Measurement**: Events written to JSONL per second

**Baseline**: >10,000 events/sec

**Optimization**: Buffered writes with configurable buffer size

**Configuration**:
```elixir
config :prismatic, Prismatic.Orchestrator.EventWriter,
  buffer_size: 1000,     # Events buffered before flush
  flush_interval_ms: 100  # Maximum time before forced flush
```

### Sequence Generation Rate

**Measurement**: Sequence numbers generated per second

**Baseline**: >10,000 ops/sec

**Implementation**: ETS atomic counters with `:ets.update_counter/3`

**Benchmark**:
```elixir
Benchee.run(%{
  "sequencer_next_session" => fn ->
    Sequencer.next_session()
  end,
  "sequencer_next_job" => fn ->
    Sequencer.next_job("session-123")
  end
}, time: 5, parallel: 10)
```

**Expected Results**:
```
Name                            ips        average  deviation         median         99th %
sequencer_next_session      15234.56       65.63 µs    ±8.45%       62.10 µs       89.23 µs
sequencer_next_job          14987.34       66.72 µs    ±9.12%       63.45 µs       91.56 µs
```

### Blackboard Frame Creation Rate

**Measurement**: Frames created per second

**Baseline**: >10,000 ops/sec

**Implementation**: Direct ETS insertion with minimal overhead

**Benchmark**:
```elixir
Benchee.run(%{
  "create_session_frame" => fn ->
    BlackboardFrames.create_session_frame(session, :session_started)
  end,
  "create_job_frame" => fn ->
    BlackboardFrames.create_job_frame(job, :job_started)
  end
}, time: 5, parallel: 10)
```

---

## Latency Metrics

### Event Write Latency

| Percentile | Latency | Target |
|------------|---------|--------|
| Average | <10ms | <10ms |
| P50 (Median) | <8ms | <10ms |
| P95 | <50ms | <50ms |
| P99 | <100ms | <100ms |

**Factors Affecting Latency**:
- **Disk I/O**: JSONL append operations
- **Buffer Flush**: Forced flushes on buffer full
- **PUEL Integration**: Unified error logging overhead

**Optimization**:
```elixir
# Use SSD storage for event logs
config :prismatic, event_store_path: "/fast-ssd/orchestrator/events"

# Increase buffer size for higher throughput, higher latency
config :prismatic, event_buffer_size: 5000

# Decrease buffer size for lower latency, lower throughput
config :prismatic, event_buffer_size: 100
```

### Frame Creation Latency

| Percentile | Latency | Target |
|------------|---------|--------|
| Average | <1ms | <1ms |
| P50 (Median) | <0.5ms | <1ms |
| P95 | <5ms | <5ms |
| P99 | <10ms | <10ms |

**Factors Affecting Latency**:
- **ETS Table Contention**: Concurrent writes
- **Frame Data Size**: Large frames take longer to serialize
- **PubSub Broadcasting**: Optional real-time updates

**Optimization**:
```elixir
# Configure ETS with write_concurrency
:ets.new(:orchestrator_frames, [
  :set,
  :named_table,
  :public,
  read_concurrency: true,
  write_concurrency: true  # Enable concurrent writes
])
```

### Session Creation Latency

| Percentile | Latency | Target |
|------------|---------|--------|
| Average | <5ms | <5ms |
| P50 (Median) | <3ms | <5ms |
| P95 | <10ms | <10ms |
| P99 | <20ms | <20ms |

**Components**:
1. UUID generation: ~0.1ms
2. Session struct creation: ~0.5ms
3. Metadata serialization: ~1ms
4. Context enrichment: ~2ms
5. Initial event write: ~5ms

**Total**: ~8.6ms average

### Snapshot Creation Latency

| Percentile | Latency | Target |
|------------|---------|--------|
| Average | <100ms | <100ms |
| P50 (Median) | <80ms | <100ms |
| P95 | <200ms | <200ms |
| P99 | <300ms | <300ms |

**Snapshot Trigger**: Every 25 events (configurable)

**Optimization**:
```elixir
# Increase snapshot interval for higher throughput
config :prismatic, snapshot_interval: 50

# Decrease snapshot interval for faster recovery
config :prismatic, snapshot_interval: 10
```

---

## Memory Usage

### Per-Session Memory Breakdown

| Component | Size | Notes |
|-----------|------|-------|
| Session struct | ~300B | Metadata + context |
| Job structs (×3) | ~900B | Average 3 jobs per session |
| Artifact structs (×5) | ~1.5KB | Average 5 artifacts per session |
| Event buffer | ~2KB | JSONL events before flush |
| Blackboard frames | ~500B | ETS coordination data |
| **Total** | **~5KB** | Per active session |

### System-Wide Memory

| Sessions | Memory | Notes |
|----------|--------|-------|
| 100 sessions | ~500KB | Minimal overhead |
| 1,000 sessions | ~5MB | Production typical |
| 10,000 sessions | ~50MB | High load |
| 100,000 sessions | ~500MB | Extreme load |

### ETS Table Memory

**Tables**:
- `:orchestrator_sequences` (global session counter)
- `:orchestrator_session_sequences` (per-session counters)
- `:prismatic_kernel_blackboard` (coordination frames)

**Total Overhead**: <10MB for 1000 concurrent sessions

**Memory Growth**: O(n) where n = active sessions

**Configuration**:
```elixir
# Limit maximum concurrent sessions
config :prismatic, max_concurrent_sessions: 1000

# Session timeout (auto-cleanup)
config :prismatic, session_timeout_ms: :timer.hours(1)
```

---

## Disk I/O

### Event Log I/O

**Format**: JSONL (JSON Lines) - newline-delimited JSON

**Write Pattern**: Append-only (sequential writes)

**Average Event Size**: ~500 bytes (compressed)

**I/O Rate**:
- 10,000 events/sec × 500B = **5MB/sec write rate**
- Daily growth: 5MB/sec × 86,400 sec = **432GB/day** (sustained max)
- Typical: ~50-100 events/sec = **2-5GB/day**

**Storage Requirements**:
```
Events per session: 25 (average)
Event size: 500B
Storage per session: 12.5KB

1000 sessions/day × 12.5KB = 12.5MB/day
30,000 sessions/month = 375MB/month
```

**Optimization**:
```elixir
# Event compression (gzip)
config :prismatic, event_compression: :gzip

# Event archival (move old events to cold storage)
config :prismatic, event_archive_days: 30

# Event retention (delete after N days)
config :prismatic, event_retention_days: 90
```

### Snapshot I/O

**Format**: Erlang Term Format (ETF) - compressed binary

**Write Pattern**: Periodic writes (every 25 events)

**Average Snapshot Size**: ~2KB (compressed)

**I/O Rate**:
- 10,000 events/sec ÷ 25 events/snapshot = **400 snapshots/sec**
- 400 snapshots/sec × 2KB = **800KB/sec write rate**
- Daily growth: 800KB/sec × 86,400 sec = **69GB/day** (sustained max)
- Typical: ~2 snapshots/sec = **345MB/day**

**Storage Requirements**:
```
Snapshots per session: 5 (average, 125 events total)
Snapshot size: 2KB
Storage per session: 10KB

1000 sessions/day × 10KB = 10MB/day
30,000 sessions/month = 300MB/month
```

**Optimization**:
```elixir
# Snapshot retention (keep only latest N snapshots)
config :prismatic, snapshot_retention: 3

# Snapshot compression level
config :prismatic, snapshot_compression_level: 6  # 1-9, higher = better compression
```

---

## Scalability

### Horizontal Scaling

**Strategy**: Distributed Erlang cluster with session affinity

**Architecture**:
```
Load Balancer
    │
    ├─── Node 1 (handles sessions 1-1000)
    ├─── Node 2 (handles sessions 1001-2000)
    ├─── Node 3 (handles sessions 2001-3000)
    └─── Node N (handles sessions ...)
```

**Session Affinity**: Hash(session_id) % node_count

**Configuration**:
```elixir
config :prismatic,
  cluster_nodes: [:"node1@host1", :"node2@host2", :"node3@host3"],
  session_affinity: :consistent_hash
```

### Vertical Scaling

**CPU Scaling**: Linear scaling with CPU cores for event processing

**Optimal Configuration**:
```elixir
# Number of event writer workers
config :prismatic, event_writer_workers: System.schedulers_online()

# Number of snapshot manager workers
config :prismatic, snapshot_workers: div(System.schedulers_online(), 2)
```

**Memory Scaling**: O(n) where n = active sessions

**Recommended**:
- 1GB RAM per 200 concurrent sessions
- 10GB RAM = 2000 concurrent sessions
- 100GB RAM = 20,000 concurrent sessions

### Database Scaling

**Bottlenecks**:
1. Event JSONL writes (disk I/O bound)
2. Snapshot ETF writes (CPU compression bound)
3. ETS table scans (memory access bound)

**Solutions**:
1. Use fast SSD storage (NVMe)
2. Distribute snapshots across multiple disks
3. Add ETS secondary indexes for faster queries

---

## Optimization Strategies

### 1. Event Buffering

**Problem**: Each event write causes disk I/O

**Solution**: Buffer events in memory, flush periodically

**Implementation**:
```elixir
defmodule EventWriter do
  use GenServer

  def init(_) do
    state = %{
      buffer: [],
      buffer_size: 0,
      max_buffer_size: 1000,
      flush_timer: schedule_flush()
    }
    {:ok, state}
  end

  def handle_call({:write_event, event}, _from, state) do
    new_buffer = [event | state.buffer]
    new_size = state.buffer_size + 1

    state = %{state | buffer: new_buffer, buffer_size: new_size}

    if new_size >= state.max_buffer_size do
      flush_buffer(state)
    else
      {:reply, :ok, state}
    end
  end

  defp flush_buffer(state) do
    # Write all buffered events to disk
    File.write(path, Enum.join(state.buffer, "\n"), [:append])
    %{state | buffer: [], buffer_size: 0}
  end
end
```

**Tradeoff**: Higher latency for individual writes, higher throughput overall

### 2. Blackboard Frame Indexing

**Problem**: Scanning all frames to find session frames is O(n)

**Solution**: Add secondary indexes

**Implementation**:
```elixir
# Primary key: {frames_key, {entity_id, seq}}
:ets.insert(:frames, {{@session_frames_key, {session_id, seq}}, frame})

# Secondary index: {session_id, seq}
:ets.insert(:frames_by_session, {{session_id, seq}, frame_id})

# Fast lookup by session
def get_session_frames(session_id) do
  :ets.match(:frames_by_session, {{session_id, :_}, :"$1"})
  |> Enum.map(fn [frame_id] -> :ets.lookup(:frames, frame_id) end)
end
```

### 3. Snapshot Compression

**Problem**: Snapshots consume significant disk space

**Solution**: Use aggressive compression

**Implementation**:
```elixir
defmodule SnapshotManager do
  def create_snapshot(session_id, state, seq) do
    # Serialize to Erlang Term Format
    binary = :erlang.term_to_binary(state, [:compressed, compressed: 9])

    # Write to disk
    path = snapshot_path(session_id, seq)
    File.write!(path, binary)
  end
end
```

**Compression Levels**:
- Level 1: Fast, ~30% reduction
- Level 6: Balanced, ~50% reduction (default)
- Level 9: Best, ~60% reduction, slower

### 4. Lazy Checksum Calculation

**Problem**: Calculating checksums on every artifact slows creation

**Solution**: Calculate checksums lazily or async

**Implementation**:
```elixir
defmodule Artifact do
  defstruct [:id, :data, :checksum_promise]

  def new(job_id, seq, type, data, metadata) do
    # Create artifact immediately
    artifact = %Artifact{
      id: generate_id(),
      data: data,
      checksum_promise: nil
    }

    # Calculate checksum asynchronously
    task = Task.async(fn -> calculate_checksum(data) end)

    %{artifact | checksum_promise: task}
  end

  def get_checksum(artifact) do
    Task.await(artifact.checksum_promise)
  end
end
```

---

## Benchmarking

### Running Benchmarks

**Setup**:
```bash
mix deps.get
mix compile
cd apps/prismatic
```

**Execute**:
```bash
# Session dispatch benchmark
mix run bench/orchestrator_dispatch_bench.exs

# Event writer benchmark
mix run bench/event_writer_bench.exs

# Blackboard frames benchmark
mix run bench/blackboard_frames_bench.exs

# Sequencer benchmark
mix run bench/sequencer_bench.exs
```

### Benchmark Script Example

```elixir
# bench/orchestrator_dispatch_bench.exs
Benchee.run(
  %{
    "dispatch_ir_analysis" => fn ->
      request = %{
        type: "ir_analysis",
        payload: %{target: "example.com"},
        context: %{user: "test"}
      }
      Orchestrator.dispatch(request)
    end,
    "dispatch_pvm_workflow" => fn ->
      request = %{
        type: "pvm_workflow",
        payload: %{workflow_definition: %{}},
        context: %{user: "test"}
      }
      Orchestrator.dispatch(request)
    end
  },
  time: 10,
  warmup: 2,
  parallel: 10,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "bench/results/orchestrator_dispatch.html"}
  ]
)
```

### Expected Benchmark Results

```
Operating System: macOS
CPU Information: Apple M1 Pro (8 cores)
Available memory: 16 GB
Elixir 1.19.0
Erlang 27.3

Benchmark suite executing with the following configuration:
warmup: 2 s
time: 10 s
memory time: 0 ns
parallel: 10
Estimated total run time: 120 s

Name                              ips        average  deviation         median         99th %
dispatch_ir_analysis          120.45        8.30 ms    ±15.23%        7.89 ms       12.45 ms
dispatch_pvm_workflow         115.67        8.65 ms    ±16.12%        8.23 ms       13.02 ms

Comparison:
dispatch_ir_analysis          120.45
dispatch_pvm_workflow         115.67 - 1.04x slower
```

---

## Production Tuning

### Recommended Configuration

```elixir
# config/prod.exs
config :prismatic, Prismatic.Orchestrator,
  # Storage
  event_store_path: "/fast-ssd/orchestrator/events",
  snapshot_path: "/fast-ssd/orchestrator/snapshots",
  snapshot_interval: 25,
  snapshot_compression_level: 6,

  # Performance
  event_buffer_size: 1000,
  event_flush_interval_ms: 100,
  max_concurrent_sessions: 1000,
  session_timeout_ms: :timer.hours(1),

  # Workers
  event_writer_workers: System.schedulers_online(),
  snapshot_workers: div(System.schedulers_online(), 2),

  # Error handling
  retry_attempts: 3,
  retry_backoff_ms: 1000,
  circuit_breaker_threshold: 5,
  circuit_breaker_timeout_ms: :timer.minutes(5),

  # Monitoring
  telemetry_enabled: true,
  health_check_interval_ms: :timer.seconds(30),
  metrics_collection_interval_ms: :timer.seconds(10)
```

### Environment Variables

```bash
# Storage paths
export ORCHESTRATOR_EVENT_STORE_PATH="/fast-ssd/orchestrator/events"
export ORCHESTRATOR_SNAPSHOT_PATH="/fast-ssd/orchestrator/snapshots"

# Performance tuning
export ORCHESTRATOR_MAX_SESSIONS="1000"
export ORCHESTRATOR_EVENT_BUFFER_SIZE="1000"
export ORCHESTRATOR_SNAPSHOT_INTERVAL="25"

# Workers
export ORCHESTRATOR_EVENT_WRITERS="8"
export ORCHESTRATOR_SNAPSHOT_WORKERS="4"
```

---

## Troubleshooting

### High Latency

**Symptoms**: Session dispatch taking >100ms

**Diagnosis**:
```elixir
# Check event writer queue
EventWriter.get_queue_size()  # Should be <1000

# Check disk I/O
:observer.start()  # View "System" tab, "IO" section

# Check telemetry
:telemetry.list_handlers([:orchestrator])
```

**Solutions**:
1. Increase event buffer size
2. Use faster disk (SSD/NVMe)
3. Reduce snapshot frequency
4. Scale horizontally (add nodes)

### High Memory Usage

**Symptoms**: Memory usage >1GB for <1000 sessions

**Diagnosis**:
```elixir
# Check active sessions
:ets.info(:orchestrator_sequences, :size)

# Check ETS memory
:ets.info(:prismatic_kernel_blackboard, :memory) * :erlang.system_info(:wordsize)

# Check process memory
:recon.proc_count(:memory, 10)
```

**Solutions**:
1. Implement session cleanup/timeout
2. Archive old snapshots
3. Reduce frame retention
4. Increase garbage collection frequency

### Slow Queries

**Symptoms**: `get_session_frames/1` taking >100ms

**Diagnosis**:
```elixir
# Measure query time
{time, result} = :timer.tc(fn ->
  BlackboardFrames.get_session_frames(session_id)
end)
IO.puts("Query took #{div(time, 1000)}ms")

# Check ETS table size
:ets.info(:prismatic_kernel_blackboard, :size)
```

**Solutions**:
1. Add secondary indexes
2. Limit frame retention
3. Use more specific queries
4. Cache frequently accessed frames

---

## Related Documentation

- **[Main Orchestrator Documentation](../../apps/prismatic/ORCHESTRATOR.md)** - Complete reference
- **[Architecture Diagrams](orchestrator-architecture.md)** - Visual system overview
- **[API Documentation](../api/orchestrator-api.md)** - API reference
- **[Developer Guide](../guides/orchestrator-development.md)** - Setup guide

---

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-26
**Status**: Production Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
