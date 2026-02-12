+++
title = "Distributed System"
weight = 14
[extra]
category = "architecture"
description = "Computing system where components on networked computers coordinate through message passing"
related_terms = ["cap-theorem", "eventual-consistency", "cluster", "message-passing", "consensus-algorithm"]
+++

## Definition

A distributed system is a collection of independent computing nodes that communicate through message passing to coordinate actions and share state, appearing to users as a single coherent system. Distributed systems must handle partial failures, network partitions, clock skew, and message ordering challenges. They offer horizontal scalability and fault tolerance at the cost of increased complexity.

## Context in Prismatic

The Prismatic Platform is built on the BEAM VM, which provides native distributed computing primitives. Elixir nodes can form clusters with transparent message passing, distributed process registries, and global state coordination. The PrismaticSupervisor supports Horde-based distributed supervision for production clusters, and the platform's storage layer spans multiple distributed backends including PostgreSQL, Redis, Meilisearch, and KuzuDB.

## Key Characteristics

- **Transparent Distribution**: BEAM's location-transparent message passing allows processes to communicate across nodes identically to local calls
- **Partition Tolerance**: Platform components continue operating during network partitions with graceful degradation
- **Horizontal Scalability**: Additional nodes can be added to the cluster to increase processing capacity

## Related Terms

- [CAP Theorem](@/glossary/cap-theorem.md) - Fundamental theorem constraining distributed system guarantees
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model for distributed replicas
- [Cluster](@/glossary/cluster.md) - Connected group of BEAM nodes forming the distributed system
- [Message Passing](@/glossary/message-passing.md) - Communication primitive between distributed processes

## See Also

- [Architecture](@/architecture/_index.md) - Distributed platform architecture
- [Technologies](@/technologies/_index.md) - BEAM distributed computing
