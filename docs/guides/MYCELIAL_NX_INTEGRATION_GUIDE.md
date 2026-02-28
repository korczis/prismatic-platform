# Prismatic Mycelial NX - Integration Guide

**Version**: 1.0.0
**Date**: 2026-01-26
**Audience**: Platform developers integrating with Mycelial NX

---

## Table of Contents

1. [Overview](#1-overview)
2. [Getting Started](#2-getting-started)
3. [Integration Patterns](#3-integration-patterns)
4. [Migration Guide](#4-migration-guide)
5. [Troubleshooting](#5-troubleshooting)
6. [Best Practices](#6-best-practices)

---

## 1. Overview

### What is Prismatic Mycelial NX?

Prismatic Mycelial NX is the next-generation infrastructure layer for the Prismatic Platform. It provides:

- **Dependency Graph Analysis** - Track and analyze dependencies between computations
- **Computational Caching** - Content-based memoization with smart invalidation
- **Distributed Sync** - CRDT-based synchronization across nodes
- **Pipeline Integration** - Flow and Broadway integration for data processing
- **Autonomous Evolution** - Self-improving platform capabilities

### When to Use Mycelial NX

| Use Case | Mycelial NX Component |
|----------|----------------------|
| Expensive repeated computations | Computational Cache |
| Build systems, task ordering | Dependency Graph |
| Incremental processing | Affected Analysis |
| Multi-node state sync | Streaming Sync |
| High-throughput events | Broadway Pipeline |
| Parallel transformations | Flow Integration |
| Platform self-improvement | Evolution Engine |

---

## 2. Getting Started

### 2.1 Add Dependency

The `prismatic_mycelial_nx` app is part of the umbrella. For apps in the umbrella:

```elixir
# In your app's mix.exs
defp deps do
  [
    {:prismatic_mycelial_nx, in_umbrella: true}
  ]
end
```

### 2.2 Basic Usage

```elixir
# Import the main module
alias PrismaticMycelialNx

# Create a dependency graph
{:ok, dag} = PrismaticMycelialNx.create_dag()
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "fetch", deps: [])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "process", deps: ["fetch"])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "store", deps: ["process"])

# Get execution order
{:ok, order} = PrismaticMycelialNx.topological_sort(dag)
# => ["fetch", "process", "store"]

# Use caching
{:ok, result} = PrismaticMycelialNx.cached_compute(
  fn -> expensive_operation() end,
  key: "my_operation",
  ttl: :timer.minutes(30)
)
```

### 2.3 Configuration

Add to your config:

```elixir
# config/config.exs
config :prismatic_mycelial_nx,
  cache: [
    backend: PrismaticMycelialNx.Cache.Backend.ETS,
    default_ttl: :timer.minutes(30),
    max_size: 100_000
  ],
  graph: [
    cycle_detection: :on_insert
  ],
  flow: [
    default_stages: System.schedulers_online()
  ]
```

---

## 3. Integration Patterns

### 3.1 Caching Expensive Computations

**Problem**: You have expensive computations that are called repeatedly with the same inputs.

**Solution**: Use the computational cache with content-based keys.

```elixir
defmodule MyApp.DataProcessor do
  alias PrismaticMycelialNx

  def process_report(report_id, params) do
    # Cache key is automatically generated from inputs
    PrismaticMycelialNx.cached_compute(
      fn -> generate_expensive_report(report_id, params) end,
      key: {:report, report_id, params},
      ttl: :timer.hours(1)
    )
  end

  # Or use the @cacheable decorator
  defmodule ReportGenerator do
    use PrismaticMycelialNx.Cache.ComputationalCache

    @cacheable ttl: :timer.hours(1)
    def generate(report_id, params) do
      # This is automatically cached
      heavy_computation(report_id, params)
    end
  end
end
```

### 3.2 Task Orchestration with DAG

**Problem**: You have tasks with dependencies that need to execute in correct order.

**Solution**: Build a DAG and use topological sort.

```elixir
defmodule MyApp.TaskOrchestrator do
  alias PrismaticMycelialNx
  alias PrismaticMycelialNx.Graph.DAG

  def execute_workflow(tasks) do
    # Build DAG from tasks
    {:ok, dag} = build_dag_from_tasks(tasks)

    # Get execution order
    {:ok, order} = PrismaticMycelialNx.topological_sort(dag)

    # Execute in order
    Enum.reduce_while(order, {:ok, %{}}, fn task_id, {:ok, results} ->
      case execute_task(task_id, results) do
        {:ok, result} -> {:cont, {:ok, Map.put(results, task_id, result)}}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp build_dag_from_tasks(tasks) do
    Enum.reduce(tasks, {:ok, DAG.new()}, fn task, {:ok, dag} ->
      PrismaticMycelialNx.add_node(dag, task.id, deps: task.dependencies)
    end)
  end
end
```

### 3.3 Incremental Processing with Affected Analysis

**Problem**: Only process what changed, not the entire dataset.

**Solution**: Use affected analysis to identify impacted items.

```elixir
defmodule MyApp.IncrementalBuilder do
  alias PrismaticMycelialNx

  def rebuild_affected(dag, changed_files) do
    # Find all affected modules
    {:ok, affected} = PrismaticMycelialNx.affected_by(dag, changed_files)

    # Only rebuild affected modules
    affected
    |> Flow.from_enumerable(stages: 4)
    |> Flow.map(&rebuild_module/1)
    |> Enum.to_list()
  end
end
```

### 3.4 Flow Pipeline with Caching

**Problem**: Process a large stream of items, caching repeated transformations.

**Solution**: Use `map_cached` in your Flow.

```elixir
defmodule MyApp.DataPipeline do
  alias PrismaticMycelialNx

  def process_events(events) do
    events
    |> Flow.from_enumerable(stages: 4, max_demand: 100)
    |> PrismaticMycelialNx.map_cached(&enrich_event/1,
         cache: :event_cache,
         ttl: :timer.minutes(30)
       )
    |> Flow.filter(&valid_event?/1)
    |> Flow.partition(key: & &1.user_id)
    |> Flow.reduce(fn -> %{} end, &aggregate_events/2)
    |> Enum.to_list()
  end

  defp enrich_event(event) do
    # Expensive enrichment - will be cached
    %{event | metadata: fetch_user_metadata(event.user_id)}
  end
end
```

### 3.5 Broadway Pipeline with Graph Awareness

**Problem**: High-throughput event processing with dependency tracking.

**Solution**: Use the Broadway pipeline integration.

```elixir
defmodule MyApp.EventPipeline do
  use PrismaticMycelialNx.Broadway.Pipeline,
    cache: :event_cache,
    domains: [:analytics, :notifications]

  @impl true
  def handle_message(_processor, message, context) do
    case process_event(message.data) do
      {:ok, result} ->
        Broadway.Message.update_data(message, fn _ -> result end)

      {:error, reason} ->
        Broadway.Message.failed(message, reason)
    end
  end

  @impl true
  def handle_batch(:analytics_domain, messages, _batch_info, _context) do
    # Batch process analytics events
    analytics_batch(messages)
    messages
  end

  @impl true
  def handle_batch(:notifications_domain, messages, _batch_info, _context) do
    # Batch process notification events
    send_notifications(messages)
    messages
  end
end

# Start the pipeline
{:ok, _pid} = MyApp.EventPipeline.start_link(
  processor_concurrency: 8,
  batch_size: 50,
  batch_timeout: 3000
)
```

### 3.6 Distributed Synchronization

**Problem**: Keep state synchronized across multiple nodes.

**Solution**: Use the Sync system with CRDTs.

```elixir
defmodule MyApp.DistributedState do
  alias PrismaticMycelialNx.Sync

  def start do
    # Start coordinator on this node
    {:ok, coordinator} = Sync.start_coordinator(
      node_id: node_id(),
      domains: [:user_prefs, :feature_flags],
      cluster: get_cluster_nodes()
    )

    {:ok, coordinator}
  end

  def update_preference(coordinator, user_id, key, value) do
    # Create knowledge state
    state = Sync.create_knowledge(node_id(), :user_prefs, %{
      user_id: user_id,
      key: key,
      value: value
    })

    # Propagate to all nodes
    :ok = Sync.propagate(coordinator, state)
  end

  def get_preferences_stream(coordinator) do
    # Create a Flow for real-time preference updates
    Sync.create_flow(coordinator, :user_prefs)
    |> Flow.map(&decode_preference/1)
  end

  # For critical consensus-required operations
  def update_feature_flag(consensus, flag, enabled) do
    Sync.propose(consensus, {:set_flag, flag, enabled})
  end

  defp node_id, do: "node-#{Node.self()}"
end
```

### 3.7 Platform Evolution Integration

**Problem**: Automatically improve code quality and performance.

**Solution**: Use the Evolution Orchestrator.

```elixir
defmodule MyApp.QualityManager do
  alias PrismaticMycelialNx.Evolution.Orchestrator

  def run_daily_evolution do
    # Analyze opportunities
    {:ok, analysis} = Orchestrator.analyze_evolution_opportunities()

    if analysis.quick_wins > 0 do
      # Apply safe evolutions
      {:ok, result} = Orchestrator.evolve_platform(
        strategies: [:pattern_refactoring, :performance_optimization],
        max_changes: 20,
        dry_run: false
      )

      # Log results
      Logger.info("Evolution complete: #{result.metrics.applied} changes applied")

      result
    else
      {:ok, :no_opportunities}
    end
  end

  def evolve_specific_module(module) do
    Orchestrator.evolve_module(module,
      strategy: :performance_optimization,
      include_dependents: true
    )
  end
end
```

---

## 4. Migration Guide

### 4.1 From Manual Caching to Computational Cache

**Before:**

```elixir
defmodule OldCache do
  def get_or_compute(key, fun, ttl) do
    case :ets.lookup(:my_cache, key) do
      [{^key, value, expiry}] when expiry > :os.system_time(:millisecond) ->
        value

      _ ->
        value = fun.()
        expiry = :os.system_time(:millisecond) + ttl
        :ets.insert(:my_cache, {key, value, expiry})
        value
    end
  end
end
```

**After:**

```elixir
defmodule NewCache do
  def get_or_compute(key, fun, ttl) do
    {:ok, value} = PrismaticMycelialNx.cached_compute(fun,
      key: key,
      ttl: ttl
    )
    value
  end
end
```

### 4.2 From Enum to Flow with Caching

**Before:**

```elixir
items
|> Enum.map(&expensive_transform/1)
|> Enum.filter(&valid?/1)
```

**After:**

```elixir
items
|> Flow.from_enumerable(stages: 4)
|> PrismaticMycelialNx.map_cached(&expensive_transform/1, cache: :transform_cache)
|> Flow.filter(&valid?/1)
|> Enum.to_list()
```

### 4.3 From GenServer State to CRDT

**Before:**

```elixir
defmodule CounterServer do
  use GenServer

  def increment(pid, amount) do
    GenServer.call(pid, {:increment, amount})
  end

  def handle_call({:increment, amount}, _from, count) do
    {:reply, :ok, count + amount}
  end
end
```

**After:**

```elixir
defmodule DistributedCounter do
  alias PrismaticMycelialNx.Sync

  def create(node_id) do
    Sync.crdt(:gcounter).new(node_id)
  end

  def increment(counter, amount) do
    Sync.crdt(:gcounter).increment(counter, amount)
  end

  def merge(local, remote) do
    Sync.crdt(:gcounter).merge(local, remote)
  end

  def value(counter) do
    Sync.crdt(:gcounter).value(counter)
  end
end
```

---

## 5. Troubleshooting

### 5.1 Common Issues

#### Cache Not Working

**Symptoms**: Always getting cache misses, computations always run.

**Causes & Solutions**:

1. **Non-deterministic key**: Ensure your cache key is deterministic
   ```elixir
   # Bad - includes timestamp
   key: {:report, DateTime.utc_now()}

   # Good - deterministic
   key: {:report, report_id, params}
   ```

2. **TTL too short**: Check TTL configuration
   ```elixir
   # Check default TTL
   Application.get_env(:prismatic_mycelial_nx, :cache)[:default_ttl]
   ```

3. **Cache not started**: Verify cache process is running
   ```elixir
   Process.whereis(PrismaticMycelialNx.Cache.Store)
   ```

#### Cycle Detected in DAG

**Symptoms**: `{:error, :cycle_detected}` when adding nodes.

**Solution**: Check your dependencies for circular references:

```elixir
# Debug: visualize dependencies
dag.nodes
|> Enum.map(fn {id, node} -> {id, node.dependencies} end)
|> IO.inspect(label: "Dependencies")
```

#### Flow/Broadway Backpressure Issues

**Symptoms**: Memory growing, slow processing.

**Solutions**:

1. **Reduce max_demand**:
   ```elixir
   Flow.from_enumerable(items, max_demand: 50)  # Lower from default 1000
   ```

2. **Add more stages**:
   ```elixir
   Flow.from_enumerable(items, stages: System.schedulers_online() * 2)
   ```

3. **Enable backpressure monitoring**:
   ```elixir
   # Monitor GenStage demand
   :telemetry.attach("demand-monitor",
     [:gen_stage, :demand],
     &log_demand/4,
     nil
   )
   ```

#### Sync Conflicts Not Resolving

**Symptoms**: Knowledge states showing conflicts.

**Solution**: Specify resolution strategy:

```elixir
# Use last-write-wins
Sync.merge_knowledge(local, remote, resolution: :lww)

# Or custom resolver
Sync.resolve_knowledge(state, fn values ->
  Enum.max_by(values, & &1[:priority])
end)
```

### 5.2 Debugging Tools

```elixir
# Cache statistics
{:ok, stats} = PrismaticMycelialNx.Cache.ComputationalCache.stats(:my_cache)
IO.inspect(stats, label: "Cache Stats")

# DAG visualization
dag.nodes |> Map.keys() |> IO.inspect(label: "Nodes")
dag.edges |> IO.inspect(label: "Edges")

# Sync status
status = PrismaticMycelialNx.Sync.status(coordinator)
IO.inspect(status, label: "Sync Status")

# Evolution health
status = PrismaticMycelialNx.Evolution.Orchestrator.status()
IO.inspect(status.health, label: "Evolution Health")
```

---

## 6. Best Practices

### 6.1 Caching Best Practices

1. **Use meaningful cache keys**
   ```elixir
   # Good: structured, meaningful
   key: {:user_report, user_id, :monthly, date}

   # Bad: opaque
   key: "abc123"
   ```

2. **Set appropriate TTLs**
   ```elixir
   # Short TTL for volatile data
   ttl: :timer.minutes(5)

   # Long TTL for stable data
   ttl: :timer.hours(24)
   ```

3. **Invalidate on mutations**
   ```elixir
   def update_user(user_id, changes) do
     result = do_update(user_id, changes)
     PrismaticMycelialNx.invalidate({:user, user_id})
     result
   end
   ```

### 6.2 Graph Best Practices

1. **Use descriptive node IDs**
   ```elixir
   # Good
   "module:MyApp.Users"
   "task:deploy:production"

   # Bad
   "n1", "n2"
   ```

2. **Keep graphs focused**
   - One graph per domain/concern
   - Don't create massive monolithic graphs

3. **Batch node additions**
   ```elixir
   # Efficient
   PrismaticMycelialNx.add_nodes(dag, [
     {"a", []},
     {"b", [deps: ["a"]]},
     {"c", [deps: ["a", "b"]]}
   ])

   # Less efficient (3 separate operations)
   {:ok, dag} = PrismaticMycelialNx.add_node(dag, "a")
   {:ok, dag} = PrismaticMycelialNx.add_node(dag, "b", deps: ["a"])
   {:ok, dag} = PrismaticMycelialNx.add_node(dag, "c", deps: ["a", "b"])
   ```

### 6.3 Flow/Broadway Best Practices

1. **Tune concurrency to workload**
   ```elixir
   # CPU-bound: match schedulers
   stages: System.schedulers_online()

   # IO-bound: more stages
   stages: System.schedulers_online() * 4
   ```

2. **Use partitioning for ordering guarantees**
   ```elixir
   Flow.partition(key: & &1.user_id)  # All events for same user go to same stage
   ```

3. **Handle failures gracefully**
   ```elixir
   def handle_message(_processor, message, _context) do
     case process(message.data) do
       {:ok, result} ->
         Broadway.Message.update_data(message, fn _ -> result end)

       {:error, reason} ->
         # Mark as failed, will be retried or dead-lettered
         Broadway.Message.failed(message, reason)
     end
   end
   ```

### 6.4 Sync Best Practices

1. **Choose appropriate CRDT types**
   - Counters: GCounter (add-only) or PNCounter (add/subtract)
   - Sets: GSet (add-only) or ORSet (add/remove)
   - Values: LWWRegister (last-write-wins) or MVRegister (preserve all)

2. **Use consensus sparingly**
   - Only for critical operations (config changes, leader election)
   - CRDTs are faster for most use cases

3. **Handle network partitions**
   ```elixir
   # Design for eventual consistency
   # Local operations should always succeed
   # Merge conflicts when network heals
   ```

### 6.5 Evolution Best Practices

1. **Start with dry runs**
   ```elixir
   {:ok, analysis} = Orchestrator.evolve_platform(dry_run: true)
   IO.inspect(analysis.changes, label: "Proposed Changes")
   ```

2. **Use checkpoints for major changes**
   ```elixir
   {:ok, checkpoint_id} = Orchestrator.checkpoint("before-major-refactor")
   # ... make changes ...
   # If something goes wrong:
   :ok = Orchestrator.restore(checkpoint_id)
   ```

3. **Monitor evolution metrics**
   ```elixir
   status = Orchestrator.status()
   IO.inspect(status.metrics, label: "Evolution Metrics")
   ```

---

## Quick Reference Card

### Essential Imports

```elixir
alias PrismaticMycelialNx
alias PrismaticMycelialNx.Graph.DAG
alias PrismaticMycelialNx.Sync
alias PrismaticMycelialNx.Evolution.Orchestrator
alias PrismaticMycelialNx.Cache.ComputationalCache
```

### Common Operations

```elixir
# Caching
{:ok, v} = PrismaticMycelialNx.cached_compute(fn -> ... end, key: k)
:ok = PrismaticMycelialNx.invalidate(k)

# Graphs
{:ok, dag} = PrismaticMycelialNx.create_dag()
{:ok, dag} = PrismaticMycelialNx.add_node(dag, id, deps: deps)
{:ok, order} = PrismaticMycelialNx.topological_sort(dag)
{:ok, affected} = PrismaticMycelialNx.affected_by(dag, changed)

# Flow
flow |> PrismaticMycelialNx.map_cached(&fun/1, cache: :c)
flow |> PrismaticMycelialNx.filter_affected(change_set: cs, dag: dag)

# Sync
{:ok, coord} = Sync.start_coordinator(node_id: id, domains: doms)
state = Sync.create_knowledge(node, domain, data)
:ok = Sync.propagate(coord, state)

# Evolution
{:ok, r} = Orchestrator.evolve_platform(strategies: [:perf])
{:ok, r} = Orchestrator.rollback(1)
```

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-26
**Author**: Strategic Command / Quebec Squad

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
