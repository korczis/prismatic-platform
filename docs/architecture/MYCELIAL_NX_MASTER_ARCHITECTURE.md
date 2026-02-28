# Prismatic Mycelial NX - Master Architecture Documentation

**Version**: 1.0.0
**Date**: 2026-01-26
**Status**: Production Ready
**Classification**: ARCHER SUPREME Platform Evolution

---

## Executive Summary

Prismatic Mycelial NX is a next-generation platform infrastructure that combines NX-inspired computational patterns with biological mycelial network principles. The system provides eight major integrated components that enable intelligent dependency management, computational caching, distributed synchronization, and autonomous platform evolution.

### Key Achievements

| Metric | Value |
|--------|-------|
| **Components** | 8 major subsystems |
| **Protocols** | 8 core protocols |
| **Behaviours** | 6 core behaviours |
| **Test Coverage** | 33+ test files |
| **Performance** | O(1) cache, O(V+E) graph operations |
| **Integration** | Flow + Broadway + GenStage |

---

## Table of Contents

1. [System Overview](#1-system-overview)
2. [Core Components](#2-core-components)
3. [Protocols and Behaviours](#3-protocols-and-behaviours)
4. [Integration Architecture](#4-integration-architecture)
5. [Performance Characteristics](#5-performance-characteristics)
6. [Configuration Reference](#6-configuration-reference)
7. [Deployment Guide](#7-deployment-guide)
8. [API Quick Reference](#8-api-quick-reference)

---

## 1. System Overview

### 1.1 High-Level Architecture

```
+================================================================================================+
|                              PRISMATIC MYCELIAL NX PLATFORM                                     |
|================================================================================================|
|                                                                                                 |
|  +---------------------+    +------------------------+    +---------------------------+        |
|  |  DEPENDENCY GRAPH   |    |  COMPUTATIONAL CACHE   |    |  STREAMING SYNC           |        |
|  |  - DAG Operations   |    |  - Content Hashing     |    |  - Vector Clocks          |        |
|  |  - Topological Sort |    |  - Multi-Level (L1-L3) |    |  - CRDT Types             |        |
|  |  - Affected Analysis|    |  - TTL/LRU Eviction    |    |  - Raft Consensus         |        |
|  |  - Git Integration  |    |  - Compression (LZ4)   |    |  - Flow/Broadway Streams  |        |
|  +---------------------+    +------------------------+    +---------------------------+        |
|                                                                                                 |
|  +---------------------+    +------------------------+    +---------------------------+        |
|  |  FLOW INTEGRATION   |    |  BROADWAY PIPELINES    |    |  EVOLUTION ENGINE         |        |
|  |  - Cached Map       |    |  - Graph Producer      |    |  - Strategy Selection     |        |
|  |  - Affected Filter  |    |  - Domain Batchers     |    |  - Safety Gates           |        |
|  |  - Incremental      |    |  - Backpressure        |    |  - Quality Validation     |        |
|  |  - Partitioning     |    |  - Circuit Breaker     |    |  - Rollback Management    |        |
|  +---------------------+    +------------------------+    +---------------------------+        |
|                                                                                                 |
|  +---------------------+    +------------------------+    +---------------------------+        |
|  |  META/DSL LAYER     |    |  TESTING FRAMEWORK     |    |  TELEMETRY & MONITORING   |        |
|  |  - defstage macro   |    |  - Property Tests      |    |  - Event Emission         |        |
|  |  - defcacheable     |    |  - StreamData Gens     |    |  - Metrics Collection     |        |
|  |  - Pipeline DSL     |    |  - Benchee Suites      |    |  - Health Checks          |        |
|  |  - Runtime Registry |    |  - Contract Tests      |    |  - Alerting               |        |
|  +---------------------+    +------------------------+    +---------------------------+        |
|                                                                                                 |
+================================================================================================+
```

### 1.2 Design Principles

| Principle | Implementation |
|-----------|----------------|
| **NX-Inspired Computation** | Content-based caching, dependency graphs, affected analysis |
| **Biological Patterns** | Mycelial network topology, self-organization, adaptive routing |
| **OTP Excellence** | Process per entity, supervision trees, fault tolerance |
| **Protocol-Driven** | 8 protocols define contracts for extensibility |
| **Flow/Broadway Native** | First-class integration with data processing pipelines |
| **NO MERCY, NO DOUBTS** | Complete execution, evidence-based decisions |

### 1.3 Module Hierarchy

```
lib/
  prismatic_mycelial_nx.ex                    # Main API Facade
  prismatic_mycelial_nx/
    application.ex                            # OTP Application

    # ========== CORE PROTOCOLS (8) ==========
    core/protocols/
      graphable.ex                            # Graph node/edge operations
      cacheable.ex                            # Caching contract
      stageable.ex                            # Flow/Broadway stage
      affectable.ex                           # Change detection
      propagatable.ex                         # Signal propagation
      hashable.ex                             # Content hashing
      composable.ex                           # Functional composition
      inspectable.ex                          # Runtime introspection

    # ========== CORE BEHAVIOURS (6) ==========
    core/behaviours/
      node.ex                                 # Graph node behaviour
      edge.ex                                 # Graph edge behaviour
      cache_backend.ex                        # Cache storage backend
      stage.ex                                # Processing stage
      orchestrator.ex                         # Task orchestration
      propagator.ex                           # Signal propagation

    # ========== GRAPH ENGINE ==========
    graph/
      dag.ex                                  # Directed Acyclic Graph
      node.ex                                 # Node implementation
      edge.ex                                 # Edge with weight/metadata

    # ========== CACHE SYSTEM ==========
    cache/
      store.ex                                # Cache GenServer
      hasher.ex                               # Content-based hashing
      backend/ets.ex                          # ETS backend
      computational_cache.ex                  # Multi-level cache
      computational_cache/
        invalidator.ex                        # Dependency invalidation
        stats.ex                              # Cache statistics
        compressor.ex                         # LZ4/Zstd compression
        flow_stage.ex                         # Flow integration

    # ========== AFFECTED ANALYSIS ==========
    affected/
      detector.ex                             # Change detection

    # ========== DEPENDENCY GRAPH ==========
    dependency_graph.ex                       # Main module
    dependency_graph/
      analyzer.ex                             # Project analysis
      affected_engine.ex                      # Affected computation
      git_integration.ex                      # Git change detection
      flow_integration.ex                     # Flow pipelines
      benchmark.ex                            # Performance benchmarks

    # ========== FLOW INTEGRATION ==========
    flow/
      stage.ex                                # Flow.Stage adapter

    # ========== BROADWAY INTEGRATION ==========
    broadway/
      pipeline.ex                             # Base Broadway pipeline

    # ========== PIPELINE ==========
    pipeline/
      producer.ex                             # GenStage producer
      processor.ex                            # Message processor
      consumer.ex                             # Message consumer
      event.ex                                # Event structure
      circuit_breaker.ex                      # Fault isolation
      backpressure.ex                         # Flow control

    # ========== STREAMING SYNC ==========
    sync.ex                                   # Main sync API
    sync/
      vector_clock.ex                         # Causality tracking
      crdt.ex                                 # CRDT implementations
      knowledge_state.ex                      # Versioned data
      stream_producer.ex                      # GenStage producer
      stream_consumer.ex                      # GenStage consumer
      consensus.ex                            # Raft-inspired protocol
      coordinator.ex                          # Sync orchestration

    # ========== EVOLUTION ENGINE ==========
    evolution/
      orchestrator.ex                         # Main orchestrator
      strategy.ex                             # Evolution strategies
      safety_gate.ex                          # Trinity Gate validation
      quality_validator.ex                    # Quality enforcement
      rollback.ex                             # State recovery
      metrics.ex                              # Evolution metrics
      dsl.ex                                  # Evolution DSL
      broadway_pipeline.ex                    # Broadway integration

    # ========== META/DSL ==========
    meta/
      registry.ex                             # Component registry
      stage_builder.ex                        # Stage code generation
      pipeline_dsl.ex                         # Pipeline definition
      introspection/registry.ex               # Runtime discovery

    # ========== TESTING ==========
    testing/
      generators.ex                           # StreamData generators
      master_runner.ex                        # Test orchestration
      helpers/flow_test_helper.ex             # Flow testing
      macros/contract_test.ex                 # Contract test macro
      macros/crdt_property_test.ex            # CRDT property tests

    # ========== BENCHMARKING ==========
    benchmark/
      suite.ex                                # Complete Benchee suite
      pipeline_benchmark.ex                   # Pipeline benchmarks

    # ========== TELEMETRY ==========
    telemetry/
      handler.ex                              # Telemetry event handler
```

---

## 2. Core Components

### 2.1 Dependency Graph System

The dependency graph system provides DAG-based computation ordering with NX-inspired affected analysis.

#### Data Structure

```elixir
%PrismaticMycelialNx.Graph.DAG{
  name: "my_graph",
  nodes: %{
    "task-1" => %Node{id: "task-1", dependencies: [], metadata: %{}},
    "task-2" => %Node{id: "task-2", dependencies: ["task-1"], metadata: %{}}
  },
  edges: %{
    "task-1" => MapSet.new(["task-2"])
  },
  reverse_edges: %{
    "task-2" => MapSet.new(["task-1"])
  },
  node_count: 2,
  edge_count: 1
}
```

#### Key Operations

```elixir
# Create DAG
{:ok, dag} = PrismaticMycelialNx.create_dag(name: "tasks")

# Add nodes with dependencies
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "compile", deps: [])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "test", deps: ["compile"])
{:ok, dag} = PrismaticMycelialNx.add_node(dag, "deploy", deps: ["compile", "test"])

# Topological sort (Kahn's algorithm)
{:ok, order} = PrismaticMycelialNx.topological_sort(dag)
# => ["compile", "test", "deploy"]

# Affected analysis
{:ok, affected} = PrismaticMycelialNx.affected_by(dag, ["compile"])
# => MapSet.new(["test", "deploy"])

# Cycle detection
false = PrismaticMycelialNx.Graph.DAG.has_cycle?(dag)
```

#### Performance

| Operation | Complexity | Time (n=1000) |
|-----------|------------|---------------|
| add_node | O(d) | ~10us |
| get_node | O(1) | ~1us |
| topological_sort | O(V + E) | ~1ms |
| affected_by | O(V + E) | ~1ms |
| has_cycle? | O(V + E) | ~1ms |

### 2.2 Computational Cache

NX-inspired multi-level computational cache with content-based hashing.

#### Architecture

```
+----------------+    +----------------+    +----------------+
|   L1 (ETS)     |    |  L2 (Redis)    |    |  L3 (Disk)     |
|  ~1us latency  | -> | ~100us latency | -> | ~1ms latency   |
|  Hot data      |    | Shared state   |    | Cold storage   |
+----------------+    +----------------+    +----------------+
```

#### Key Operations

```elixir
# Memoize expensive computation
{:ok, result} = PrismaticMycelialNx.cached_compute(
  fn -> expensive_calculation() end,
  key: "***REMOVED***",
  ttl: :timer.minutes(30)
)

# Multi-level caching
alias PrismaticMycelialNx.Cache.ComputationalCache

{:ok, pid} = ComputationalCache.start_link(
  l1: [max_size: 100_000],
  l2: [backend: :redis, host: "localhost"],
  l3: [path: "priv/cache"]
)

# Automatic memoization with @cacheable decorator
defmodule MyModule do
  use PrismaticMycelialNx.Cache.ComputationalCache

  @cacheable ttl: :timer.minutes(30)
  def transform(data) do
    # Automatically cached
    heavy_processing(data)
  end
end
```

#### Cache Invalidation

```elixir
# Direct invalidation
:ok = PrismaticMycelialNx.invalidate("key")

# Dependency-based invalidation
{:ok, count} = ComputationalCache.invalidate_dependency(:my_cache, "module:MyModule")

# Pattern-based invalidation
:ok = ComputationalCache.clear(:my_cache, levels: [:l1])
```

### 2.3 Streaming Sync

Distributed synchronization with CRDTs and Raft consensus.

#### CRDT Types

| Type | Use Case | Merge Behavior |
|------|----------|----------------|
| GCounter | Distributed counters | Max of all values |
| PNCounter | Inc/dec counters | Sum of positive + negative |
| GSet | Add-only sets | Union |
| ORSet | Add/remove sets | Observed-Remove |
| LWWRegister | Last-write-wins | Highest timestamp |
| MVRegister | Multi-value | Preserve all concurrent |

#### Usage

```elixir
alias PrismaticMycelialNx.Sync

# Start coordinator
{:ok, coordinator} = Sync.start_coordinator(
  node_id: "node-1",
  domains: [:osint, :nabla, :agent]
)

# Create knowledge state
state = Sync.create_knowledge("node-1", :osint, %{
  entity: "target.com",
  intel: %{source: "sig", confidence: 0.95}
})

# Propagate through network
:ok = Sync.propagate(coordinator, state)

# Merge with conflict resolution
merged = Sync.merge_knowledge(local_state, remote_state, resolution: :lww)

# Consensus for critical decisions
{:ok, consensus} = Sync.start_consensus(
  node_id: "node-1",
  cluster: ["node-1", "node-2", "node-3"]
)

{:ok, result} = Sync.propose(consensus, {:update_config, new_config})
```

### 2.4 Flow Integration

Seamless integration with Elixir Flow for parallel data processing.

#### Operators

```elixir
# Cached map - avoids recomputation
events
|> Flow.from_enumerable(stages: 4)
|> PrismaticMycelialNx.map_cached(&expensive_transform/1,
     cache: :my_cache,
     ttl: :timer.minutes(30)
   )
|> Enum.to_list()

# Affected filter - only process changed items
events
|> Flow.from_enumerable()
|> PrismaticMycelialNx.filter_affected(change_set: changes, dag: graph)
|> Enum.to_list()

# Incremental reduce - state persistence across restarts
flow
|> PrismaticMycelialNx.Flow.Stage.reduce_incremental(
     &reducer/2,
     initial,
     checkpoint_interval: 1000,
     state_key: :reduce_state
   )
```

### 2.5 Broadway Pipeline

High-throughput event processing with graph awareness.

```elixir
defmodule MyPipeline do
  use PrismaticMycelialNx.Broadway.Pipeline,
    graph: MyGraph,
    cache: :pipeline_cache,
    domains: [:osint, :nabla]

  @impl true
  def handle_message(_processor, message, context) do
    # Automatically cached processing
    result = cached_compute(message.data, context)
    Message.update_data(message, fn _ -> result end)
  end
end

# Start pipeline
{:ok, _pid} = MyPipeline.start_link(
  processor_concurrency: 8,
  batch_size: 50
)

# Dynamic reconfiguration
MyPipeline.update_config(concurrency: 16, batch_size: 100)
```

### 2.6 Evolution Engine

Autonomous platform evolution with safety guarantees.

#### Evolution Strategies

| Strategy | Purpose |
|----------|---------|
| `:performance_optimization` | Bottleneck detection and optimization |
| `:pattern_refactoring` | Code pattern recognition and improvement |
| `:architecture_improvement` | Structural recommendations |
| `:dependency_simplification` | Dependency graph optimization |
| `:quality_restoration` | Automated quality debt elimination |

#### Usage

```elixir
alias PrismaticMycelialNx.Evolution.Orchestrator

# Start orchestrator
{:ok, pid} = Orchestrator.start_link([])

# Full platform evolution
{:ok, result} = Orchestrator.evolve_platform(
  strategies: [:performance, :patterns],
  max_changes: 50
)

# Targeted module evolution
{:ok, result} = Orchestrator.evolve_module(MyModule,
  strategy: :pattern_refactoring,
  include_dependents: true
)

# Dry run analysis
{:ok, analysis} = Orchestrator.analyze_evolution_opportunities()

# Rollback if needed
{:ok, result} = Orchestrator.rollback(1)

# Checkpoint management
{:ok, id} = Orchestrator.checkpoint("pre-refactor")
:ok = Orchestrator.restore(id)
```

### 2.7 Pipeline Infrastructure

Complete GenStage-based pipeline with fault tolerance.

```elixir
# Producer with backpressure
defmodule MyProducer do
  use PrismaticMycelialNx.Pipeline.Producer,
    buffer_size: 1000,
    dedup: true
end

# Processor with circuit breaker
defmodule MyProcessor do
  use PrismaticMycelialNx.Pipeline.Processor,
    circuit_breaker: [
      threshold: 5,
      reset_timeout: 30_000
    ]
end

# Event structure
event = %PrismaticMycelialNx.Pipeline.Event{
  id: UUID.uuid4(),
  type: :osint_result,
  data: %{...},
  metadata: %{priority: :high},
  timestamp: DateTime.utc_now()
}
```

### 2.8 Metaprogramming Framework

Code generation for protocols, behaviours, and tests.

```elixir
# Stage definition macro
defmodule MyProcessor do
  use PrismaticMycelialNx.Meta.Macros.DefStage,
    type: :processor,
    protocols: [Stageable, Cacheable],
    generate_tests: true,
    generate_benchmarks: true

  defstage do
    field :processed_count, :integer, default: 0
    field :error_count, :integer, default: 0
  end

  @impl true
  def handle_message(message, context) do
    {:ok, transform(message), context}
  end
end

# Pipeline DSL
defmodule MyPipeline do
  use PrismaticMycelialNx.Meta.PipelineDSL

  pipeline :main do
    stage :fetch, &fetch_data/1
    stage :transform, &transform/1
    stage :store, &store/1
  end
end
```

---

## 3. Protocols and Behaviours

### 3.1 Core Protocols

#### Graphable

```elixir
defprotocol PrismaticMycelialNx.Core.Protocols.Graphable do
  @spec id(t()) :: term()
  def id(entity)

  @spec dependencies(t()) :: [term()]
  def dependencies(entity)

  @spec metadata(t()) :: map()
  def metadata(entity)
end
```

#### Cacheable

```elixir
defprotocol PrismaticMycelialNx.Core.Protocols.Cacheable do
  @spec cache_key(t()) :: binary()
  def cache_key(entity)

  @spec ttl(t()) :: non_neg_integer() | :infinity
  def ttl(entity)

  @spec cacheable?(t()) :: boolean()
  def cacheable?(entity)

  @spec invalidation_deps(t()) :: [term()]
  def invalidation_deps(entity)
end
```

#### Stageable

```elixir
defprotocol PrismaticMycelialNx.Core.Protocols.Stageable do
  @spec partition_key(t()) :: term()
  def partition_key(entity)

  @spec transform(t()) :: term()
  def transform(entity)

  @spec acknowledge(t(), :ok | {:failed, term()}) :: :ok | {:error, term()}
  def acknowledge(entity, result)

  @spec batch_key(t()) :: term()
  def batch_key(entity)
end
```

#### Affectable

```elixir
defprotocol PrismaticMycelialNx.Core.Protocols.Affectable do
  @spec changed?(t(), t()) :: boolean()
  def changed?(old, new)

  @spec version(t()) :: term()
  def version(entity)

  @spec affects(t()) :: [term()]
  def affects(entity)
end
```

### 3.2 Core Behaviours

#### Node Behaviour

```elixir
defmodule PrismaticMycelialNx.Core.Behaviours.Node do
  @callback id(t()) :: node_id()
  @callback compute(t(), inputs()) :: compute_result()
  @callback dependencies(t()) :: [node_id()]
  @optional_callbacks [validate: 1, serialize: 1, deserialize: 1]
end
```

#### Stage Behaviour

```elixir
defmodule PrismaticMycelialNx.Core.Behaviours.Stage do
  @callback init(opts()) :: {:ok, context()} | {:error, term()}
  @callback handle_message(message(), context()) ::
              {:ok, message(), context()} | {:error, term(), context()}
  @callback handle_batch(batch(), context()) :: {:ok, batch(), context()}
  @optional_callbacks [terminate: 2, metrics: 1]
end
```

#### CacheBackend Behaviour

```elixir
defmodule PrismaticMycelialNx.Core.Behaviours.CacheBackend do
  @callback get(key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  @callback put(key(), value(), opts()) :: :ok | {:error, term()}
  @callback delete(key(), opts()) :: :ok | {:error, term()}
  @callback exists?(key(), opts()) :: boolean()
  @callback clear(opts()) :: :ok
  @optional_callbacks [keys: 1, stats: 1]
end
```

---

## 4. Integration Architecture

### 4.1 Prismatic Platform Integration

```
+----------------+     +----------------------+     +------------------+
| Prismatic Core |<--->| Prismatic Mycelial NX|<--->| Prismatic Agents |
+----------------+     +----------------------+     +------------------+
        |                       |                          |
        v                       v                          v
+----------------+     +----------------------+     +------------------+
| Storage Layer  |     | Cache/Graph/Sync     |     | Agent Runtime    |
+----------------+     +----------------------+     +------------------+
```

### 4.2 Dependencies

```elixir
# Internal
{:prismatic_core, in_umbrella: true}

# External
{:flow, "~> 1.2"}           # Parallel processing
{:broadway, "~> 1.0"}        # High-throughput events
{:gen_stage, "~> 1.2"}       # Backpressure handling
{:phoenix_pubsub, "~> 2.1"}  # Event distribution
{:jason, "~> 1.4"}           # JSON encoding
{:telemetry, "~> 1.2"}       # Instrumentation
```

### 4.3 PubSub Integration

```elixir
# Evolution events
Phoenix.PubSub.subscribe(Prismatic.PubSub, "evolution:opportunities")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "evolution:completed")

# Sync events
Phoenix.PubSub.subscribe(Prismatic.PubSub, "sync:knowledge_update")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "sync:conflict_detected")
```

---

## 5. Performance Characteristics

### 5.1 Benchmark Results

| Component | Operation | Performance |
|-----------|-----------|-------------|
| **Graph** | add_node | ~10us |
| **Graph** | topological_sort (1000 nodes) | ~1ms |
| **Graph** | affected_analysis (1000 nodes) | ~1ms |
| **Cache** | L1 get (hit) | ~1us |
| **Cache** | L1 put | ~5us |
| **Cache** | memoize (hit) | ~2us |
| **Sync** | vector_clock increment | ~100ns |
| **Sync** | CRDT merge | ~1-10us |
| **Flow** | map_cached (1k items) | ~50ms |
| **Broadway** | process batch (50 messages) | ~5ms |

### 5.2 Scaling Characteristics

| Component | Scaling | Notes |
|-----------|---------|-------|
| Graph | O(V + E) | Linear with vertices + edges |
| Cache L1 | O(1) | ETS-backed constant time |
| Cache L2 | O(1) | Redis constant time |
| Sync | O(n) | Linear with cluster size |
| Flow | O(n/p) | Parallel stages reduce time |
| Evolution | O(modules) | Parallel module analysis |

### 5.3 Memory Footprint

| Component | Typical Usage |
|-----------|---------------|
| DAG (10k nodes) | ~10 MB |
| Cache L1 (100k entries) | ~50-200 MB |
| Sync State | ~5 MB per domain |
| Evolution State | ~20 MB |
| **Total Overhead** | ~100-300 MB |

---

## 6. Configuration Reference

### 6.1 Main Configuration

```elixir
config :prismatic_mycelial_nx,
  # Cache configuration
  cache: [
    backend: PrismaticMycelialNx.Cache.Backend.ETS,
    default_ttl: :timer.minutes(30),
    max_size: 100_000,
    eviction_policy: :lru
  ],

  # Graph configuration
  graph: [
    max_nodes: 1_000_000,
    cycle_detection: :on_insert,
    persistence: false
  ],

  # Flow configuration
  flow: [
    default_stages: System.schedulers_online(),
    default_max_demand: 1000
  ],

  # Broadway configuration
  broadway: [
    default_processor_concurrency: 8,
    default_batch_size: 50,
    default_batch_timeout: 3000
  ],

  # Sync configuration
  sync: [
    default_domains: [:osint, :nabla, :agent],
    max_buffer_size: 10_000,
    dedup_window_ms: 60_000,
    health_check_interval_ms: 5_000
  ],

  # Evolution configuration
  evolution_orchestrator: [
    strategies: [:performance, :patterns, :architecture],
    safety_level: :strict,
    auto_rollback: true,
    quality_floor: 95,
    parallel_evolutions: 4
  ],

  # Telemetry
  telemetry: [
    enabled: true,
    metrics_interval: :timer.seconds(10)
  ]
```

### 6.2 Environment-Specific

```elixir
# config/dev.exs
config :prismatic_mycelial_nx,
  cache: [max_size: 10_000],
  evolution_orchestrator: [safety_level: :moderate]

# config/test.exs
config :prismatic_mycelial_nx,
  cache: [backend: PrismaticMycelialNx.Cache.Backend.ETS],
  sync: [health_check_interval_ms: 1_000]

# config/prod.exs
config :prismatic_mycelial_nx,
  cache: [
    backend: PrismaticMycelialNx.Cache.Backend.ETS,
    max_size: 500_000
  ],
  sync: [
    cluster_nodes: System.get_env("CLUSTER_NODES", "") |> String.split(",")
  ]
```

---

## 7. Deployment Guide

### 7.1 Supervision Tree

```elixir
# Application supervisor (automatic)
defmodule PrismaticMycelialNx.Application do
  use Application

  def start(_type, _args) do
    children = [
      # Cache stores
      {PrismaticMycelialNx.Cache.Store, name: :default},
      {PrismaticMycelialNx.Cache.ComputationalCache, name: :computation_cache},

      # Telemetry handler
      PrismaticMycelialNx.Telemetry.Handler,

      # Component registry
      PrismaticMycelialNx.Meta.Registry,

      # Sync coordinator (optional)
      {PrismaticMycelialNx.Sync.Coordinator,
       name: :sync_coordinator,
       domains: [:osint, :nabla]},

      # Evolution orchestrator (optional)
      {PrismaticMycelialNx.Evolution.Orchestrator,
       name: :evolution_orchestrator}
    ]

    opts = [strategy: :one_for_one, name: PrismaticMycelialNx.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### 7.2 Health Checks

```elixir
# Health check endpoint
def health_check do
  %{
    cache: PrismaticMycelialNx.Cache.Store.stats(:default),
    sync: PrismaticMycelialNx.Sync.status(:sync_coordinator),
    evolution: PrismaticMycelialNx.Evolution.Orchestrator.status(),
    uptime: System.monotonic_time(:second)
  }
end
```

### 7.3 Monitoring

```elixir
# Telemetry events to monitor
telemetry_events = [
  [:prismatic_mycelial_nx, :cache, :get],
  [:prismatic_mycelial_nx, :cache, :put],
  [:prismatic_mycelial_nx, :cache, :hit],
  [:prismatic_mycelial_nx, :cache, :miss],
  [:prismatic_mycelial_nx, :graph, :topological_sort],
  [:prismatic_mycelial_nx, :affected, :detected],
  [:prismatic_mycelial_nx, :sync, :propagated],
  [:prismatic_mycelial_nx, :evolution, :completed]
]
```

---

## 8. API Quick Reference

### 8.1 Main Module (`PrismaticMycelialNx`)

```elixir
# Graph Operations
create_dag(opts \\ []) :: {:ok, dag}
add_node(dag, node_id, opts \\ []) :: {:ok, dag} | {:error, term}
add_nodes(dag, [{node_id, opts}]) :: {:ok, dag} | {:error, term}
topological_sort(dag) :: {:ok, [node_id]} | {:error, :has_cycle}
affected_by(dag, [node_id]) :: {:ok, MapSet.t()}
node_count(dag) :: non_neg_integer
edge_count(dag) :: non_neg_integer

# Cache Operations
cached_compute(fun, opts) :: {:ok, term} | {:error, term}
cache_get(key, opts \\ []) :: {:ok, term} | {:error, :not_found}
cache_put(key, value, opts \\ []) :: :ok
invalidate(key, opts \\ []) :: :ok

# Flow Integration
map_cached(flow, mapper, opts \\ []) :: Flow.t()
filter_affected(flow, opts) :: Flow.t()

# System Info
info() :: map
```

### 8.2 Sync Module

```elixir
start_coordinator(opts) :: {:ok, pid}
propagate(coordinator, state, opts \\ []) :: :ok | {:error, term}
status(coordinator) :: map
create_knowledge(node_id, domain, data, opts \\ []) :: KnowledgeState.t()
merge_knowledge(local, remote, opts \\ []) :: KnowledgeState.t()
create_flow(coordinator, domain, opts \\ []) :: Flow.t()
start_consensus(opts) :: {:ok, pid}
propose(consensus, command, timeout \\ 5000) :: {:ok, term} | {:error, term}
```

### 8.3 Evolution Orchestrator

```elixir
start_link(opts \\ []) :: {:ok, pid}
evolve_platform(opts \\ []) :: {:ok, result} | {:error, term}
evolve_module(module, opts \\ []) :: {:ok, result} | {:error, term}
analyze_evolution_opportunities(opts \\ []) :: {:ok, analysis}
rollback(n \\ 1) :: {:ok, result} | {:error, term}
status() :: map
checkpoint(name \\ nil) :: {:ok, id}
restore(checkpoint_id) :: :ok | {:error, term}
```

---

## Appendix A: Test Coverage

### Test Files (33+)

| Category | Files |
|----------|-------|
| **Graph** | dag_test.exs, dag_property_test.exs |
| **Cache** | store_test.exs, hasher_test.exs, hasher_property_test.exs, computational_cache_test.exs, computational_cache_property_test.exs, computational_cache_benchmark_test.exs |
| **Pipeline** | producer_test.exs, processor_test.exs, pipeline_property_test.exs, circuit_breaker_test.exs, backpressure_test.exs |
| **Flow** | stage_test.exs |
| **Broadway** | pipeline_test.exs |
| **Meta** | pipeline_dsl_test.exs, stage_builder_test.exs |
| **Dependency Graph** | affected_engine_test.exs, git_integration_test.exs, affected_engine_property_test.exs, dependency_graph_benchmark_test.exs, analyzer_test.exs, flow_integration_test.exs |
| **Sync** | vector_clock_test.exs, vector_clock_property_test.exs, crdt_test.exs, crdt_property_test.exs, stream_producer_test.exs, sync_benchmark_test.exs |
| **Evolution** | orchestrator_test.exs, strategy_property_test.exs, evolution_benchmark_test.exs |
| **Affected** | detector_test.exs |

### Running Tests

```bash
cd apps/prismatic_mycelial_nx

# All tests
mix test

# With coverage
mix test --cover

# Property tests
mix test.property

# Unit tests only
mix test.unit

# Integration tests
mix test.all

# Benchmarks
mix benchmark
mix benchmark.ci
```

---

## Appendix B: Telemetry Events

```elixir
# Cache events
[:prismatic_mycelial_nx, :cache, :get, :start | :stop | :exception]
[:prismatic_mycelial_nx, :cache, :put, :start | :stop | :exception]
[:prismatic_mycelial_nx, :computational_cache, :memoize, :hit | :miss]
[:prismatic_mycelial_nx, :computational_cache, :invalidate, :start | :stop]

# Graph events
[:prismatic_mycelial_nx, :graph, :add_node]
[:prismatic_mycelial_nx, :graph, :topological_sort]
[:prismatic_mycelial_nx, :graph, :affected_analysis]

# Sync events
[:prismatic_mycelial_nx, :sync, :propagate]
[:prismatic_mycelial_nx, :sync, :merge]
[:prismatic_mycelial_nx, :sync, :conflict]
[:prismatic_mycelial_nx, :consensus, :propose]
[:prismatic_mycelial_nx, :consensus, :committed]

# Evolution events
[:prismatic_mycelial_nx, :evolution, :started]
[:prismatic_mycelial_nx, :evolution, :completed]
[:prismatic_mycelial_nx, :evolution, :rollback]
[:prismatic_mycelial_nx, :evolution, :checkpoint]
```

---

## Appendix C: Glossary

| Term | Definition |
|------|------------|
| **Affected Analysis** | Finding all nodes impacted by changes to a set of nodes |
| **CRDT** | Conflict-free Replicated Data Type |
| **DAG** | Directed Acyclic Graph |
| **GenStage** | Elixir library for producer-consumer pipelines |
| **Knowledge State** | Versioned data with causality tracking |
| **Memoization** | Caching function results based on inputs |
| **NX-Inspired** | Patterns from the Numerical Elixir library |
| **Raft** | Distributed consensus algorithm |
| **Topological Sort** | Ordering of DAG nodes respecting dependencies |
| **Trinity Gate** | Three-layer validation (structural, logical, formal) |
| **Vector Clock** | Causality tracking mechanism for distributed systems |

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-26
**Author**: Strategic Command / Quebec Squad
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
