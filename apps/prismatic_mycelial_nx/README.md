# Prismatic Mycelial NX — Distribuovaná infrastruktura inspirovaná myceliem

## Manažerské shrnutí

`prismatic_mycelial_nx` je infrastrukturní aplikace nové generace, která spojuje výpočetní vzory inspirované Nx s biologickými principy myceliálních sítí pro inteligentní správu závislostí, cachování a distribuovanou synchronizaci. Poskytuje 8 jádrových komponent: DAG závislostí (topologické řazení Kahn algoritmem v O(V+E), detekce cyklů, analýza dotčených uzlů), víceúrovňový výpočetní cache (L1 ETS ~1us, L2 Redis ~100us, L3 disk ~1ms; obsahový hash SHA-256/BLAKE2b/XXHash; LZ4/Zstd komprese), streaming sync (vector clocks, CRDTs — GCounter, PNCounter, GSet, ORSet, LWWRegister, MVRegister; Raft konsensus), integrace s `Flow` (`map_cached`, `filter_affected`) a `Broadway` (graph-aware batching, circuit breaker), evoluční engine (5 strategií: výkon, vzory, architektura, závislosti, kvalita; Trinity Gate validace, checkpoint a rollback), pipeline infrastruktura na bázi GenStage a metaprogramming (`defstage` makro, pipeline DSL, runtime registry komponent). Cílem je inteligentní orchestrace cross-app práce — graf inkrementálně rozhoduje, co je nutné přepočítat na základě změn v Gitu, cache šetří CPU, CRDT a vector clocks zajišťují konzistenci napříč uzly bez centrálního koordinátora. Throughput: cache L1 get ~1us, topo_sort 1k uzlů ~1ms, Flow ~150k/s, Broadway ~80k/s. 33+ testů (unit, property, benchmark, integration). Aplikace je deeply integrovaná s `prismatic_core`, `prismatic_storage` a runtime agentů `prismatic_agents`.

---

> Next-generation platform infrastructure combining NX-inspired computational patterns with biological mycelial network principles for intelligent dependency management, caching, and distributed synchronization.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-Production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-Infrastructure-blue.svg)]()
[![Tests](https://img.shields.io/badge/Tests-33+-brightgreen.svg)]()

---

## Highlights

| Feature | Description |
|---------|-------------|
| **8 Core Components** | DAG, Cache, Sync, Flow, Broadway, Pipeline, Evolution, Meta |
| **O(1) Cache Ops** | ~1us L1 cache latency |
| **O(V+E) Graph Ops** | Efficient topological sort and affected analysis |
| **33+ Test Files** | Unit, property, benchmark, and integration tests |
| **Flow + Broadway** | First-class integration with Elixir's data processing libraries |

---

## Documentation

| Document | Description |
|----------|-------------|
| **[Quick Reference](./QUICK_REFERENCE.md)** | Cheat sheet for common operations |
| **[Master Architecture](../../docs/architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md)** | Complete system architecture |
| **[Integration Guide](../../docs/guides/MYCELIAL_NX_INTEGRATION_GUIDE.md)** | How to integrate with your app |
| **[Performance Guide](../../docs/performance/MYCELIAL_NX_PERFORMANCE.md)** | Benchmarks and tuning |
| **[Development Guide](./CLAUDE.md)** | Development and contribution |

---

## Quick Start

### Dependency Graph

```elixir
alias PrismaticMycelialNx

# Build a task graph
{:ok, dag} = PrismaticMycelialNx.create_dag()
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "compile", deps: [])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "test", deps: ["compile"])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "deploy", deps: ["compile", "test"])

# Get execution order
{:ok, order} = PrismaticMycelialNx.topological_sort(dag)
# => ["compile", "test", "deploy"]

# Find affected by changes
{:ok, affected} = PrismaticMycelialNx.affected_by(dag, ["compile"])
# => MapSet<["test", "deploy"]>
```elixir

### Computational Cache

```elixir
# Memoize expensive computation
{:ok, result} = PrismaticMycelialNx.cached_compute(
  fn -> expensive_api_call() end,
  key: "api_data",
  ttl: :timer.minutes(30)
)

# With @cacheable decorator
defmodule MyModule do
  use PrismaticMycelialNx.Cache.ComputationalCache

  @cacheable ttl: :timer.hours(1)
  def transform(data) do
    # Automatically cached
  end
end
```elixir

### Flow Integration

```elixir
# Parallel processing with caching
events
|> Flow.from_enumerable(stages: 4)
|> PrismaticMycelialNx.map_cached(&expensive_transform/1, cache: :my_cache)
|> Flow.filter(&valid?/1)
|> Enum.to_list()
```text

### Distributed Sync

```elixir
alias PrismaticMycelialNx.Sync

# Start coordinator
{:ok, coordinator} = Sync.start_coordinator(
  node_id: "node-1",
  domains: [:osint, :nabla]
)

# Create and propagate knowledge
state = Sync.create_knowledge("node-1", :osint, %{entity: "target.com"})
:ok = Sync.propagate(coordinator, state)

# Use CRDTs for distributed state
counter = Sync.crdt(:gcounter).new("node-1")
counter = Sync.crdt(:gcounter).increment(counter, 5)
```text

### Evolution Engine

```elixir
alias PrismaticMycelialNx.Evolution.Orchestrator

# Analyze and evolve platform
{:ok, result} = Orchestrator.evolve_platform(
  strategies: [:performance, :patterns],
  max_changes: 50
)

# Rollback if needed
{:ok, _} = Orchestrator.rollback()
```text

---

## Core Components

### 1. Dependency Graph (DAG)

- O(V+E) topological sort using Kahn's algorithm
- Affected analysis for incremental processing
- Cycle detection
- Git integration for change detection

### 2. Computational Cache

- Multi-level: L1 (ETS ~1us), L2 (Redis ~100us), L3 (Disk ~1ms)
- Content-based hashing (SHA-256/BLAKE2b/XXHash)
- Dependency-based invalidation
- LZ4/Zstd compression for large values

### 3. Streaming Sync

- Vector clocks for causality
- CRDTs: GCounter, PNCounter, GSet, ORSet, LWWRegister, MVRegister
- Raft-inspired consensus for critical decisions
- Flow/Broadway integration for event streams

### 4. Flow Integration

- `map_cached` - Cached transformations
- `filter_affected` - Incremental processing
- Automatic partitioning and backpressure

### 5. Broadway Pipeline

- Graph-aware message processing
- Domain-based batching
- Circuit breaker and backpressure

### 6. Evolution Engine

- Autonomous platform improvement
- 5 strategies: performance, patterns, architecture, dependencies, quality
- Trinity Gate validation
- Checkpoint and rollback support

### 7. Pipeline Infrastructure

- GenStage-based producer/processor/consumer
- Event structure with metadata
- Circuit breaker for fault isolation

### 8. Metaprogramming

- `defstage` macro for stage definition
- Pipeline DSL
- Runtime component registry

---

## Architecture Overview

```elixir
+===============================================================================+
|                         PRISMATIC MYCELIAL NX                                  |
+===============================================================================+
|                                                                                |
|  +----------------+    +------------------+    +--------------------+          |
|  |  DEPENDENCY    |    |  COMPUTATIONAL   |    |  STREAMING SYNC    |          |
|  |  GRAPH (DAG)   |    |  CACHE           |    |  - Vector Clocks   |          |
|  |  - Topo Sort   |    |  - L1/L2/L3      |    |  - CRDTs           |          |
|  |  - Affected    |    |  - Memoization   |    |  - Consensus       |          |
|  +----------------+    +------------------+    +--------------------+          |
|                                                                                |
|  +----------------+    +------------------+    +--------------------+          |
|  |  FLOW          |    |  BROADWAY        |    |  EVOLUTION         |          |
|  |  - map_cached  |    |  - Batching      |    |  - Strategies      |          |
|  |  - Parallel    |    |  - Domains       |    |  - Safety Gates    |          |
|  +----------------+    +------------------+    +--------------------+          |
|                                                                                |
+===============================================================================+
```text

---

## Performance

| Component | Operation | Performance |
|-----------|-----------|-------------|
| **Cache L1** | get | ~1us |
| **Cache L1** | put | ~5us |
| **Graph** | topo_sort (1k) | ~1ms |
| **Graph** | affected (1k) | ~1ms |
| **Flow** | throughput | ~150k/s |
| **Broadway** | throughput | ~80k/s |

See [Performance Guide](../../docs/performance/MYCELIAL_NX_PERFORMANCE.md) for detailed benchmarks.

---


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_mycelial_nx

# All tests
mix test

# Property tests
mix test.property

# Coverage
mix test --cover

# Benchmarks
mix benchmark
```text

### Test Categories

- **Unit Tests**: dag_test, store_test, hasher_test
- **Property Tests**: dag_property_test, crdt_property_test, cache_property_test
- **Benchmark Tests**: dependency_graph_benchmark_test, cache_benchmark_test
- **Integration Tests**: flow_integration_test, git_integration_test

---

## Configuration

```elixir
config :prismatic_mycelial_nx,
  cache: [
    backend: PrismaticMycelialNx.Cache.Backend.ETS,
    default_ttl: :timer.minutes(30),
    max_size: 100_000
  ],
  flow: [
    default_stages: System.schedulers_online()
  ],
  sync: [
    default_domains: [:osint, :nabla]
  ],
  evolution_orchestrator: [
    strategies: [:performance, :patterns],
    safety_level: :strict,
    quality_floor: 95
  ]
```elixir

---

## Dependencies

### Internal
- `prismatic_core` - Core utilities

### External
- `flow` (~> 1.2) - Parallel processing
- `broadway` (~> 1.0) - High-throughput events
- `gen_stage` (~> 1.2) - Backpressure handling
- `phoenix_pubsub` (~> 2.1) - Event distribution
- `jason` (~> 1.4) - JSON encoding
- `telemetry` (~> 1.2) - Instrumentation

---

## API Documentation

Generate with:

```bash
mix docs
open doc/index.html
```

---

## Related Applications

| App | Relationship |
|-----|--------------|
| [prismatic_core](../prismatic_core/) | Dependency - Core utilities |
| [prismatic_storage](../prismatic_storage/) | Sibling - Storage layer |
| [prismatic_agents](../prismatic_agents/) | Consumer - Agent runtime |

---

## Links

- **[Master Architecture](../../docs/architecture/MYCELIAL_NX_MASTER_ARCHITECTURE.md)** - Complete system documentation
- **[Integration Guide](../../docs/guides/MYCELIAL_NX_INTEGRATION_GUIDE.md)** - Integration patterns
- **[Performance Guide](../../docs/performance/MYCELIAL_NX_PERFORMANCE.md)** - Benchmarks and tuning
- **[Quick Reference](./QUICK_REFERENCE.md)** - Cheat sheet
- **[Development Guide](./CLAUDE.md)** - Development details

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.

**Version**: 0.1.0 | **Last Updated**: 2026-01-26

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Broadway`
- `BroadwayProducer`
- `DrainConsumer`
- `GCounter`
- `GSet`
- `LWWRegister`
- `LoadBalancer`
- `MVRegister`
- `Mix.Tasks.Evolution`
- `Mix.Tasks.MycelialNx.Test`
- `ORSet`
- `PNCounter`
- `PrismaticMycelialNx`
- `PrismaticMycelialNx.Affected.Detector`
- `PrismaticMycelialNx.Application`
- `PrismaticMycelialNx.Benchmark.PipelineBenchmark`
- `PrismaticMycelialNx.Benchmark.Suite`
- `PrismaticMycelialNx.Broadway.Pipeline`
- `PrismaticMycelialNx.Broadway.Producer.DAG`
- `PrismaticMycelialNx.Broadway.Producer.External`
- `PrismaticMycelialNx.Broadway.Producer.Manual`
- `PrismaticMycelialNx.Cache.Backend.ETS`
- `PrismaticMycelialNx.Cache.ComputationalCache`
- `PrismaticMycelialNx.Cache.ComputationalCache.Benchmark`
- `PrismaticMycelialNx.Cache.ComputationalCache.Compressor`
- `PrismaticMycelialNx.Cache.ComputationalCache.FlowStage`
- `PrismaticMycelialNx.Cache.ComputationalCache.Invalidator`
- `PrismaticMycelialNx.Cache.ComputationalCache.Stats`
- `PrismaticMycelialNx.Cache.Hasher`
- `PrismaticMycelialNx.Cache.Store`
- `PrismaticMycelialNx.Core.Behaviours.CacheBackend`
- `PrismaticMycelialNx.Core.Behaviours.Edge`
- `PrismaticMycelialNx.Core.Behaviours.Node`
- `PrismaticMycelialNx.Core.Behaviours.Orchestrator`
- `PrismaticMycelialNx.Core.Behaviours.Propagator`
- `PrismaticMycelialNx.Core.Behaviours.Stage`
- `PrismaticMycelialNx.DependencyGraph`
- `PrismaticMycelialNx.DependencyGraph.AffectedEngine`
- `PrismaticMycelialNx.DependencyGraph.Analyzer`
- `PrismaticMycelialNx.DependencyGraph.Benchmark`
- `PrismaticMycelialNx.DependencyGraph.FlowIntegration`
- `PrismaticMycelialNx.DependencyGraph.GitIntegration`
- `PrismaticMycelialNx.Evolution.Bridge`
- `PrismaticMycelialNx.Evolution.BroadwayPipeline`
- `PrismaticMycelialNx.Evolution.DSL`
- `PrismaticMycelialNx.Evolution.Metrics`
- `PrismaticMycelialNx.Evolution.Orchestrator`
- `PrismaticMycelialNx.Evolution.QualityValidator`
- `PrismaticMycelialNx.Evolution.Rollback`
- `PrismaticMycelialNx.Evolution.SafetyGate`
- `PrismaticMycelialNx.Evolution.Strategy`
- `PrismaticMycelialNx.Flow.Stage`
- `PrismaticMycelialNx.Graph.DAG`
- `PrismaticMycelialNx.Graph.Edge`
- `PrismaticMycelialNx.Graph.Node`
- `PrismaticMycelialNx.Meta.Introspection.Registry`
- `PrismaticMycelialNx.Meta.PipelineDSL`
- `PrismaticMycelialNx.Meta.PipelineDSL.Router`
- `PrismaticMycelialNx.Meta.PipelineDSL.Runtime`
- `PrismaticMycelialNx.Meta.Registry`
- `PrismaticMycelialNx.Meta.StageBuilder`
- `PrismaticMycelialNx.Pipeline.Backpressure`
- `PrismaticMycelialNx.Pipeline.CircuitBreaker`
- `PrismaticMycelialNx.Pipeline.CircuitBreaker.Registry`
- `PrismaticMycelialNx.Pipeline.Consumer`
- `PrismaticMycelialNx.Pipeline.Consumer.Pool`
- `PrismaticMycelialNx.Pipeline.Event`
- `PrismaticMycelialNx.Pipeline.Processor`
- `PrismaticMycelialNx.Pipeline.Processor.L1.Basic`
- `PrismaticMycelialNx.Pipeline.Processor.L2.Advanced`
- `PrismaticMycelialNx.Pipeline.Processor.L3.Intelligence`
- `PrismaticMycelialNx.Pipeline.Producer`
- `PrismaticMycelialNx.Sync`
- `PrismaticMycelialNx.Sync.CRDT`
- `PrismaticMycelialNx.Sync.Consensus`
- `PrismaticMycelialNx.Sync.Coordinator`
- `PrismaticMycelialNx.Sync.KnowledgeState`
- `PrismaticMycelialNx.Sync.StreamConsumer`
- `PrismaticMycelialNx.Sync.StreamProducer`
- `PrismaticMycelialNx.Sync.VectorClock`
- `PrismaticMycelialNx.Telemetry.Handler`
- `Producer`
- `RateLimiter`
- `SpilloverQueue`
<!-- /RDME:MODULE-INDEX -->
