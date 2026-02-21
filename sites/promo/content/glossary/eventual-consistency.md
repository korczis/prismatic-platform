+++
title = "Eventual Consistency"
weight = 31
[extra]
category = "architecture"
description = "Distributed systems guarantee that all nodes converge to the same state given sufficient time, trading strong consistency for availability and partition tolerance."
related_terms = ["distributed-system", "cap-theorem", "event-sourcing", "cqrs", "idempotency", "cluster", "consensus-algorithm", "postgresql", "redis"]
+++

## Definition

Eventual consistency is a consistency model used in [distributed systems](@/glossary/distributed-system.md) where replicas are guaranteed to converge to the same state given sufficient time and no new updates. Unlike strong consistency -- which blocks operations until all replicas agree on the current state -- eventual consistency allows temporary divergence between replicas in exchange for higher availability and lower latency. A client reading from different replicas during the convergence window may observe different values, but once all updates have propagated and no new writes occur, every replica will return the same result.

The model was formalized in the context of the [CAP theorem](@/glossary/cap-theorem.md) (Brewer's theorem), which proves that a distributed system can provide at most two of three guarantees: Consistency, Availability, and Partition tolerance. Since network partitions are inevitable in real distributed systems, designers must choose between strong consistency (CP systems like ZooKeeper) and eventual consistency (AP systems like Cassandra, DynamoDB). Eventual consistency is not a compromise -- it is a deliberate architectural choice that enables systems to remain available and responsive during network partitions, accepting that some reads may return stale data during the convergence period.

The convergence time depends on the system's replication topology, network latency, conflict resolution strategy, and write volume. In practice, most eventually consistent systems converge within milliseconds to seconds under normal conditions. Conflict-free Replicated Data Types (CRDTs) provide a mathematical foundation for eventual consistency by defining data structures that can be updated independently at multiple replicas and merged deterministically without coordination, guaranteeing convergence regardless of update order.

## Implementation in Prismatic Platform

The Prismatic Platform uses eventual consistency in its multi-store architecture as a deliberate design choice. The authoritative data store is [PostgreSQL](@/glossary/postgresql.md), which provides strong consistency for critical writes. Read-optimized stores -- ETS caches, Meilisearch search indices, [KuzuDB](@/glossary/knowledge-graph.md) graph projections, and [Redis](@/glossary/redis.md) caches -- are eventually consistent with PostgreSQL, accepting brief staleness in exchange for query performance and specialized access patterns.

The AIAD agent registry exemplifies this pattern: it is loaded from persistent storage into ETS at boot time and refreshed periodically, accepting that newly registered agents may not be discoverable for a brief window (typically under 1 second). Quality DNA state propagates eventually across session boundaries through file-based persistence, and the [autoevolve](@/glossary/autoevolve.md) system accepts eventual convergence of quality metrics across the umbrella. When running in distributed mode with Horde, agent process registrations use CRDT-based consensus for eventual consistency across [cluster](@/glossary/cluster.md) nodes.

## Consistency Model Spectrum

Eventual consistency exists on a spectrum of consistency guarantees, from weakest to strongest:

| Model | Guarantee | Latency | Availability | Example System |
|-------|-----------|---------|-------------|---------------|
| **Eventual** | Replicas converge eventually | Lowest | Highest | DynamoDB, Cassandra |
| **Causal** | Causally related ops seen in order | Low | High | MongoDB (causal sessions) |
| **Session** | Reads within a session see own writes | Low | High | Client-side caching |
| **Monotonic Read** | Once a value is seen, newer values follow | Low | High | Read replicas with version tracking |
| **Read-Your-Writes** | Writer sees own updates immediately | Medium | High | Prismatic ETS write-through |
| **Bounded Staleness** | Replicas lag by at most N seconds/versions | Medium | Medium | Azure CosmosDB |
| **Linearizable** | All ops appear to execute atomically in order | Highest | Lowest | PostgreSQL single-node |

## CRDTs: Mathematical Foundation

CRDTs (Conflict-free Replicated Data Types) provide the theoretical foundation for guaranteed convergence without coordination:

```elixir
# G-Counter CRDT: grow-only counter (used in distributed metrics)
defmodule PrismaticDistributed.GCounter do
  @moduledoc "Grow-only counter CRDT for distributed metric aggregation."

  @type t :: %{node_id() => non_neg_integer()}
  @type node_id :: atom()

  @spec new() :: t()
  def new, do: %{}

  @spec increment(t(), node_id()) :: t()
  def increment(counter, node) do
    Map.update(counter, node, 1, &(&1 + 1))
  end

  @spec value(t()) :: non_neg_integer()
  def value(counter) do
    counter |> Map.values() |> Enum.sum()
  end

  # Merge is commutative, associative, and idempotent
  @spec merge(t(), t()) :: t()
  def merge(counter_a, counter_b) do
    Map.merge(counter_a, counter_b, fn _node, a, b -> max(a, b) end)
  end
end
```

| CRDT Type | Operations | Merge Strategy | Use in Prismatic |
|-----------|-----------|----------------|-----------------|
| **G-Counter** | Increment only | Max per node | Distributed metric counters |
| **PN-Counter** | Increment and decrement | Pair of G-Counters | Agent activation tracking |
| **G-Set** | Add only | Union | Asset discovery sets |
| **OR-Set** | Add and remove | Observed-remove | Agent registry (Horde) |
| **LWW-Register** | Last-write-wins | Timestamp comparison | Configuration values |

## Prismatic Multi-Store Consistency Architecture

The platform's consistency architecture uses PostgreSQL as the source of truth with eventually consistent read stores:

```
Write Path (Strong Consistency):
  Client --> Phoenix Endpoint --> Ecto --> PostgreSQL (authoritative)

Read Paths (Eventually Consistent):
  Client --> ETS Cache         (staleness: < 1s, refreshed on write + periodic)
  Client --> Meilisearch       (staleness: < 5s, indexed via Broadway pipeline)
  Client --> KuzuDB Graph      (staleness: < 30s, projected from Ecto changes)
  Client --> Redis Cache       (staleness: TTL-based, invalidated on write)
```

| Store | Role | Staleness Budget | Refresh Mechanism |
|-------|------|-----------------|-------------------|
| **PostgreSQL** | Source of truth | 0 (strongly consistent) | N/A |
| **ETS** | Fast local cache | < 1 second | Write-through + periodic refresh |
| **Meilisearch** | Full-text search | < 5 seconds | [Broadway](@/glossary/broadway.md) indexing pipeline |
| **KuzuDB** | Graph queries | < 30 seconds | Batch graph projection |
| **Redis** | Distributed cache | TTL-based (configurable) | TTL expiration + explicit invalidation |

## Conflict Resolution Strategies

When replicas diverge, conflicts must be resolved to achieve convergence:

| Strategy | Description | Trade-off | Prismatic Usage |
|----------|-------------|-----------|----------------|
| **Last-Writer-Wins** | Timestamp-based; latest write wins | May lose concurrent updates | Redis cache values |
| **Merge Function** | Application-specific merge logic | Complex but preserves intent | Agent state reconciliation |
| **CRDT Merge** | Mathematically guaranteed convergence | Limited data structure types | Horde process registry |
| **Version Vector** | Track causal history per replica | Detects conflicts for manual resolution | Quality DNA cross-session merge |
| **Application Resolution** | Human or application decides | Most flexible, highest latency | Intelligence entity resolution |

## Consistency Patterns in Practice

### Write-Through Cache

```elixir
defmodule PrismaticStorage.CacheAdapter do
  @moduledoc "Write-through ETS cache with eventual consistency guarantees."

  @spec put(String.t(), term()) :: :ok
  def put(key, value) do
    # Strong write to PostgreSQL
    :ok = PrismaticStorage.Ecto.put(key, value)
    # Eventually consistent write to ETS cache
    :ets.insert(:cache_table, {key, value, System.monotonic_time()})
    :ok
  end

  @spec get(String.t()) :: {:ok, term()} | {:error, :not_found}
  def get(key) do
    case :ets.lookup(:cache_table, key) do
      [{^key, value, _ts}] -> {:ok, value}
      [] -> PrismaticStorage.Ecto.get(key)  # Fallback to source of truth
    end
  end
end
```

### Read-Your-Writes Consistency

The platform ensures that within a single user session, writes are immediately visible to the writer, even though other users may see stale data:

| Scenario | Consistency Level | Mechanism |
|----------|------------------|-----------|
| **Same process** | Immediate | ETS write-through in same process |
| **Same node** | < 1ms | ETS table shared across processes |
| **Cross-node** | < 100ms | PubSub-based cache invalidation |
| **Cross-store** | < 5s | Broadway pipeline processing delay |

## Monitoring Convergence

Effective use of eventual consistency requires monitoring the convergence lag:

| Metric | Measurement | Alert Threshold |
|--------|-------------|----------------|
| **Replication Lag** | Time since last sync per store | > 10x staleness budget |
| **Stale Read Rate** | % of reads returning outdated data | > 5% during normal operation |
| **Convergence Time** | Time from write to all stores consistent | > 30 seconds |
| **Conflict Rate** | Conflicts requiring resolution per hour | > 100/hour |

## Best Practices

**Define Staleness Budgets Per Store**: Assign explicit maximum acceptable staleness to each read store (e.g., ETS < 1 second, Meilisearch < 5 seconds). Monitor actual convergence times against these budgets and alert when budgets are exceeded.

**Implement Read-Your-Writes for User-Facing Mutations**: After a user performs a write operation, ensure the response reflects the updated state by reading from the write model rather than an eventually consistent cache, preventing confusing UI states.

**Use CRDTs for Coordination-Free Convergence**: When data structures support it, use CRDTs (via Horde or custom implementations) to guarantee convergence without requiring coordination protocols. CRDTs eliminate the possibility of conflicting updates by mathematical construction.

**Monitor Convergence Lag Continuously**: Track replication lag, stale read rate, and convergence time as operational metrics. Increasing lag indicates infrastructure degradation that may lead to user-visible staleness.

## Use Cases

- **Multi-Store Architecture**: Maintaining eventually consistent read replicas across ETS, Meilisearch, KuzuDB, and Redis from the authoritative PostgreSQL write store
- **Distributed Agent Registry**: Using CRDT-based convergence via Horde for distributed process registrations across cluster nodes
- **Quality DNA Propagation**: Propagating quality metric snapshots across session boundaries through file-based persistence with eventual convergence
- **Dashboard Caching**: Serving pre-computed dashboard metrics from ETS caches with periodic refresh, accepting brief staleness for sub-millisecond read latency
- **Search Index Updates**: Maintaining Meilisearch full-text search indices through Broadway pipeline processing with configurable indexing delay

## Related Concepts

- [Distributed System](@/glossary/distributed-system.md) - Systems where eventual consistency is a design choice
- [CAP Theorem](@/glossary/cap-theorem.md) - Theoretical foundation for consistency trade-offs
- [Consensus Algorithm](@/glossary/consensus-algorithm.md) - Protocols for achieving agreement in distributed systems
- [Event Sourcing](@/glossary/event-sourcing.md) - Event replay enables consistency recovery
- [CQRS](@/glossary/cqrs.md) - Read models are typically eventually consistent with write models
- [Idempotency](@/glossary/idempotency.md) - Enables safe retry during convergence
- [Cluster](@/glossary/cluster.md) - BEAM cluster nodes maintaining eventually consistent state
- [PostgreSQL](@/glossary/postgresql.md) - Strongly consistent authoritative store
- [Redis](@/glossary/redis.md) - Eventually consistent distributed cache
- [Broadway](@/glossary/broadway.md) - Pipeline for propagating updates to read stores

## See Also

- [Architecture](@/architecture/_index.md) - Distributed consistency design patterns
- [Technologies](@/technologies/_index.md) - Multi-store consistency approaches

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)