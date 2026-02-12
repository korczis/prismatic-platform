+++
title = "Mnesia"
weight = 42
[extra]
category = "technology"
description = "Distributed real-time database built into the Erlang/OTP runtime"
related_terms = ["ets", "otp", "beam", "cluster", "distributed-system", "postgresql"]
+++

## Definition

Mnesia is a distributed, real-time database management system built into the Erlang/OTP platform. It combines the speed of in-memory ETS storage with optional disk persistence, ACID transactions, and automatic data replication across BEAM nodes. Mnesia supports both RAM-only and disc-backed table types, pattern-based queries via QLC, and transparent failover. Unlike external databases, Mnesia runs inside the BEAM virtual machine, storing native Erlang terms without serialization overhead.

## Context in Prismatic

The Prismatic Platform evaluates Mnesia for distributed state scenarios where cross-node data sharing is required without external database dependencies. While PostgreSQL serves as the primary persistent store and ETS handles local caching, Mnesia occupies the niche of distributed in-memory state that must survive node restarts. Cluster formation in the PrismaticSupervisor Horde backend and distributed agent coordination across BEAM nodes are potential Mnesia integration points within the platform's 89-app umbrella architecture.

## Key Characteristics

- **Native BEAM Integration**: Runs inside the VM with zero serialization cost for Erlang/Elixir terms
- **Flexible Persistence**: Tables can be RAM-only, disc-only, or RAM-plus-disc for performance-durability tradeoffs
- **Distributed Transactions**: ACID transactions span multiple nodes with automatic two-phase commit
- **Schema Evolution**: Table schemas can be modified at runtime without downtime across the cluster

## Related Terms

- [ETS](@/glossary/ets.md) - In-memory storage that Mnesia extends with persistence and distribution
- [OTP](@/glossary/otp.md) - Runtime platform that includes Mnesia as a standard application
- [BEAM](@/glossary/beam.md) - Virtual machine hosting Mnesia processes natively
- [Cluster](@/glossary/cluster.md) - Multi-node deployment where Mnesia replicates data
- [PostgreSQL](@/glossary/postgresql.md) - External relational database complementing Mnesia for heavy persistence

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
