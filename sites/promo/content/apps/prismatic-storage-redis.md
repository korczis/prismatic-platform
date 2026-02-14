+++
title = "Prismatic Storage Redis"
weight = 38
[extra]
icon = "bolt"
color = "red"
description = "Redis storage adapter for caching, pub/sub, and distributed state"
category = "Storage"
files = "85"
status = "Production"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [Redis](@/glossary/redis.md) implements the storage adapter [protocol](@/glossary/protocol.md) using Redis for distributed caching, cross-node state coordination, and real-time pub/sub messaging. It provides sub-millisecond access to frequently used data, distributed locks for singleton process coordination, and [message passing](@/glossary/message-passing.md) between platform components running on separate [BEAM](@/glossary/beam.md) nodes.

Within the platform's multi-level caching architecture, Redis serves as the L2 (second-level) cache. Hot data lives in [ETS](@/apps/prismatic-storage-ets.md) for microsecond access within a single node, while Redis provides millisecond access across all nodes in a cluster. When data is not found in either cache layer, it is fetched from [PostgreSQL](@/apps/prismatic-storage-ecto.md) and populated back through both cache levels.

The adapter manages [connection pooling](@/glossary/connection-pooling.md), automatic reconnection, and pipeline batching to maximize throughput. All Redis operations are instrumented with [telemetry events](@/apps/prismatic-telemetry.md) for latency monitoring and cache hit rate analysis.

## Architecture

```
Application Code
       |
  PrismaticStorageCore Behaviour (Protocol)
       |
  Redis Adapter
       |
  +----+----+----+
  |         |         |
Cache     Distributed  Pub/Sub
Manager   Coordination  Engine
  |         |         |
  +----+----+----+
       |
  Connection Pool (Redix)
       |
  Redis Server
```

The Cache Manager handles TTL-based caching with stampede prevention. The Distributed Coordination module provides locks, counters, and leader election primitives. The Pub/Sub Engine manages [channel](@/glossary/channel.md) subscriptions and message routing. All three subsystems share a connection pool managed by the Redix library with configurable pool size and overflow.

## Key Features

### Caching
- Automatic cache population on miss with configurable loaders
- TTL-based expiration with per-key and per-namespace policies
- Cache stampede prevention using probabilistic early expiration and lock-based recomputation
- Multi-level caching integration: L1 [ETS](@/apps/prismatic-storage-ets.md) + L2 Redis
- Cache invalidation via pub/sub for cross-node consistency

### Distributed Coordination
- Distributed locks with automatic [release](@/glossary/release.md) on process crash (Redlock algorithm)
- Sliding window [rate limiting](@/glossary/rate-limiting.md) with atomic Lua script execution
- Distributed counters and gauges for shared [metrics](@/glossary/metrics.md) across nodes
- Leader election for singleton [GenServer](@/glossary/genserver.md) processes in clustered deployments

### Pub/Sub
- Channel-based real-time messaging for cross-node event propagation
- Pattern-based subscriptions for wildcard channel matching
- Message serialization with configurable formats (JSON, Protocol Buffers, ETF)
- Delivery guarantees with Redis Streams for critical event channels

## Usage

```elixir
# Cache with TTL and automatic population
{:ok, entity} = PrismaticStorageRedis.fetch("entity:123", ttl: :timer.minutes(15), fn ->
  PrismaticStorageEcto.get(:entities, "123")
end)

# Distributed lock for exclusive operations
{:ok, lock} = PrismaticStorageRedis.lock("scan:example.com", ttl: 30_000)
try do
  perform_exclusive_scan("example.com")
after
  PrismaticStorageRedis.unlock(lock)
end

# Sliding window rate limiting
case PrismaticStorageRedis.rate_limit("api:user:123", limit: 100, window: 60) do
  :ok -> proceed_with_request()
  {:error, :rate_limited, retry_after} -> reject_with_retry(retry_after)
end

# Pub/sub for cross-node events
PrismaticStorageRedis.subscribe("osint:findings:*", fn channel, message ->
  process_finding(channel, message)
end)
```

## Integration Points

[Prismatic Auth](@/apps/prismatic-auth.md) uses Redis-backed rate limiting to enforce per-user and per-API-key request quotas across all nodes in the cluster. [Prismatic HAWKEYE](@/apps/prismatic-hawkeye.md) shares visitor [threat intelligence](@/glossary/threat-intelligence.md) between nodes via Redis pub/sub, ensuring all instances have current risk assessments. The [Prismatic API](@/apps/prismatic-api.md) gateway uses Redis for response caching with ETag support, reducing redundant computation for frequently requested endpoints.

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Adapter protocol definition
- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- L1 in-memory cache layer
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- Durable PostgreSQL persistence
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Cache performance metrics

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures Redis adapter conforms to the PrismaticStorageCore protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews distributed cache topology and connection pooling strategies
- [Deployment Commander](@/agents/deployment-commander-agent.md) -- Coordinates Redis cluster deployment and failover configuration

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Redis adapter provides cross-node state coordination for all platform domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract tests verify adapter protocol compliance and concurrency safety
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Cache hit rates and latency metrics emitted for performance monitoring
