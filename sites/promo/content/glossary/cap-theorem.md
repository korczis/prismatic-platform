+++
title = "CAP Theorem"
weight = 32
[extra]
category = "architecture"
description = "Theorem stating distributed systems can guarantee at most two of consistency, availability, and partition tolerance"
related_terms = ["distributed-system", "eventual-consistency", "postgresql", "redis", "ets", "cluster", "consensus-algorithm", "circuit-breaker", "fault-tolerance"]
+++

## Definition

The CAP theorem, formulated by Eric Brewer in 2000 and formally proved by Seth Gilbert and Nancy Lynch in 2002, states that a [distributed system](@/glossary/distributed-system.md) can simultaneously guarantee at most two of three properties: Consistency (every read receives the most recent write or an error), Availability (every request receives a non-error response, without guarantee that it contains the most recent write), and Partition tolerance (the system continues to operate despite an arbitrary number of messages being dropped or delayed by the network between nodes). Since network partitions are an unavoidable reality of distributed computing -- hardware fails, cables are cut, switches misconfigure -- the theorem's practical implication is that system designers must choose between consistency and availability during partition events.

The theorem is frequently misunderstood as forcing a binary choice between three options. In reality, the trade-off only activates during a network partition. When the network is healthy, a well-designed system can provide both consistency and availability simultaneously. The meaningful design question is not "which two of three?" but rather "when the network partitions, do we sacrifice consistency or availability?" This nuance led Daniel Abadi to propose the PACELC extension in 2012: if there is a Partition, choose between Availability and Consistency; Else (when the system is running normally), choose between Latency and Consistency. PACELC captures the reality that even during normal operation, stronger consistency requires coordination between nodes, which increases latency.

Understanding CAP is essential for the Prismatic Platform because it operates as a polyglot persistence system where different storage backends make different CAP trade-offs. The platform does not make a single CAP choice -- it makes the appropriate choice for each data concern, ranging from strongly consistent [PostgreSQL](@/glossary/postgresql.md) transactions for security ratings to [eventually consistent](@/glossary/eventual-consistency.md) ETS caches for OSINT data that tolerates brief staleness.

## The Three Guarantees

### Consistency (C)

In the CAP context, consistency means linearizability -- the strongest single-object consistency model. Every read operation returns the value of the most recent completed write, regardless of which node services the request. If client A writes value V to the system and client B subsequently reads the same data, client B is guaranteed to see V (or a later value), never an older value.

Achieving consistency requires coordination: after a write, the system must ensure all replicas agree on the new value before acknowledging reads. This coordination is the source of latency and availability trade-offs.

### Availability (A)

CAP availability means every request received by a non-failing node must result in a non-error response. The system cannot simply refuse to answer because it cannot reach other nodes to verify consistency. Note that CAP does not specify how quickly the response must arrive -- only that it eventually arrives without an error.

In practice, "available" means the system serves requests even when some nodes or network links are unreachable. An available system never tells the client "I cannot serve you because I cannot reach a quorum."

### Partition Tolerance (P)

Partition tolerance means the system continues to function when network communication between nodes is unreliable -- messages may be lost, delayed, duplicated, or delivered out of order. A network partition divides the [cluster](@/glossary/cluster.md) into two or more groups that cannot communicate with each other.

Partition tolerance is not optional in any real-world distributed system. Networks fail. The question is never "should we be partition-tolerant?" but rather "given that we must tolerate partitions, do we sacrifice C or A when they occur?"

## PACELC Extension

| Condition | Trade-off | Examples |
|-----------|-----------|---------|
| **Partition** | Availability vs. Consistency | Network split forces choice |
| **Else** (normal operation) | Latency vs. Consistency | Coordination adds latency |

The PACELC framework (Abadi, 2012) extends CAP to address normal operation trade-offs:

| System Classification | During Partition | During Normal Operation | Example |
|----------------------|------------------|------------------------|---------|
| **PA/EL** | Available + Partition Tolerant | Low Latency | DynamoDB, Cassandra |
| **PA/EC** | Available + Partition Tolerant | Consistent | Cosmos DB (session consistency) |
| **PC/EL** | Consistent + Partition Tolerant | Low Latency | PNUTS |
| **PC/EC** | Consistent + Partition Tolerant | Consistent | PostgreSQL, traditional RDBMS |

The Prismatic Platform's storage backends span this classification space:

- **PostgreSQL** (PC/EC): Always consistent, accepts higher latency for coordination
- **ETS** (PA/EL): Node-local, always available, no cross-node coordination
- **[Redis](@/glossary/redis.md)** (PA/EL): Available with asynchronous replication, low latency reads
- **Meilisearch** (PA/EL): Eventually consistent search indices, optimized for read latency

## Prismatic's Polyglot CAP Strategy

The platform does not make a single CAP trade-off -- it makes the appropriate trade-off for each data concern based on business requirements.

```
+-----------------------------------------------------------+
|                 Prismatic Data Flow                         |
|                                                            |
|  +--------------+     +--------------+                     |
|  |  Write Path   |     |  Read Path   |                    |
|  |               |     |              |                     |
|  |  PostgreSQL   |---->|  ETS Cache   |  (AP, fast)        |
|  |  (CP, strong) |     |              |                     |
|  |               |---->|  Meilisearch |  (AP, search)      |
|  |               |     |              |                     |
|  |               |---->|  Redis       |  (AP, shared)      |
|  +--------------+     +--------------+                     |
|                                                            |
|  CP = Authoritative     AP = Read-optimized                |
+-----------------------------------------------------------+
```

### CP Data (Consistency Prioritized)

Data requiring absolute correctness uses [PostgreSQL](@/glossary/postgresql.md) with serializable transaction isolation:

| Data Type | Why CP | Consequence of Inconsistency |
|-----------|--------|------------------------------|
| Security ratings (A-F grades) | Incorrect ratings create liability | Regulatory exposure, client trust damage |
| Compliance assessments (NIS2, ZKB) | Legal compliance data must be authoritative | Legal violations, audit failures |
| Agent configurations | Agents must execute correct policies | Unpredictable platform behavior |
| Audit trails | Immutable provenance chain | Regulatory non-compliance |
| User authentication | Session and credential integrity | Security vulnerability |

```elixir
# CP write path: serializable transaction
Ecto.Multi.new()
|> Ecto.Multi.insert(:rating, %SecurityRating{
  domain: "example.com",
  grade: :B,
  score: 780,
  assessed_at: DateTime.utc_now()
})
|> Ecto.Multi.insert(:audit, %AuditTrail{
  action: :rating_created,
  entity_type: "SecurityRating",
  provenance: provenance_chain
})
|> Repo.transaction(isolation_level: :serializable)
```

### AP Data (Availability Prioritized)

Data tolerating brief staleness uses ETS, [Redis](@/glossary/redis.md), or Meilisearch:

| Data Type | Why AP | Staleness Tolerance |
|-----------|--------|---------------------|
| OSINT intelligence cache | Source data refreshes hourly | Minutes to hours |
| Search indices | Near-real-time indexing acceptable | Seconds to minutes |
| Dashboard metrics | Approximate counts acceptable | Seconds |
| Agent health status | Best-effort monitoring | Seconds |
| Session state | Sticky sessions bound to specific nodes | N/A (node-local) |

```elixir
# AP read path: ETS with TTL
case PrismaticStorage.ETS.get(:osint_cache, domain) do
  {:ok, cached} when not expired?(cached) ->
    {:ok, cached.data}

  _ ->
    # Cache miss or expired: fetch from authoritative source
    {:ok, fresh} = PrismaticPerimeter.discover(domain)
    PrismaticStorage.ETS.put(:osint_cache, domain, fresh, ttl: :timer.hours(1))
    {:ok, fresh}
end
```

## Practical Implications for OSINT

OSINT intelligence data presents a nuanced CAP challenge. Raw intelligence from sources like [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), and [GreyNoise](@/glossary/greynoise.md) is inherently stale -- the data represents the state of the internet at scan time, which may be hours or days old. Applying strong consistency to inherently stale data adds latency without improving correctness.

The platform therefore treats OSINT data as AP during collection and caching, but applies CP semantics when OSINT data is synthesized into security ratings or compliance assessments. The transition from AP to CP occurs at the analysis boundary:

1. **Collection** (AP): OSINT providers are queried with best-effort availability; cached results served during provider outages
2. **Fusion** (AP): Entity resolution and knowledge graph construction tolerates eventual consistency
3. **Analysis** (CP): Security rating calculation requires consistent input; reads from PostgreSQL authoritative store
4. **Publication** (CP): Published ratings are transactionally consistent with their audit trails

## ETS vs. Distributed ETS

A key architectural decision in [BEAM](@/glossary/beam.md) distributed systems is whether to use node-local ETS tables or distributed ETS (`:dets`, Mnesia, or Horde-backed distributed ETS).

| Dimension | Local ETS | Distributed ETS |
|-----------|-----------|-----------------|
| **Read latency** | ~0.5 microseconds | ~50-500 microseconds (network hop) |
| **Consistency** | Strong (single node) | Eventual (replication lag) |
| **Availability** | Node-local only | Survives node failure |
| **Capacity** | Bound by single node memory | Aggregated cluster memory |
| **Complexity** | Trivial | Significant (conflict resolution, replication) |

The Prismatic Platform defaults to node-local ETS for read-heavy caches where each node can independently populate its cache from the authoritative [PostgreSQL](@/glossary/postgresql.md) source. This avoids the complexity of distributed ETS while accepting that different nodes may serve slightly different cache contents during the brief window between a write and cache invalidation.

## Consensus and Coordination Costs

Achieving consistency in a distributed system requires [consensus](@/glossary/consensus-algorithm.md) -- agreement among nodes on the order and outcome of operations. Classical consensus protocols (Paxos, Raft) require a majority quorum: in a 3-node cluster, at least 2 nodes must agree on every write. This has measurable latency implications.

| Operation | Local | Cross-datacenter |
|-----------|-------|-------------------|
| ETS read (no consensus) | 0.5 us | 0.5 us |
| PostgreSQL read (local replica) | 0.5 ms | 0.5 ms |
| PostgreSQL write (consensus) | 2-5 ms | 50-200 ms |
| Distributed lock acquisition | 1-5 ms | 50-200 ms |

The platform minimizes consensus operations by structuring data flows so that writes are infrequent relative to reads. A security rating is computed once and read thousands of times. The one-time consistency cost of the write is amortized across many low-latency cached reads.

## Common Misconceptions

| Misconception | Reality |
|---------------|---------|
| "You must choose 2 of 3" | Trade-off only activates during partitions; normal operation can have both C and A |
| "CP means unavailable" | CP systems reject writes during partition but can serve consistent reads from the majority partition |
| "AP means wrong answers" | AP systems serve the best available data; eventual consistency means they converge to correct state |
| "NoSQL = AP, SQL = CP" | Many NoSQL databases offer tunable consistency; PostgreSQL can be configured for AP with async replicas |
| "Partitions are rare" | In cloud environments, micro-partitions from network congestion are common; design for them |

## Related Terms

- [Distributed System](@/glossary/distributed-system.md) -- Systems governed by CAP constraints
- [Eventual Consistency](@/glossary/eventual-consistency.md) -- AP-side consistency model where replicas converge over time
- [Cluster](@/glossary/cluster.md) -- BEAM node group where CAP trade-offs are realized
- [Consensus Algorithm](@/glossary/consensus-algorithm.md) -- Protocols (Paxos, Raft) enabling CP guarantees
- [PostgreSQL](@/glossary/postgresql.md) -- CP-oriented authoritative data store for the platform
- [Redis](@/glossary/redis.md) -- AP-oriented shared cache with configurable consistency
- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Pattern for graceful degradation during partition-induced failures
- [Fault Tolerance](@/glossary/fault-tolerance.md) -- System resilience that CAP constrains but does not prevent
- [BEAM](@/glossary/beam.md) -- Virtual machine providing the distribution layer
- [Connection Pooling](@/glossary/connection-pooling.md) -- Resource management for CP database connections
- [Load Balancing](@/glossary/load-balancing.md) -- Request distribution affected by CAP trade-offs

## See Also

- [Architecture](@/architecture/_index.md) -- Distributed storage architecture and CAP decisions
- [Technologies](@/technologies/_index.md) -- Storage backend trade-offs and implementations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)