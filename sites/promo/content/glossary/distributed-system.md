+++
title = "Distributed System"
weight = 14
[extra]
category = "architecture"
description = "Computing system where components on networked computers coordinate through message passing"
related_terms = ["cap-theorem", "eventual-consistency", "cluster", "message-passing", "consensus-algorithm", "fault-tolerance", "supervisor", "process-isolation", "circuit-breaker", "load-balancing"]
+++

## Definition

A distributed system is a collection of independent computing nodes that communicate through message passing to coordinate actions and share state, appearing to users as a single coherent system. Unlike monolithic architectures where all components share memory and a single failure domain, distributed systems spread computation across multiple physical or virtual machines connected by a network. This distribution introduces fundamental challenges -- partial failures, network partitions, clock skew, message reordering, and Byzantine faults -- that do not exist in single-node systems. The reward for managing this complexity is horizontal scalability, fault tolerance through redundancy, and geographic distribution that can place computation close to data sources or end users.

The theoretical foundations of distributed systems rest on several impossibility results that constrain what any distributed system can achieve. The [CAP theorem](@/glossary/cap-theorem.md) proves that no distributed data store can simultaneously guarantee consistency, availability, and partition tolerance. The FLP impossibility result (Fischer, Lynch, Paterson, 1985) proves that no deterministic consensus protocol can guarantee termination in an asynchronous system where even a single process may crash. These results are not obstacles to be overcome but fundamental properties of networked computation that inform every design decision in a distributed platform.

The BEAM virtual machine, which underpins the Prismatic Platform's Elixir runtime, was designed from its inception for distributed computing. Erlang was created at Ericsson in the 1980s to build telephone switches requiring 99.999% uptime -- systems that are inherently distributed across multiple hardware units. This heritage means that distribution is not bolted onto the BEAM as an afterthought but woven into its process model, message passing semantics, and failure handling philosophy.

## BEAM Distribution Model

### Node Connectivity

BEAM nodes form clusters through a fully connected mesh topology. When node A connects to node B, and node B is already connected to node C, node A automatically discovers and connects to node C. This transitive connectivity simplifies cluster formation but limits maximum cluster size -- a fully connected mesh of N nodes requires N*(N-1)/2 connections, making clusters of hundreds of nodes impractical without partitioning strategies.

Each BEAM node runs an independent instance of the virtual machine with its own scheduler, memory allocator, and process table. Processes on different nodes communicate through the same `send/2` primitive used for local message passing -- the runtime transparently serializes messages, routes them over the network, and deserializes them at the destination. This location transparency is a core principle: code that works locally works identically across nodes without modification.

### Distribution Primitives

| Primitive | Purpose | Scope |
|-----------|---------|-------|
| `Node.connect/1` | Establish connection between BEAM nodes | Cluster formation |
| `Node.list/0` | List all connected nodes | Cluster discovery |
| `:global` | Cluster-wide process name registration | Global singleton processes |
| `:pg` (process groups) | Group processes across nodes | Pub/sub, fan-out |
| `:rpc` | Remote procedure calls to other nodes | Cross-node function execution |
| Distributed ETS | Replicated in-memory tables | Shared state across nodes |
| Horde | Distributed supervisor and registry | Fault-tolerant process placement |

### Cluster Formation in Production

```elixir
# Fly.io cluster formation using DNS-based discovery
config :libcluster,
  topologies: [
    fly6pn: [
      strategy: Cluster.Strategy.DNSPoll,
      config: [
        polling_interval: 5_000,
        query: "prismatic.internal",
        node_basename: "prismatic"
      ]
    ]
  ]
```

The Prismatic Platform uses `libcluster` with DNS-based discovery for automatic cluster formation on [Fly.io](@/glossary/fly-io.md). Fly.io's WireGuard mesh network provides encrypted, low-latency connectivity between nodes across regions. When a new node starts, it queries the internal DNS record, discovers existing nodes, and joins the cluster automatically. When a node fails, the remaining nodes detect the disconnection through BEAM's built-in heartbeat mechanism and redistribute work accordingly.

## Consistency Models

Distributed systems must choose among several consistency models, each offering different trade-offs between correctness guarantees and performance.

| Model | Guarantee | Latency | Use Case in Prismatic |
|-------|-----------|---------|----------------------|
| **Strong Consistency** | All nodes see same data at same time | High (coordination required) | Security ratings, compliance assessments |
| **Eventual Consistency** | All nodes converge to same state given sufficient time | Low (no coordination) | OSINT cache synchronization, search indices |
| **Causal Consistency** | Operations that are causally related are seen in order | Medium | Event processing pipelines, audit trails |
| **Session Consistency** | A single client sees its own writes | Low-Medium | User dashboard state, session data |

The Prismatic Platform employs polyglot consistency -- different storage backends and data flows use different consistency models based on business requirements. [PostgreSQL](@/glossary/postgresql.md) provides strong consistency for authoritative data through serializable transactions. [Redis](@/glossary/redis.md) provides eventual consistency for cached data with configurable TTLs. ETS tables are node-local by default (strong consistency within a node) with optional cross-node replication through Horde ([eventual consistency](@/glossary/eventual-consistency.md) across nodes).

## Failure Modes and Handling

Distributed systems experience failure modes that are qualitatively different from single-node failures.

### Partial Failure

In a distributed system, some components can fail while others continue operating. A network partition might isolate node A from node B while both continue serving requests independently. The [let-it-crash](@/glossary/let-it-crash.md) philosophy, enforced through OTP [supervisors](@/glossary/supervisor.md), provides a principled approach: when a process fails, its supervisor restarts it with clean state rather than attempting complex error recovery. This approach scales naturally to distributed systems -- when a node fails, distributed supervisors (Horde) restart its processes on surviving nodes.

### Network Partitions

Network partitions -- where the [cluster](@/glossary/cluster.md) splits into two or more groups that cannot communicate -- are the defining challenge of distributed systems. The [CAP theorem](@/glossary/cap-theorem.md) proves that during a partition, the system must choose between consistency (rejecting requests that might produce inconsistent state) and availability (serving requests with potentially stale data).

The Prismatic Platform handles partitions through a combination of strategies:

- **PostgreSQL**: Uses primary-replica topology; during partition, only the primary accepts writes (CP behavior)
- **ETS/Horde**: Each partition continues operating independently; state reconciles when partition heals (AP behavior)
- **Application layer**: [Circuit breakers](@/glossary/circuit-breaker.md) detect partition-induced failures and provide graceful degradation

### Split-Brain Resolution

When a network partition heals, the cluster must reconcile divergent state. The platform uses conflict-free replicated data types (CRDTs) for counters, sets, and registers where automatic merge is possible, and last-writer-wins with vector clocks for cases where automatic merge is not semantically meaningful.

## Prismatic's Distributed Architecture

```
                    +-----------------------------------------+
                    |       Fly.io WireGuard Mesh              |
                    |                                          |
    +-----------+   |   +-----------+       +-----------+     |
    |  Node A   |<--+-->|  Node B   |<----->|  Node C   |     |
    |  (iad)    |   |   |  (cdg)    |       |  (nrt)    |     |
    |           |   |   |           |       |           |     |
    | [Agents]  |   |   | [Agents]  |       | [Agents]  |     |
    | [ETS]     |   |   | [ETS]     |       | [ETS]     |     |
    +-----------+   |   +-----------+       +-----------+     |
                    |          |                               |
                    |   +------+------+                       |
                    |   | PostgreSQL  |  (shared, CP)          |
                    |   |  Primary    |                        |
                    |   +-------------+                        |
                    +-----------------------------------------+
```

Each [BEAM](@/glossary/beam.md) node runs a full copy of the Prismatic Platform application, including its own agent processes, ETS caches, and [Phoenix](@/glossary/phoenix.md) endpoint. Horde distributes singleton processes (the Quality Floor Guardian, the SEADF evolution engine) across the cluster, ensuring exactly one instance runs at any time. If the node hosting a singleton fails, Horde automatically restarts it on a surviving node.

## Distributed Process Management

The platform uses Horde for distributed process supervision and registry, building on the BEAM's native distribution primitives.

```elixir
# Distributed supervisor with Horde
defmodule PrismaticSupervisor.Distributed do
  use Horde.DynamicSupervisor

  def start_link(opts) do
    Horde.DynamicSupervisor.start_link(
      __MODULE__,
      [strategy: :one_for_one, members: :auto],
      opts
    )
  end

  def start_agent(agent_spec) do
    Horde.DynamicSupervisor.start_child(
      __MODULE__,
      {PrismaticAgents.Worker, agent_spec}
    )
  end
end

# Distributed registry for agent lookup
defmodule PrismaticSupervisor.Registry do
  use Horde.Registry

  def start_link(opts) do
    Horde.Registry.start_link(
      __MODULE__,
      [keys: :unique, members: :auto],
      opts
    )
  end

  def lookup(agent_id) do
    Horde.Registry.lookup(__MODULE__, agent_id)
  end
end
```

The `:auto` membership option enables automatic cluster member discovery -- when a new BEAM node joins the cluster, Horde's distributed supervisor and registry automatically incorporate it. Process placement uses a consistent hashing strategy to minimize redistribution when nodes join or leave.

## Observability in Distributed Systems

Distributed systems require specialized [observability](@/glossary/observability.md) tooling because no single node has a complete view of system behavior.

| Observability Layer | Implementation | Purpose |
|--------------------|----------------|---------|
| [Distributed Tracing](@/glossary/distributed-tracing.md) | OpenTelemetry spans across nodes | End-to-end request tracking |
| [Structured Logging](@/glossary/structured-logging.md) | JSON logs with node/process metadata | Cross-node log correlation |
| [Metrics](@/glossary/metrics.md) | Telemetry events aggregated centrally | Cluster-wide health monitoring |
| Node Monitoring | BEAM `:net_kernel` heartbeats | Partition and failure detection |

The platform attaches distributed trace context to every cross-node message, enabling reconstruction of the full request path even when it spans multiple nodes and storage backends. The [Observer](@/glossary/observer.md) tool provides real-time visualization of process distribution across the cluster.

## Historical Context and Industry Evolution

The field of distributed systems has evolved through several paradigm shifts. The 1970s saw foundational work on [message passing](@/glossary/message-passing.md) and [consensus](@/glossary/consensus-algorithm.md) (Lamport clocks, 1978). The 1980s introduced practical distributed databases (two-phase commit, Paxos). The 2000s brought large-scale web systems (Google's MapReduce, Amazon's Dynamo) that prioritized availability over consistency. The 2010s introduced container orchestration ([Docker](@/glossary/docker.md), Kubernetes) as a platform-agnostic distribution layer.

The BEAM ecosystem occupies a unique position in this evolution. While most distributed systems frameworks treat distribution as a deployment concern layered on top of single-node programming models, the BEAM treats distribution as a language-level primitive. This means that the Prismatic Platform's distributed architecture is not a separate system from its single-node architecture -- it is the same system, transparently scaled across multiple nodes.

## Related Terms

- [CAP Theorem](@/glossary/cap-theorem.md) -- Fundamental theorem constraining distributed system guarantees
- [Eventual Consistency](@/glossary/eventual-consistency.md) -- Consistency model for distributed replicas converging over time
- [Cluster](@/glossary/cluster.md) -- Connected group of BEAM nodes forming the distributed system
- [Message Passing](@/glossary/message-passing.md) -- Communication primitive between distributed processes
- [Consensus Algorithm](@/glossary/consensus-algorithm.md) -- Protocols for distributed agreement (Paxos, Raft)
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- System's ability to continue operating despite component failures
- [Supervisor](@/glossary/supervisor.md) -- OTP process monitoring and restart, extended to distributed by Horde
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM isolation guarantees that make distribution safe
- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Pattern for graceful degradation during partial failures
- [Load Balancing](@/glossary/load-balancing.md) -- Request distribution across cluster nodes
- [BEAM](@/glossary/beam.md) -- Virtual machine providing native distributed computing primitives
- [Fly.io](@/glossary/fly-io.md) -- Deployment platform providing WireGuard mesh networking

## See Also

- [Architecture](@/architecture/_index.md) -- Distributed platform architecture
- [Technologies](@/technologies/_index.md) -- BEAM distributed computing technology stack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)