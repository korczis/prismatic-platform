+++
title = "Redis"
weight = 12
[extra]
category = "infrastructure"
description = "In-memory data store used for caching, session management, and PubSub messaging in the Prismatic Platform."
related_terms = ["ets", "postgresql", "pubsub", "connection-pooling"]
+++

## Definition

Redis is an open-source, in-memory data structure store that serves as a database, cache, message broker, and streaming engine. It supports strings, hashes, lists, sets, sorted sets, streams, and more with sub-millisecond latency. Redis provides persistence options (RDB snapshots, AOF logs) for durability, and supports clustering for horizontal scaling and high availability.

Redis is often used alongside primary databases to cache frequently accessed data and reduce load on slower storage backends.

## Context in Prismatic

The Prismatic Platform uses Redis for high-speed caching layers, session storage, and as a PubSub transport for distributed messaging across cluster nodes. API response caching in `prismatic_api` uses Redis to avoid recomputing expensive endpoint discovery results. Redis also backs rate limiting for the API gateway and stores ephemeral state that does not warrant PostgreSQL persistence.

## Key Characteristics

- **Sub-Millisecond Latency**: In-memory storage for fastest possible reads and writes
- **Data Structures**: Native support for hashes, lists, sets, sorted sets, streams
- **PubSub Capability**: Built-in publish-subscribe for real-time messaging
- **Persistence Options**: RDB and AOF for optional durability

## Related Terms

- [ETS](@/glossary/ets.md) - Erlang in-memory store complementing Redis
- [PostgreSQL](@/glossary/postgresql.md) - Primary persistent database alongside Redis
- [PubSub](@/glossary/pubsub.md) - Messaging pattern Redis supports as transport

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
