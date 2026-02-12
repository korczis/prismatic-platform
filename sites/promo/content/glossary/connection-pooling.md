+++
title = "Connection Pooling"
weight = 49
[extra]
category = "storage"
description = "Managed database connection reuse for performance and resource efficiency"
related_terms = ["adapter-pattern", "ets", "genserver", "supervision-tree", "redis", "duckdb", "postgresql", "ecto"]
+++

## Definition

Connection Pooling is the practice of maintaining a pool of reusable database connections rather than creating and destroying connections for each request. A pool manager (typically a GenServer-based process) allocates connections from the pool, tracks their usage, handles timeouts, and recycles connections after use. This eliminates connection establishment overhead (TCP handshake, authentication, SSL negotiation) and bounds resource consumption to prevent database server overload. In Elixir, the DBConnection library provides the standard pooling implementation.

## Context in Prismatic

Within the Prismatic Platform, connection pooling is managed by DBConnection and configured per-adapter in each umbrella application. PostgreSQL connections use configurable pool sizes tuned to each app's concurrency requirements across the 89 umbrella applications. The platform's OTP-first architecture means pools are supervised processes that automatically recover from connection failures through supervision tree restart strategies. Connection pooling is critical given the platform's multi-backend storage architecture, with separate pools for PostgreSQL (relational), Redis (caching), and other backends that require persistent connections.

## Key Characteristics

- **OTP-Supervised**: Connection pools run as supervised GenServer processes with automatic recovery from failures
- **Per-App Configuration**: Each of the 89 umbrella applications configures pool sizes independently based on concurrency needs
- **DBConnection Standard**: The Elixir DBConnection library provides the standard pooling implementation used by Ecto and other adapters
- **Bounded Resources**: Pool sizes cap maximum concurrent connections, preventing database server overload under high load

## Related Terms

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction where each adapter manages its own connection pool
- [GenServer](@/glossary/genserver.md) - Process model underlying pool management and connection tracking
- [Supervision Tree](@/glossary/supervision-tree.md) - Fault tolerance ensuring connection pools recover from failures
- [ETS](@/glossary/ets.md) - Alternative in-memory storage that avoids connection overhead entirely
- [PostgreSQL](@/glossary/postgresql.md) - Primary relational database requiring connection pooling
- [Ecto](@/glossary/ecto.md) - Database wrapper that integrates with DBConnection pooling

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
