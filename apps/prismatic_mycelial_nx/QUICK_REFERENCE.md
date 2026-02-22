# Prismatic Mycelial NX - Quick Reference

**Version**: 1.0.0 | **Last Updated**: 2026-01-26

---

## Essential Aliases

```elixir
alias PrismaticMycelialNx
alias PrismaticMycelialNx.Graph.DAG
alias PrismaticMycelialNx.Cache.ComputationalCache
alias PrismaticMycelialNx.Sync
alias PrismaticMycelialNx.Evolution.Orchestrator
```

---

## Graph Operations

### Create and Build DAG

```elixir
# Create empty DAG
{:ok, dag} = PrismaticMycelialNx.create_dag()

# Add nodes with dependencies
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-a", deps: [])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-b", deps: ["task-a"])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "task-c", deps: ["task-a", "task-b"])

# Batch add
{:ok, dag} = PrismaticMycelialNx.add_nodes(dag, [
  {"a", []},
  {"b", [deps: ["a"]]},
  {"c", [deps: ["a", "b"]]}
])
```

### Query DAG

```elixir
# Topological sort
{:ok, order} = PrismaticMycelialNx.topological_sort(dag)
# => ["task-a", "task-b", "task-c"]

# Find affected nodes
{:ok, affected} = PrismaticMycelialNx.affected_by(dag, ["task-a"])
# => MapSet<["task-b", "task-c"]>

# Check for cycles
false = DAG.has_cycle?(dag)

# Get roots and leaves
roots = DAG.roots(dag)
leaves = DAG.leaves(dag)

# Statistics
node_count = DAG.node_count(dag)
edge_count = DAG.edge_count(dag)
```

---

## Cache Operations

### Basic Caching

```elixir
# Memoize computation
{:ok, result} = PrismaticMycelialNx.cached_compute(
  fn -> expensive_operation() end,
  key: "my_key",
  ttl: :timer.minutes(30)
)

# Direct cache operations
PrismaticMycelialNx.cache_put("key", value, ttl: 60_000)
{:ok, value} = PrismaticMycelialNx.cache_get("key")
:ok = PrismaticMycelialNx.invalidate("key")
```

### Computational Cache

```elixir
# Start cache
{:ok, pid} = ComputationalCache.start_link(name: :my_cache)

# Memoize with function reference
{:ok, result} = ComputationalCache.memoize_fn(&transform/1, [data],
  cache: :my_cache,
  ttl: :timer.hours(1)
)

# Get statistics
{:ok, stats} = ComputationalCache.stats(:my_cache)

# Clear cache
:ok = ComputationalCache.clear(:my_cache)
:ok = ComputationalCache.clear(:my_cache, levels: [:l1])
```

### @cacheable Decorator

```elixir
defmodule MyModule do
  use PrismaticMycelialNx.Cache.ComputationalCache

  @cacheable ttl: :timer.minutes(30)
  def expensive_function(arg) do
    # Automatically cached
  end
end
```

---

## Flow Integration

### Cached Map

```elixir
events
|> Flow.from_enumerable(stages: 4)
|> PrismaticMycelialNx.map_cached(&expensive_transform/1,
     cache: :my_cache,
     ttl: :timer.minutes(30)
   )
|> Enum.to_list()
```

### Affected Filter

```elixir
events
|> Flow.from_enumerable()
|> PrismaticMycelialNx.filter_affected(
     change_set: changed_ids,
     dag: dependency_graph
   )
|> Enum.to_list()
```

### Complete Pipeline

```elixir
results =
  large_dataset
  |> Flow.from_enumerable(stages: 8, max_demand: 100)
  |> Flow.map(&preprocess/1)
  |> PrismaticMycelialNx.map_cached(&expensive_transform/1, cache: :cache)
  |> Flow.filter(&valid?/1)
  |> Flow.partition(key: & &1.user_id)
  |> Flow.reduce(fn -> %{} end, &aggregate/2)
  |> Enum.to_list()
```

---

## Broadway Pipeline

### Basic Pipeline

```elixir
defmodule MyPipeline do
  use PrismaticMycelialNx.Broadway.Pipeline,
    cache: :pipeline_cache,
    domains: [:domain_a, :domain_b]

  @impl true
  def handle_message(_processor, message, _context) do
    # Process message
    Broadway.Message.update_data(message, &transform/1)
  end

  @impl true
  def handle_batch(:domain_a, messages, _batch_info, _context) do
    # Batch process
    messages
  end
end

# Start
{:ok, _} = MyPipeline.start_link(
  processor_concurrency: 8,
  batch_size: 50
)
```

---

## Streaming Sync

### Coordinator

```elixir
# Start coordinator
{:ok, coordinator} = Sync.start_coordinator(
  node_id: "node-1",
  domains: [:osint, :nabla]
)

# Check status
status = Sync.status(coordinator)
```

### Knowledge State

```elixir
# Create
state = Sync.create_knowledge("node-1", :osint, %{
  entity: "target.com",
  intel: %{source: "sig"}
})

# Propagate
:ok = Sync.propagate(coordinator, state)

# Merge
merged = Sync.merge_knowledge(local, remote, resolution: :lww)

# Check conflicts
if Sync.knowledge_conflicted?(state) do
  Sync.resolve_knowledge(state, &pick_highest_priority/1)
end
```

### CRDTs

```elixir
# GCounter (add-only counter)
counter = Sync.crdt(:gcounter).new("node-1")
counter = Sync.crdt(:gcounter).increment(counter, 5)
value = Sync.crdt(:gcounter).value(counter)

# PNCounter (add/subtract)
counter = Sync.crdt(:pncounter).new("node-1")
counter = Sync.crdt(:pncounter).decrement(counter, 3)

# ORSet (add/remove)
set = Sync.crdt(:orset).new("node-1")
set = Sync.crdt(:orset).add(set, "item")
set = Sync.crdt(:orset).remove(set, "item")
```

### Consensus

```elixir
# Start consensus group
{:ok, consensus} = Sync.start_consensus(
  node_id: "node-1",
  cluster: ["node-1", "node-2", "node-3"]
)

# Propose command
{:ok, result} = Sync.propose(consensus, {:set, :key, "value"})

# Check leadership
is_leader = Sync.is_leader?(consensus)
```

### Flow Integration

```elixir
# Create sync flow
Sync.create_flow(coordinator, :osint)
|> Flow.map(&process_knowledge/1)
|> Enum.to_list()
```

---

## Evolution Engine

### Basic Operations

```elixir
# Start orchestrator
{:ok, _} = Orchestrator.start_link([])

# Full platform evolution
{:ok, result} = Orchestrator.evolve_platform(
  strategies: [:performance, :patterns],
  max_changes: 50
)

# Targeted module evolution
{:ok, result} = Orchestrator.evolve_module(MyModule,
  strategy: :pattern_refactoring
)

# Dry run (analyze without applying)
{:ok, analysis} = Orchestrator.evolve_platform(dry_run: true)

# Analyze opportunities
{:ok, analysis} = Orchestrator.analyze_evolution_opportunities()
```

### Checkpoints and Rollback

```elixir
# Create checkpoint
{:ok, checkpoint_id} = Orchestrator.checkpoint("before-refactor")

# Rollback last evolution
{:ok, result} = Orchestrator.rollback()

# Rollback multiple
{:ok, result} = Orchestrator.rollback(3)

# Restore from checkpoint
:ok = Orchestrator.restore(checkpoint_id)
```

### Status

```elixir
status = Orchestrator.status()
# %{
#   active_evolutions: 0,
#   history_count: 15,
#   metrics: %{...},
#   health: :healthy
# }
```

---

## Dependency Graph

### Analyze Project

```elixir
alias PrismaticMycelialNx.DependencyGraph

# Analyze entire project
{:ok, graph} = DependencyGraph.analyze_project()

# Affected modules from changes
{:ok, affected} = DependencyGraph.affected_by_modules(graph, [MyModule])

# Git integration - changed since last commit
{:ok, changed} = DependencyGraph.Git.changed_files_since("HEAD~1")
```

---

## Configuration Quick Reference

```elixir
# config/config.exs
config :prismatic_mycelial_nx,
  cache: [
    backend: PrismaticMycelialNx.Cache.Backend.ETS,
    default_ttl: :timer.minutes(30),
    max_size: 100_000
  ],
  flow: [
    default_stages: System.schedulers_online(),
    default_max_demand: 1000
  ],
  sync: [
    default_domains: [:osint, :nabla],
    max_buffer_size: 10_000
  ],
  evolution_orchestrator: [
    strategies: [:performance, :patterns],
    safety_level: :strict,
    quality_floor: 95
  ]
```

---

## Performance Tips

| Situation | Recommendation |
|-----------|----------------|
| CPU-bound work | `stages: System.schedulers_online()` |
| IO-bound work | `stages: System.schedulers_online() * 4` |
| Large items | `max_demand: 50` |
| Small items | `max_demand: 1000` |
| Memory pressure | `max_size: 10_000`, compress |
| Volatile data | `ttl: :timer.minutes(5)` |
| Stable data | `ttl: :timer.hours(24)` |

---

## Common Patterns

### Incremental Build

```elixir
def rebuild_affected(dag, changed_files) do
  {:ok, affected} = PrismaticMycelialNx.affected_by(dag, changed_files)

  affected
  |> Flow.from_enumerable(stages: 4)
  |> Flow.map(&rebuild_module/1)
  |> Enum.to_list()
end
```

### Cached API Call

```elixir
def fetch_user(user_id) do
  PrismaticMycelialNx.cached_compute(
    fn -> API.get_user(user_id) end,
    key: {:user, user_id},
    ttl: :timer.minutes(5)
  )
end
```

### Distributed Counter

```elixir
def increment_views(article_id) do
  key = {:views, article_id}
  counter = get_or_create_counter(key)
  updated = Sync.crdt(:gcounter).increment(counter, 1)
  store_counter(key, updated)
end
```

---

## Mix Tasks

```bash
# Run tests
mix test

# Property tests
mix test.property

# Benchmarks
mix benchmark
mix benchmark.ci

# Generate docs
mix docs

# Quality checks
mix quality
```

---

## Telemetry Events

```elixir
# Cache
[:prismatic_mycelial_nx, :cache, :get]
[:prismatic_mycelial_nx, :computational_cache, :memoize, :hit | :miss]

# Graph
[:prismatic_mycelial_nx, :graph, :topological_sort]
[:prismatic_mycelial_nx, :affected, :detected]

# Sync
[:prismatic_mycelial_nx, :sync, :propagate]
[:prismatic_mycelial_nx, :consensus, :propose]

# Evolution
[:prismatic_mycelial_nx, :evolution, :completed]
```

---

**Full Documentation**: [Master Architecture](../../docs/architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
