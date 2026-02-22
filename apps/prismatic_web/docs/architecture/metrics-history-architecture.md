# Metrics History Architecture Deep Dive

**Design Decisions, Trade-offs, and Extension Points**

---

## Executive Summary

The Prismatic Metrics System is a reference implementation demonstrating how to build intelligent, persistent metrics infrastructure. This document explains the *why* behind every design decision, enabling you to understand, extend, and adapt the system for your specific needs.

**Key Design Principles**:
1. **Performance First** - ETS provides O(1) operations; analysis is optional
2. **Epistemic Honesty** - NABLA prevents overconfident conclusions
3. **Session Continuity** - Metrics survive restarts without external databases
4. **Layered Analysis** - 3NL provides progressive insight depth
5. **AIAD Compliance** - Comprehensive testing validates every component

---

## 1. High-Level Architecture

```
                                    ┌──────────────────────────────────────────┐
                                    │           Application Layer              │
                                    │  (Phoenix Controllers, LiveViews, etc.)  │
                                    └────────────────────┬─────────────────────┘
                                                         │
                                                         ▼
┌────────────────────────────────────────────────────────────────────────────────────┐
│                              Metrics API Layer                                      │
│  ┌──────────────────────────────────────────────────────────────────────────────┐  │
│  │  PrismaticWeb.Metrics.HistoryManager                                         │  │
│  │  - record_metric/3                                                           │  │
│  │  - get_recent_history/2                                                      │  │
│  │  - analyze_trends/2                                                          │  │
│  │  - get_all_metrics_summary/0                                                 │  │
│  │  - save_to_session_context/0                                                 │  │
│  │  - load_from_session_context/0                                               │  │
│  └──────────────────────────────────────────────────────────────────────────────┘  │
│                                          │                                          │
│  ┌───────────────────────────────────────┼───────────────────────────────────────┐  │
│  │  PrismaticWeb.Metrics.Collector       │                                       │  │
│  │  - Telemetry event handling           │                                       │  │
│  │  - Latency/throughput/error tracking  │                                       │  │
│  │  - Circuit breaker status             │                                       │  │
│  └───────────────────────────────────────┼───────────────────────────────────────┘  │
└──────────────────────────────────────────┼──────────────────────────────────────────┘
                                           │
                                           ▼
┌────────────────────────────────────────────────────────────────────────────────────┐
│                              Storage Layer                                          │
│  ┌──────────────────────────────────────────────────────────────────────────────┐  │
│  │  ETS Table: :metrics_history                                                 │  │
│  │  - Key: {metric_name :: atom(), timestamp :: DateTime.t()}                   │  │
│  │  - Value: %{timestamp, value, context}                                       │  │
│  │  - Options: :set, :named_table, :public, read_concurrency, write_concurrency │  │
│  └──────────────────────────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────────────────────────┘
                                           │
                                           ▼
┌────────────────────────────────────────────────────────────────────────────────────┐
│                              Analysis Layer                                         │
│  ┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────────────┐ │
│  │  3NL Framework      │  │  NABLA Processing   │  │  Session Persistence        │ │
│  │  ─────────────────  │  │  ─────────────────  │  │  ─────────────────────────  │ │
│  │  L1: Logic Layer    │  │  Uncertainty        │  │  JSON Export/Import         │ │
│  │  - Trend detection  │  │  quantification     │  │  Cross-session continuity   │ │
│  │  - Anomaly finding  │  │  Gradient analysis  │  │  Automatic save/load        │ │
│  │  L2: Neural Layer   │  │  Epistemic honesty  │  │  Graceful degradation       │ │
│  │  - Adaptive thresh  │  │  Optimization hints │  │  Version migration          │ │
│  │  L3: Linguistic     │  │                     │  │                             │ │
│  │  - NL insights      │  │                     │  │                             │ │
│  └─────────────────────┘  └─────────────────────┘  └─────────────────────────────┘ │
└────────────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Design Decisions

### 2.1 Why ETS Instead of Database?

**Decision**: Use ETS (Erlang Term Storage) for primary metric storage.

**Rationale**:

| Factor | ETS | Database |
|--------|-----|----------|
| **Read Latency** | O(1), ~1us | O(log n), ~1-10ms |
| **Write Latency** | O(1), ~1us | ~5-50ms |
| **Concurrency** | Built-in read/write | Connection pooling |
| **Memory Model** | In-process | Network I/O |
| **Persistence** | Session context | Native |
| **Query Power** | Pattern matching | SQL |

**Trade-offs Accepted**:
- **No ACID transactions** - Acceptable for metrics (eventual consistency OK)
- **Memory-bound capacity** - Mitigated by buffer limits and retention policies
- **Process-coupled lifecycle** - Mitigated by session context persistence

**Why It Works**:
```elixir
# ETS options chosen for optimal metrics workload
:ets.new(@ets_table, [
  :set,                    # One value per key (no duplicates)
  :named_table,            # Access by atom name, not reference
  :public,                 # All processes can read/write
  read_concurrency: true,  # Optimized for read-heavy workloads
  write_concurrency: true  # Optimized for write-heavy workloads
])
```

### 2.2 Why GenServer for HistoryManager?

**Decision**: Wrap ETS in a GenServer rather than direct access.

**Rationale**:
1. **Single point of coordination** for complex operations (analysis, cleanup)
2. **Graceful shutdown handling** for session persistence
3. **Configuration management** centralized in state
4. **Message queue** provides natural backpressure

**Trade-off**: Slight latency overhead (1-2us per call) accepted for coordination benefits.

### 2.3 Why Session Context Persistence?

**Decision**: Persist to JSON files in `.claude/session-context/` instead of database.

**Rationale**:
1. **Zero external dependencies** - No database required for metrics
2. **Session continuity** - Aligns with platform's session-based workflow
3. **Human-readable format** - JSON enables debugging and manual recovery
4. **Cross-session portability** - Files can be shared between environments

**Trade-offs Accepted**:
- **Not suitable for distributed systems** - Single-node design
- **JSON serialization limitations** - Some Elixir types don't serialize well
- **File I/O latency** - Mitigated by periodic async saves

### 2.4 Why 3NL Framework Integration?

**Decision**: Implement three-layer analysis (Logic, Neural, Linguistic).

**Rationale**:
```
Raw Metrics → L1 Logic → Statistical patterns (trends, anomalies)
           → L2 Neural → Adaptive learning (future: ML thresholds)
           → L3 Linguistic → Natural language insights
```

1. **Progressive depth** - Simple queries use fast L1 only
2. **Layered complexity** - Advanced features are opt-in
3. **Future-proof** - L2/L3 can evolve without breaking L1

**Current Implementation**:
- **L1 Logic**: Fully implemented (linear regression, anomaly detection)
- **L2 Neural**: Structure ready, placeholder implementation
- **L3 Linguistic**: Basic recommendations, extensible

### 2.5 Why NABLA Epistemic Processing?

**Decision**: Include uncertainty quantification in all analyses.

**Rationale**:
Traditional metrics: "Trend is increasing"
NABLA-enhanced: "Trend is increasing (confidence: 72%, uncertainty: 15%)"

This prevents overconfident decisions:
- High uncertainty = "Don't act on this analysis yet"
- Low uncertainty = "Safe to act"

**Implementation**:
```elixir
nabla_analysis: %{
  # Variance-based uncertainty (0.0 = certain, 1.0 = random)
  uncertainty: variance / (max_value + 0.001),

  # Gradient shows direction of metric improvement
  gradient: %{direction: [dx, dy], magnitude: magnitude},

  # Human-readable optimization suggestion
  optimization: "Increase buffer size by 20% to reduce spikes"
}
```

---

## 3. Data Flow

### 3.1 Recording Flow

```
1. record_metric(:latency, 150.5, %{endpoint: "/api"})
                         │
                         ▼
2. GenServer receives {:record_metric, name, value, context}
                         │
                         ▼
3. Normalize metric name (atom → atom, string → atom)
                         │
                         ▼
4. Create entry: %{timestamp: now, value: value, context: context}
                         │
                         ▼
5. ETS insert with key: {name, timestamp}
                         │
                         ▼
6. [Optional] 3NL real-time processing
                         │
                         ▼
7. [Optional] NABLA update
                         │
                         ▼
8. Enforce buffer limit (delete oldest if over limit)
                         │
                         ▼
9. Return :ok
```

### 3.2 Retrieval Flow

```
1. get_recent_history(:latency, limit: 50)
                         │
                         ▼
2. GenServer receives {:get_recent_history, name, opts}
                         │
                         ▼
3. Build ETS pattern: {{name, :"$1"}, :"$2"}
                         │
                         ▼
4. [Optional] Add time guards if since/until provided
                         │
                         ▼
5. Execute :ets.select/2 with pattern and guards
                         │
                         ▼
6. Sort by timestamp (descending - newest first)
                         │
                         ▼
7. Apply limit
                         │
                         ▼
8. Return {:ok, entries} or {:error, :metric_not_found}
```

### 3.3 Analysis Flow

```
1. analyze_trends(:latency, window_size: 100)
                         │
                         ▼
2. Retrieve history: get_recent_history(name, limit: window_size)
                         │
                         ▼
3. Validate: minimum 3 entries required
                         │
                         ▼
4. L1 Logic Analysis:
   ├── Trend: Linear regression → direction, slope, confidence
   ├── Anomalies: 2-sigma detection → outliers with severity
   └── Patterns: Cycle detection (placeholder)
                         │
                         ▼
5. L2 Neural Analysis (if enabled):
   └── Adaptive thresholds, predictions, learning rate
                         │
                         ▼
6. L3 Linguistic Analysis (if enabled):
   └── Generate natural language recommendations
                         │
                         ▼
7. NABLA Analysis (if enabled):
   ├── Calculate uncertainty from variance
   ├── Compute gradient direction and magnitude
   └── Generate optimization suggestions
                         │
                         ▼
8. Filter results by confidence threshold
                         │
                         ▼
9. Return {:ok, analysis}
```

---

## 4. Scalability Considerations

### 4.1 Vertical Scaling

**Current Design**: Single-node, single-process

**Capacity Estimates**:
| Metrics | Entries/Metric | Memory | Query Latency |
|---------|----------------|--------|---------------|
| 100 | 1,000 | ~50 MB | <5ms |
| 1,000 | 1,000 | ~500 MB | <10ms |
| 10,000 | 1,000 | ~5 GB | <50ms |

**Optimization Strategies**:
1. Reduce `buffer_size` for non-critical metrics
2. Lower `retention_hours` for transient metrics
3. Use analysis sparingly (avoid on every request)

### 4.2 Horizontal Scaling (Future)

For multi-node deployments, consider:

1. **Distributed ETS** - Use `:global` or custom registry
2. **Event Streaming** - Publish metrics to Kafka/NATS
3. **Time-Series DB** - Migrate to InfluxDB/TimescaleDB for large scale
4. **Partitioning** - Shard by metric name or time window

**Migration Path**:
```elixir
# Abstract storage behind behaviour
defmodule PrismaticWeb.Metrics.StorageBehaviour do
  @callback store(atom(), number(), map()) :: :ok | {:error, term()}
  @callback retrieve(atom(), keyword()) :: {:ok, list()} | {:error, term()}
end

# Current implementation
defmodule PrismaticWeb.Metrics.ETSStorage do
  @behaviour PrismaticWeb.Metrics.StorageBehaviour
  # ... current ETS implementation
end

# Future implementation
defmodule PrismaticWeb.Metrics.InfluxStorage do
  @behaviour PrismaticWeb.Metrics.StorageBehaviour
  # ... InfluxDB implementation
end
```

---

## 5. Extension Points

### 5.1 Custom Metric Types

Add new metric types by wrapping recording:

```elixir
defmodule MyApp.Metrics.Histogram do
  alias PrismaticWeb.Metrics.HistoryManager

  def record(name, value, buckets \\ [10, 50, 100, 500, 1000]) do
    bucket = Enum.find(buckets, List.last(buckets), &(value <= &1))
    HistoryManager.record_metric(name, value, %{type: :histogram, bucket: bucket})
  end
end
```

### 5.2 Custom Analyzers

Implement additional analysis algorithms:

```elixir
defmodule MyApp.Analyzers.ForecastAnalyzer do
  def analyze(metric_name, opts \\ []) do
    horizon = Keyword.get(opts, :horizon, 10)

    case HistoryManager.get_recent_history(metric_name, limit: 100) do
      {:ok, history} ->
        values = Enum.map(history, & &1.value)
        forecast = simple_exponential_smoothing(values, horizon)
        {:ok, %{forecast: forecast, method: :exponential_smoothing}}

      error -> error
    end
  end

  defp simple_exponential_smoothing(values, horizon) do
    alpha = 0.3
    initial = hd(values)

    smoothed = Enum.reduce(values, initial, fn value, prev ->
      alpha * value + (1 - alpha) * prev
    end)

    for _ <- 1..horizon, do: smoothed
  end
end
```

### 5.3 Custom Storage Backends

Replace ETS with alternative storage:

```elixir
defmodule MyApp.Metrics.RedisStorage do
  @behaviour PrismaticWeb.Metrics.StorageBehaviour

  def store(metric_name, value, context) do
    key = "metrics:#{metric_name}:#{System.system_time(:millisecond)}"
    entry = Jason.encode!(%{value: value, context: context})
    Redix.command(:redix, ["SET", key, entry, "EX", 86400])
    :ok
  end

  def retrieve(metric_name, opts) do
    pattern = "metrics:#{metric_name}:*"
    {:ok, keys} = Redix.command(:redix, ["KEYS", pattern])
    entries = Enum.map(keys, fn key ->
      {:ok, json} = Redix.command(:redix, ["GET", key])
      Jason.decode!(json)
    end)
    {:ok, entries}
  end
end
```

### 5.4 Telemetry Integration Points

Add custom telemetry events:

```elixir
defmodule MyApp.Telemetry do
  def attach_handlers do
    :telemetry.attach_many(
      "myapp-metrics",
      [
        [:myapp, :job, :completed],
        [:myapp, :api, :called]
      ],
      &__MODULE__.handle_event/4,
      nil
    )
  end

  def handle_event([:myapp, :job, :completed], measurements, metadata, _config) do
    PrismaticWeb.Metrics.HistoryManager.record_metric(
      :job_duration,
      measurements.duration_ms,
      Map.take(metadata, [:job_type, :queue])
    )
  end

  def handle_event([:myapp, :api, :called], measurements, metadata, _config) do
    PrismaticWeb.Metrics.Collector.record_latency(
      metadata.endpoint,
      measurements.latency_ms,
      metadata
    )
  end
end
```

---

## 6. Security Considerations

### 6.1 Data Protection

- **No sensitive data in context** - Avoid PII in metric context
- **Metric name validation** - Prevent injection via dynamic names
- **Session context security** - Files contain metric values, protect accordingly

```elixir
# Good: Sanitized metric name
def record_safe(operation, value) do
  safe_name = operation |> String.replace(~r/[^a-z0-9_]/, "_") |> String.to_atom()
  HistoryManager.record_metric(safe_name, value)
end

# Bad: Arbitrary user input as metric name
def record_unsafe(user_input, value) do
  HistoryManager.record_metric(String.to_atom(user_input), value)
end
```

### 6.2 Access Control

- ETS table is `:public` - Consider `:protected` for sensitive metrics
- GenServer controls write access through API
- Session context files should have appropriate permissions

---

## 7. Testing Architecture

### 7.1 Test Categories

```
tests/
├── unit/                      # Pure function tests
│   ├── history_manager_test.exs
│   └── collector_test.exs
├── property_based/            # Property-based with StreamData
│   └── property_based_test.exs
├── edge_cases/               # Boundary conditions
│   └── edge_cases_test.exs
├── integration/              # Component interaction
│   └── collector_integration_test.exs
├── performance/              # Benchmarks and regression
│   ├── load_test.exs
│   ├── stress_test.exs
│   └── performance_regression_test.exs
└── failure_scenarios/        # Error handling
    └── failure_scenarios_test.exs
```

### 7.2 Testing Patterns

**Pattern: ETS Isolation**
```elixir
setup do
  # Clear ETS between tests for isolation
  if :ets.whereis(@ets_table) != :undefined do
    :ets.delete_all_objects(@ets_table)
  end
  :ok
end
```

**Pattern: Property-Based Invariants**
```elixir
property "average is between min and max" do
  check all values <- list_of(float(), min_length: 3) do
    # Record values, then verify invariant
    {:ok, summary} = HistoryManager.get_all_metrics_summary()
    assert summary.metric.avg >= summary.metric.min
    assert summary.metric.avg <= summary.metric.max
  end
end
```

---

## 8. Performance Tuning

### 8.1 Configuration Tuning

| Parameter | Low Memory | Balanced | High Performance |
|-----------|------------|----------|------------------|
| `buffer_size` | 100 | 1,000 | 10,000 |
| `retention_hours` | 4 | 24 | 168 |
| `session_save_interval` | 600,000 | 300,000 | 60,000 |
| `enable_3nl` | false | true | true |
| `enable_nabla` | false | true | true |

### 8.2 Query Optimization

```elixir
# Fast: Limit results
{:ok, _} = HistoryManager.get_recent_history(:metric, limit: 10)

# Slower: No limit (scans all)
{:ok, _} = HistoryManager.get_recent_history(:metric)

# Fast: Trend only
{:ok, _} = HistoryManager.analyze_trends(:metric, analysis_types: [:trend])

# Slower: Full analysis
{:ok, _} = HistoryManager.analyze_trends(:metric)

# Fast: Small window
{:ok, _} = HistoryManager.analyze_trends(:metric, window_size: 20)

# Slower: Large window
{:ok, _} = HistoryManager.analyze_trends(:metric, window_size: 1000)
```

---

## 9. Monitoring the Metrics System

### 9.1 Health Indicators

```elixir
defmodule MyApp.MetricsHealth do
  alias PrismaticWeb.Metrics.HistoryManager

  def check do
    %{
      genserver_alive: Process.whereis(HistoryManager) != nil,
      ets_table_exists: :ets.whereis(:metrics_history) != :undefined,
      ets_entry_count: ets_entry_count(),
      memory_usage_mb: ets_memory_mb(),
      last_recording: last_recording_time()
    }
  end

  defp ets_entry_count do
    case :ets.whereis(:metrics_history) do
      :undefined -> 0
      _ -> :ets.info(:metrics_history, :size)
    end
  end

  defp ets_memory_mb do
    case :ets.whereis(:metrics_history) do
      :undefined -> 0
      _ -> :ets.info(:metrics_history, :memory) * :erlang.system_info(:wordsize) / 1_048_576
    end
  end

  defp last_recording_time do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} when map_size(summary) > 0 ->
        summary
        |> Map.values()
        |> Enum.map(& &1.recent_history)
        |> Enum.max_by(&length/1, fn -> [] end)
        |> case do
          [] -> nil
          _ -> DateTime.utc_now()
        end
      _ -> nil
    end
  end
end
```

### 9.2 Alerting on Metrics System Issues

```elixir
def metrics_system_alert_check do
  health = MyApp.MetricsHealth.check()

  cond do
    not health.genserver_alive ->
      {:critical, "HistoryManager process is down"}
    not health.ets_table_exists ->
      {:critical, "Metrics ETS table missing"}
    health.memory_usage_mb > 1000 ->
      {:warning, "Metrics memory usage high: #{health.memory_usage_mb}MB"}
    health.ets_entry_count > 100_000 ->
      {:warning, "Metrics entry count high: #{health.ets_entry_count}"}
    true ->
      {:ok, "Metrics system healthy"}
  end
end
```

---

## 10. Summary

The Prismatic Metrics System demonstrates how to build production-grade metrics infrastructure with:

1. **ETS-based storage** for O(1) performance
2. **GenServer coordination** for complex operations
3. **3NL analysis** for progressive insight depth
4. **NABLA epistemic processing** for uncertainty awareness
5. **Session context persistence** for cross-session continuity
6. **Comprehensive testing** for AIAD compliance

This architecture serves as a reference implementation for similar subsystems throughout the Prismatic Platform.

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-28
**Maintained by**: Prismatic Platform Team
**AIAD Compliant**: YES

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
