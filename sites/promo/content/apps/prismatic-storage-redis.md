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

Prismatic Storage Redis implements the storage adapter protocol using Redis for caching, distributed state management, and pub/sub messaging. It provides sub-millisecond access to frequently used data, distributed locks for coordination, and real-time message passing between platform components.

## Key Features

### Caching
- Automatic cache population and invalidation
- TTL-based expiration with configurable policies
- Cache stampede prevention (lock-based)
- Multi-level caching (L1 ETS + L2 Redis)

### Distributed Coordination
- Distributed locks with automatic release
- Rate limiting with sliding window
- Distributed counters and gauges
- Leader election for singleton processes

### Pub/Sub
- Channel-based real-time messaging
- Pattern-based subscriptions
- Message serialization with Protocol Buffers
- Delivery guarantees with Redis Streams

## Usage

```elixir
# Cache with TTL
PrismaticStorageRedis.cache("entity:123", entity, ttl: :timer.minutes(15))

# Distributed lock
{:ok, lock} = PrismaticStorageRedis.lock("scan:example.com", ttl: 30_000)

# Rate limiting
case PrismaticStorageRedis.rate_limit("api:user:123", limit: 100, window: 60) do
  :ok -> proceed()
  {:error, :rate_limited} -> reject()
end
```
