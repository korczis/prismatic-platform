# PrismaticStorageRedis — vysokovýkonný Redis adaptér pro cache a pub/sub

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_redis` je adaptér pro Prismatic Storage systém, který přes Redis poskytuje ultrarychlou in-memory cache, fronty, množiny, hash struktury a real-time pub/sub messaging. Slouží jako horká vrstva — sub-milisekundové GET/SET operace pro session storage, rate-limiting čítače, distribuované zámky, krátkodobé tokeny, leaderboardy a fan-out notifikací mezi platformovými moduly.

Implementuje pět standardních Prismatic Storage traitů: **Storable** (put/get/delete s TTL), **Identifiable** (validace/normalizace klíčů), **Queryable** (libovolné Redis příkazy + DBSIZE), **Streamable** (SCAN-based enumerace, batch zápisy), **Observable** (publish/subscribe, pattern subscriptions, named observers, listen-once). Tím se napojuje na unifikované storage rozhraní stejně jako PostgreSQL, ETS nebo Meilisearch adaptéry — kód aplikace tedy nemusí vědět, jestli pod ním běží Redis.

Architektura počítá s connection poolem (default 10, max 50), 5s timeoutem, automatickou rekonekcí a periodickým health checkem (PING + INFO + zápisový/čtecí cyklus). Měřené metriky pokrývají počet operací, cache hit/miss poměr, počet pub/sub zpráv a chyb. Doporučené nasazení: Docker s `--appendonly yes` pro perzistenci, Redis Sentinel pro HA, oddělené instance pro cache a pub/sub při vysoké zátěži. Limitace jsou inherentně Redisové — data v RAM, single-thread, žádný built-in clustering bez Sentinelu/Cluster módu, TTL je přibližný. Vhodný kdykoli je rychlost důležitější než trvanlivost.

## Original English content

# PrismaticStorageRedis
## Abstract

Redis cache backend integration for distributed caching, sessions, and high-performance data structures.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

High-performance in-memory cache and pub/sub storage adapter for Prismatic Storage system using Redis. For example, it's perfect for session caching, real-time messaging, and distributed locks.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Quick Start

```elixir
# Create an adapter instance
adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379)

# Basic caching
:ok = PrismaticStorageRedis.put(adapter, "user:123", %{name: "John"}, ttl: 3600)
{:ok, user} = PrismaticStorageRedis.get(adapter, "user:123")
:ok = PrismaticStorageRedis.delete(adapter, "user:123")

# List operations (queues)
{:ok, 1} = PrismaticStorageRedis.lpush(adapter, "tasks", %{id: 1})
{:ok, task} = PrismaticStorageRedis.lpop(adapter, "tasks")

# Set operations
{:ok, 1} = PrismaticStorageRedis.sadd(adapter, "users:online", "user:1")
{:ok, users} = PrismaticStorageRedis.smembers(adapter, "users:online")

# Pub/Sub messaging
{:ok, count} = PrismaticStorageRedis.publish(adapter, "events", %{type: "login"})
{:ok, sub_id} = PrismaticStorageRedis.subscribe(adapter, "events", fn msg ->
  IO.inspect(msg)
end)

# Observable trait for event management
{:ok, sub_id} = PrismaticStorageRedis.Observable.observe(adapter, "notifications", fn msg ->
  Logger.info("Event: #{inspect(msg)}")
end)

# Transactions
{:ok, responses} = PrismaticStorageRedis.transaction(adapter, fn adapter ->
  PrismaticStorageRedis.put(adapter, "counter", 1)
  PrismaticStorageRedis.query(adapter, ["INCR", "counter"])
end)
```elixir

## Features

- **Ultra-Fast Caching**: Sub-millisecond operations
- **Data Structures**: Strings, lists, sets, sorted sets, hashes, streams
- **Pub/Sub Messaging**: Real-time event broadcasting
- **Key Expiration**: TTL support for automatic cache invalidation
- **Transactions**: MULTI/EXEC command pipelining
- **Connection Pooling**: Efficient concurrent access
- **Observable Pattern**: Full event-driven architecture support

## Configuration

```elixir
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: "localhost",                # Redis host
  port: 6379,                       # Redis port
  database: 0,                      # Redis DB (0-15)
  timeout: 5_000,                   # Command timeout (ms)
  pool_size: 10,                    # Connection pool size
  max_connections: 50,              # Max concurrent connections
  ssl: false,                       # Enable SSL/TLS
  reconnect_interval: 1_000         # Reconnect delay (ms)
```text

## Traits

Implements the following Prismatic Storage traits:

- **Storable**: `put/4`, `get/3`, `delete/3` for cache operations
- **Identifiable**: `validate_key/1`, `normalize_key/1`, `generate_key/0`
- **Queryable**: `query/2-3`, `count/2` for arbitrary Redis commands
- **Streamable**: `stream/2`, `stream_into/3` for batch operations
- **Observable**: `publish/4`, `subscribe/4`, `unsubscribe/3` for pub/sub

## Data Structure Operations

### Lists (Queues)

```elixir
{:ok, len} = PrismaticStorageRedis.lpush(adapter, "queue", item)
{:ok, item} = PrismaticStorageRedis.lpop(adapter, "queue")
{:ok, len} = PrismaticStorageRedis.llen(adapter, "queue")
```elixir

### Sets

```elixir
{:ok, added} = PrismaticStorageRedis.sadd(adapter, "set_key", member)
{:ok, members} = PrismaticStorageRedis.smembers(adapter, "set_key")
```text

### Pub/Sub

```elixir
# Simple publish/subscribe
{:ok, subscribers} = PrismaticStorageRedis.publish(adapter, "channel", message)
{:ok, sub_id} = PrismaticStorageRedis.subscribe(adapter, "channel", handler)
:ok = PrismaticStorageRedis.unsubscribe(adapter, sub_id)

# Pattern subscriptions
{:ok, sub_id} = PrismaticStorageRedis.Observable.observe_pattern(
  adapter, "user:*:events", handler)

# Named observers
{:ok, sub_id} = PrismaticStorageRedis.Observable.register_observer(
  adapter, "log_watcher", "logs", &log_handler/1)

# One-time listeners
{:ok, msg} = PrismaticStorageRedis.Observable.listen_once(adapter, "urgent", 5_000)
```text

## Performance

| Operation | Complexity | Latency | Use Case |
|-----------|-----------|---------|----------|
| GET/SET | O(1) | <1ms | Caching |
| LPUSH/LPOP | O(1) | <1ms | Queuing |
| SADD/SMEMBERS | O(N) | <1ms | Sets |
| PUBLISH | O(N) | <1ms | Broadcasting |
| SCAN | O(N) | <10ms | Key enumeration |
| Transaction | O(N) | <5ms | Atomic multi-op |

## Health Checks

```elixir
:ok = PrismaticStorageRedis.health_check(adapter)
```text

Performs:
1. PING connectivity test
2. INFO server query
3. Write/read cycle test

## Metrics

```elixir
metrics = PrismaticStorageRedis.get_metrics(adapter)

%{
  operations: 42,        # Total PUT/DELETE operations
  queries: 15,           # Redis commands executed
  cache_hits: 8,         # Successful GET operations
  cache_misses: 2,       # Failed GET operations
  pubsub_messages: 5,    # Published messages
  errors: 0              # Error count
}
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
# Requires running Redis
redis-server

# Then in another terminal
mix test
mix test --cover
mix credo --strict
```text

## Deployment

### Local Development

```bash
docker run -d -p 6379:6379 redis:latest
```text

### Production (with persistence)

```bash
docker run -d \
  -p 6379:6379 \
  -v redis_data:/data \
  redis:latest redis-server --appendonly yes
```text

### Fly.io

```bash
fly resource create redis
fly secrets set REDIS_URL=redis://...
```text

## Integration

```elixir
# Use via PrismaticStorage unified interface
{:ok, adapter} = PrismaticStorage.new(:cache, PrismaticStorageRedis)
{:ok, data} = PrismaticStorage.get(adapter, "user:123")

# Multi-adapter fallback
data =
  case PrismaticStorageRedis.get(redis_cache, key) do
    {:ok, value} -> value
    {:error, _} -> fetch_from_database()
  end

# Cache warming
PrismaticStorageRedis.stream_into(adapter, [
  {"user:1", user_1_data},
  {"user:2", user_2_data}
])

# Event-driven architecture
{:ok, _} = PrismaticStorageRedis.Observable.observe(adapter, "system:alerts", fn alert ->
  PrismaticWeb.send_to_admins(alert)
end)
```

## Use Cases

- **Session Management**: Fast session storage with TTL
- **Rate Limiting**: Counter-based request throttling
- **Real-Time Updates**: Pub/Sub for live notifications
- **Queue Management**: Task queues and job processing
- **Cache Layer**: Reduce database load with caching
- **Leaderboards**: Sorted set rankings
- **Real-Time Analytics**: Stream processing and aggregation
- **Temporary Data**: One-time tokens, OTPs, codes

## Best Practices

### Cache Design
- Use key prefixes: `"app:resource:id"`
- Set appropriate TTLs based on data freshness
- Monitor cache hit/miss rates in metrics
- Implement cache invalidation strategies

### Pub/Sub Patterns
- Use structured topic hierarchies: `"entity:action:status"`
- Handle disconnects gracefully in listeners
- Use pattern subscriptions for dynamic routing
- Consider message ordering requirements

### Performance
- Use pipelining for batch operations
- Monitor connection pool utilization
- Consider separate instances for cache vs pub/sub
- Enable persistence for critical data

### Data Safety
- Don't store sensitive data without encryption
- Implement proper Redis persistence (RDB/AOF)
- Use Redis Sentinel for high availability
- Regular backups for disaster recovery

## Limitations

- **Memory-Based**: All data in RAM; needs persistence for durability
- **Volatile**: Data lost on restart without persistence
- **Single-Threaded**: Commands executed serially
- **No Built-in Clustering**: Use Redis Cluster or Sentinel

## Future Enhancements

- Redis Cluster support
- Redis Streams integration
- Geospatial operations
- Bloom filter support
- Advanced monitoring/metrics
- Connection pool auto-scaling

## AIAD Integration

This adapter provides **distributed caching and pub/sub messaging** for the AIAD ecosystem.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **cache-coordinator** | Distributed cache strategy | Domain Expertise |
| **pubsub-architect** | Event architecture | Tactical |
| **session-manager** | Session storage | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/health` | Redis health check |
| `/optimize` | Cache optimization |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Connection pool must maintain availability
- Pub/sub delivery must be reliable
- Cache invalidation must be immediate

---

## See Also

- [CLAUDE.md](./CLAUDE.md) - Detailed documentation
- [PrismaticStorageCore](../prismatic_storage_core) - Trait definitions
- [PrismaticStorage](../prismatic_storage) - Unified adapter interface
- [Prismatic Platform](../../docs/architecture) - System design
- [Redis Documentation](https://redis.io/documentation) - Redis reference

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- `prismatic_storage_redis` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticStorageRedis`
- `PrismaticStorageRedis.Application`
- `PrismaticStorageRedis.ConnectionPool`
- `PrismaticStorageRedis.Observable`
<!-- /RDME:MODULE-INDEX -->
