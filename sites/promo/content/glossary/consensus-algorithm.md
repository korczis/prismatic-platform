+++
title = "Consensus Algorithm"
weight = 33
[extra]
category = "architecture"
description = "Protocol enabling distributed nodes to agree on a single value despite failures"
related_terms = ["distributed-system", "cap-theorem", "cluster", "fault-tolerance", "eventual-consistency"]
+++

## Definition

A consensus algorithm is a protocol that enables a group of distributed nodes to agree on a single value or sequence of values even when some nodes fail or network messages are lost. Classic consensus algorithms include Paxos, Raft, and PBFT. They are fundamental to distributed databases, leader election, and replicated state machines, providing the theoretical foundation for strong consistency in partitioned networks.

## Context in Prismatic

The Prismatic Platform leverages consensus indirectly through its distributed infrastructure. PostgreSQL uses write-ahead logging and replication consensus for data durability. When running in distributed mode with Horde, the platform uses CRDT-based (Conflict-free Replicated Data Type) consensus for distributed process registry and supervision. The BEAM VM's built-in `global` module provides leader election for distributed named processes across the cluster.

## Key Characteristics

- **Agreement Guarantee**: All non-faulty nodes eventually agree on the same value despite partial failures
- **Fault Tolerance**: Algorithms tolerate a defined number of node failures (typically minority of nodes)
- **Ordering**: Consensus establishes a total order of operations critical for replicated state machines

## Related Terms

- [Distributed System](@/glossary/distributed-system.md) - Systems requiring consensus for coordination
- [CAP Theorem](@/glossary/cap-theorem.md) - Theoretical constraints on consensus achievability
- [Cluster](@/glossary/cluster.md) - Node group participating in consensus protocols
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Resilience property enabled by consensus

## See Also

- [Architecture](@/architecture/_index.md) - Distributed coordination design
- [Technologies](@/technologies/_index.md) - Consensus implementations
