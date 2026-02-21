+++
title = "Redis"
weight = 12
[extra]
category = "infrastructure"
description = "In-memory data store used for caching, session management, and PubSub messaging in the Prismatic Platform."
related_terms = ["ets", "postgresql", "pubsub", "connection-pooling"]
+++

## Definition

Redis (Remote Dictionary Server) is an open-source, in-memory data structure store that functions as a database, cache, message broker, and streaming engine. Originally created by Salvatore Sanfilippo in 2009, Redis has become one of the most widely deployed infrastructure components in modern distributed systems. Its defining characteristic is that all data resides in memory, enabling sub-millisecond read and write latency that is orders of magnitude faster than disk-based storage systems.

Unlike simple key-value caches such as Memcached, Redis provides a rich collection of native data structures---strings, hashes, lists, sets, sorted sets, bitmaps, hyperloglogs, geospatial indexes, and streams---each with dedicated atomic operations. This structural richness transforms Redis from a flat cache into a versatile data platform capable of implementing leaderboards (sorted sets), rate limiters (atomic counters with expiry), job queues (lists with blocking pops), and real-time analytics (hyperloglogs and streams) without external application logic.

Redis also supports optional persistence through RDB (point-in-time snapshots) and AOF (append-only file logging), enabling data survival across restarts. For high availability, Redis Sentinel provides automatic failover monitoring, while Redis Cluster offers horizontal sharding across multiple nodes with automatic partition tolerance. These features position Redis as both an ephemeral acceleration layer and, when configured appropriately, a durable data store for specific workloads.

## Core Data Structures

Redis's power derives from its native data structures, each optimized for specific access patterns and backed by efficient in-memory representations.

| Structure | Description | Common Operations | Use Case |
|-----------|-------------|-------------------|----------|
| **String** | Binary-safe byte sequence up to 512MB | `GET`, `SET`, `INCR`, `APPEND` | Caching, counters, simple values |
| **Hash** | Field-value map within a single key | `HGET`, `HSET`, `HMGET`, `HINCRBY` | Object storage, user profiles |
| **List** | Ordered sequence with O(1) push/pop | `LPUSH`, `RPOP`, `LRANGE`, `BLPOP` | Job queues, activity feeds |
| **Set** | Unordered collection of unique members | `SADD`, `SMEMBERS`, `SINTER`, `SUNION` | Tags, unique tracking, set operations |
| **Sorted Set** | Set with floating-point score per member | `ZADD`, `ZRANGE`, `ZRANGEBYSCORE` | Leaderboards, priority queues |
| **Stream** | Append-only log with consumer groups | `XADD`, `XREAD`, `XREADGROUP` | Event streaming, audit logs |
| **Bitmap** | Bit-level operations on strings | `SETBIT`, `GETBIT`, `BITCOUNT` | Feature flags, presence tracking |
| **HyperLogLog** | Probabilistic cardinality estimation | `PFADD`, `PFCOUNT`, `PFMERGE` | Unique visitor counting |

## Caching Patterns

Redis excels as a caching layer, and several established patterns govern how caches interact with primary data stores like [PostgreSQL](@/glossary/postgresql.md).

**Cache-Aside (Lazy Loading)** is the most common pattern: the application checks Redis first, and on a cache miss, queries the primary database, stores the result in Redis with a TTL (time-to-live), and returns the data. This pattern ensures Redis only contains data that has actually been requested.

**Write-Through** caching writes data to both Redis and the primary store simultaneously, guaranteeing cache freshness at the cost of higher write latency. **Write-Behind (Write-Back)** inverts this by writing to Redis immediately and asynchronously persisting to the database, optimizing write throughput but introducing a window of potential data loss.

```elixir
# Cache-aside pattern in Elixir with Redix
defmodule PrismaticCache do
  @ttl_seconds 300

  def fetch(key, fallback_fn) do
    case Redix.command(:redis, ["GET", key]) do
      {:ok, nil} ->
        value = fallback_fn.()
        Redix.command(:redis, ["SETEX", key, @ttl_seconds, :erlang.term_to_binary(value)])
        {:ok, value}

      {:ok, binary} ->
        {:ok, :erlang.binary_to_term(binary)}
    end
  end

  def invalidate(key) do
    Redix.command(:redis, ["DEL", key])
  end
end
```

**Cache Invalidation** remains one of the hardest problems in distributed systems. Common strategies include TTL-based expiry (simple but allows stale reads), event-driven invalidation (accurate but complex), and versioned keys (append version numbers to cache keys, increment on mutation).

## Pub/Sub Messaging

Redis includes a built-in [publish-subscribe](@/glossary/pubsub.md) messaging system that enables real-time communication between processes. Publishers send messages to named channels, and all subscribers listening on those channels receive the messages instantly. Unlike Redis's data structures, Pub/Sub messages are fire-and-forget---they are not persisted, and subscribers who are not connected at the time of publication will miss the message.

```elixir
# Publishing events
Redix.command(:redis, ["PUBLISH", "security:alerts", Jason.encode!(alert)])

# Subscribing to events (using Redix.PubSub)
{:ok, pubsub} = Redix.PubSub.start_link()
Redix.PubSub.subscribe(pubsub, "security:alerts", self())

# Receiving messages
receive do
  {:redix_pubsub, _pubsub, _ref, :message, %{channel: channel, payload: payload}} ->
    handle_alert(channel, Jason.decode!(payload))
end
```

For durable messaging where message loss is unacceptable, Redis Streams provide an alternative with consumer groups, acknowledgment tracking, and message persistence. Streams function as append-only logs where multiple consumer groups can independently read and process messages at their own pace, similar to Apache Kafka's consumer group model.

| Feature | Pub/Sub | Streams |
|---------|---------|---------|
| **Persistence** | None (fire-and-forget) | Persistent until explicitly trimmed |
| **Consumer Groups** | No | Yes, with acknowledgment |
| **Message Replay** | Not possible | Full replay from any position |
| **Backpressure** | None (subscribers must keep up) | Consumer-controlled read rate |
| **Use Case** | Real-time notifications | Event sourcing, job processing |

## Session and State Management

Redis's combination of atomic operations, key expiry, and sub-millisecond latency makes it the standard choice for web session storage across the industry. Sessions are stored as Redis hashes with a TTL matching the desired session lifetime, enabling instant session lookups without database queries.

Beyond sessions, Redis manages several categories of ephemeral state that benefit from in-memory speed but do not warrant [PostgreSQL](@/glossary/postgresql.md) persistence:

- **Rate Limiting**: Atomic `INCR` with `EXPIRE` implements sliding window rate limiters for API endpoints
- **Distributed Locks**: The Redlock algorithm coordinates exclusive access across [distributed system](@/glossary/distributed-system.md) nodes
- **Feature Flags**: Simple key-value toggles with instant propagation across all application instances
- **Temporary Tokens**: One-time-use tokens (password reset, email verification) with automatic expiry

```elixir
# Sliding window rate limiter
defmodule PrismaticRateLimiter do
  @window_seconds 60
  @max_requests 100

  def check_rate(client_id) do
    key = "rate:#{client_id}:#{div(System.system_time(:second), @window_seconds)}"

    case Redix.pipeline(:redis, [
      ["INCR", key],
      ["EXPIRE", key, @window_seconds]
    ]) do
      {:ok, [count, _]} when count <= @max_requests -> :allow
      {:ok, _} -> :deny
    end
  end
end
```

## Persistence and Durability

While Redis is fundamentally an in-memory store, it offers two persistence mechanisms for data durability across restarts.

| Mechanism | Description | Tradeoffs |
|-----------|-------------|-----------|
| **RDB (Snapshotting)** | Point-in-time binary snapshots at configurable intervals | Fast recovery, potential data loss between snapshots |
| **AOF (Append-Only File)** | Logs every write operation to disk | Minimal data loss, larger files, slower recovery |
| **RDB + AOF** | Combined approach using both mechanisms | Best durability with fast recovery via RDB and completeness via AOF |
| **No Persistence** | Pure in-memory mode | Zero disk I/O overhead, data lost on restart |

For cache-only deployments where data can be reconstructed from the primary database, disabling persistence entirely eliminates disk I/O overhead and maximizes throughput. When Redis stores authoritative data (rate limits, distributed locks, session state), AOF with `appendfsync everysec` provides a practical balance between durability and performance.

## Clustering and High Availability

Redis offers two complementary high-availability solutions:

**Redis Sentinel** monitors Redis instances and performs automatic failover when a primary node fails. Sentinel nodes form a quorum to agree on failure detection, then promote a replica to primary and reconfigure clients. This is suitable for single-shard deployments needing automatic failover.

**Redis Cluster** provides horizontal sharding across multiple nodes, distributing data across 16,384 hash slots. Each node owns a subset of slots and handles requests for keys mapping to those slots. Cluster supports automatic resharding and node addition/removal without downtime.

| Feature | Sentinel | Cluster |
|---------|----------|---------|
| **Sharding** | No (single dataset) | Yes (16,384 hash slots) |
| **Failover** | Automatic with quorum | Automatic per shard |
| **Scaling** | Vertical only | Horizontal across nodes |
| **Multi-Key Ops** | All keys accessible | Only within same hash slot |
| **Complexity** | Lower | Higher |

## Context in Prismatic

The Prismatic Platform uses Redis as a high-speed acceleration layer complementing [PostgreSQL](@/glossary/postgresql.md) as the primary persistent store. Redis serves multiple roles across the platform:

**API Response Caching**: The `prismatic_api` application caches endpoint discovery results in Redis, avoiding recomputation of expensive module introspection on every request. Cache entries carry TTLs aligned with deployment cycles, and cache invalidation triggers on application restarts.

**Rate Limiting**: API gateway rate limiting uses Redis atomic counters with sliding window algorithms, protecting backend services from traffic spikes while providing per-client fairness guarantees.

**Distributed PubSub Transport**: Redis Pub/Sub serves as a transport layer for [Phoenix.PubSub](@/glossary/pubsub.md) in multi-node deployments, enabling real-time event propagation across [cluster](@/glossary/cluster.md) nodes. LiveView dashboard updates, agent state changes, and security alerts broadcast through Redis-backed PubSub channels.

**Session Storage**: Web sessions for the LiveView dashboards are stored in Redis with automatic expiry, keeping session data close to the application tier for minimal lookup latency.

**Ephemeral State**: Temporary computation results, [backpressure](@/glossary/backpressure.md) counters, and coordination tokens that do not warrant database persistence reside in Redis with appropriate TTLs.

The platform manages Redis connections through a [connection pool](@/glossary/connection-pooling.md) supervised by OTP, ensuring that connection failures are isolated and automatically recovered without affecting other platform components.

## Performance Characteristics

| Metric | Typical Value | Notes |
|--------|---------------|-------|
| **Read Latency** | <0.1ms (local), <1ms (network) | Single-threaded event loop |
| **Write Latency** | <0.1ms (local), <1ms (network) | Atomic operations |
| **Throughput** | 100,000+ ops/sec per node | Pipeline mode increases 5-10x |
| **Memory Efficiency** | ~85 bytes overhead per key | Varies by data structure |
| **Max Key Size** | 512MB per value | Practical limit much lower |

Redis's single-threaded execution model eliminates locking overhead and ensures atomic operations without the complexity of multi-threaded synchronization. Redis 6.0+ introduced I/O threading for network operations while maintaining single-threaded command execution, improving throughput on multi-core machines without sacrificing atomicity guarantees.

## Redis vs ETS

Both Redis and [ETS (Erlang Term Storage)](@/glossary/ets.md) serve as in-memory data stores in the Prismatic Platform, but they address different requirements:

| Aspect | Redis | ETS |
|--------|-------|-----|
| **Scope** | Network-accessible, shared across nodes | Process-local to BEAM VM |
| **Persistence** | Optional (RDB/AOF) | None (process lifecycle) |
| **Data Format** | Byte strings (serialization required) | Native Erlang terms |
| **Distribution** | Built-in clustering | Manual replication needed |
| **Latency** | Network hop required | Direct memory access |
| **Use Case** | Cross-service caching, distributed state | Local caching, registries |

The platform uses ETS for high-frequency, node-local lookups (agent registries, module caches) and Redis for data that must be shared across nodes or survive process restarts.

## Related Terms

- [PostgreSQL](@/glossary/postgresql.md) - Primary persistent database that Redis accelerates through caching
- [PubSub](@/glossary/pubsub.md) - Messaging pattern that Redis implements as a transport layer
- [Connection Pooling](@/glossary/connection-pooling.md) - Pool management for Redis client connections
- [Cluster](@/glossary/cluster.md) - Distributed deployment topology Redis supports natively
- [Backpressure](@/glossary/backpressure.md) - Flow control mechanism using Redis counters
- [Distributed System](@/glossary/distributed-system.md) - Architecture pattern requiring shared state management
- [Rate Limiting](@/glossary/rate-limiting.md) - Traffic control implemented with Redis atomic operations
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Fault tolerance pattern applied to Redis connections
- [Message Passing](@/glossary/message-passing.md) - Communication paradigm that Redis Pub/Sub extends across network boundaries
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern implementable with Redis Streams

## See Also

- [prismatic_storage_redis](../../../apps/prismatic_storage_redis/README.md) -- Redis storage adapter
- [prismatic_storage_core](../../../apps/prismatic_storage_core/README.md) -- Storage behaviour definitions including caching
- [prismatic_storage_ets](../../../apps/prismatic_storage_ets/README.md) -- In-memory alternative for development
- [Architecture](@/architecture/_index.md) -- Platform architecture and data flow patterns
- [Apps](@/apps/_index.md) -- Applications consuming Redis services

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)