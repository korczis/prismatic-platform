# PrismaticStorageRedis Documentation

**Status**: Production-Ready
**Version**: 0.1.0
**Traits**: Storable, Identifiable, Queryable, Streamable, Observable

## Overview

PrismaticStorageRedis is a high-performance in-memory cache and pub/sub storage adapter using Redis for Prismatic Storage system. It provides ultra-fast caching, real-time messaging, data structures, and stream operations.

## Key Features

- **Ultra-Fast Caching**: Sub-millisecond read/write operations
- **Data Structures**: Strings, lists, sets, sorted sets, hashes, streams
- **Pub/Sub Messaging**: Real-time message broadcasting
- **Key Expiration**: Automatic TTL support for cache invalidation
- **Transactions**: MULTI/EXEC command pipelining
- **Connection Pooling**: Efficient connection management
- **Observable Trait**: Full event-driven architecture support

## Traits Implementation

### Storable
- `put/4`: Set cache values with optional TTL
- `get/3`: Retrieve cached values
- `delete/3`: Remove cache entries

### Identifiable
- `validate_key/1`: Ensure valid cache keys (1-512 bytes)
- `normalize_key/1`: Preserve key case
- `generate_key/0`: UUID v4 generation

### Queryable
- `query/2-3`: Execute Redis commands
- `count/2`: DBSIZE for total key count
- Data structure operations: lists, sets, hashes

### Streamable
- `stream/2`: SCAN-based key enumeration
- `stream_into/3`: Batch write operations

### Observable
- `publish/4`: Broadcast messages to channels
- `subscribe/4`: Listen to channel messages
- `unsubscribe/3`: Disconnect from channels
- Pattern subscriptions: `PSUBSCRIBE`
- Named observers: Persistent subscriptions

## Cache Operations

### Basic Caching

```elixir
adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379)

# Store with expiration
PrismaticStorageRedis.put(adapter, "user:123", %{name: "John"}, ttl: 3600)

# Retrieve
{:ok, user} = PrismaticStorageRedis.get(adapter, "user:123")

# Delete
:ok = PrismaticStorageRedis.delete(adapter, "user:123")

# Check existence
{:ok, 1} = PrismaticStorageRedis.query(adapter, ["EXISTS", "user:123"])

# Increment counter
{:ok, 5} = PrismaticStorageRedis.query(adapter, ["INCR", "counter:views"])
```

### List Operations

```elixir
# Push to list (queue)
{:ok, 1} = PrismaticStorageRedis.lpush(adapter, "queue:tasks", %{id: 1})
{:ok, 2} = PrismaticStorageRedis.lpush(adapter, "queue:tasks", %{id: 2})

# Pop from list
{:ok, task} = PrismaticStorageRedis.lpop(adapter, "queue:tasks")

# Get list length
{:ok, 0} = PrismaticStorageRedis.llen(adapter, "queue:tasks")
```

### Set Operations

```elixir
# Add to set
{:ok, 1} = PrismaticStorageRedis.sadd(adapter, "users:online", "user:1")
{:ok, 1} = PrismaticStorageRedis.sadd(adapter, "users:online", "user:2")

# Get all members
{:ok, users} = PrismaticStorageRedis.smembers(adapter, "users:online")

# Check membership
{:ok, 1} = PrismaticStorageRedis.query(adapter, ["SISMEMBER", "users:online", "user:1"])
```

## Pub/Sub Operations

### Basic Publishing

```elixir
# Publish to channel
{:ok, num_subscribers} = PrismaticStorageRedis.publish(adapter, "events", %{
  event: "user_login",
  user_id: "user:123"
})

# Subscribe with callback
{:ok, subscription_id} = PrismaticStorageRedis.subscribe(adapter, "events", fn message ->
  IO.inspect(message)
end)

# Unsubscribe
:ok = PrismaticStorageRedis.unsubscribe(adapter, subscription_id)
```

### Observable Pattern

```elixir
# Use Observable trait for event management
{:ok, sub_id} = PrismaticStorageRedis.Observable.observe(adapter, "notifications", fn msg ->
  Logger.info("Notification: #{inspect(msg)}")
end)

# Emit events
{:ok, count} = PrismaticStorageRedis.Observable.emit(adapter, "notifications", "alert", %{
  severity: "high",
  message: "System is at capacity"
})

# Stop observing
:ok = PrismaticStorageRedis.Observable.unobserve(adapter, sub_id)
```

### Pattern Subscriptions

```elixir
# Subscribe to multiple channels matching pattern
{:ok, sub_id} = PrismaticStorageRedis.Observable.observe_pattern(adapter, "user:*:events", fn msg ->
  IO.inspect(msg)
end)

# Get subscriber count
{:ok, count} = PrismaticStorageRedis.Observable.subscriber_count(adapter, "user:123:events")

# List active channels
{:ok, channels} = PrismaticStorageRedis.Observable.active_channels(adapter, pattern: "*:events")
```

### Named Observers

```elixir
# Register persistent observer
{:ok, sub_id} = PrismaticStorageRedis.Observable.register_observer(
  adapter,
  "log_watcher",
  "logs:*",
  &Logger.info/1
)

# Unregister later
:ok = PrismaticStorageRedis.Observable.unregister_observer(adapter, "log_watcher", sub_id)

# Listen once with timeout
{:ok, message} = PrismaticStorageRedis.Observable.listen_once(adapter, "urgent", 5_000)
```

## Transactions

```elixir
# MULTI/EXEC transactions
{:ok, responses} = PrismaticStorageRedis.transaction(adapter, fn _adapter ->
  PrismaticStorageRedis.put(adapter, "counter", 1)
  PrismaticStorageRedis.query(adapter, ["INCR", "counter"])
  PrismaticStorageRedis.query(adapter, ["INCR", "counter"])
end)
```

## Configuration

```elixir
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: "localhost",
  port: 6379,
  password: nil,
  database: 0,
  timeout: 5_000,
  pool_size: 10,
  max_connections: 50,
  ssl: false,
  reconnect_interval: 1_000
```

### Environment-Based Configuration

```elixir
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: System.get_env("REDIS_HOST", "localhost"),
  port: String.to_integer(System.get_env("REDIS_PORT", "6379")),
  password: System.get_env("REDIS_PASSWORD"),
  ssl: System.get_env("REDIS_SSL") == "true"
```

## Performance Characteristics

| Operation | Complexity | Latency | Use Case |
|-----------|-----------|---------|----------|
| `get/put` | O(1) | <1ms | Caching |
| `lpush/lpop` | O(1) | <1ms | Queuing |
| `sadd/smembers` | O(N) | <1ms | Set operations |
| `publish` | O(N) | <1ms | Broadcasting |
| `subscribe` | O(1) | <1ms | Event listening |
| `transaction` | O(N) | <5ms | Atomic operations |

## Connection Pool

- **Default Size**: 10
- **Max Connections**: 50
- **Timeout**: 5 seconds
- **Health Check**: 30-second intervals
- **Reconnect Interval**: 1 second

## Health Checks

The adapter performs comprehensive health checks:

1. **Connection Test**: PING Redis server
2. **Command Execution**: INFO server query
3. **Write/Read Operations**: Test CRUD cycle

```elixir
:ok = PrismaticStorageRedis.health_check(adapter)
```

## Metrics

The adapter tracks:
- `operations`: Total CRUD operations
- `queries`: Redis command count
- `cache_hits`: Successful GET operations
- `cache_misses`: Failed GET operations
- `pubsub_messages`: Published messages
- `errors`: Error count

```elixir
metrics = PrismaticStorageRedis.get_metrics(adapter)
IO.inspect(metrics)
# %{operations: 42, queries: 15, cache_hits: 8, cache_misses: 2, ...}
```

## Testing

```bash
cd apps/prismatic_storage_redis
mix test
mix test --cover
mix credo --strict
```

## Integration with Prismatic Storage

```elixir
# Use as a storage adapter
{:ok, redis} = PrismaticStorage.new(:cache, PrismaticStorageRedis)

# Multi-adapter usage with fallback
data =
  case PrismaticStorage.get(redis, "user:123") do
    {:ok, value} -> value
    {:error, _} -> fetch_from_database()
  end
```

## Best Practices

### Cache Design
- Use key prefixes: `app:resource:id`
- Set appropriate TTLs based on data freshness needs
- Monitor cache hit rates in metrics

### Pub/Sub Patterns
- Use structured topic hierarchies: `entity:action:status`
- Handle disconnects gracefully in listeners
- Use pattern subscriptions for dynamic routing

### Performance
- Use pipelining for batch operations
- Monitor connection pool utilization
- Consider separate instances for cache vs pub/sub

### Data Safety
- Use transactions for multi-step operations
- Don't store sensitive data without encryption
- Implement proper Redis persistence (RDB/AOF)

## Limitations & Considerations

1. **Memory-Based**: All data stored in RAM; use RDB/AOF for persistence
2. **Volatile**: Data lost on restart without persistence enabled
3. **Single-Threaded**: Commands execute serially; watch command latency
4. **TTL Precision**: Approximate expiration; not guaranteed exact timing

## Deployment

### Local Development
```bash
docker run -d -p 6379:6379 redis:latest
```

### Production
```bash
docker run -d \
  -p 6379:6379 \
  -v redis_data:/data \
  redis:latest redis-server --appendonly yes
```

## Future Enhancements

- [ ] Redis Cluster support
- [ ] Redis Streams integration
- [ ] Geospatial operations
- [ ] Bloom filter operations
- [ ] Advanced monitoring/metrics
- [ ] Connection pool auto-scaling

## Dependencies

- `redix ~> 1.2` (Redis client)
- `jason ~> 1.2` (JSON serialization)
- `prismatic_storage_core` (trait definitions)

## License

Same as Prismatic Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
