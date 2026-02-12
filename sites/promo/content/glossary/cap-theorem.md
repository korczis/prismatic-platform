+++
title = "CAP Theorem"
weight = 32
[extra]
category = "architecture"
description = "Theorem stating distributed systems can guarantee at most two of consistency, availability, and partition tolerance"
related_terms = ["distributed-system", "eventual-consistency", "postgresql", "redis", "ets"]
+++

## Definition

The CAP theorem (Brewer's theorem) states that a distributed data store can provide at most two of three guarantees simultaneously: Consistency (all nodes see the same data at the same time), Availability (every request receives a response), and Partition tolerance (the system continues operating despite network partitions). Since network partitions are unavoidable in practice, the real choice is between consistency and availability during partitions.

## Context in Prismatic

The Prismatic Platform makes deliberate CAP trade-offs across its storage backends. PostgreSQL provides CP (consistent, partition-tolerant) guarantees for authoritative data. ETS caches and Meilisearch indices operate as AP (available, partition-tolerant) systems, accepting eventual consistency for read performance. This polyglot persistence strategy allows each data concern to choose the appropriate consistency model based on business requirements.

## Key Characteristics

- **Partition Reality**: Network partitions are inevitable; the meaningful choice is between C and A during partitions
- **Polyglot Trade-offs**: Different storage backends make different CAP choices based on their use case
- **Business-Driven Selection**: Critical data (security ratings, compliance) chooses consistency; caches choose availability

## Related Terms

- [Distributed System](@/glossary/distributed-system.md) - Systems governed by CAP constraints
- [Eventual Consistency](@/glossary/eventual-consistency.md) - AP-side consistency model
- [PostgreSQL](@/glossary/postgresql.md) - CP-oriented authoritative data store
- [ETS](@/glossary/ets.md) - AP-oriented in-memory cache layer

## See Also

- [Architecture](@/architecture/_index.md) - Distributed storage architecture
- [Technologies](@/technologies/_index.md) - Storage backend trade-offs
