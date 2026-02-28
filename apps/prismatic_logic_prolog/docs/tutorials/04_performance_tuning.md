# Performance Tuning and Optimization

**Tutorial 4 of 4** | **Difficulty**: Advanced | **Time**: 25 minutes

---

## Introduction

This tutorial covers advanced performance tuning techniques for the Prolog engine, including indexing strategies, query optimization, memory management, and production deployment considerations.

## What You'll Learn

- First-argument indexing strategy
- Query plan optimization
- Memory management techniques
- Telemetry and monitoring
- Profiling and benchmarking
- Production best practices

## Prerequisites

- Complete all previous tutorials
- Understanding of performance concepts
- Familiarity with ETS and GenServer

## Part 1: Understanding Performance Characteristics

### Performance Targets

The engine aims for these latency targets:

| Operation | p50 | p95 | p99 |
|-----------|-----|-----|-----|
| **Simple Query** (1-2 predicates) | <10ms | <100ms | <200ms |
| **Complex Query** (3-5 predicates) | <50ms | <500ms | <1s |
| **Fact Assertion** | <5ms | <50ms | <100ms |
| **Unification** | <1ms | <10ms | <50ms |

### Throughput Targets

| Operation | Target |
|-----------|--------|
| **Simple Queries** | >10,000/sec |
| **Fact Assertions** | >50,000/sec |
| **Unifications** | >100,000/sec |

### Architecture Overview

```
┌─────────────────────────────────────┐
│     PrismaticLogicProlog            │
├─────────────────────────────────────┤
│  ┌─────────────┐   ┌─────────────┐ │
│  │ Query Engine│──▶│  Resolution │ │
│  └─────────────┘   └─────────────┘ │
│         │                  │        │
│         ▼                  ▼        │
│  ┌─────────────────────────────┐   │
│  │   Knowledge Base (GenServer) │   │
│  └─────────────────────────────┘   │
│         │                           │
│         ▼                           │
│  ┌─────────────────────────────┐   │
│  │   ETS Tables (Backing Store)│   │
│  │  • Facts Table (:set)       │   │
│  │  • Rules Table (:bag)       │   │
│  │  • Index Table (:ordered_set)│  │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘
```

## Part 2: First-Argument Indexing

### How It Works

The engine indexes clauses by their first argument for O(log n) lookup:

```elixir
# Given these facts:
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :alice}, {:atom, :pat}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :alice}, {:atom, :kim}]})

# Internal index structure:
# {
#   {:parent, :tom} => [clause1, clause2],
#   {:parent, :alice} => [clause3, clause4]
# }

# FAST: Uses index (only scans tom's children)
PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
# Index lookup: O(log n)
# Scans: 2 clauses

# SLOWER: Cannot use index (must scan all)
PrismaticLogicProlog.query(kb, {:compound, :parent, [{:var, "P"}, {:atom, :bob}]})
# Scans: 4 clauses
```

### Optimizing for Indexing

**Strategy 1**: Put the most selective argument first

```elixir
# BAD: Variable in first position
# likes(X, pizza) - must scan all likes facts
{:compound, :likes, [{:var, "X"}, {:atom, :pizza}]}

# GOOD: Constant in first position
# person_likes(tom, X) - uses index on person
{:compound, :person_likes, [{:atom, :tom}, {:var, "X"}]}
```

**Strategy 2**: Restructure predicates for better indexing

```elixir
# Instead of:
# fact(attribute, value, entity)
{:compound, :fact, [{:atom, :color}, {:atom, :red}, {:var, "Entity"}]}

# Use:
# entity_has_color(entity, color)
{:compound, :entity_has_color, [{:var, "Entity"}, {:atom, :red}]}

# Then query:
{:compound, :entity_has_color, [{:atom, :ball1}, {:var, "Color"}]}  # Uses index!
```

### Measuring Index Effectiveness

```elixir
defmodule IndexProfile do
  def profile_query(kb, goal) do
    stats_before = PrismaticLogicProlog.stats(kb)

    {time_microseconds, solutions} = :timer.tc(fn ->
      PrismaticLogicProlog.find_all(kb, goal)
    end)

    stats_after = PrismaticLogicProlog.stats(kb)

    %{
      time_ms: time_microseconds / 1000,
      solutions: length(solutions),
      clauses_scanned: stats_after.clauses_scanned - stats_before.clauses_scanned,
      index_hits: stats_after.index_hits - stats_before.index_hits
    }
  end
end

# Usage:
metrics = IndexProfile.profile_query(kb, goal)
IO.inspect(metrics)
# => %{
#   time_ms: 5.2,
#   solutions: 3,
#   clauses_scanned: 3,  # Only 3 scanned (good!)
#   index_hits: 1        # Index was used
# }
```

## Part 3: Query Optimization

### Goal Ordering

**Rule**: Order goals from most to least restrictive

```elixir
# BAD: Broad goal first
goals_bad = [
  {:compound, :person, [{:var, "P"}]},           # 100,000 people
  {:compound, :lives_in, [{:var, "P"}, {:atom, :nyc}]},  # 10,000 in NYC
  {:compound, :age, [{:var, "P"}, {:var, "Age"}]},
  {:compound, :gt, [{:var, "Age"}, {:number, 65}]}  # 2,000 seniors
]

# GOOD: Restrictive goals first
goals_good = [
  {:compound, :lives_in, [{:var, "P"}, {:atom, :nyc}]},  # 10,000 candidates
  {:compound, :age, [{:var, "P"}, {:var, "Age"}]},       # Still 10,000
  {:compound, :gt, [{:var, "Age"}, {:number, 65}]},      # Filter to 2,000
  {:compound, :person, [{:var, "P"}]}                    # Verify 2,000
]

# Speedup: ~50x (100,000 → 2,000 candidates)
```

### Estimating Goal Selectivity

```elixir
defmodule SelectivityEstimator do
  def estimate_selectivity(kb, goal) do
    # Count how many solutions this goal produces
    count = PrismaticLogicProlog.count(kb, goal, limit: 10_000)

    # Get total clause count
    stats = PrismaticLogicProlog.stats(kb)
    total = stats.clause_count

    # Selectivity = solutions / total
    count / total
  end

  def optimal_goal_order(kb, goals) do
    # Estimate selectivity for each goal
    goals_with_selectivity = Enum.map(goals, fn goal ->
      {goal, estimate_selectivity(kb, goal)}
    end)

    # Sort by selectivity (most selective first)
    goals_with_selectivity
    |> Enum.sort_by(fn {_goal, selectivity} -> selectivity end)
    |> Enum.map(fn {goal, _selectivity} -> goal end)
  end
end
```

### Query Caching

For repeated queries, cache results:

```elixir
defmodule QueryCache do
  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, %{}, opts)
  end

  def cached_query(cache, kb, goal, opts \\ []) do
    key = {goal, opts}

    GenServer.call(cache, {:get_or_compute, kb, key, opts})
  end

  @impl true
  def init(_) do
    {:ok, %{}}
  end

  @impl true
  def handle_call({:get_or_compute, kb, key, opts}, _from, state) do
    case Map.get(state, key) do
      nil ->
        # Compute and cache
        {goal, _} = key
        result = PrismaticLogicProlog.find_all(kb, goal, opts)
        new_state = Map.put(state, key, result)
        {:reply, result, new_state}

      cached_result ->
        # Return cached
        {:reply, cached_result, state}
    end
  end
end

# Usage:
{:ok, cache} = QueryCache.start_link()
results = QueryCache.cached_query(cache, kb, goal)
```

## Part 4: Memory Management

### ETS Table Configuration

```elixir
defmodule OptimizedKnowledgeBase do
  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: opts[:name])
  end

  @impl true
  def init(opts) do
    # Configure ETS tables for performance
    facts_table = :ets.new(:facts, [
      :set,                    # Unique facts
      :public,                 # Accessible from queries
      :named_table,
      {:read_concurrency, true},  # Multiple readers
      {:write_concurrency, false} # Single writer (this process)
    ])

    rules_table = :ets.new(:rules, [
      :bag,                    # Multiple rules per functor
      :public,
      :named_table,
      {:read_concurrency, true}
    ])

    index_table = :ets.new(:index, [
      :ordered_set,            # Efficient range queries
      :public,
      :named_table,
      {:read_concurrency, true}
    ])

    {:ok, %{
      facts: facts_table,
      rules: rules_table,
      index: index_table
    }}
  end
end
```

### Memory Monitoring

```elixir
defmodule MemoryMonitor do
  def monitor_kb(kb) do
    stats = PrismaticLogicProlog.stats(kb)

    memory_mb = stats.memory_bytes / (1024 * 1024)
    clause_count = stats.clause_count
    table_size = stats.table_size

    IO.puts("""
    Knowledge Base Memory Usage:
      Memory: #{Float.round(memory_mb, 2)} MB
      Clauses: #{clause_count}
      Table Size: #{table_size}
      Avg bytes/clause: #{Float.round(stats.memory_bytes / clause_count, 2)}
    """)

    # Alert if memory exceeds threshold
    if memory_mb > 100 do
      IO.puts("⚠️  WARNING: Memory usage exceeds 100 MB")
    end
  end
end
```

### Garbage Collection

```elixir
# Periodically clean up unused data
defmodule GarbageCollector do
  def compact_kb(kb) do
    # 1. Get all clauses
    stats_before = PrismaticLogicProlog.stats(kb)

    # 2. Remove and re-add (compacts ETS tables)
    clauses = get_all_clauses(kb)
    PrismaticLogicProlog.clear(kb)
    Enum.each(clauses, &reassert(kb, &1))

    # 3. Verify
    stats_after = PrismaticLogicProlog.stats(kb)

    memory_saved = stats_before.memory_bytes - stats_after.memory_bytes
    IO.puts("Compaction saved #{memory_saved / 1024} KB")
  end
end
```

## Part 5: Telemetry and Monitoring

### Telemetry Events

The engine emits telemetry events for all operations:

```elixir
defmodule PrologTelemetry do
  def attach_handlers do
    :telemetry.attach_many(
      "prolog-metrics",
      [
        [:prismatic_logic_prolog, :query, :start],
        [:prismatic_logic_prolog, :query, :stop],
        [:prismatic_logic_prolog, :query, :exception],
        [:prismatic_logic_prolog, :assert, :start],
        [:prismatic_logic_prolog, :assert, :stop],
        [:prismatic_logic_prolog, :unification, :start],
        [:prismatic_logic_prolog, :unification, :stop]
      ],
      &handle_event/4,
      nil
    )
  end

  def handle_event([:prismatic_logic_prolog, :query, :stop], measurements, metadata, _config) do
    duration_ms = measurements.duration / 1_000_000

    if duration_ms > 100 do
      IO.puts("⚠️  Slow query: #{inspect(metadata.goal)} took #{Float.round(duration_ms, 2)}ms")
    end

    # Send to monitoring system
    :telemetry.execute(
      [:my_app, :prolog, :query_duration],
      %{duration: measurements.duration},
      metadata
    )
  end

  def handle_event([:prismatic_logic_prolog, :query, :exception], measurements, metadata, _config) do
    IO.puts("❌ Query failed: #{inspect(metadata.goal)}")
    IO.puts("   Error: #{inspect(metadata.reason)}")
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end

# Attach handlers on application start
PrologTelemetry.attach_handlers()
```

### Metrics Dashboard

```elixir
defmodule MetricsDashboard do
  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, %{}, opts)
  end

  @impl true
  def init(_) do
    # Schedule periodic metrics collection
    Process.send_after(self(), :collect_metrics, 1_000)

    {:ok, %{
      queries_per_second: 0,
      avg_query_time_ms: 0,
      p95_query_time_ms: 0,
      error_rate: 0
    }}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    # Collect metrics from telemetry
    metrics = collect_current_metrics()

    # Update state
    new_state = Map.merge(state, metrics)

    # Log dashboard
    print_dashboard(new_state)

    # Schedule next collection
    Process.send_after(self(), :collect_metrics, 1_000)

    {:noreply, new_state}
  end

  defp print_dashboard(metrics) do
    IO.puts("""
    ┌─────────────────────────────────────┐
    │   Prolog Engine Metrics (1s)        │
    ├─────────────────────────────────────┤
    │ Queries/sec:     #{metrics.queries_per_second}
    │ Avg latency:     #{Float.round(metrics.avg_query_time_ms, 2)}ms
    │ p95 latency:     #{Float.round(metrics.p95_query_time_ms, 2)}ms
    │ Error rate:      #{Float.round(metrics.error_rate * 100, 2)}%
    └─────────────────────────────────────┘
    """)
  end
end
```

## Part 6: Benchmarking

### Basic Benchmarking

```elixir
defmodule PrologBenchmark do
  def run do
    {:ok, kb} = PrismaticLogicProlog.start_link()

    # Setup
    setup_data(kb)

    # Benchmark queries
    Benchee.run(%{
      "simple_fact_query" => fn ->
        PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
      end,
      "rule_based_query" => fn ->
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
        )
      end,
      "recursive_query" => fn ->
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:atom, :root}, {:var, "X"}]},
          max_depth: 100
        )
      end,
      "multi_goal_query" => fn ->
        PrismaticLogicProlog.query_all(kb, [
          {:compound, :parent, [{:var, "P"}, {:var, "C"}]},
          {:compound, :male, [{:var, "C"}]}
        ])
        |> Enum.to_list()
      end
    },
    time: 10,
    memory_time: 2,
    formatters: [
      Benchee.Formatters.Console,
      {Benchee.Formatters.HTML, file: "bench/results.html"}
    ])
  end

  defp setup_data(kb) do
    # Add test data
    1..1000
    |> Enum.each(fn i ->
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :person, [{:atom, :"person_#{i}"}]}
      )
    end)
  end
end
```

### Performance Regression Tests

```elixir
defmodule PerformanceTest do
  use ExUnit.Case

  @tag :performance
  test "simple query meets latency target" do
    {:ok, kb} = PrismaticLogicProlog.start_link()
    setup_test_data(kb)

    goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}

    {time_microseconds, _result} = :timer.tc(fn ->
      PrismaticLogicProlog.find_all(kb, goal)
    end)

    time_ms = time_microseconds / 1000

    # p95 target: <100ms
    assert time_ms < 100, "Query took #{time_ms}ms (target: <100ms)"
  end

  @tag :performance
  test "throughput meets target" do
    {:ok, kb} = PrismaticLogicProlog.start_link()
    setup_test_data(kb)

    goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}

    # Run queries for 1 second
    start_time = System.monotonic_time(:millisecond)
    count = run_queries_for_duration(kb, goal, 1_000)
    end_time = System.monotonic_time(:millisecond)

    duration_sec = (end_time - start_time) / 1_000
    qps = count / duration_sec

    # Target: >10,000 qps
    assert qps > 10_000, "QPS: #{qps} (target: >10,000)"
  end
end
```

## Part 7: Production Best Practices

### Configuration

```elixir
# config/runtime.exs
config :prismatic_logic_prolog,
  # Query defaults
  default_max_depth: 1_000,
  default_timeout: 5_000,
  default_limit: 10_000,

  # Performance tuning
  ets_read_concurrency: true,
  ets_write_concurrency: false,

  # Monitoring
  telemetry_enabled: true,
  metrics_interval_ms: 1_000,

  # Memory management
  max_memory_mb: 1_000,
  gc_interval_ms: 60_000
```

### Health Checks

```elixir
defmodule PrologHealthCheck do
  def check(kb) do
    checks = [
      {:memory, check_memory(kb)},
      {:responsiveness, check_responsiveness(kb)},
      {:consistency, check_consistency(kb)}
    ]

    failed = Enum.filter(checks, fn {_name, result} -> result != :ok end)

    if Enum.empty?(failed) do
      {:ok, "All checks passed"}
    else
      {:error, failed}
    end
  end

  defp check_memory(kb) do
    stats = PrismaticLogicProlog.stats(kb)
    memory_mb = stats.memory_bytes / (1024 * 1024)

    if memory_mb < 1_000 do
      :ok
    else
      {:error, "Memory usage: #{memory_mb} MB"}
    end
  end

  defp check_responsiveness(kb) do
    goal = {:compound, :health_check, []}

    {time_microseconds, _} = :timer.tc(fn ->
      PrismaticLogicProlog.exists?(kb, goal)
    end)

    if time_microseconds < 10_000 do
      :ok
    else
      {:error, "Slow response: #{time_microseconds}μs"}
    end
  end

  defp check_consistency(_kb) do
    # Add consistency checks
    :ok
  end
end
```

### Deployment Checklist

- [ ] Configure appropriate ETS table sizes
- [ ] Set memory limits
- [ ] Enable telemetry
- [ ] Configure health checks
- [ ] Set up monitoring dashboard
- [ ] Test under load
- [ ] Configure timeouts
- [ ] Enable query caching if needed
- [ ] Set up alerting
- [ ] Document performance characteristics

## Summary

### Key Takeaways

1. **Indexing**: Structure predicates for first-argument indexing
2. **Goal Ordering**: Most restrictive goals first
3. **Streaming**: Use lazy evaluation, don't materialize unnecessarily
4. **Limits**: Always set max_depth, timeout, and limit
5. **Monitoring**: Use telemetry for observability
6. **Benchmarking**: Measure before optimizing
7. **Testing**: Include performance regression tests

### Performance Checklist

- [ ] First argument is most selective
- [ ] Goals ordered by selectivity
- [ ] Depth limits configured
- [ ] Timeouts set
- [ ] Streaming used appropriately
- [ ] Telemetry enabled
- [ ] Benchmarks run
- [ ] Memory usage monitored

## Additional Resources

- **[Benchmarks](../../test/bench/)** - Complete benchmark suite
- **[Telemetry Events](../API_REFERENCE.md#telemetry)** - Event reference
- **[Production Guide](../PRODUCTION.md)** - Deployment guide

---

**Previous**: [← Tutorial 03: Writing Rules](03_writing_rules.md)
**See Also**: [Examples →](../../examples/)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
