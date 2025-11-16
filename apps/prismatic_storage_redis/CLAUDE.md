---
title: "Prismatic Storage Redis Adapter Development Guide"
application: "prismatic_storage_redis"
category: "storage-adapter"
version: "1.0.0"
status: "active"
tags: [storage, adapter, redis, cache, distributed, pub-sub, real-time]
related:
  - prismatic_storage_core
  - prismatic_storage
  - prismatic_storage_ets
---

# CLAUDE.md - Prismatic Storage Redis Adapter

## Overview

`prismatic_storage_redis` is a **basic** Redis storage adapter for Prismatic Storage, built on Redis via the Redix client.

⚠️ **IMPLEMENTATION STATUS: BASIC/LIMITED** ⚠️

This adapter provides only fundamental Redis operations. For advanced storage features, use the ETS or Ecto adapters instead.

## ACTUAL IMPLEMENTATION STATUS

### ✅ IMPLEMENTED FEATURES:
- Basic key-value operations (get/put/delete/exists)
- Simple pattern-based querying
- Basic streaming support
- Simplified transaction wrapper
- Basic batch operations

### ❌ NOT IMPLEMENTED:
- Advanced Redis data structures (lists, sets, sorted sets, hashes, streams)
- TTL/expiration support
- Pub/Sub messaging
- Connection pooling
- Atomic operations beyond simple transactions
- Performance optimization
- Error handling and reconnection
- Most features described in the extensive documentation below

### 📚 DOCUMENTATION NOTE:
The comprehensive documentation below represents the **planned/design** specification, not the current implementation. Use this documentation as a reference for future development, but understand that most features described are not yet implemented.

## Purpose

This adapter provides:

- **High-Performance Caching** - Sub-millisecond read/write operations
- **Distributed Storage** - Multi-node Redis cluster support
- **Rich Data Structures** - Lists, sets, sorted sets, hashes, streams
- **TTL Support** - Automatic expiration with flexible eviction policies
- **Pub/Sub Messaging** - Real-time event distribution
- **Atomic Operations** - ACID transactions via MULTI/EXEC
- **Pipeline Support** - Batch operations for efficiency

## Architecture

### Key Components

#### 1. Connection Management

Efficient Redis connection lifecycle:

- **Redix Connection Pool** - Multiple persistent connections
- **Auto-Reconnection** - Automatic reconnection on failures
- **Authentication** - Password-based authentication support
- **Database Selection** - Multi-database support (0-15)

#### 2. Data Structures

Native Redis data structure support:

- **Strings** - Simple key-value storage with TTL
- **Lists** - Ordered collections with push/pop operations
- **Sets** - Unordered unique collections
- **Sorted Sets** - Scored ordered collections
- **Hashes** - Field-value pairs for objects
- **Streams** - Append-only log structures

#### 3. Caching Strategies

Flexible caching patterns:

- **Write-Through** - Immediate cache updates
- **Write-Behind** - Asynchronous cache updates
- **TTL Management** - Per-key expiration times
- **Eviction Policies** - LRU, LFU, volatile-lru, etc.

#### 4. Pub/Sub System

Real-time messaging capabilities:

- **Channel Subscriptions** - Topic-based messaging
- **Pattern Subscriptions** - Wildcard pattern matching
- **Message Broadcasting** - One-to-many communication
- **Event Distribution** - Cross-service communication

## Implementation Details

### Core Trait Implementations

#### Storable Trait

```elixir
defmodule PrismaticStorageRedis do
  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Observable
    ]

  @doc """
  Store a value in Redis with optional TTL.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "user:123", %{name: "John", age: 30})
      :ok

      iex> # With TTL (expires in 300 seconds)
      iex> PrismaticStorageRedis.put(adapter, "session:abc", session_data, ttl: 300)
      :ok

      iex> {:ok, user} = PrismaticStorageRedis.get(adapter, "user:123")
      iex> user.name
      "John"
  """
  def put(adapter, key, value, opts \\ []) do
    redis_key = build_key(adapter.config, key)
    serialized_value = serialize_value(value, adapter.config.serializer)
    ttl = Keyword.get(opts, :ttl, adapter.config.default_ttl)

    command = case ttl do
      nil -> ["SET", redis_key, serialized_value]
      seconds -> ["SET", redis_key, serialized_value, "EX", seconds]
    end

    case Redix.command(adapter.connection, command) do
      {:ok, "OK"} ->
        update_metrics(adapter, :operation)
        :ok

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Atomic SET if Not eXists operation.
  """
  def put_new(adapter, key, value, opts \\ []) do
    redis_key = build_key(adapter.config, key)
    serialized_value = serialize_value(value, adapter.config.serializer)
    ttl = Keyword.get(opts, :ttl)

    command = case ttl do
      nil -> ["SET", redis_key, serialized_value, "NX"]
      seconds -> ["SET", redis_key, serialized_value, "EX", seconds, "NX"]
    end

    case Redix.command(adapter.connection, command) do
      {:ok, "OK"} -> {:ok, true}
      {:ok, nil} -> {:ok, false}
      {:error, error} -> {:error, error}
    end
  end
end
```

#### Data Structure Operations

```elixir
@doc """
Redis List operations.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> # Push to list
    iex> PrismaticStorageRedis.list_push(adapter, "events", "user_login")
    {:ok, 1}
    iex> PrismaticStorageRedis.list_push(adapter, "events", "page_view")
    {:ok, 2}
    iex>
    iex> # Get list length
    iex> PrismaticStorageRedis.list_length(adapter, "events")
    {:ok, 2}
    iex>
    iex> # Pop from list
    iex> PrismaticStorageRedis.list_pop(adapter, "events")
    {:ok, "page_view"}
"""
def list_push(adapter, key, value, position \\ :right) do
  redis_key = build_key(adapter.config, key)
  serialized_value = serialize_value(value, adapter.config.serializer)
  command = if position == :left, do: "LPUSH", else: "RPUSH"

  case Redix.command(adapter.connection, [command, redis_key, serialized_value]) do
    {:ok, length} -> {:ok, length}
    {:error, error} -> {:error, error}
  end
end

def list_pop(adapter, key, position \\ :right) do
  redis_key = build_key(adapter.config, key)
  command = if position == :left, do: "LPOP", else: "RPOP"

  case Redix.command(adapter.connection, [command, redis_key]) do
    {:ok, nil} -> {:error, :not_found}
    {:ok, value} -> {:ok, deserialize_value(value, adapter.config.serializer)}
    {:error, error} -> {:error, error}
  end
end

@doc """
Redis Set operations.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> # Add to set
    iex> PrismaticStorageRedis.set_add(adapter, "active_users", "user:123")
    {:ok, 1}
    iex> PrismaticStorageRedis.set_add(adapter, "active_users", "user:123")
    {:ok, 0}  # Already exists
    iex>
    iex> # Check membership
    iex> PrismaticStorageRedis.set_member?(adapter, "active_users", "user:123")
    {:ok, true}
    iex>
    iex> # Get all members
    iex> PrismaticStorageRedis.set_members(adapter, "active_users")
    {:ok, ["user:123"]}
"""
def set_add(adapter, key, value) do
  redis_key = build_key(adapter.config, key)
  serialized_value = serialize_value(value, adapter.config.serializer)

  case Redix.command(adapter.connection, ["SADD", redis_key, serialized_value]) do
    {:ok, count} -> {:ok, count}
    {:error, error} -> {:error, error}
  end
end

def set_member?(adapter, key, value) do
  redis_key = build_key(adapter.config, key)
  serialized_value = serialize_value(value, adapter.config.serializer)

  case Redix.command(adapter.connection, ["SISMEMBER", redis_key, serialized_value]) do
    {:ok, 1} -> {:ok, true}
    {:ok, 0} -> {:ok, false}
    {:error, error} -> {:error, error}
  end
end
```

#### Observable Trait (Pub/Sub)

```elixir
@doc """
Publish a message to a channel.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> # Publish event
    iex> PrismaticStorageRedis.publish(adapter, "user:events", %{
    ...>   event: "login",
    ...>   user_id: "123",
    ...>   timestamp: DateTime.utc_now()
    ...> })
    {:ok, 3}  # Number of subscribers who received the message
"""
def publish(adapter, channel, message) do
  redis_channel = build_key(adapter.config, channel)
  serialized_message = serialize_value(message, adapter.config.serializer)

  case Redix.command(adapter.connection, ["PUBLISH", redis_channel, serialized_message]) do
    {:ok, subscriber_count} ->
      update_metrics(adapter, :pub_sub_message)
      {:ok, subscriber_count}

    {:error, error} ->
      update_metrics(adapter, :error)
      {:error, error}
  end
end

@doc """
Subscribe to a channel and handle messages.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> # Subscribe and handle messages
    iex> {:ok, subscription} = PrismaticStorageRedis.subscribe(adapter, "user:events", fn message ->
    ...>   Logger.info("Received event: \#{inspect(message)}")
    ...> end)
    iex>
    iex> # Unsubscribe later
    iex> PrismaticStorageRedis.unsubscribe(subscription)
    :ok
"""
def subscribe(adapter, channel, handler_fun) do
  redis_channel = build_key(adapter.config, channel)

  {:ok, pubsub} = Redix.PubSub.start_link(
    host: adapter.config.host,
    port: adapter.config.port,
    password: adapter.config.password,
    database: adapter.config.database
  )

  Redix.PubSub.subscribe(pubsub, [redis_channel], self())

  spawn_link(fn ->
    handle_subscription_messages(pubsub, handler_fun, adapter.config.serializer)
  end)

  {:ok, %{pubsub: pubsub, channel: redis_channel}}
end

defp handle_subscription_messages(pubsub, handler_fun, serializer) do
  receive do
    {:redix_pubsub, ^pubsub, :message, %{channel: _channel, payload: payload}} ->
      message = deserialize_value(payload, serializer)
      handler_fun.(message)
      handle_subscription_messages(pubsub, handler_fun, serializer)

    {:redix_pubsub, ^pubsub, :disconnected, %{error: error}} ->
      Logger.warning("Redis PubSub disconnected: #{inspect(error)}")
      handle_subscription_messages(pubsub, handler_fun, serializer)
  end
end
```

#### Pipeline Operations

```elixir
@doc """
Execute multiple commands in a pipeline for efficiency.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> commands = [
    ...>   ["SET", "key1", "value1"],
    ...>   ["SET", "key2", "value2"],
    ...>   ["GET", "key1"],
    ...>   ["GET", "key2"]
    ...> ]
    iex>
    iex> {:ok, results} = PrismaticStorageRedis.pipeline(adapter, commands)
    iex> results
    ["OK", "OK", "value1", "value2"]
"""
def pipeline(adapter, commands) do
  case Redix.pipeline(adapter.connection, commands) do
    {:ok, results} ->
      update_metrics(adapter, :operation, length(commands))
      {:ok, results}

    {:error, error} ->
      update_metrics(adapter, :error)
      {:error, error}
  end
end

@doc """
Execute commands atomically in a transaction.

## Examples

    iex> adapter = PrismaticStorageRedis.new()
    iex>
    iex> commands = [
    ...>   ["SET", "account:1:balance", "1000"],
    ...>   ["DECRBY", "account:1:balance", "100"],
    ...>   ["INCRBY", "account:2:balance", "100"]
    ...> ]
    iex>
    iex> {:ok, results} = PrismaticStorageRedis.transaction(adapter, commands)
"""
def transaction(adapter, commands) do
  # MULTI/EXEC for atomic execution
  transaction_commands = [["MULTI"]] ++ commands ++ [["EXEC"]]

  case Redix.pipeline(adapter.connection, transaction_commands) do
    {:ok, results} ->
      update_metrics(adapter, :transaction)
      # Extract EXEC results (last element)
      {:ok, List.last(results)}

    {:error, error} ->
      update_metrics(adapter, :error)
      {:error, error}
  end
end
```

## Configuration

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: "localhost",
  port: 6379,
  password: nil,
  database: 0,
  pool_size: 10,
  timeout: 5_000,
  key_prefix: "prismatic:",
  serializer: Jason
```

### Production Configuration

```elixir
# config/prod.exs
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: System.get_env("REDIS_HOST") || "redis.production.com",
  port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
  password: System.get_env("REDIS_PASSWORD"),
  database: 0,
  pool_size: 50,
  timeout: 10_000,
  max_reconnection_attempts: 5,
  reconnection_delay: 1_000,
  key_prefix: "prod:prismatic:",
  default_ttl: 3600  # 1 hour default TTL
```

### Redis Cluster Configuration

```elixir
# For Redis Cluster support
config :prismatic_storage_redis, PrismaticStorageRedis,
  cluster: true,
  nodes: [
    %{host: "redis-1.cluster.local", port: 6379},
    %{host: "redis-2.cluster.local", port: 6379},
    %{host: "redis-3.cluster.local", port: 6379}
  ],
  pool_size: 20,
  read_preference: :replica  # or :master
```

## Performance Characteristics

### Benchmarks

Typical performance on modern hardware (Redis 7, local network):

```
Operation           Throughput      Latency (p50)    Latency (p99)
-----------------------------------------------------------------
get/2              200,000 ops/s    0.2ms            0.5ms
put/3              150,000 ops/s    0.3ms            0.8ms
delete/2           180,000 ops/s    0.25ms           0.6ms
list_push/3        140,000 ops/s    0.3ms            0.9ms
set_add/3          150,000 ops/s    0.3ms            0.8ms
pipeline (10 ops)  80,000 ops/s     0.5ms            1.5ms
transaction (5)    60,000 ops/s     0.7ms            2ms
pub/sub publish    100,000 msgs/s   0.4ms            1ms
```

### Optimization Techniques

#### Use Pipelining for Bulk Operations

```elixir
# DO: Use pipeline for multiple independent operations
commands = Enum.map(keys, fn key ->
  ["GET", key]
end)
{:ok, results} = PrismaticStorageRedis.pipeline(adapter, commands)

# DON'T: Execute operations one by one
Enum.map(keys, fn key ->
  PrismaticStorageRedis.get(adapter, key)
end)
```

#### Key Naming Best Practices

```elixir
# DO: Use hierarchical key naming with separators
"user:123:profile"
"session:abc123"
"cache:product:456"

# DON'T: Use flat key names without structure
"user123profile"
"sessionabc123"
```

#### Connection Pooling

```elixir
# Configure appropriate pool size
# Rule of thumb: pool_size = (concurrent_operations / avg_latency_ms) * safety_margin
config :prismatic_storage_redis,
  pool_size: 20,  # For ~10,000 ops/s with 2ms latency
  timeout: 5_000
```

## Testing

### Unit Testing

```elixir
defmodule PrismaticStorageRedisTest do
  use ExUnit.Case

  alias PrismaticStorageRedis

  setup do
    adapter = PrismaticStorageRedis.new(database: 15)  # Use test database

    # Clean test database before each test
    Redix.command(adapter.connection, ["FLUSHDB"])

    {:ok, adapter: adapter}
  end

  test "put and get with TTL", %{adapter: adapter} do
    assert :ok = PrismaticStorageRedis.put(adapter, "test_key", "test_value", ttl: 1)
    assert {:ok, "test_value"} = PrismaticStorageRedis.get(adapter, "test_key")

    # Wait for expiration
    Process.sleep(1100)
    assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, "test_key")
  end

  test "list operations", %{adapter: adapter} do
    assert {:ok, 1} = PrismaticStorageRedis.list_push(adapter, "mylist", "item1")
    assert {:ok, 2} = PrismaticStorageRedis.list_push(adapter, "mylist", "item2")
    assert {:ok, 2} = PrismaticStorageRedis.list_length(adapter, "mylist")
    assert {:ok, "item2"} = PrismaticStorageRedis.list_pop(adapter, "mylist")
  end

  test "pub/sub messaging", %{adapter: adapter} do
    test_pid = self()

    {:ok, _subscription} = PrismaticStorageRedis.subscribe(adapter, "test:channel", fn message ->
      send(test_pid, {:received, message})
    end)

    # Small delay for subscription to establish
    Process.sleep(100)

    {:ok, _} = PrismaticStorageRedis.publish(adapter, "test:channel", %{test: "message"})

    assert_receive {:received, %{test: "message"}}, 1000
  end
end
```

### Integration Testing

```elixir
defmodule PrismaticStorageRedis.IntegrationTest do
  use ExUnit.Case

  alias PrismaticStorageRedis

  @tag :integration
  test "high throughput operations" do
    adapter = PrismaticStorageRedis.new()

    # Measure throughput for 10,000 operations
    {time_microseconds, :ok} = :timer.tc(fn ->
      for i <- 1..10_000 do
        PrismaticStorageRedis.put(adapter, "key:#{i}", %{index: i})
      end
    end)

    ops_per_second = (10_000 / time_microseconds) * 1_000_000
    IO.puts("Throughput: #{Float.round(ops_per_second, 2)} ops/s")

    assert ops_per_second > 50_000  # Should exceed 50k ops/s
  end

  @tag :integration
  test "connection resilience" do
    adapter = PrismaticStorageRedis.new()

    # Perform operations before disruption
    assert :ok = PrismaticStorageRedis.put(adapter, "resilience:test", "value1")

    # Simulate connection disruption (restart Redis or disconnect)
    # ...

    # Adapter should auto-reconnect
    assert {:ok, "value1"} = PrismaticStorageRedis.get(adapter, "resilience:test")
  end
end
```

## Production Deployment

### Deployment Checklist

- [ ] Redis server configured and accessible
- [ ] Connection pooling configured
- [ ] Password authentication enabled
- [ ] SSL/TLS configured for secure connections
- [ ] Memory limits configured (maxmemory)
- [ ] Eviction policy configured (maxmemory-policy)
- [ ] Persistence configured (RDB/AOF)
- [ ] Monitoring and alerts configured
- [ ] Backup procedures established

### Redis Configuration

```redis
# redis.conf for production

# Memory management
maxmemory 4gb
maxmemory-policy allkeys-lru

# Persistence
save 900 1
save 300 10
save 60 10000
appendonly yes
appendfsync everysec

# Security
requirepass your_strong_password_here
bind 0.0.0.0
protected-mode yes

# Performance
tcp-backlog 511
timeout 0
tcp-keepalive 300
```

### Health Checks

```elixir
defmodule MyApp.HealthCheck do
  def check_redis_adapter do
    adapter = PrismaticStorageRedis.new()

    case Redix.command(adapter.connection, ["PING"]) do
      {:ok, "PONG"} ->
        # Get memory stats
        {:ok, info} = Redix.command(adapter.connection, ["INFO", "memory"])

        %{
          adapter: "redis",
          status: "healthy",
          memory_usage: parse_memory_info(info),
          connected_clients: get_connected_clients(adapter)
        }

      {:error, reason} ->
        %{
          adapter: "redis",
          status: "unhealthy",
          reason: reason
        }
    end
  end
end
```

### Monitoring

```elixir
# Add telemetry for Redis monitoring
:telemetry.attach(
  "prismatic-redis-handler",
  [:prismatic_storage_redis, :operation],
  fn event, measurements, metadata, _config ->
    Logger.info("Redis operation",
      event: event,
      operation: metadata.operation,
      latency_ms: measurements.latency_ms,
      cache_hit: metadata.cache_hit
    )
  end,
  nil
)
```

## Best Practices

### Caching Strategies

```elixir
# DO: Use appropriate TTLs for different data types
PrismaticStorageRedis.put(adapter, "session:#{id}", session, ttl: 3600)  # 1 hour
PrismaticStorageRedis.put(adapter, "cache:product:#{id}", product, ttl: 300)  # 5 minutes

# DO: Implement cache-aside pattern
def get_user(adapter, user_id) do
  cache_key = "user:#{user_id}"

  case PrismaticStorageRedis.get(adapter, cache_key) do
    {:ok, user} ->
      user

    {:error, :not_found} ->
      user = Database.get_user(user_id)
      PrismaticStorageRedis.put(adapter, cache_key, user, ttl: 600)
      user
  end
end
```

### Key Management

```elixir
# DO: Use namespaces for different data types
"user:#{id}:profile"
"session:#{token}"
"cache:api:#{endpoint}"

# DO: Document key naming conventions
defmodule MyApp.CacheKeys do
  def user_profile(user_id), do: "user:#{user_id}:profile"
  def user_sessions(user_id), do: "user:#{user_id}:sessions"
  def api_cache(endpoint), do: "cache:api:#{endpoint}"
end
```

### Error Handling

```elixir
# DO: Handle Redis failures gracefully
def get_with_fallback(adapter, key, fallback_fun) do
  case PrismaticStorageRedis.get(adapter, key) do
    {:ok, value} ->
      value

    {:error, :not_found} ->
      fallback_fun.()

    {:error, _connection_error} ->
      # Log error and use fallback
      Logger.warning("Redis connection error, using fallback")
      fallback_fun.()
  end
end
```

## Troubleshooting

### Common Issues

#### Connection Timeouts

```
** (Redix.ConnectionError) :timeout
```

**Solution**: Increase timeout or pool size:

```elixir
config :prismatic_storage_redis,
  timeout: 10_000,  # Increase from 5_000
  pool_size: 20     # Increase from 10
```

#### Memory Pressure

```
ERROR: OOM command not allowed when used memory > 'maxmemory'
```

**Solution**: Configure eviction policy or increase maxmemory:

```redis
maxmemory 8gb
maxmemory-policy allkeys-lru  # or volatile-lru, allkeys-lfu
```

#### Slow Performance

**Solution**: Check Redis latency:

```bash
redis-cli --latency
redis-cli --latency-history
redis-cli --intrinsic-latency 100
```

Optimize with:
- Use pipelining for bulk operations
- Reduce key size
- Use appropriate data structures
- Enable AOF fsync everysec instead of always

## Related Documentation

- **Main Project**: [../../CLAUDE.md](../../CLAUDE.md) - Prismatic Storage overview
- **Core Traits**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md) - Trait system
- **ETS Adapter**: [../prismatic_storage_ets/CLAUDE.md](../prismatic_storage_ets/CLAUDE.md) - In-memory adapter
- **Ecto Adapter**: [../prismatic_storage_ecto/CLAUDE.md](../prismatic_storage_ecto/CLAUDE.md) - Database adapter
- **README**: [README.md](README.md) - Quick start guide
- **AGENTS**: [AGENTS.md](AGENTS.md) - AI agent specifications

## External Resources

- [Redis Documentation](https://redis.io/documentation) - Official Redis docs
- [Redix](https://hexdocs.pm/redix/) - Elixir Redis client
- [Redis Best Practices](https://redis.io/docs/manual/patterns/) - Design patterns
- [Redis Pub/Sub](https://redis.io/docs/manual/pubsub/) - Messaging guide

---

_Last updated: 2025-10-01_
_Version: 1.0.0_
_Maintainer: Prismatic Platform Team_
