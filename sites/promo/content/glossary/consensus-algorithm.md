+++
title = "Consensus Algorithm"
weight = 33
[extra]
category = "architecture"
description = "Protocol enabling distributed nodes to agree on a single value or sequence of operations despite partial failures and network partitions."
related_terms = ["distributed-system", "cap-theorem", "cluster", "fault-tolerance", "eventual-consistency", "message-passing", "beam"]
+++

## Definition

A consensus algorithm is a protocol that enables a group of distributed nodes to agree on a single value or sequence of values even when some nodes fail, messages are delayed or lost, and network partitions divide the system into isolated segments. Consensus is the foundational primitive of distributed computing -- without it, distributed databases cannot replicate data consistently, leader election cannot select a coordinator reliably, and state machine replication cannot maintain identical copies across nodes. The problem was first formalized by Leslie Lamport, who proved (with the FLP impossibility result) that no deterministic consensus protocol can guarantee termination in a fully asynchronous system with even one faulty process.

Practical consensus algorithms work around this theoretical impossibility by introducing timing assumptions (partial synchrony), randomization, or failure detectors. The most widely deployed algorithms are Paxos (Lamport, 1989), Raft (Ongaro and Ousterhout, 2014), and PBFT (Castro and Liskov, 1999). Each makes different trade-offs between understandability, performance, and fault tolerance. Raft has largely displaced Paxos in modern systems due to its significantly clearer specification and equivalent correctness guarantees.

Consensus algorithms guarantee three properties: **Agreement** (all non-faulty nodes decide on the same value), **Validity** (the decided value was proposed by some node), and **Termination** (all non-faulty nodes eventually decide). These guarantees hold as long as a majority of nodes (typically 2f+1 out of 3f for f failures) remain operational and can communicate. When a majority is unavailable, the system sacrifices availability to preserve consistency -- the "C" side of the [CAP theorem](@/glossary/cap-theorem.md) trade-off.

## Implementation in Prismatic Platform

The Prismatic Platform leverages consensus indirectly through its distributed infrastructure layers. [PostgreSQL](@/glossary/postgresql.md) uses write-ahead logging and synchronous replication for data durability, with Raft-based consensus in PostgreSQL HA configurations. When running in distributed mode with Horde, the platform uses CRDT-based (Conflict-free Replicated Data Type) convergence for distributed process registry and supervision -- a weaker form of consensus that trades strong consistency for availability and partition tolerance, aligning with the platform's AP design choice.

The [BEAM](@/glossary/beam.md) VM's built-in `global` module provides leader election for distributed named processes across the [cluster](@/glossary/cluster.md), and Erlang's `pg` module (process groups) uses a gossip-based protocol for group membership consensus. The NABLA Infinity [Trinity Gate](@/glossary/trinity-gate.md) applies a form of consensus to epistemic claims -- three independent verification gates must agree before a claim is established, analogous to Byzantine fault tolerance requiring agreement from multiple independent validators.

## Major Consensus Algorithms

### Paxos

The original consensus algorithm, proposed by Leslie Lamport. Paxos defines three roles (Proposer, Acceptor, Learner) and achieves consensus through a two-phase protocol: Prepare/Promise followed by Accept/Accepted.

| Property | Value |
|----------|-------|
| **Fault Tolerance** | f failures with 2f+1 nodes |
| **Phases** | 2 (Prepare + Accept) |
| **Leader Required** | No (but Multi-Paxos uses stable leader) |
| **Understandability** | Low (notoriously difficult to implement correctly) |
| **Used By** | Google Chubby, Apache ZooKeeper (variant) |

### Raft

Designed explicitly for understandability while maintaining Paxos-equivalent correctness. Raft separates consensus into three sub-problems: leader election, log replication, and safety.

| Property | Value |
|----------|-------|
| **Fault Tolerance** | f failures with 2f+1 nodes |
| **Phases** | Leader election + log replication |
| **Leader Required** | Yes (strong leader model) |
| **Understandability** | High (designed for clarity) |
| **Used By** | etcd, CockroachDB, Consul, TiKV |

```
Raft State Machine:
  Follower --(election timeout)--> Candidate
  Candidate --(majority votes)--> Leader
  Candidate --(higher term seen)--> Follower
  Leader --(higher term seen)--> Follower

Log Replication:
  Client --> Leader --> AppendEntries RPC --> Followers
                    --> Commit when majority acknowledges
```

### PBFT (Practical Byzantine Fault Tolerance)

Handles Byzantine failures (nodes that behave arbitrarily, including maliciously). Requires 3f+1 nodes to tolerate f Byzantine failures.

| Property | Value |
|----------|-------|
| **Fault Tolerance** | f Byzantine failures with 3f+1 nodes |
| **Phases** | 3 (Pre-Prepare, Prepare, Commit) |
| **Leader Required** | Yes (primary with view change) |
| **Understandability** | Medium |
| **Used By** | Hyperledger Fabric, some blockchain systems |

## Comparison of Consensus Algorithms

| Feature | Paxos | Raft | PBFT | CRDTs |
|---------|-------|------|------|-------|
| **Failure Model** | Crash | Crash | Byzantine | None (coordination-free) |
| **Nodes for f faults** | 2f+1 | 2f+1 | 3f+1 | Any |
| **Consistency** | Strong | Strong | Strong | [Eventual](@/glossary/eventual-consistency.md) |
| **Availability** | Low during partition | Low during partition | Low during partition | High always |
| **Latency** | 2 RTT | 1 RTT (leader write) | 3 RTT | 0 (local) |
| **Complexity** | Very High | Medium | High | Low |
| **Prismatic Usage** | PostgreSQL HA | etcd (infra) | Trinity Gate (epistemic) | Horde registry |

## BEAM Distribution and Consensus

The BEAM VM provides several consensus-adjacent primitives for distributed Elixir applications:

```elixir
# Global process registration (uses a form of consensus)
:global.register_name({:agent_coordinator, :primary}, self())

# Process groups (gossip-based membership)
:pg.join(:agent_group, self())
members = :pg.get_members(:agent_group)

# Horde distributed supervisor (CRDT-based)
Horde.DynamicSupervisor.start_child(
  PrismaticSupervisor.Distributed,
  {AgentWorker, agent_config}
)

# Horde distributed registry (CRDT-based)
Horde.Registry.register(PrismaticRegistry.Distributed, agent_id, agent_metadata)
```

| BEAM Primitive | Consensus Type | Consistency | Use in Prismatic |
|----------------|---------------|-------------|-----------------|
| **:global** | Leader-based coordination | Strong (within connected nodes) | Named process registration |
| **:pg** | Gossip-based membership | Eventually consistent | Agent group membership |
| **Horde.Registry** | delta-CRDT | Eventually consistent | Distributed agent registry |
| **Horde.DynamicSupervisor** | delta-CRDT | Eventually consistent | Distributed agent supervision |
| **Mnesia** | Two-phase commit | Strong (when majority available) | Not used (PostgreSQL preferred) |

## Leader Election

Many consensus algorithms require a leader (or primary) node. Leader election is itself a consensus problem:

```elixir
defmodule PrismaticCluster.LeaderElection do
  @moduledoc "Simple leader election using :global registration."
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:global, :cluster_leader})
  end

  def init(opts) do
    # Only one process across the cluster can hold this name
    # If this node's process registered successfully, it is the leader
    {:ok, %{role: :leader, started_at: DateTime.utc_now()}}
  end

  @spec current_leader() :: pid() | nil
  def current_leader do
    :global.whereis_name(:cluster_leader)
  end
end
```

| Election Method | Mechanism | Failure Handling | BEAM Support |
|----------------|-----------|-----------------|-------------|
| **:global registration** | First to register wins | Re-election on node disconnect | Built-in |
| **Raft (via library)** | Term-based voting | Automatic re-election | `ra` library |
| **Horde** | CRDT convergence | Eventual leader agreement | Horde library |
| **External** | etcd/Consul lease | Lease expiration triggers re-election | API integration |

## Consensus in the Epistemic Domain

The [Trinity Gate](@/glossary/trinity-gate.md) applies consensus principles to knowledge claims:

| Trinity Gate | Consensus Analogy | Validates |
|-------------|-------------------|-----------|
| **Structural Consistency** | Node agreement on graph structure | Belief network forms valid DAG |
| **Logical Consistency** | Agreement on inference rules | Propositions follow logical rules |
| **Formal Necessity** | Proof verification | Claims proven in formal systems (Lean4) |

All three gates must pass (unanimous "consensus") before a claim is established -- this is analogous to PBFT requiring agreement from all non-faulty validators, providing the strongest possible guarantee for epistemic assertions.

## Performance Characteristics

| Algorithm | Throughput (ops/s) | Latency (p50) | Latency (p99) | Partition Behavior |
|-----------|-------------------|---------------|---------------|-------------------|
| **Raft** | 10,000-50,000 | 1-5ms | 10-50ms | Blocks (CP) |
| **Paxos** | 10,000-50,000 | 2-10ms | 20-100ms | Blocks (CP) |
| **PBFT** | 1,000-10,000 | 5-20ms | 50-200ms | Blocks (CP) |
| **CRDTs** | 100,000+ | < 1ms | < 5ms | Available (AP) |

## Best Practices

**Prefer CRDTs for Non-Critical State**: Use CRDTs (via Horde) for process registries and eventually consistent state. Reserve strong consensus (Raft/Paxos) for operations requiring strict ordering such as leader election and distributed locks.

**Design for Partition**: Always consider what happens when nodes cannot communicate. Choose between CP (block during partition) and AP (serve stale data during partition) based on the specific use case's consistency requirements.

**Use Odd Node Counts**: Deploy clusters with 3, 5, or 7 nodes to ensure a clear majority exists during partitions. Even node counts risk split-brain scenarios where neither partition has majority.

**Monitor Consensus Latency**: Track the time required for consensus rounds. Increasing latency indicates network degradation or overloaded nodes that may lead to consensus failures.

## Use Cases

- **Leader Election**: Selecting a coordinator node for cluster-wide operations such as quality gate enforcement and agent scheduling
- **Distributed Process Registry**: Maintaining a consistent view of which processes run on which nodes across the cluster
- **Epistemic Verification**: Trinity Gate consensus requiring agreement from three independent verification gates before establishing claims
- **Configuration Propagation**: Ensuring configuration changes are consistently applied across all cluster nodes
- **Distributed Locking**: Coordinating exclusive access to shared resources during critical operations

## Related Concepts

- [Distributed System](@/glossary/distributed-system.md) - Systems requiring consensus for coordination
- [CAP Theorem](@/glossary/cap-theorem.md) - Theoretical constraints on consensus achievability
- [Cluster](@/glossary/cluster.md) - Node group participating in consensus protocols
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Resilience property enabled by consensus
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Weaker alternative to consensus-based consistency
- [Message Passing](@/glossary/message-passing.md) - Communication primitive underlying consensus protocols
- [BEAM](@/glossary/beam.md) - VM providing distributed primitives for consensus
- [Trinity Gate](@/glossary/trinity-gate.md) - Epistemic consensus mechanism in NABLA framework
- [PostgreSQL](@/glossary/postgresql.md) - Database using consensus for HA replication
- [Load Balancing](@/glossary/load-balancing.md) - Traffic distribution complementing consensus-elected leaders

## See Also

- [Architecture](@/architecture/_index.md) - Distributed coordination design
- [Technologies](@/technologies/_index.md) - Consensus implementations in the stack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)