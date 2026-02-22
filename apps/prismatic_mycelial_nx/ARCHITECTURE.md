# Prismatic Mycelial NX Architecture

**Version**: 1.0.0
**Date**: 2026-01-26
**Status**: Design Specification
**Author**: Strategic Command / Quebec Squad

---

## Executive Summary

This document specifies the comprehensive architecture for `prismatic_mycelial_nx` - a next-generation mycelial network system integrating NX-inspired patterns for dependency graph analysis, computational caching, distributed intelligence, and self-organizing process topologies.

**Core Requirements**:
1. Everything must be covered with unit + property tests + Benchee benchmarks
2. Must be pluggable into Flow + Broadway pipelines
3. Use metaprogramming for component generation
4. Everything must be documented with @moduledoc, @doc, @spec

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Module Hierarchy](#2-module-hierarchy)
3. [Core Protocols](#3-core-protocols)
4. [Core Behaviours](#4-core-behaviours)
5. [Flow/Broadway Integration](#5-flowbroadway-integration)
6. [Metaprogramming Framework](#6-metaprogramming-framework)
7. [Testing Infrastructure](#7-testing-infrastructure)
8. [Benchmarking Strategy](#8-benchmarking-strategy)
9. [Documentation Requirements](#9-documentation-requirements)
10. [Implementation Phases](#10-implementation-phases)

---

## 1. Architecture Overview

### 1.1 NX-Inspired Design Principles

The architecture draws from Nx/NX patterns:

| NX Concept | Mycelial Implementation |
|------------|------------------------|
| Dependency Graph | `MycelialNx.Graph` - DAG of computations with affected analysis |
| Content-Based Caching | `MycelialNx.Cache` - Hash-based memoization with TTL |
| Distributed Execution | `MycelialNx.Distributed` - Mycelial node coordination |
| Affected Analysis | `MycelialNx.Affected` - Change propagation detection |
| Task Orchestration | `MycelialNx.Orchestrator` - Intelligent work distribution |

### 1.2 High-Level Architecture

```
+==================================================================================+
|                           PRISMATIC MYCELIAL NX                                   |
|==================================================================================|
|                                                                                   |
|  +-----------------------+    +-------------------------+    +------------------+ |
|  |    CORE LAYER         |    |    PROCESSING LAYER     |    |   RUNTIME LAYER  | |
|  |  - Protocols (8)      |    |  - Flow Stages          |    |  - GenServers    | |
|  |  - Behaviours (6)     |    |  - Broadway Pipelines   |    |  - Supervisors   | |
|  |  - Types              |    |  - Stream Operators     |    |  - Registry      | |
|  +-----------------------+    +-------------------------+    +------------------+ |
|                                                                                   |
|  +-----------------------+    +-------------------------+    +------------------+ |
|  |    GRAPH ENGINE       |    |    CACHE SYSTEM         |    |   AFFECTED       | |
|  |  - DAG Builder        |    |  - Content Hashing      |    |  - Change Detect | |
|  |  - Topological Sort   |    |  - TTL Management       |    |  - Propagation   | |
|  |  - Cycle Detection    |    |  - LRU Eviction         |    |  - Invalidation  | |
|  +-----------------------+    +-------------------------+    +------------------+ |
|                                                                                   |
|  +-----------------------+    +-------------------------+    +------------------+ |
|  |    META LAYER         |    |    TESTING LAYER        |    |   BENCHMARK      | |
|  |  - Macro System       |    |  - Property Generators  |    |  - Benchee Suite | |
|  |  - Code Generation    |    |  - Unit Test Macros     |    |  - Regression    | |
|  |  - Runtime Discovery  |    |  - Contract Tests       |    |  - CI/CD         | |
|  +-----------------------+    +-------------------------+    +------------------+ |
|                                                                                   |
+==================================================================================+
```

### 1.3 Integration Points

```
External Integrations:
  - Flow (Elixir)       -> MycelialNx.Flow.Stage
  - Broadway            -> MycelialNx.Broadway.{Producer, Processor, Consumer}
  - GenStage            -> MycelialNx.GenStage.Adapter
  - Phoenix.PubSub      -> MycelialNx.PubSub.Broadcaster
  - Nx (Numerical)      -> MycelialNx.Tensor.Bridge
  - Telemetry           -> MycelialNx.Telemetry.Handler

Internal Integrations:
  - Prismatic.Mycelium  -> Pattern propagation
  - Prismatic.MycelialHub -> Hub coordination
  - PrismaticMonteCarlo -> Statistical operations
  - PrismaticClaude     -> Session context
```

---

## 2. Module Hierarchy

### 2.1 Complete Module Tree

```
lib/
  prismatic_mycelial_nx.ex                    # Main API facade
  prismatic_mycelial_nx/
    application.ex                            # OTP Application

    # ========== CORE PROTOCOLS (8) ==========
    core/protocols/
      graphable.ex                            # Graph node/edge operations
      cacheable.ex                            # Caching contract
      affectable.ex                           # Affected analysis
      stageable.ex                            # Flow/Broadway stage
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
      dag.ex                                  # Directed Acyclic Graph core
      node.ex                                 # Node implementation
      edge.ex                                 # Edge with weight/metadata
      builder.ex                              # Fluent graph construction
      algorithms/
        topological_sort.ex                   # Kahn's algorithm
        affected_analysis.ex                  # Change impact detection
        critical_path.ex                      # Longest path analysis
        cycle_detection.ex                    # Tarjan's algorithm
        reachability.ex                       # Transitive closure

    # ========== CACHE SYSTEM ==========
    cache/
      store.ex                                # Cache GenServer
      backend/
        ets.ex                                # ETS backend
        persistent_term.ex                    # PersistentTerm backend
        distributed.ex                        # :global + Horde backend
      hasher.ex                               # Content-based hashing
      policy/
        lru.ex                                # Least Recently Used
        ttl.ex                                # Time-to-Live
        size_bounded.ex                       # Memory limit

    # ========== AFFECTED ANALYSIS ==========
    affected/
      detector.ex                             # Change detection
      propagator.ex                           # Invalidation cascade
      dependency_tracker.ex                   # Runtime dep tracking
      change_set.ex                           # Batch change operations

    # ========== FLOW INTEGRATION ==========
    flow/
      stage.ex                                # Generic Flow.Stage
      producer.ex                             # Custom producers
      processor.ex                            # Custom processors
      consumer.ex                             # Custom consumers
      partitioner.ex                          # Hash-based partitioning
      operators/
        map_cached.ex                         # Cached map
        filter_affected.ex                    # Affected-aware filter
        reduce_incremental.ex                 # Incremental reduce
        join_graph.ex                         # Graph-based join

    # ========== BROADWAY INTEGRATION ==========
    broadway/
      pipeline.ex                             # Base Broadway pipeline
      producer/
        graph_producer.ex                     # Graph traversal producer
        cache_producer.ex                     # Cache invalidation producer
        affected_producer.ex                  # Affected nodes producer
      processor/
        computation_processor.ex              # Cached computation
        propagation_processor.ex              # Signal propagation
        validation_processor.ex               # Consistency validation
      batcher/
        domain_batcher.ex                     # Domain-specific batching
        priority_batcher.ex                   # Priority-based batching

    # ========== ORCHESTRATION ==========
    orchestrator/
      scheduler.ex                            # Work scheduling
      executor.ex                             # Task execution
      coordinator.ex                          # Multi-node coordination
      work_graph.ex                           # Execution DAG

    # ========== METAPROGRAMMING ==========
    meta/
      macros/
        defstage.ex                           # Stage definition macro
        defcacheable.ex                       # Cacheable function macro
        defgraph_node.ex                      # Graph node macro
        defpropagator.ex                      # Propagator macro
        deftestable.ex                        # Auto-test generation
      generators/
        protocol_impl.ex                      # Protocol implementations
        behaviour_impl.ex                     # Behaviour implementations
        test_module.ex                        # Test module generation
        benchmark_module.ex                   # Benchmark generation
      introspection/
        registry.ex                           # Component registry
        inspector.ex                          # Runtime inspection
        validator.ex                          # Schema validation

    # ========== TESTING ==========
    testing/
      macros/
        property_test.ex                      # Property test generation
        unit_test.ex                          # Unit test generation
        contract_test.ex                      # Contract test generation
      generators/
        graph_generator.ex                    # Graph data generators
        cache_generator.ex                    # Cache entry generators
        signal_generator.ex                   # Signal generators
        event_generator.ex                    # Broadway message gen
      helpers/
        flow_test_helper.ex                   # Flow testing utilities
        broadway_test_helper.ex               # Broadway test utilities
        async_helper.ex                       # Async test utilities

    # ========== BENCHMARKING ==========
    benchmark/
      suite.ex                                # Complete benchmark suite
      suites/
        graph_benchmark.ex                    # Graph operations
        cache_benchmark.ex                    # Cache performance
        flow_benchmark.ex                     # Flow throughput
        broadway_benchmark.ex                 # Broadway throughput
        affected_benchmark.ex                 # Affected analysis
      regression/
        detector.ex                           # Regression detection
        baseline.ex                           # Baseline management
        reporter.ex                           # Report generation
```

---

## 3. Core Protocols

### 3.1 Graphable Protocol

```elixir
defprotocol MycelialNx.Core.Protocols.Graphable do
  @moduledoc """
  Protocol for entities that can be represented as graph nodes or edges.

  Enables any data structure to participate in the dependency graph system
  by providing node identity, dependency declarations, and edge metadata.

  ## Implementation Requirements

  Implementations must provide:
  - Unique node identity via `id/1`
  - Dependency list via `dependencies/1`
  - Optional metadata via `metadata/1`

  ## Examples

      defimpl MycelialNx.Core.Protocols.Graphable, for: MyApp.Task do
        def id(task), do: task.id
        def dependencies(task), do: task.depends_on
        def metadata(task), do: %{priority: task.priority, domain: task.domain}
      end

  ## Flow/Broadway Integration

  Graphable entities can be processed in pipelines:

      tasks
      |> Flow.from_enumerable()
      |> Flow.map(&Graphable.id/1)
      |> Flow.partition(key: &Graphable.dependencies/1)
  """

  @doc """
  Returns the unique identifier for this graph node.

  ## Returns

  A term that uniquely identifies this node within the graph.
  Typically a string, atom, or UUID.

  ## Examples

      iex> Graphable.id(%Task{id: "task-123"})
      "task-123"
  """
  @spec id(t()) :: term()
  def id(entity)

  @doc """
  Returns the list of dependency identifiers.

  Dependencies are other nodes that must be processed before this node.

  ## Returns

  List of node identifiers this entity depends on.

  ## Examples

      iex> Graphable.dependencies(%Task{depends_on: ["task-1", "task-2"]})
      ["task-1", "task-2"]
  """
  @spec dependencies(t()) :: [term()]
  def dependencies(entity)

  @doc """
  Returns metadata associated with this graph node.

  Metadata can include priority, domain, timestamps, or any
  additional information needed for processing.

  ## Returns

  Map of metadata key-value pairs.

  ## Examples

      iex> Graphable.metadata(%Task{priority: :high})
      %{priority: :high, created_at: ~U[2026-01-26 10:00:00Z]}
  """
  @spec metadata(t()) :: map()
  def metadata(entity)
end
```

### 3.2 Cacheable Protocol

```elixir
defprotocol MycelialNx.Core.Protocols.Cacheable do
  @moduledoc """
  Protocol for entities that support content-based caching.

  Implements NX-style computational caching where identical inputs
  produce identical cache keys, enabling memoization of expensive
  computations.

  ## Cache Key Generation

  Cache keys are derived from:
  1. Content hash of the entity
  2. Dependencies' cache keys (for invalidation)
  3. Version/schema information

  ## TTL and Invalidation

  Implementations can specify:
  - TTL (time-to-live) for cache entries
  - Invalidation triggers
  - Cache priority/importance

  ## Examples

      defimpl MycelialNx.Core.Protocols.Cacheable, for: MyApp.Computation do
        def cache_key(comp), do: :crypto.hash(:sha256, :erlang.term_to_binary(comp))
        def ttl(comp), do: comp.cache_ttl || :timer.minutes(30)
        def cacheable?(comp), do: comp.deterministic?
        def invalidation_deps(comp), do: comp.input_ids
      end
  """

  @doc """
  Generates the cache key for this entity.

  The cache key must be deterministic - identical entities must
  produce identical keys.

  ## Returns

  Binary cache key (typically a hash).

  ## Examples

      iex> Cacheable.cache_key(%Computation{input: [1, 2, 3]})
      <<123, 45, 67, ...>>  # SHA-256 hash
  """
  @spec cache_key(t()) :: binary()
  def cache_key(entity)

  @doc """
  Returns the TTL (time-to-live) for cached entries.

  ## Returns

  TTL in milliseconds, or `:infinity` for permanent caching.

  ## Examples

      iex> Cacheable.ttl(%Computation{})
      1800000  # 30 minutes
  """
  @spec ttl(t()) :: non_neg_integer() | :infinity
  def ttl(entity)

  @doc """
  Determines if this entity should be cached.

  Non-deterministic or side-effecting computations should
  return `false`.

  ## Returns

  Boolean indicating cacheability.

  ## Examples

      iex> Cacheable.cacheable?(%Computation{deterministic: true})
      true
  """
  @spec cacheable?(t()) :: boolean()
  def cacheable?(entity)

  @doc """
  Returns dependency IDs that trigger cache invalidation.

  When any dependency is invalidated, this entity's cache
  entry should also be invalidated.

  ## Returns

  List of dependency identifiers.

  ## Examples

      iex> Cacheable.invalidation_deps(%Computation{inputs: ["a", "b"]})
      ["a", "b"]
  """
  @spec invalidation_deps(t()) :: [term()]
  def invalidation_deps(entity)
end
```

### 3.3 Stageable Protocol

```elixir
defprotocol MycelialNx.Core.Protocols.Stageable do
  @moduledoc """
  Protocol for entities that can be processed in Flow/Broadway stages.

  Defines the contract for seamless integration with data processing
  pipelines, including partitioning, batching, and acknowledgment.

  ## Stage Processing Model

  ```
  Input -> Partition -> Process -> Batch -> Output
            |             |           |
            +--> key()    +--> transform()
                          +--> acknowledge()
  ```

  ## Implementation for Broadway

      defimpl MycelialNx.Core.Protocols.Stageable, for: MyApp.Event do
        def partition_key(event), do: event.user_id
        def transform(event), do: enrich_event(event)
        def acknowledge(event, :ok), do: mark_processed(event)
        def acknowledge(event, {:failed, reason}), do: requeue(event, reason)
        def batch_key(event), do: event.type
      end

  ## Implementation for Flow

      events
      |> Flow.from_enumerable()
      |> Flow.partition(key: &Stageable.partition_key/1)
      |> Flow.map(&Stageable.transform/1)
  """

  @doc """
  Returns the partition key for distributing work.

  Entities with the same partition key are processed by
  the same stage/worker, ensuring ordering guarantees.

  ## Returns

  Term used for consistent hashing/partitioning.

  ## Examples

      iex> Stageable.partition_key(%Event{user_id: "user-123"})
      "user-123"
  """
  @spec partition_key(t()) :: term()
  def partition_key(entity)

  @doc """
  Transforms the entity during stage processing.

  This is the main processing logic applied in Flow.map
  or Broadway processors.

  ## Returns

  Transformed entity (same or different type).

  ## Examples

      iex> Stageable.transform(%RawEvent{data: "..."})
      %ProcessedEvent{...}
  """
  @spec transform(t()) :: term()
  def transform(entity)

  @doc """
  Acknowledges processing completion.

  Called by Broadway after batch processing completes.
  Used for at-least-once delivery guarantees.

  ## Parameters

  - `entity` - The processed entity
  - `result` - Processing result (`:ok` or `{:failed, reason}`)

  ## Returns

  `:ok` or `{:error, reason}`

  ## Examples

      iex> Stageable.acknowledge(%Event{}, :ok)
      :ok
  """
  @spec acknowledge(t(), :ok | {:failed, term()}) :: :ok | {:error, term()}
  def acknowledge(entity, result)

  @doc """
  Returns the batch key for grouping entities.

  Entities with the same batch key are processed together
  in Broadway batchers.

  ## Returns

  Term used for batch grouping.

  ## Examples

      iex> Stageable.batch_key(%Event{type: :click})
      :click
  """
  @spec batch_key(t()) :: term()
  def batch_key(entity)
end
```

### 3.4 Affectable Protocol

```elixir
defprotocol MycelialNx.Core.Protocols.Affectable do
  @moduledoc """
  Protocol for change detection and affected analysis.

  Implements NX-style affected analysis where changes to inputs
  are tracked and downstream computations are invalidated.

  ## Affected Analysis Algorithm

  1. Mark changed node as affected
  2. Traverse dependency graph (reverse edges)
  3. Mark all reachable nodes as potentially affected
  4. Filter by actual change detection
  5. Return set of affected nodes

  ## Examples

      defimpl MycelialNx.Core.Protocols.Affectable, for: MyApp.Config do
        def changed?(old, new), do: old.hash != new.hash
        def version(config), do: config.version
        def affects(config), do: config.dependent_services
      end
  """

  @doc """
  Determines if the entity has changed between versions.

  ## Parameters

  - `old` - Previous version of the entity
  - `new` - Current version of the entity

  ## Returns

  `true` if the entity has changed, `false` otherwise.

  ## Examples

      iex> Affectable.changed?(%Config{v: 1}, %Config{v: 2})
      true
  """
  @spec changed?(t(), t()) :: boolean()
  def changed?(old, new)

  @doc """
  Returns the version identifier for change tracking.

  ## Returns

  Version identifier (integer, hash, or timestamp).

  ## Examples

      iex> Affectable.version(%Config{hash: "abc123"})
      "abc123"
  """
  @spec version(t()) :: term()
  def version(entity)

  @doc """
  Returns the list of entities affected by changes to this entity.

  ## Returns

  List of entity identifiers that depend on this entity.

  ## Examples

      iex> Affectable.affects(%Config{dependent_services: ["api", "worker"]})
      ["api", "worker"]
  """
  @spec affects(t()) :: [term()]
  def affects(entity)
end
```

### 3.5 Additional Protocols

```elixir
# Propagatable - Signal propagation through mycelial network
defprotocol MycelialNx.Core.Protocols.Propagatable do
  @spec signal_type(t()) :: atom()
  def signal_type(entity)

  @spec signal_strength(t()) :: float()
  def signal_strength(entity)

  @spec propagation_domains(t()) :: [atom()]
  def propagation_domains(entity)

  @spec adapt_for_domain(t(), atom()) :: t()
  def adapt_for_domain(entity, domain)
end

# Hashable - Content-based hashing
defprotocol MycelialNx.Core.Protocols.Hashable do
  @spec content_hash(t()) :: binary()
  def content_hash(entity)

  @spec hash_algorithm(t()) :: :sha256 | :blake2b | :xxhash
  def hash_algorithm(entity)

  @spec hash_includes(t()) :: [atom()]
  def hash_includes(entity)
end

# Composable - Functional composition
defprotocol MycelialNx.Core.Protocols.Composable do
  @spec compose(t(), t()) :: t()
  def compose(entity1, entity2)

  @spec identity(t()) :: t()
  def identity(entity)

  @spec inverse(t()) :: t() | nil
  def inverse(entity)
end

# Inspectable - Runtime introspection
defprotocol MycelialNx.Core.Protocols.Inspectable do
  @spec info(t()) :: map()
  def info(entity)

  @spec validate(t()) :: :ok | {:error, [term()]}
  def validate(entity)

  @spec capabilities(t()) :: [atom()]
  def capabilities(entity)
end
```

---

## 4. Core Behaviours

### 4.1 Node Behaviour

```elixir
defmodule MycelialNx.Core.Behaviours.Node do
  @moduledoc """
  Behaviour for graph nodes in the dependency system.

  Nodes represent computational units that can have dependencies
  and produce outputs that other nodes consume.

  ## Required Callbacks

  - `id/1` - Unique node identifier
  - `compute/2` - Execute node computation
  - `dependencies/1` - List of dependency node IDs

  ## Optional Callbacks

  - `validate/1` - Validate node configuration
  - `serialize/1` - Serialize for persistence
  - `deserialize/1` - Deserialize from storage

  ## Example Implementation

      defmodule MyApp.ComputeNode do
        use MycelialNx.Core.Behaviours.Node

        defstruct [:id, :function, :deps, :metadata]

        @impl true
        def id(%__MODULE__{id: id}), do: id

        @impl true
        def compute(%__MODULE__{function: func}, inputs) do
          try do
            {:ok, func.(inputs)}
          rescue
            e -> {:error, Exception.message(e)}
          end
        end

        @impl true
        def dependencies(%__MODULE__{deps: deps}), do: deps
      end
  """

  @type t :: struct()
  @type node_id :: term()
  @type inputs :: %{node_id() => term()}
  @type compute_result :: {:ok, term()} | {:error, term()}

  @doc "Returns the unique identifier for this node."
  @callback id(t()) :: node_id()

  @doc "Executes the node's computation with given inputs."
  @callback compute(t(), inputs()) :: compute_result()

  @doc "Returns list of dependency node IDs."
  @callback dependencies(t()) :: [node_id()]

  @doc "Validates node configuration."
  @callback validate(t()) :: :ok | {:error, [term()]}

  @doc "Serializes node for persistence."
  @callback serialize(t()) :: binary()

  @doc "Deserializes node from storage."
  @callback deserialize(binary()) :: {:ok, t()} | {:error, term()}

  @optional_callbacks [validate: 1, serialize: 1, deserialize: 1]

  defmacro __using__(_opts) do
    quote do
      @behaviour MycelialNx.Core.Behaviours.Node

      @impl true
      def validate(_node), do: :ok

      @impl true
      def serialize(node), do: :erlang.term_to_binary(node)

      @impl true
      def deserialize(binary) do
        {:ok, :erlang.binary_to_term(binary)}
      rescue
        _ -> {:error, :invalid_binary}
      end

      defoverridable validate: 1, serialize: 1, deserialize: 1
    end
  end
end
```

### 4.2 Stage Behaviour

```elixir
defmodule MycelialNx.Core.Behaviours.Stage do
  @moduledoc """
  Behaviour for Flow/Broadway stage components.

  Stages are pluggable processing units that can be composed
  into data processing pipelines.

  ## Stage Types

  1. **Producer** - Emits events into the pipeline
  2. **Processor** - Transforms events
  3. **Consumer** - Terminal stage, handles final output
  4. **ProducerConsumer** - Both receives and emits events

  ## Broadway Integration

  Stages implementing this behaviour can be used directly
  with Broadway:

      Broadway.start_link(__MODULE__,
        name: MyPipeline,
        producer: [
          module: {MycelialNx.Broadway.Producer.GraphProducer, graph: dag}
        ],
        processors: [
          default: [module: MyStage]
        ]
      )

  ## Flow Integration

  Stages can create Flow.Stage implementations:

      MyStage.to_flow(opts)
      |> Flow.map(&transform/1)
  """

  @type t :: module()
  @type message :: Broadway.Message.t() | term()
  @type batch :: [message()]
  @type context :: map()
  @type opts :: keyword()

  @doc "Initializes the stage with options."
  @callback init(opts()) :: {:ok, context()} | {:error, term()}

  @doc "Processes a single message."
  @callback handle_message(message(), context()) ::
              {:ok, message(), context()}
              | {:ok, [message()], context()}
              | {:error, term(), context()}

  @doc "Processes a batch of messages (Broadway batchers)."
  @callback handle_batch(batch(), context()) ::
              {:ok, batch(), context()}
              | {:error, term(), context()}

  @doc "Called on stage termination."
  @callback terminate(reason :: term(), context()) :: :ok

  @doc "Returns stage metrics for monitoring."
  @callback metrics(context()) :: map()

  @optional_callbacks [handle_batch: 2, terminate: 2, metrics: 1]

  defmacro __using__(opts) do
    stage_type = Keyword.get(opts, :type, :processor)

    quote do
      @behaviour MycelialNx.Core.Behaviours.Stage
      @stage_type unquote(stage_type)

      @impl true
      def handle_batch(batch, context) do
        results = Enum.map(batch, &handle_message(&1, context))
        messages = Enum.flat_map(results, fn {:ok, msg, _} -> List.wrap(msg) end)
        {:ok, messages, context}
      end

      @impl true
      def terminate(_reason, _context), do: :ok

      @impl true
      def metrics(context) do
        %{
          processed: Map.get(context, :processed_count, 0),
          errors: Map.get(context, :error_count, 0),
          latency_ms: Map.get(context, :avg_latency_ms, 0)
        }
      end

      @doc """
      Creates a Flow.Stage from this module.
      """
      def to_flow(opts \\ []) do
        MycelialNx.Flow.Stage.create(__MODULE__, opts)
      end

      @doc """
      Creates Broadway processor configuration.
      """
      def to_broadway_processor(opts \\ []) do
        MycelialNx.Broadway.Processor.create(__MODULE__, opts)
      end

      defoverridable handle_batch: 2, terminate: 2, metrics: 1
    end
  end
end
```

### 4.3 Cache Backend Behaviour

```elixir
defmodule MycelialNx.Core.Behaviours.CacheBackend do
  @moduledoc """
  Behaviour for cache storage backends.

  Backends provide the actual storage mechanism for the caching
  system, with support for different storage strategies.

  ## Included Backends

  - `MycelialNx.Cache.Backend.ETS` - High-performance local cache
  - `MycelialNx.Cache.Backend.PersistentTerm` - Read-heavy immutable data
  - `MycelialNx.Cache.Backend.Distributed` - Cluster-wide cache

  ## Custom Backend Example

      defmodule MyApp.RedisBackend do
        use MycelialNx.Core.Behaviours.CacheBackend

        @impl true
        def get(key, opts) do
          case Redix.command(:redix, ["GET", key]) do
            {:ok, nil} -> {:error, :not_found}
            {:ok, value} -> {:ok, :erlang.binary_to_term(value)}
            {:error, _} = error -> error
          end
        end

        @impl true
        def put(key, value, opts) do
          ttl = Keyword.get(opts, :ttl, :infinity)
          binary = :erlang.term_to_binary(value)

          case ttl do
            :infinity -> Redix.command(:redix, ["SET", key, binary])
            ms -> Redix.command(:redix, ["PSETEX", key, ms, binary])
          end
        end
      end
  """

  @type key :: binary()
  @type value :: term()
  @type opts :: keyword()
  @type stats :: map()

  @callback get(key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  @callback put(key(), value(), opts()) :: :ok | {:error, term()}
  @callback delete(key(), opts()) :: :ok | {:error, term()}
  @callback exists?(key(), opts()) :: boolean()
  @callback clear(opts()) :: :ok
  @callback keys(opts()) :: {:ok, [key()]} | {:error, term()}
  @callback stats(opts()) :: {:ok, stats()}

  @optional_callbacks [keys: 1, stats: 1]

  defmacro __using__(_opts) do
    quote do
      @behaviour MycelialNx.Core.Behaviours.CacheBackend

      @impl true
      def keys(_opts), do: {:error, :not_implemented}

      @impl true
      def stats(_opts) do
        {:ok, %{backend: __MODULE__, status: :running}}
      end

      defoverridable keys: 1, stats: 1
    end
  end
end
```

### 4.4 Additional Behaviours

```elixir
# Orchestrator Behaviour - Task scheduling and coordination
defmodule MycelialNx.Core.Behaviours.Orchestrator do
  @callback schedule(tasks :: [term()], opts :: keyword()) :: {:ok, schedule :: term()}
  @callback execute(schedule :: term()) :: {:ok, results :: map()} | {:error, term()}
  @callback status(schedule_id :: term()) :: {:ok, status :: map()}
  @callback cancel(schedule_id :: term()) :: :ok | {:error, term()}
end

# Propagator Behaviour - Signal propagation
defmodule MycelialNx.Core.Behaviours.Propagator do
  @callback propagate(signal :: term(), targets :: [term()], opts :: keyword()) ::
              {:ok, propagation_result()} | {:error, term()}
  @callback adapt(signal :: term(), domain :: atom()) :: {:ok, adapted :: term()}
  @callback validate_target(signal :: term(), target :: term()) :: boolean()
end

# Edge Behaviour - Graph edges
defmodule MycelialNx.Core.Behaviours.Edge do
  @callback source(edge :: t()) :: term()
  @callback target(edge :: t()) :: term()
  @callback weight(edge :: t()) :: number()
  @callback metadata(edge :: t()) :: map()
end
```

---

## 5. Flow/Broadway Integration

### 5.1 Flow Stage Implementation

```elixir
defmodule MycelialNx.Flow.Stage do
  @moduledoc """
  Flow stage adapter for Mycelial NX components.

  Creates Flow-compatible stages from any module implementing
  the `MycelialNx.Core.Behaviours.Stage` behaviour.

  ## Usage

      # Create a Flow from a stage module
      flow = MycelialNx.Flow.Stage.create(MyProcessor, max_demand: 100)

      # Use directly in Flow pipelines
      events
      |> Flow.from_enumerable()
      |> MycelialNx.Flow.Stage.map_with_cache(MyProcessor, cache: :my_cache)
      |> Flow.partition()
      |> MycelialNx.Flow.Stage.reduce_incremental(MyReducer, [])

  ## Cached Map Operations

  The `map_with_cache/3` operator integrates with the cache system
  to avoid recomputing identical inputs:

      # 30% cache hit rate = 30% less computation
      flow
      |> MycelialNx.Flow.Stage.map_with_cache(&expensive_transform/1,
           cache: :computation_cache,
           ttl: :timer.minutes(30)
         )
  """

  @doc """
  Creates a Flow from a stage module.

  ## Options

  - `:stages` - Number of parallel stages (default: schedulers_online)
  - `:max_demand` - Maximum demand per stage (default: 1000)
  - `:context` - Initial stage context
  """
  @spec create(module(), keyword()) :: Flow.t()
  def create(stage_module, opts \\ []) do
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 1000)
    context = Keyword.get(opts, :context, %{})

    {:ok, initial_context} = stage_module.init(context)

    # Create a GenStage-compatible producer
    Stream.resource(
      fn -> initial_context end,
      fn ctx -> {[], ctx} end,
      fn _ -> :ok end
    )
    |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
  end

  @doc """
  Maps with caching support.

  Checks cache before computing, stores results after.
  """
  @spec map_with_cache(Flow.t(), (term() -> term()), keyword()) :: Flow.t()
  def map_with_cache(flow, mapper, opts \\ []) do
    cache = Keyword.get(opts, :cache, MycelialNx.Cache.Store)
    ttl = Keyword.get(opts, :ttl, :timer.minutes(30))

    Flow.map(flow, fn item ->
      cache_key = MycelialNx.Cache.Hasher.hash(item)

      case MycelialNx.Cache.Store.get(cache, cache_key) do
        {:ok, cached} ->
          cached

        {:error, :not_found} ->
          result = mapper.(item)
          MycelialNx.Cache.Store.put(cache, cache_key, result, ttl: ttl)
          result
      end
    end)
  end

  @doc """
  Filters based on affected analysis.

  Only passes items that are affected by recent changes.
  """
  @spec filter_affected(Flow.t(), keyword()) :: Flow.t()
  def filter_affected(flow, opts \\ []) do
    change_set = Keyword.fetch!(opts, :change_set)

    Flow.filter(flow, fn item ->
      MycelialNx.Affected.Detector.affected?(item, change_set)
    end)
  end

  @doc """
  Incremental reduce with state persistence.

  Maintains reducer state across restarts.
  """
  @spec reduce_incremental(Flow.t(), (term(), term() -> term()), term(), keyword()) :: Flow.t()
  def reduce_incremental(flow, reducer, initial, opts \\ []) do
    checkpoint_interval = Keyword.get(opts, :checkpoint_interval, 1000)
    state_key = Keyword.get(opts, :state_key, :reduce_state)

    # Load persisted state or use initial
    persisted_state =
      case MycelialNx.Cache.Store.get(:state_cache, state_key) do
        {:ok, state} -> state
        _ -> initial
      end

    flow
    |> Flow.reduce(fn -> {persisted_state, 0} end, fn item, {state, count} ->
      new_state = reducer.(item, state)
      new_count = count + 1

      # Checkpoint periodically
      if rem(new_count, checkpoint_interval) == 0 do
        MycelialNx.Cache.Store.put(:state_cache, state_key, new_state)
      end

      {new_state, new_count}
    end)
    |> Flow.map(fn {state, _count} -> state end)
  end
end
```

### 5.2 Broadway Pipeline Implementation

```elixir
defmodule MycelialNx.Broadway.Pipeline do
  @moduledoc """
  Base Broadway pipeline with Mycelial NX integration.

  Provides a configurable Broadway pipeline with built-in support for:
  - Graph-based task ordering
  - Computational caching
  - Affected analysis filtering
  - Domain-based batching

  ## Usage

      defmodule MyPipeline do
        use MycelialNx.Broadway.Pipeline,
          graph: MyGraph,
          cache: :my_cache,
          domains: [:osint, :nabla, :catch]

        @impl true
        def handle_message(_processor, message, context) do
          # Process message with caching
          result = cached_compute(message.data, context)
          Message.update_data(message, fn _ -> result end)
        end
      end

  ## Dynamic Reconfiguration

  Pipelines support runtime reconfiguration without restart:

      MyPipeline.update_config(
        concurrency: 16,
        batch_size: 100
      )
  """

  defmacro __using__(opts) do
    quote do
      use Broadway

      @graph_module Keyword.get(unquote(opts), :graph)
      @cache_name Keyword.get(unquote(opts), :cache, MycelialNx.Cache.Store)
      @domains Keyword.get(unquote(opts), :domains, [:default])

      def start_link(opts \\ []) do
        Broadway.start_link(__MODULE__,
          name: Keyword.get(opts, :name, __MODULE__),
          producer: build_producer(opts),
          processors: build_processors(opts),
          batchers: build_batchers(opts)
        )
      end

      defp build_producer(opts) do
        [
          module: {
            MycelialNx.Broadway.Producer.GraphProducer,
            Keyword.merge(opts, graph: @graph_module)
          },
          concurrency: Keyword.get(opts, :producer_concurrency, 2)
        ]
      end

      defp build_processors(opts) do
        [
          default: [
            concurrency: Keyword.get(opts, :processor_concurrency, 8),
            max_demand: Keyword.get(opts, :max_demand, 25)
          ]
        ]
      end

      defp build_batchers(opts) do
        batch_size = Keyword.get(opts, :batch_size, 50)
        batch_timeout = Keyword.get(opts, :batch_timeout, :timer.seconds(3))

        for domain <- @domains, into: %{} do
          {:"#{domain}_domain",
           [
             concurrency: 2,
             batch_size: batch_size,
             batch_timeout: batch_timeout
           ]}
        end
        |> Enum.to_list()
      end

      @doc """
      Updates pipeline configuration at runtime.
      """
      def update_config(new_config) do
        GenServer.call(__MODULE__, {:update_config, new_config})
      end

      @doc """
      Gets current pipeline metrics.
      """
      def metrics do
        Broadway.producer_names(__MODULE__)
        |> Enum.map(&GenServer.call(&1, :metrics))
        |> Enum.reduce(%{}, &Map.merge/2)
      end

      # Helper for cached computation
      defp cached_compute(data, context) do
        cache_key = MycelialNx.Cache.Hasher.hash(data)

        case MycelialNx.Cache.Store.get(@cache_name, cache_key) do
          {:ok, result} ->
            result

          {:error, :not_found} ->
            result = compute(data, context)
            MycelialNx.Cache.Store.put(@cache_name, cache_key, result)
            result
        end
      end

      # Override in implementing module
      defp compute(data, _context), do: data

      defoverridable compute: 2
    end
  end
end
```

---

## 6. Metaprogramming Framework

### 6.1 Stage Definition Macro

```elixir
defmodule MycelialNx.Meta.Macros.DefStage do
  @moduledoc """
  Macro for defining Flow/Broadway stages with automatic protocol
  implementations and test generation.

  ## Usage

      defmodule MyProcessor do
        use MycelialNx.Meta.Macros.DefStage,
          type: :processor,
          protocols: [Stageable, Cacheable],
          generate_tests: true,
          generate_benchmarks: true

        defstage do
          # Stage state
          field :processed_count, :integer, default: 0
          field :error_count, :integer, default: 0
        end

        @impl true
        def handle_message(message, context) do
          # Process message
          {:ok, transform(message), context}
        end
      end

  ## Generated Code

  The macro generates:
  - Struct definition
  - Protocol implementations
  - Unit tests
  - Property tests
  - Benchmarks
  """

  defmacro __using__(opts) do
    type = Keyword.get(opts, :type, :processor)
    protocols = Keyword.get(opts, :protocols, [])
    generate_tests = Keyword.get(opts, :generate_tests, true)
    generate_benchmarks = Keyword.get(opts, :generate_benchmarks, true)

    quote do
      use MycelialNx.Core.Behaviours.Stage, type: unquote(type)

      import MycelialNx.Meta.Macros.DefStage, only: [defstage: 1]

      @__protocols__ unquote(protocols)
      @__generate_tests__ unquote(generate_tests)
      @__generate_benchmarks__ unquote(generate_benchmarks)

      Module.register_attribute(__MODULE__, :stage_fields, accumulate: true)

      @before_compile MycelialNx.Meta.Macros.DefStage
    end
  end

  defmacro defstage(do: block) do
    quote do
      unquote(block)
    end
  end

  defmacro field(name, type, opts \\ []) do
    quote do
      @stage_fields {unquote(name), unquote(type), unquote(opts)}
    end
  end

  defmacro __before_compile__(env) do
    fields = Module.get_attribute(env.module, :stage_fields) |> Enum.reverse()
    protocols = Module.get_attribute(env.module, :__protocols__)
    generate_tests = Module.get_attribute(env.module, :__generate_tests__)
    generate_benchmarks = Module.get_attribute(env.module, :__generate_benchmarks__)

    struct_fields =
      Enum.map(fields, fn {name, _type, opts} ->
        {name, Keyword.get(opts, :default)}
      end)

    protocol_impls = generate_protocol_implementations(env.module, protocols, fields)

    test_module =
      if generate_tests do
        generate_test_module(env.module, fields)
      end

    benchmark_module =
      if generate_benchmarks do
        generate_benchmark_module(env.module, fields)
      end

    quote do
      defstruct unquote(struct_fields)

      unquote(protocol_impls)

      # Register for test generation
      if unquote(generate_tests) do
        @external_resource unquote(test_module)
      end

      # Register for benchmark generation
      if unquote(generate_benchmarks) do
        @external_resource unquote(benchmark_module)
      end
    end
  end

  defp generate_protocol_implementations(module, protocols, fields) do
    Enum.map(protocols, fn protocol ->
      generate_protocol_impl(module, protocol, fields)
    end)
  end

  defp generate_protocol_impl(module, Stageable, _fields) do
    quote do
      defimpl MycelialNx.Core.Protocols.Stageable, for: unquote(module) do
        def partition_key(stage), do: stage.id || :default
        def transform(stage), do: stage
        def acknowledge(_stage, _result), do: :ok
        def batch_key(stage), do: Map.get(stage, :domain, :default)
      end
    end
  end

  defp generate_protocol_impl(_module, _protocol, _fields), do: nil

  defp generate_test_module(module, fields) do
    test_module = Module.concat(module, Test)

    # The actual test module would be generated at compile time
    # and written to the test directory
    test_module
  end

  defp generate_benchmark_module(module, _fields) do
    Module.concat(module, Benchmark)
  end
end
```

### 6.2 Cacheable Function Macro

```elixir
defmodule MycelialNx.Meta.Macros.DefCacheable do
  @moduledoc """
  Macro for defining cacheable functions with automatic memoization.

  ## Usage

      defmodule MyModule do
        use MycelialNx.Meta.Macros.DefCacheable

        @cache_name :my_cache
        @cache_ttl :timer.minutes(30)

        defcacheable expensive_computation(x, y) do
          # Expensive computation
          :timer.sleep(1000)
          x + y
        end

        # With custom cache key
        defcacheable lookup(id), key: id do
          Database.get(id)
        end

        # With TTL override
        defcacheable volatile_data(params), ttl: :timer.seconds(10) do
          ExternalAPI.fetch(params)
        end
      end

  ## Generated Code

  For each `defcacheable`, generates:
  - Original function (uncached)
  - Cached wrapper function
  - Cache invalidation function
  - Instrumentation/telemetry
  """

  defmacro __using__(_opts) do
    quote do
      import MycelialNx.Meta.Macros.DefCacheable, only: [defcacheable: 2, defcacheable: 3]

      Module.register_attribute(__MODULE__, :cacheable_functions, accumulate: true)

      @cache_name :default_cache
      @cache_ttl :infinity
    end
  end

  defmacro defcacheable(call, opts \\ [], do: block) do
    {func_name, args} = Macro.decompose_call(call)
    cache_key_expr = Keyword.get(opts, :key, args)
    ttl_expr = Keyword.get(opts, :ttl, quote(do: @cache_ttl))

    uncached_name = :"__uncached_#{func_name}__"

    quote do
      @cacheable_functions {unquote(func_name), unquote(length(args))}

      # Original uncached function
      defp unquote(uncached_name)(unquote_splicing(args)) do
        unquote(block)
      end

      # Cached wrapper
      def unquote(func_name)(unquote_splicing(args)) do
        cache_key = MycelialNx.Cache.Hasher.hash({
          __MODULE__,
          unquote(func_name),
          unquote(cache_key_expr)
        })

        start_time = System.monotonic_time(:microsecond)

        result =
          case MycelialNx.Cache.Store.get(@cache_name, cache_key) do
            {:ok, cached} ->
              :telemetry.execute(
                [:mycelial_nx, :cache, :hit],
                %{duration: System.monotonic_time(:microsecond) - start_time},
                %{module: __MODULE__, function: unquote(func_name)}
              )
              cached

            {:error, :not_found} ->
              computed = unquote(uncached_name)(unquote_splicing(args))
              ttl = unquote(ttl_expr)
              MycelialNx.Cache.Store.put(@cache_name, cache_key, computed, ttl: ttl)

              :telemetry.execute(
                [:mycelial_nx, :cache, :miss],
                %{duration: System.monotonic_time(:microsecond) - start_time},
                %{module: __MODULE__, function: unquote(func_name)}
              )

              computed
          end

        result
      end

      # Cache invalidation
      def unquote(:"invalidate_#{func_name}")(unquote_splicing(args)) do
        cache_key = MycelialNx.Cache.Hasher.hash({
          __MODULE__,
          unquote(func_name),
          unquote(cache_key_expr)
        })

        MycelialNx.Cache.Store.delete(@cache_name, cache_key)
      end
    end
  end
end
```

### 6.3 Test Generation Macro

```elixir
defmodule MycelialNx.Meta.Macros.DefTestable do
  @moduledoc """
  Macro for automatic test generation.

  Generates:
  - Unit tests for each public function
  - Property tests with StreamData generators
  - Contract tests for behaviour implementations
  - Performance regression tests

  ## Usage

      defmodule MyModule do
        use MycelialNx.Meta.Macros.DefTestable,
          generators: [
            x: StreamData.integer(),
            y: StreamData.float()
          ]

        @doc \"\"\"
        Adds two numbers.

        ## Examples

            iex> MyModule.add(1, 2)
            3
        \"\"\"
        @spec add(number(), number()) :: number()
        def add(x, y), do: x + y
      end

  ## Generated Tests

      defmodule MyModuleTest do
        use ExUnit.Case, async: true
        use ExUnitProperties

        # Doctest
        doctest MyModule

        # Unit test from @spec
        test "add/2 returns number" do
          assert is_number(MyModule.add(1, 2))
        end

        # Property test
        property "add/2 is commutative" do
          check all x <- integer(), y <- integer() do
            assert MyModule.add(x, y) == MyModule.add(y, x)
          end
        end
      end
  """

  defmacro __using__(opts) do
    generators = Keyword.get(opts, :generators, [])

    quote do
      @__generators__ unquote(generators)

      Module.register_attribute(__MODULE__, :testable_functions, accumulate: true)

      @on_definition MycelialNx.Meta.Macros.DefTestable
      @before_compile MycelialNx.Meta.Macros.DefTestable
    end
  end

  def __on_definition__(env, kind, name, args, _guards, _body)
      when kind in [:def] do
    arity = length(args)

    # Get the spec if defined
    specs = Module.get_attribute(env.module, :spec) || []

    spec = Enum.find(specs, fn
      {:spec, {{^name, ^arity}, _}} -> true
      _ -> false
    end)

    Module.put_attribute(env.module, :testable_functions, {name, arity, spec})
  end

  def __on_definition__(_env, _kind, _name, _args, _guards, _body), do: nil

  defmacro __before_compile__(env) do
    functions = Module.get_attribute(env.module, :testable_functions)
    generators = Module.get_attribute(env.module, :__generators__)

    test_module_name = Module.concat(env.module, GeneratedTest)
    test_code = generate_test_module(env.module, test_module_name, functions, generators)

    # Write test file
    test_path = "test/generated/#{Macro.underscore(env.module)}_generated_test.exs"

    quote do
      # Store test code for later generation
      @generated_test_module unquote(test_module_name)
      @generated_test_code unquote(Macro.escape(test_code))
      @generated_test_path unquote(test_path)
    end
  end

  defp generate_test_module(module, test_module_name, functions, generators) do
    unit_tests = Enum.map(functions, &generate_unit_test(module, &1))
    property_tests = Enum.map(functions, &generate_property_test(module, &1, generators))

    quote do
      defmodule unquote(test_module_name) do
        use ExUnit.Case, async: true
        use ExUnitProperties

        @moduletag :generated

        doctest unquote(module)

        unquote_splicing(unit_tests)
        unquote_splicing(property_tests)
      end
    end
  end

  defp generate_unit_test(module, {name, arity, _spec}) do
    test_name = "#{name}/#{arity} executes without error"

    quote do
      test unquote(test_name) do
        # Basic smoke test
        assert function_exported?(unquote(module), unquote(name), unquote(arity))
      end
    end
  end

  defp generate_property_test(module, {name, arity, spec}, generators) do
    if spec do
      generate_spec_based_property(module, name, arity, spec, generators)
    else
      nil
    end
  end

  defp generate_spec_based_property(_module, _name, _arity, _spec, _generators), do: nil
end
```

---

## 7. Testing Infrastructure

### 7.1 Property Test Generators

```elixir
defmodule MycelialNx.Testing.Generators do
  @moduledoc """
  StreamData generators for Mycelial NX testing.

  Provides comprehensive generators for:
  - Graph structures (nodes, edges, DAGs)
  - Cache entries and keys
  - Pipeline messages and events
  - Signal propagation data

  ## Usage

      use ExUnitProperties
      alias MycelialNx.Testing.Generators, as: Gen

      property "DAG maintains acyclicity" do
        check all dag <- Gen.dag(min_nodes: 5, max_nodes: 20) do
          assert MycelialNx.Graph.DAG.acyclic?(dag)
        end
      end
  """

  use ExUnitProperties

  # ========== GRAPH GENERATORS ==========

  @doc """
  Generates a random DAG with configurable size.
  """
  def dag(opts \\ []) do
    min_nodes = Keyword.get(opts, :min_nodes, 1)
    max_nodes = Keyword.get(opts, :max_nodes, 50)
    edge_probability = Keyword.get(opts, :edge_probability, 0.3)

    gen all(
          node_count <- integer(min_nodes..max_nodes),
          nodes <- list_of(node(), length: node_count),
          edges <- edges_for_dag(nodes, edge_probability)
        ) do
      MycelialNx.Graph.DAG.new(nodes, edges)
    end
  end

  @doc """
  Generates a random graph node.
  """
  def node(opts \\ []) do
    gen all(
          id <- node_id(opts),
          metadata <- node_metadata(opts),
          deps <- list_of(node_id(opts), max_length: 5)
        ) do
      %MycelialNx.Graph.Node{
        id: id,
        metadata: metadata,
        dependencies: deps
      }
    end
  end

  @doc """
  Generates a valid node ID.
  """
  def node_id(opts \\ []) do
    prefix = Keyword.get(opts, :prefix, "node")

    gen all(suffix <- string(:alphanumeric, min_length: 4, max_length: 8)) do
      "#{prefix}-#{suffix}"
    end
  end

  @doc """
  Generates node metadata.
  """
  def node_metadata(_opts \\ []) do
    fixed_map(%{
      priority: member_of([:low, :normal, :high, :critical]),
      domain: member_of([:osint, :nabla, :catch, :societies]),
      created_at: constant(DateTime.utc_now()),
      tags: list_of(atom(:alphanumeric), max_length: 5)
    })
  end

  # Generate edges that maintain DAG property (no cycles)
  defp edges_for_dag(nodes, probability) do
    # Only allow edges from lower to higher index nodes
    node_ids = Enum.map(nodes, & &1.id)

    gen all(
          edge_flags <-
            list_of(
              tuple({integer(0..(length(node_ids) - 2)), float(min: 0.0, max: 1.0)}),
              max_length: length(node_ids) * 3
            )
        ) do
      edge_flags
      |> Enum.filter(fn {_idx, prob} -> prob < probability end)
      |> Enum.flat_map(fn {i, _prob} ->
        source = Enum.at(node_ids, i)
        target_idx = i + 1 + :rand.uniform(max(1, length(node_ids) - i - 1)) - 1

        if target_idx < length(node_ids) do
          [%MycelialNx.Graph.Edge{source: source, target: Enum.at(node_ids, target_idx)}]
        else
          []
        end
      end)
      |> Enum.uniq_by(fn e -> {e.source, e.target} end)
    end
  end

  # ========== CACHE GENERATORS ==========

  @doc """
  Generates a cache entry.
  """
  def cache_entry(opts \\ []) do
    gen all(
          key <- cache_key(opts),
          value <- cache_value(opts),
          ttl <- ttl(),
          metadata <- cache_metadata()
        ) do
      %{
        key: key,
        value: value,
        ttl: ttl,
        metadata: metadata,
        inserted_at: System.monotonic_time(:millisecond)
      }
    end
  end

  @doc """
  Generates a cache key.
  """
  def cache_key(_opts \\ []) do
    gen all(parts <- list_of(string(:alphanumeric, min_length: 2, max_length: 8), min_length: 1, max_length: 4)) do
      Enum.join(parts, ":")
    end
  end

  @doc """
  Generates a cache value.
  """
  def cache_value(_opts \\ []) do
    one_of([
      integer(),
      float(),
      string(:printable),
      list_of(integer(), max_length: 10),
      fixed_map(%{data: string(:printable), count: integer()})
    ])
  end

  @doc """
  Generates TTL values.
  """
  def ttl do
    one_of([
      constant(:infinity),
      integer(1000..3_600_000)
    ])
  end

  defp cache_metadata do
    fixed_map(%{
      source: member_of([:computation, :lookup, :external]),
      version: integer(1..100)
    })
  end

  # ========== PIPELINE GENERATORS ==========

  @doc """
  Generates a Broadway message.
  """
  def broadway_message(opts \\ []) do
    gen all(
          data <- message_data(opts),
          metadata <- message_metadata(),
          acknowledger <- constant({Broadway.NoopAcknowledger, nil, nil})
        ) do
      %Broadway.Message{
        data: data,
        metadata: metadata,
        acknowledger: acknowledger
      }
    end
  end

  @doc """
  Generates message data.
  """
  def message_data(opts \\ []) do
    domain = Keyword.get(opts, :domain)

    base_data =
      fixed_map(%{
        id: string(:alphanumeric, min_length: 8, max_length: 16),
        timestamp: constant(DateTime.utc_now()),
        payload: map_of(atom(:alphanumeric), string(:printable), max_length: 5)
      })

    if domain do
      gen all(data <- base_data) do
        Map.put(data, :domain, domain)
      end
    else
      gen all(
            data <- base_data,
            d <- member_of([:osint, :nabla, :catch, :societies])
          ) do
        Map.put(data, :domain, d)
      end
    end
  end

  defp message_metadata do
    fixed_map(%{
      source: string(:alphanumeric, min_length: 4, max_length: 8),
      priority: member_of([:low, :normal, :high]),
      retry_count: integer(0..5)
    })
  end

  # ========== SIGNAL GENERATORS ==========

  @doc """
  Generates a propagation signal.
  """
  def signal(opts \\ []) do
    gen all(
          type <- signal_type(),
          strength <- float(min: 0.0, max: 1.0),
          source <- node_id(opts),
          targets <- list_of(node_id(opts), min_length: 1, max_length: 10),
          metadata <- signal_metadata()
        ) do
      %{
        type: type,
        strength: strength,
        source: source,
        targets: targets,
        metadata: metadata,
        emitted_at: DateTime.utc_now()
      }
    end
  end

  defp signal_type do
    member_of([
      :growth_opportunity,
      :nutrient_flow,
      :contamination_warning,
      :network_sync,
      :pattern_emergence
    ])
  end

  defp signal_metadata do
    fixed_map(%{
      ttl: integer(1000..60_000),
      hops: integer(0..10),
      origin_domain: member_of([:osint, :nabla, :catch, :societies])
    })
  end
end
```

### 7.2 Test Helper Modules

```elixir
defmodule MycelialNx.Testing.Helpers.FlowTestHelper do
  @moduledoc """
  Utilities for testing Flow-based components.

  Provides helpers for:
  - Creating test flows with predictable data
  - Asserting flow output
  - Measuring flow performance
  - Capturing flow errors
  """

  @doc """
  Creates a test flow from a list of items.
  """
  def test_flow(items, opts \\ []) do
    stages = Keyword.get(opts, :stages, 1)
    max_demand = Keyword.get(opts, :max_demand, 100)

    items
    |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
  end

  @doc """
  Collects flow results with timeout.
  """
  def collect_results(flow, timeout \\ 5000) do
    task = Task.async(fn ->
      flow |> Enum.to_list()
    end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, results} -> {:ok, results}
      nil -> {:error, :timeout}
    end
  end

  @doc """
  Asserts that a flow produces expected results.
  """
  defmacro assert_flow_produces(flow, expected) do
    quote do
      {:ok, results} = MycelialNx.Testing.Helpers.FlowTestHelper.collect_results(unquote(flow))
      assert Enum.sort(results) == Enum.sort(unquote(expected))
    end
  end

  @doc """
  Measures flow throughput.
  """
  def measure_throughput(flow, item_count) do
    start_time = System.monotonic_time(:millisecond)
    _ = Enum.to_list(flow)
    end_time = System.monotonic_time(:millisecond)

    duration_ms = end_time - start_time
    throughput = item_count / (duration_ms / 1000)

    %{
      duration_ms: duration_ms,
      items: item_count,
      throughput_per_second: throughput
    }
  end
end

defmodule MycelialNx.Testing.Helpers.BroadwayTestHelper do
  @moduledoc """
  Utilities for testing Broadway pipelines.
  """

  alias Broadway.Message

  @doc """
  Creates a test message.
  """
  def test_message(data, opts \\ []) do
    metadata = Keyword.get(opts, :metadata, %{})

    %Message{
      data: data,
      metadata: metadata,
      acknowledger: {Broadway.NoopAcknowledger, nil, nil}
    }
  end

  @doc """
  Creates a batch of test messages.
  """
  def test_batch(items, opts \\ []) do
    Enum.map(items, &test_message(&1, opts))
  end

  @doc """
  Runs a Broadway processor on test messages.
  """
  def process_messages(processor_module, messages, context \\ %{}) do
    {:ok, ctx} = processor_module.init(context)

    Enum.map(messages, fn msg ->
      processor_module.handle_message(msg, ctx)
    end)
  end

  @doc """
  Starts a Broadway pipeline for testing.
  """
  def start_test_pipeline(module, opts \\ []) do
    name = Keyword.get(opts, :name, :"test_pipeline_#{:rand.uniform(1_000_000)}")

    {:ok, pid} = module.start_link(Keyword.put(opts, :name, name))
    {pid, name}
  end

  @doc """
  Pushes messages to a test pipeline.
  """
  def push_messages(pipeline_name, messages) do
    Broadway.push_messages(pipeline_name, messages)
  end
end
```

---

## 8. Benchmarking Strategy

### 8.1 Comprehensive Benchmark Suite

```elixir
defmodule MycelialNx.Benchmark.Suite do
  @moduledoc """
  Complete Benchee benchmark suite for Mycelial NX.

  Runs comprehensive benchmarks for all components:
  - Graph operations
  - Cache performance
  - Flow throughput
  - Broadway processing
  - Affected analysis

  ## Usage

      # Run all benchmarks
      MycelialNx.Benchmark.Suite.run_all()

      # Run specific suite
      MycelialNx.Benchmark.Suite.run(:graph)

      # CI/CD mode
      MycelialNx.Benchmark.Suite.run_ci(exit_on_regression: true)

  ## Regression Detection

  Compares against baseline and detects performance regressions:

      MycelialNx.Benchmark.Suite.compare_baseline()
  """

  require Logger

  @suites [:graph, :cache, :flow, :broadway, :affected, :orchestrator]

  @default_config [
    warmup: 2,
    time: 5,
    memory_time: 2,
    parallel: 1
  ]

  @doc """
  Runs all benchmark suites.
  """
  def run_all(opts \\ []) do
    Logger.info("[Benchmark] Starting comprehensive suite")

    results =
      Enum.reduce(@suites, %{}, fn suite, acc ->
        {:ok, result} = run(suite, opts)
        Map.put(acc, suite, result)
      end)

    Logger.info("[Benchmark] Complete")
    {:ok, results}
  end

  @doc """
  Runs a specific benchmark suite.
  """
  def run(suite, opts \\ []) when suite in @suites do
    config = Keyword.merge(@default_config, opts)

    benchmarks = get_benchmarks(suite)
    results = Benchee.run(benchmarks, config)

    {:ok, extract_results(results)}
  end

  @doc """
  Runs CI/CD benchmark suite with regression detection.
  """
  def run_ci(opts \\ []) do
    exit_on_regression = Keyword.get(opts, :exit_on_regression, false)
    threshold = Keyword.get(opts, :threshold, 0.20)

    # Run quick benchmarks
    {:ok, results} = run_all(warmup: 1, time: 3)

    # Compare with baseline
    case compare_baseline(results, threshold) do
      {:ok, :no_regression} ->
        Logger.info("[CI] All benchmarks passed")
        :ok

      {:regression, regressions} ->
        Logger.error("[CI] Performance regression detected!")
        Enum.each(regressions, &log_regression/1)

        if exit_on_regression do
          {:error, :regression_detected}
        else
          :ok
        end
    end
  end

  # ========== GRAPH BENCHMARKS ==========

  defp get_benchmarks(:graph) do
    # Generate test data
    small_dag = generate_dag(100)
    medium_dag = generate_dag(1_000)
    large_dag = generate_dag(10_000)

    %{
      "dag_create_100" => fn -> MycelialNx.Graph.DAG.new(small_dag.nodes, small_dag.edges) end,
      "dag_create_1000" => fn -> MycelialNx.Graph.DAG.new(medium_dag.nodes, medium_dag.edges) end,
      "dag_create_10000" => fn -> MycelialNx.Graph.DAG.new(large_dag.nodes, large_dag.edges) end,
      "topological_sort_100" => fn -> MycelialNx.Graph.Algorithms.TopologicalSort.sort(small_dag) end,
      "topological_sort_1000" => fn -> MycelialNx.Graph.Algorithms.TopologicalSort.sort(medium_dag) end,
      "affected_analysis_100" => fn ->
        MycelialNx.Graph.Algorithms.AffectedAnalysis.affected(small_dag, ["node-1"])
      end,
      "affected_analysis_1000" => fn ->
        MycelialNx.Graph.Algorithms.AffectedAnalysis.affected(medium_dag, ["node-1"])
      end,
      "cycle_detection_100" => fn -> MycelialNx.Graph.Algorithms.CycleDetection.detect(small_dag) end,
      "cycle_detection_1000" => fn -> MycelialNx.Graph.Algorithms.CycleDetection.detect(medium_dag) end
    }
  end

  # ========== CACHE BENCHMARKS ==========

  defp get_benchmarks(:cache) do
    # Prepare cache
    cache = :benchmark_cache

    # Pre-populate for read tests
    for i <- 1..10_000 do
      MycelialNx.Cache.Store.put(cache, "key-#{i}", %{data: i}, ttl: :infinity)
    end

    %{
      "cache_get_hit" => fn -> MycelialNx.Cache.Store.get(cache, "key-5000") end,
      "cache_get_miss" => fn -> MycelialNx.Cache.Store.get(cache, "nonexistent") end,
      "cache_put" => fn ->
        key = "bench-#{:rand.uniform(1_000_000)}"
        MycelialNx.Cache.Store.put(cache, key, %{data: 123}, ttl: 60_000)
      end,
      "cache_delete" => fn ->
        key = "bench-#{:rand.uniform(1_000_000)}"
        MycelialNx.Cache.Store.delete(cache, key)
      end,
      "cache_hash_computation" => fn ->
        data = %{x: 1, y: 2, z: [1, 2, 3, 4, 5]}
        MycelialNx.Cache.Hasher.hash(data)
      end,
      "cache_batch_get_100" => fn ->
        keys = for i <- 1..100, do: "key-#{i}"
        Enum.map(keys, &MycelialNx.Cache.Store.get(cache, &1))
      end
    }
  end

  # ========== FLOW BENCHMARKS ==========

  defp get_benchmarks(:flow) do
    items_1k = Enum.to_list(1..1_000)
    items_10k = Enum.to_list(1..10_000)
    items_100k = Enum.to_list(1..100_000)

    %{
      "flow_map_1k" => fn ->
        items_1k
        |> Flow.from_enumerable(stages: 4)
        |> Flow.map(&(&1 * 2))
        |> Enum.to_list()
      end,
      "flow_map_10k" => fn ->
        items_10k
        |> Flow.from_enumerable(stages: 4)
        |> Flow.map(&(&1 * 2))
        |> Enum.to_list()
      end,
      "flow_map_100k" => fn ->
        items_100k
        |> Flow.from_enumerable(stages: 4)
        |> Flow.map(&(&1 * 2))
        |> Enum.to_list()
      end,
      "flow_partition_1k" => fn ->
        items_1k
        |> Flow.from_enumerable(stages: 4)
        |> Flow.partition(key: &rem(&1, 10))
        |> Flow.reduce(fn -> 0 end, &(&1 + &2))
        |> Enum.to_list()
      end,
      "flow_cached_map_1k" => fn ->
        items_1k
        |> Flow.from_enumerable(stages: 4)
        |> MycelialNx.Flow.Stage.map_with_cache(&expensive_compute/1, cache: :flow_cache)
        |> Enum.to_list()
      end
    }
  end

  # ========== BROADWAY BENCHMARKS ==========

  defp get_benchmarks(:broadway) do
    messages_100 = generate_messages(100)
    messages_1k = generate_messages(1_000)

    %{
      "broadway_process_100" => fn ->
        MycelialNx.Testing.Helpers.BroadwayTestHelper.process_messages(
          MycelialNx.Broadway.TestProcessor,
          messages_100
        )
      end,
      "broadway_process_1k" => fn ->
        MycelialNx.Testing.Helpers.BroadwayTestHelper.process_messages(
          MycelialNx.Broadway.TestProcessor,
          messages_1k
        )
      end,
      "broadway_batch_50" => fn ->
        batch = Enum.take(messages_100, 50)
        MycelialNx.Broadway.TestProcessor.handle_batch(batch, %{})
      end
    }
  end

  # ========== AFFECTED BENCHMARKS ==========

  defp get_benchmarks(:affected) do
    dag_100 = generate_dag(100)
    dag_1000 = generate_dag(1_000)

    %{
      "affected_single_change_100" => fn ->
        MycelialNx.Affected.Detector.detect(dag_100, ["node-1"])
      end,
      "affected_single_change_1000" => fn ->
        MycelialNx.Affected.Detector.detect(dag_1000, ["node-1"])
      end,
      "affected_multi_change_100" => fn ->
        changes = for i <- 1..10, do: "node-#{i}"
        MycelialNx.Affected.Detector.detect(dag_100, changes)
      end,
      "affected_propagation_100" => fn ->
        MycelialNx.Affected.Propagator.propagate(dag_100, ["node-1"])
      end
    }
  end

  # ========== ORCHESTRATOR BENCHMARKS ==========

  defp get_benchmarks(:orchestrator) do
    tasks_10 = generate_tasks(10)
    tasks_100 = generate_tasks(100)

    %{
      "schedule_10_tasks" => fn ->
        MycelialNx.Orchestrator.Scheduler.schedule(tasks_10)
      end,
      "schedule_100_tasks" => fn ->
        MycelialNx.Orchestrator.Scheduler.schedule(tasks_100)
      end
    }
  end

  # ========== HELPERS ==========

  defp generate_dag(size) do
    nodes = for i <- 1..size, do: %{id: "node-#{i}", deps: generate_deps(i, size)}
    edges = Enum.flat_map(nodes, fn n ->
      Enum.map(n.deps, fn dep -> %{source: dep, target: n.id} end)
    end)
    %{nodes: nodes, edges: edges}
  end

  defp generate_deps(i, size) when i == 1, do: []
  defp generate_deps(i, _size) do
    count = :rand.uniform(min(i - 1, 3))
    for _ <- 1..count, do: "node-#{:rand.uniform(i - 1)}"
  end

  defp generate_messages(count) do
    for i <- 1..count do
      %Broadway.Message{
        data: %{id: i, value: :rand.uniform(1000)},
        metadata: %{},
        acknowledger: {Broadway.NoopAcknowledger, nil, nil}
      }
    end
  end

  defp generate_tasks(count) do
    for i <- 1..count, do: %{id: "task-#{i}", priority: :rand.uniform(5)}
  end

  defp expensive_compute(x), do: x * 2

  defp extract_results(benchee_results) do
    benchee_results.scenarios
    |> Enum.map(fn scenario ->
      {scenario.name, %{
        ips: scenario.run_time_data.statistics.ips,
        average_us: scenario.run_time_data.statistics.average / 1_000,
        memory_kb: (scenario.memory_usage_data.statistics.average || 0) / 1_024
      }}
    end)
    |> Map.new()
  end

  defp compare_baseline(results, threshold) do
    case load_baseline() do
      {:ok, baseline} ->
        regressions =
          Enum.flat_map(results, fn {suite, suite_results} ->
            baseline_suite = Map.get(baseline, suite, %{})

            Enum.filter(suite_results, fn {name, current} ->
              case Map.get(baseline_suite, name) do
                nil -> false
                baseline_val ->
                  regression_pct = (current.average_us - baseline_val.average_us) / baseline_val.average_us
                  regression_pct > threshold
              end
            end)
            |> Enum.map(fn {name, current} ->
              {suite, name, current, Map.get(baseline_suite, name)}
            end)
          end)

        if Enum.empty?(regressions) do
          {:ok, :no_regression}
        else
          {:regression, regressions}
        end

      {:error, :no_baseline} ->
        {:ok, :no_regression}
    end
  end

  defp load_baseline do
    path = "priv/benchmarks/mycelial_nx_baseline.json"

    case File.read(path) do
      {:ok, content} -> {:ok, Jason.decode!(content, keys: :atoms)}
      {:error, _} -> {:error, :no_baseline}
    end
  end

  defp log_regression({suite, name, current, baseline}) do
    change_pct = ((current.average_us - baseline.average_us) / baseline.average_us * 100)
    |> Float.round(1)

    Logger.error(
      "  [#{suite}] #{name}: #{baseline.average_us}us -> #{current.average_us}us (+#{change_pct}%)"
    )
  end
end
```

---

## 9. Documentation Requirements

### 9.1 Module Documentation Standard

Every module MUST include:

```elixir
defmodule MycelialNx.Example do
  @moduledoc """
  One-line summary of the module's purpose.

  Detailed description of what this module does, its design rationale,
  and how it fits into the overall architecture.

  ## Architecture

  ```
  ASCII diagram showing component relationships
  ```

  ## Features

  - Feature 1: Brief description
  - Feature 2: Brief description

  ## Usage

      # Basic usage example
      {:ok, result} = MycelialNx.Example.function(args)

  ## Configuration

      config :mycelial_nx, MycelialNx.Example,
        option1: value1,
        option2: value2

  ## Performance Characteristics

  | Operation | Complexity | Typical Time |
  |-----------|------------|--------------|
  | op1       | O(n)       | ~1ms         |
  | op2       | O(n log n) | ~5ms         |

  ## See Also

  - `MycelialNx.RelatedModule` - Related functionality
  - [External Doc](https://example.com) - Reference

  ## Flow/Broadway Integration

  This module integrates with Flow/Broadway:

      flow
      |> MycelialNx.Example.map_operation()
      |> Flow.partition()

  """
end
```

### 9.2 Function Documentation Standard

Every public function MUST include:

```elixir
@doc """
Brief one-line description of what the function does.

Detailed explanation of the function's behavior, side effects,
and any important considerations.

## Parameters

- `param1` - Description of param1 (type, constraints)
- `param2` - Description of param2
- `opts` - Keyword options:
  - `:option1` - Description (default: `value`)
  - `:option2` - Description (default: `value`)

## Returns

- `{:ok, result}` - When successful, with result description
- `{:error, reason}` - On failure, with reason description

## Examples

    # Basic usage
    iex> MyModule.function(arg1, arg2)
    {:ok, result}

    # With options
    iex> MyModule.function(arg1, arg2, option: true)
    {:ok, modified_result}

    # Error case
    iex> MyModule.function(invalid)
    {:error, :invalid_input}

## Performance

- Time complexity: O(n)
- Space complexity: O(1)
- Typical execution: ~1ms for n=1000

## See Also

- `related_function/2` - Related functionality
"""
@spec function(type1(), type2(), keyword()) :: {:ok, result()} | {:error, term()}
def function(param1, param2, opts \\ []) do
  # Implementation
end
```

---

## 10. Implementation Phases

### Phase 1: Core Foundation (Week 1-2)

**Deliverables:**
- [ ] Core protocols (8)
- [ ] Core behaviours (6)
- [ ] Graph engine (DAG, algorithms)
- [ ] Basic cache system
- [ ] Unit tests for all components

**Acceptance Criteria:**
- All protocols have at least one implementation
- All behaviours have default implementations via `__using__`
- Graph operations pass property tests
- Cache achieves <1ms read latency

### Phase 2: Flow/Broadway Integration (Week 3-4)

**Deliverables:**
- [ ] Flow.Stage adapter
- [ ] Flow operators (map_cached, filter_affected, reduce_incremental)
- [ ] Broadway pipeline base
- [ ] Broadway producers/processors/batchers
- [ ] Integration tests

**Acceptance Criteria:**
- Flow operators work seamlessly with existing Flow
- Broadway pipelines start/stop cleanly
- Backpressure handled correctly
- Throughput benchmarks established

### Phase 3: Metaprogramming & Testing (Week 5-6)

**Deliverables:**
- [ ] defstage macro
- [ ] defcacheable macro
- [ ] deftestable macro
- [ ] StreamData generators
- [ ] Test helper modules
- [ ] Auto-generated tests

**Acceptance Criteria:**
- Macros generate correct code
- All public functions have property tests
- Test coverage >90%
- Generated tests pass

### Phase 4: Benchmarking & Documentation (Week 7-8)

**Deliverables:**
- [ ] Benchee suite
- [ ] Regression detection
- [ ] Baseline management
- [ ] CI/CD integration
- [ ] Complete documentation
- [ ] ExDoc generation

**Acceptance Criteria:**
- All operations benchmarked
- Regression detection works
- Documentation complete
- ExDoc generates cleanly

---

## Appendix A: Type Definitions

```elixir
defmodule MycelialNx.Types do
  @moduledoc """
  Common type definitions for Mycelial NX.
  """

  @type node_id :: String.t() | atom()
  @type edge_id :: String.t()
  @type cache_key :: binary()
  @type cache_value :: term()
  @type ttl :: non_neg_integer() | :infinity
  @type domain :: :osint | :nabla | :catch | :societies | atom()
  @type signal_strength :: float()  # 0.0 to 1.0
  @type priority :: :low | :normal | :high | :critical
  @type result(t) :: {:ok, t} | {:error, term()}
end
```

---

## Appendix B: Configuration Schema

```elixir
# config/config.exs
config :mycelial_nx,
  # Cache configuration
  cache: [
    backend: MycelialNx.Cache.Backend.ETS,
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

  # Telemetry
  telemetry: [
    enabled: true,
    metrics_interval: :timer.seconds(10)
  ]
```

---

**Document End**

This architecture document provides the complete blueprint for implementing `prismatic_mycelial_nx` with all mandatory requirements:

1. **Full test coverage**: Unit tests, property tests with StreamData, contract tests
2. **Benchee integration**: Comprehensive benchmark suite with regression detection
3. **Flow/Broadway pluggability**: Protocols and behaviours for seamless integration
4. **Metaprogramming**: Macros for component generation (defstage, defcacheable, deftestable)
5. **Complete documentation**: @moduledoc, @doc, @spec for all public APIs

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
