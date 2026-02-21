+++
title = "Mnesia"
weight = 42
[extra]
category = "technology"
description = "Distributed real-time database built into the Erlang/OTP runtime"
related_terms = ["ets", "otp", "beam", "cluster", "distributed-system", "postgresql"]
+++

## Definition

Mnesia is a distributed, soft real-time database management system built into the Erlang/OTP platform, designed for telecommunications applications requiring high availability, fault tolerance, and predictable response times. Unlike external database systems that communicate over network protocols, Mnesia runs inside the BEAM virtual machine as a native OTP application, storing Erlang and Elixir terms directly in memory without serialization overhead. It combines the speed of in-memory storage (via ETS tables) with optional disk persistence (via DETS), ACID transactions across distributed nodes, transparent data replication, and schema evolution at runtime without downtime.

Mnesia was developed at Ericsson in the 1990s as part of the Open Telecom Platform, specifically to meet the requirements of telecommunications switching systems that demanded sub-millisecond data access, continuous availability (five-nines or better), and transparent failover across hardware boundaries. These requirements drove Mnesia's distinctive design: data lives in-process with zero serialization cost, replication is automatic and configurable per-table, transactions work across nodes using a two-phase commit protocol, and the schema can be modified while the system continues serving requests.

The system occupies a unique position in the database landscape. It is neither a traditional relational database (it stores arbitrary Erlang terms, not SQL-structured rows) nor a simple key-value store (it supports secondary indexes, QLC queries, and multi-table transactions). It is a distributed, in-memory, term-storage database with optional persistence, native to the BEAM runtime. This makes it the natural choice for storing application state that must survive node restarts and replicate across cluster members without external infrastructure dependencies.

## Overview

### Mnesia in the Storage Hierarchy

```
                    Application Layer
                          |
        +-----------------+------------------+
        |                 |                  |
    ETS (local)     Mnesia (distributed)  External DB
    - Fastest       - Distributed           - PostgreSQL
    - No persist    - Persistent optional   - Full SQL
    - No replicate  - Replicated            - Rich queries
    - In-process    - In-process            - Network I/O
    - Per-node      - Cross-node            - Centralized
```

### Table Types

Mnesia supports multiple table storage backends, each optimized for different access patterns:

| Table Type | Storage | Persistence | Performance | Use Case |
|------------|---------|-------------|-------------|----------|
| **ram_copies** | RAM only (ETS) | Lost on restart | Fastest reads/writes | Session data, caches |
| **disc_copies** | RAM + disk (ETS + DETS) | Survives restarts | Fast reads, slower writes | Configuration, registries |
| **disc_only_copies** | Disk only (DETS) | Survives restarts | Slowest (disk I/O) | Audit logs, large datasets |

### Data Model

Mnesia stores records as Erlang/Elixir tuples where the first element is the table name and the second element is the primary key:

```elixir
# Record format: {TableName, PrimaryKey, Field1, Field2, ...}
# Using Elixir records (compile-time convenience):

defmodule AgentRegistry do
  require Record

  Record.defrecord(:agent, [
    :id,           # Primary key
    :name,
    :tier,
    :status,
    :last_heartbeat,
    :node
  ])
end

# Stored as: {:agent, "agent-001", "scanner", :l2, :active, ~U[2026-02-15T10:00:00Z], :"app@host1"}
```

## Technical Details

### Schema Definition and Table Creation

```elixir
defmodule PrismaticCluster.MnesiaSetup do
  @moduledoc """
  Mnesia schema initialization and table creation for
  distributed platform state.
  """

  @spec initialize_schema(list(node())) :: :ok | {:error, term()}
  def initialize_schema(nodes) do
    # Stop Mnesia on all nodes before schema creation
    Enum.each(nodes, &:rpc.call(&1, :mnesia, :stop, []))

    # Create distributed schema
    case :mnesia.create_schema(nodes) do
      :ok -> :ok
      {:error, {_, {:already_exists, _}}} -> :ok
      error -> error
    end

    # Start Mnesia on all nodes
    Enum.each(nodes, &:rpc.call(&1, :mnesia, :start, []))

    # Create tables with replication
    create_tables(nodes)
  end

  defp create_tables(nodes) do
    :mnesia.create_table(:agent_registry, [
      attributes: [:id, :name, :tier, :status, :last_heartbeat, :node],
      disc_copies: nodes,
      index: [:name, :tier, :status],
      type: :set
    ])

    :mnesia.create_table(:session_state, [
      attributes: [:session_id, :user_id, :data, :created_at, :expires_at],
      ram_copies: nodes,
      index: [:user_id],
      type: :set
    ])

    :mnesia.create_table(:config_store, [
      attributes: [:key, :value, :updated_at, :updated_by],
      disc_copies: nodes,
      type: :set
    ])

    :ok
  end
end
```

### Transaction Types

| Transaction Type | Consistency | Performance | Use Case |
|-----------------|-------------|-------------|----------|
| **`transaction/1`** | Full ACID, distributed locks | Slower (lock contention) | Multi-record updates, cross-table consistency |
| **`sync_transaction/1`** | ACID + synchronous replication | Slowest (waits for all nodes) | Critical data that must be immediately consistent |
| **`async_dirty/1`** | No locks, no transaction log | Fastest | Read-heavy workloads, eventual consistency acceptable |
| **`sync_dirty/1`** | No locks, synchronous write | Fast | Single-record writes where consistency is less critical |
| **`activity/2`** | Configurable access context | Varies | Testing, custom access patterns |

### Query Capabilities

```elixir
defmodule PrismaticCluster.MnesiaQueries do
  @moduledoc "Mnesia query patterns for distributed state."

  # Simple key lookup (fastest)
  @spec get_agent(String.t()) :: {:ok, tuple()} | {:error, :not_found}
  def get_agent(id) do
    case :mnesia.dirty_read(:agent_registry, id) do
      [record] -> {:ok, record}
      [] -> {:error, :not_found}
    end
  end

  # Index-based lookup
  @spec agents_by_tier(atom()) :: {:ok, list(tuple())}
  def agents_by_tier(tier) do
    records = :mnesia.dirty_index_read(:agent_registry, tier, :tier)
    {:ok, records}
  end

  # Transaction with match specification
  @spec active_agents_on_node(node()) :: {:ok, list(tuple())}
  def active_agents_on_node(target_node) do
    :mnesia.transaction(fn ->
      :mnesia.match_object({:agent_registry, :_, :_, :_, :active, :_, target_node})
    end)
  end

  # QLC (Query List Comprehension) for complex queries
  @spec agents_with_stale_heartbeat(integer()) :: {:ok, list(tuple())}
  def agents_with_stale_heartbeat(max_age_seconds) do
    cutoff = DateTime.add(DateTime.utc_now(), -max_age_seconds, :second)

    :mnesia.transaction(fn ->
      query = :qlc.q([
        agent ||
          agent <- :mnesia.table(:agent_registry),
          elem(agent, 5) < cutoff
      ])

      :qlc.e(query)
    end)
  end
end
```

### Replication and Failover

```
Node A                    Node B                    Node C
+------------------+     +------------------+     +------------------+
| agent_registry   |<--->| agent_registry   |<--->| agent_registry   |
| (disc_copies)    |     | (disc_copies)    |     | (disc_copies)    |
+------------------+     +------------------+     +------------------+
| session_state    |<--->| session_state    |<--->| session_state    |
| (ram_copies)     |     | (ram_copies)     |     | (ram_copies)     |
+------------------+     +------------------+     +------------------+

Replication: Automatic, synchronous for transactions
Failover: Automatic, surviving nodes continue serving
Recovery: Rejoining node syncs from surviving nodes
```

## Implementation in Prismatic Platform

The Prismatic Platform evaluates Mnesia for distributed state scenarios. Here is the integration pattern:

```elixir
defmodule PrismaticCluster.DistributedRegistry do
  @moduledoc """
  Distributed agent registry using Mnesia for cross-node
  state management with automatic replication and failover.
  """

  use GenServer

  @table :distributed_agents

  @spec register_agent(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def register_agent(agent_id, metadata) do
    record = {
      @table,
      agent_id,
      metadata.name,
      metadata.tier,
      :active,
      DateTime.utc_now(),
      node()
    }

    case :mnesia.transaction(fn -> :mnesia.write(record) end) do
      {:atomic, :ok} -> {:ok, agent_id}
      {:aborted, reason} -> {:error, reason}
    end
  end

  @spec deregister_agent(String.t()) :: :ok | {:error, term()}
  def deregister_agent(agent_id) do
    case :mnesia.transaction(fn -> :mnesia.delete({@table, agent_id}) end) do
      {:atomic, :ok} -> :ok
      {:aborted, reason} -> {:error, reason}
    end
  end

  @spec list_agents(keyword()) :: {:ok, list(map())}
  def list_agents(opts \\ []) do
    tier_filter = Keyword.get(opts, :tier)
    node_filter = Keyword.get(opts, :node)

    result =
      :mnesia.transaction(fn ->
        :mnesia.foldl(fn record, acc ->
          if matches_filters?(record, tier_filter, node_filter) do
            [record_to_map(record) | acc]
          else
            acc
          end
        end, [], @table)
      end)

    case result do
      {:atomic, agents} -> {:ok, agents}
      {:aborted, reason} -> {:error, reason}
    end
  end
end
```

## Comparison with Alternatives

| Feature | Mnesia | ETS | PostgreSQL | Redis | Horde |
|---------|--------|-----|------------|-------|-------|
| **Location** | In-BEAM | In-BEAM | External server | External server | In-BEAM (library) |
| **Distribution** | Built-in (multi-node) | Local only | Separate replication | Redis Cluster | CRDT-based |
| **Persistence** | Optional (RAM/disk) | None | Always persistent | Optional (RDB/AOF) | None (in-memory) |
| **Transactions** | ACID (distributed) | None | Full ACID | Limited (MULTI) | None (eventual) |
| **Query language** | Match specs, QLC | Match specs, ETS | SQL | Commands | Elixir API |
| **Schema** | Runtime-evolvable | Schemaless | Migrations | Schemaless | Schemaless |
| **Serialization** | None (native terms) | None (native terms) | Protocol-based | RESP protocol | None (native terms) |
| **Best for** | Distributed BEAM state | Local caching | Structured data, reporting | External caching | Process distribution |

## Best Practices

1. **Use Mnesia for BEAM-Distributed State**: Mnesia is optimal when data needs to be shared across BEAM nodes without external dependencies. For data that does not require cross-node access, ETS is simpler. For data that requires rich queries, PostgreSQL is more capable.

2. **Choose Table Types Carefully**: Use `ram_copies` for ephemeral data (sessions, caches), `disc_copies` for important state (registries, configuration), and `disc_only_copies` only for large datasets where memory is a constraint.

3. **Minimize Transaction Scope**: Keep transactions as short as possible to reduce lock contention. Use `dirty_read` for reads that do not require strict consistency, and `dirty_write` when eventual consistency is acceptable.

4. **Plan for Network Partitions**: Mnesia does not handle network partitions gracefully by default. Configure the `majority` table setting for critical tables, and implement a partition resolution strategy (either manual or automatic).

5. **Index Sparingly**: Secondary indexes improve read performance but increase write overhead. Add indexes only for fields that are frequently queried and have moderate cardinality.

6. **Monitor Table Sizes**: Mnesia tables in `ram_copies` or `disc_copies` consume BEAM process memory. Monitor table sizes and implement eviction strategies for growing datasets.

## Use Cases

- **Distributed Agent Registry**: Cross-node agent registration and discovery, enabling the platform's 434 agents to coordinate across BEAM cluster nodes with automatic failover.

- **Session State Management**: User session data replicated across nodes for seamless failover, with `ram_copies` providing fast access and automatic eviction on expiry.

- **Configuration Store**: Runtime-configurable platform settings that must be consistent across all cluster nodes, with `disc_copies` ensuring persistence across restarts.

- **Cluster Coordination**: PrismaticSupervisor's Horde backend can leverage Mnesia for consensus state when stronger consistency guarantees are needed than CRDTs provide.

- **Event Buffer**: Temporary storage for events during processing pipeline stages, replicated across nodes for fault tolerance but not requiring external database durability.

## Related Concepts

- [ETS](@/glossary/ets.md) - In-memory storage that Mnesia extends with persistence and distribution
- [OTP](@/glossary/otp.md) - Runtime platform that includes Mnesia as a standard application
- [BEAM](@/glossary/beam.md) - Virtual machine hosting Mnesia processes natively
- [Cluster](@/glossary/cluster.md) - Multi-node deployment where Mnesia replicates data
- [PostgreSQL](@/glossary/postgresql.md) - External relational database complementing Mnesia
- [Distributed System](@/glossary/distributed-system.md) - Architecture pattern Mnesia supports natively
- [Node](@/glossary/node.md) - BEAM instances across which Mnesia replicates

## See Also

- [Architecture](@/architecture/_index.md) - Distributed storage architecture
- [Technologies](@/technologies/_index.md) - Database technology stack
- [Capabilities](@/capabilities/_index.md) - Distributed data management capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)