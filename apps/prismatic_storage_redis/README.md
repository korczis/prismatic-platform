# Prismatic Storage Redis - Distributed Caching Adapter
## 📑 Navigation

- **[← Back to Apps](../README.md)** - All applications
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository



A high-performance distributed caching adapter for Prismatic Storage, built on Redis. This adapter provides lightning-fast distributed caching, pub/sub messaging, atomic operations, and advanced data structures for scalable applications.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_redis.svg)](https://hex.pm/packages/prismatic_storage_redis)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_redis/)

## Overview

Prismatic Storage Redis leverages Redis's battle-tested in-memory data structure store to provide distributed caching, session storage, real-time messaging, and advanced data operations across multiple application instances.

## Key Features

- **⚡ Lightning Fast** - Sub-millisecond response times with in-memory storage
- **🌐 Distributed** - Shared cache across multiple application instances
- **📡 Pub/Sub Messaging** - Real-time event broadcasting and subscriptions
- **🔒 Atomic Operations** - Thread-safe operations with ACID guarantees
- **⏰ TTL Support** - Automatic expiration with flexible TTL management
- **📊 Advanced Data Types** - Lists, sets, sorted sets, hashes, and more
- **🔄 Persistence** - Optional data persistence with RDB and AOF
- **📈 Monitoring** - Built-in metrics and connection health monitoring

## Installation

Add `prismatic_storage_redis` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_redis, "~> 0.1.0"},
    {:redix, "~> 1.2"}
  ]
end
```

## Quick Start

### Redis Setup

First, start a Redis instance:

```bash
# Using Docker
docker run --name redis -p 6379:6379 -d redis:7-alpine

# Or install locally (macOS)
brew install redis
redis-server

# Or install locally (Ubuntu)
sudo apt-get install redis-server
redis-server
```

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    cache: {PrismaticStorageRedis, [
      host: "localhost",
      port: 6379,
      database: 0,
      password: nil
    ]}
  ]
```

### Basic Usage

```elixir
# Create adapter instance
adapter = PrismaticStorageRedis.new([
  host: "localhost",
  port: 6379,
  database: 0,
  pool_size: 10
])

# Store data
user_data = %{name: "John Doe", email: "john@example.com", active: true}
PrismaticStorageRedis.put(adapter, "user:123", user_data)

# Store with TTL
PrismaticStorageRedis.put(adapter, "session:abc", session_data, ttl: 3600)

# Retrieve data
{:ok, user} = PrismaticStorageRedis.get(adapter, "user:123")

# Delete data
PrismaticStorageRedis.delete(adapter, "user:123")

# Atomic operations
PrismaticStorageRedis.increment(adapter, "page_views:home", 1)
PrismaticStorageRedis.decrement(adapter, "inventory:item_123", 1)
```

## Configuration

### Adapter Configuration

```elixir
adapter = PrismaticStorageRedis.new([
  # Connection settings
  host: "localhost",
  port: 6379,
  password: nil,
  database: 0,

  # Connection pool
  pool_size: 10,
  max_overflow: 5,

  # Timeouts
  timeout: 5000,
  connection_timeout: 5000,
  idle_timeout: 30000,

  # Retry configuration
  retry_attempts: 3,
  retry_delay: 100,

  # Key prefix for namespacing
  key_prefix: "myapp:",

  # Default TTL
  default_ttl: nil,  # No expiration by default

  # Serialization
  serializer: :json,  # :json, :erlang, :raw

  # SSL settings (for Redis SSL)
  ssl: false,
  ssl_opts: [],

  # Pub/Sub settings
  pubsub_pool_size: 5,
  enable_pubsub: true
])
```

### Production Configuration

```elixir
config :prismatic_storage_redis,
  # Connection settings from environment
  host: System.get_env("REDIS_HOST") || "localhost",
  port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
  password: System.get_env("REDIS_PASSWORD"),
  database: String.to_integer(System.get_env("REDIS_DATABASE") || "0"),

  # Production pool settings
  pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "20"),
  max_overflow: String.to_integer(System.get_env("REDIS_MAX_OVERFLOW") || "10"),

  # Production timeouts
  timeout: String.to_integer(System.get_env("REDIS_TIMEOUT") || "5000"),
  connection_timeout: 10_000,
  idle_timeout: 60_000,

  # SSL for production
  ssl: System.get_env("REDIS_SSL") == "true",
  ssl_opts: [
    verify: :verify_peer,
    cacerts: :public_key.cacerts_get()
  ],

  # Monitoring
  enable_telemetry: true,
  health_check_interval: :timer.minutes(1),

  # Key management
  key_prefix: System.get_env("REDIS_KEY_PREFIX") || "prod:",
  default_ttl: String.to_integer(System.get_env("REDIS_DEFAULT_TTL") || "0")
```

### Redis Cluster Configuration

```elixir
# For Redis Cluster setup
config :prismatic_storage_redis,
  cluster_mode: true,
  cluster_nodes: [
    %{host: "redis-node-1.example.com", port: 6379},
    %{host: "redis-node-2.example.com", port: 6379},
    %{host: "redis-node-3.example.com", port: 6379}
  ],
  cluster_pool_size: 5
```

## Core Operations

### Basic CRUD Operations

```elixir
# String operations
:ok = PrismaticStorageRedis.put(adapter, "user:name", "John Doe")
{:ok, "John Doe"} = PrismaticStorageRedis.get(adapter, "user:name")
:ok = PrismaticStorageRedis.delete(adapter, "user:name")

# JSON object storage
user = %{id: 123, name: "John", email: "john@example.com", active: true}
:ok = PrismaticStorageRedis.put(adapter, "user:123", user)
{:ok, ^user} = PrismaticStorageRedis.get(adapter, "user:123")

# TTL operations
:ok = PrismaticStorageRedis.put(adapter, "session:abc", session_data, ttl: 3600)
{:ok, remaining_ttl} = PrismaticStorageRedis.ttl(adapter, "session:abc")
:ok = PrismaticStorageRedis.expire(adapter, "user:123", 7200)

# Conditional operations
:ok = PrismaticStorageRedis.put_if_not_exists(adapter, "lock:resource", "locked")
{:ok, true} = PrismaticStorageRedis.put_if_exists(adapter, "user:123", updated_user)
```

### Batch Operations

```elixir
# Batch set
items = [
  {"user:123", %{name: "John", email: "john@example.com"}},
  {"user:124", %{name: "Jane", email: "jane@example.com"}},
  {"user:125", %{name: "Bob", email: "bob@example.com"}}
]

:ok = PrismaticStorageRedis.put_batch(adapter, items)

# Batch get
keys = ["user:123", "user:124", "user:125"]
{:ok, values} = PrismaticStorageRedis.get_batch(adapter, keys)
# Returns: [{"user:123", user_data}, {"user:124", user_data}, ...]

# Batch delete
:ok = PrismaticStorageRedis.delete_batch(adapter, keys)

# Atomic batch operations with pipeline
result = PrismaticStorageRedis.pipeline(adapter, fn ->
  PrismaticStorageRedis.put(adapter, "counter:a", 1)
  PrismaticStorageRedis.increment(adapter, "counter:a", 5)
  PrismaticStorageRedis.get(adapter, "counter:a")
end)
# Returns results of all operations in order
```

### Atomic Operations

```elixir
# Increment/Decrement
{:ok, 1} = PrismaticStorageRedis.increment(adapter, "page_views", 1)
{:ok, 10} = PrismaticStorageRedis.increment(adapter, "page_views", 9)
{:ok, 5} = PrismaticStorageRedis.decrement(adapter, "page_views", 5)

# Append operations
:ok = PrismaticStorageRedis.append(adapter, "log:events", "Event 1\n")
:ok = PrismaticStorageRedis.append(adapter, "log:events", "Event 2\n")

# Bit operations
:ok = PrismaticStorageRedis.set_bit(adapter, "user_flags:123", 5, 1)
{:ok, 1} = PrismaticStorageRedis.get_bit(adapter, "user_flags:123", 5)
{:ok, 1} = PrismaticStorageRedis.bit_count(adapter, "user_flags:123")

# Compare and swap
{:ok, true} = PrismaticStorageRedis.compare_and_swap(adapter, "config:value", "old_value", "new_value")
```

### Advanced Data Structures

```elixir
# Lists
:ok = PrismaticStorageRedis.list_push(adapter, "queue:tasks", "task1")
:ok = PrismaticStorageRedis.list_push(adapter, "queue:tasks", "task2")
{:ok, "task1"} = PrismaticStorageRedis.list_pop(adapter, "queue:tasks")
{:ok, 1} = PrismaticStorageRedis.list_length(adapter, "queue:tasks")

# Sets
:ok = PrismaticStorageRedis.set_add(adapter, "user:tags", "elixir")
:ok = PrismaticStorageRedis.set_add(adapter, "user:tags", "redis")
{:ok, ["elixir", "redis"]} = PrismaticStorageRedis.set_members(adapter, "user:tags")
{:ok, true} = PrismaticStorageRedis.set_member?(adapter, "user:tags", "elixir")

# Sorted Sets (for leaderboards, rankings)
:ok = PrismaticStorageRedis.sorted_set_add(adapter, "leaderboard", "player1", 100)
:ok = PrismaticStorageRedis.sorted_set_add(adapter, "leaderboard", "player2", 150)
:ok = PrismaticStorageRedis.sorted_set_add(adapter, "leaderboard", "player3", 75)

{:ok, top_players} = PrismaticStorageRedis.sorted_set_range(adapter, "leaderboard", 0, 2, with_scores: true)
# Returns: [{"player2", 150}, {"player1", 100}, {"player3", 75}]

# Hashes (for structured data)
:ok = PrismaticStorageRedis.hash_set(adapter, "user:123:profile", "name", "John")
:ok = PrismaticStorageRedis.hash_set(adapter, "user:123:profile", "email", "john@example.com")
{:ok, "John"} = PrismaticStorageRedis.hash_get(adapter, "user:123:profile", "name")
{:ok, profile} = PrismaticStorageRedis.hash_get_all(adapter, "user:123:profile")
# Returns: %{"name" => "John", "email" => "john@example.com"}
```

## Pub/Sub Messaging

### Publishing Messages

```elixir
# Publish to channel
:ok = PrismaticStorageRedis.publish(adapter, "user_events", %{
  type: "user_registered",
  user_id: 123,
  timestamp: DateTime.utc_now()
})

# Publish to pattern-based channels
:ok = PrismaticStorageRedis.publish(adapter, "notifications:user:123", %{
  type: "message",
  content: "Hello, John!"
})

# Publish with event emission (Observable trait)
:ok = PrismaticStorageRedis.publish_event(adapter, "user_login", %{user_id: 123}, %{
  channel: "user_events",
  broadcast: true
})
```

### Subscribing to Messages

```elixir
# Subscribe to specific channels
{:ok, subscription_id} = PrismaticStorageRedis.subscribe(adapter, ["user_events", "system_alerts"], fn event_type, message ->
  case event_type do
    :message ->
      IO.puts("Received message: #{inspect(message)}")
      handle_user_event(message)

    :subscribe ->
      IO.puts("Subscribed to channel: #{message.channel}")

    :unsubscribe ->
      IO.puts("Unsubscribed from channel: #{message.channel}")
  end
end)

# Subscribe to pattern-based channels
{:ok, pattern_sub_id} = PrismaticStorageRedis.psubscribe(adapter, ["notifications:user:*"], fn event_type, message ->
  case event_type do
    :pmessage ->
      user_id = extract_user_id_from_pattern(message.channel)
      send_notification_to_user(user_id, message.data)

    :psubscribe ->
      IO.puts("Subscribed to pattern: #{message.pattern}")
  end
end)

# Unsubscribe
:ok = PrismaticStorageRedis.unsubscribe(adapter, subscription_id)
```

## Advanced Features

### Distributed Locking

```elixir
defmodule MyApp.DistributedLock do
  @adapter PrismaticStorageRedis.new([])

  def acquire_lock(resource, ttl \\ 30) do
    lock_key = "lock:#{resource}"
    lock_value = "#{node()}:#{System.unique_integer()}"

    case PrismaticStorageRedis.put_if_not_exists(@adapter, lock_key, lock_value, ttl: ttl) do
      :ok -> {:ok, lock_value}
      {:error, :already_exists} -> {:error, :lock_held}
      error -> error
    end
  end

  def release_lock(resource, lock_value) do
    lock_key = "lock:#{resource}"

    # Use Lua script for atomic check-and-delete
    script = """
      if redis.call("get", KEYS[1]) == ARGV[1] then
        return redis.call("del", KEYS[1])
      else
        return 0
      end
    """

    case PrismaticStorageRedis.eval_script(@adapter, script, [lock_key], [lock_value]) do
      {:ok, 1} -> :ok
      {:ok, 0} -> {:error, :lock_not_held}
      error -> error
    end
  end

  def with_lock(resource, ttl \\ 30, fun) do
    case acquire_lock(resource, ttl) do
      {:ok, lock_value} ->
        try do
          fun.()
        after
          release_lock(resource, lock_value)
        end

      error -> error
    end
  end
end

# Usage
MyApp.DistributedLock.with_lock("user:123:update", 10, fn ->
  # Critical section - only one process can execute this at a time
  user = get_user(123)
  updated_user = update_user_data(user)
  save_user(updated_user)
end)
```

### Rate Limiting

```elixir
defmodule MyApp.RateLimiter do
  @adapter PrismaticStorageRedis.new([])

  def check_rate_limit(identifier, limit, window_seconds) do
    current_time = System.system_time(:second)
    window_start = current_time - window_seconds
    key = "rate_limit:#{identifier}"

    # Use Lua script for atomic rate limiting
    script = """
      local key = KEYS[1]
      local window_start = tonumber(ARGV[1])
      local current_time = tonumber(ARGV[2])
      local limit = tonumber(ARGV[3])

      -- Remove expired entries
      redis.call('ZREMRANGEBYSCORE', key, '-inf', window_start)

      -- Count current requests in window
      local current_count = redis.call('ZCARD', key)

      if current_count < limit then
        -- Add current request
        redis.call('ZADD', key, current_time, current_time .. ':' .. math.random())
        redis.call('EXPIRE', key, #{window_seconds + 1})
        return {1, limit - current_count - 1}
      else
        return {0, 0}
      end
    """

    case PrismaticStorageRedis.eval_script(@adapter, script, [key], [window_start, current_time, limit]) do
      {:ok, [1, remaining]} -> {:ok, remaining}
      {:ok, [0, 0]} -> {:error, :rate_limit_exceeded}
      error -> error
    end
  end

  def sliding_window_rate_limit(identifier, limit, window_seconds) do
    current_time = System.system_time(:millisecond)
    key = "sliding_rate_limit:#{identifier}"

    # Sliding window log implementation
    script = """
      local key = KEYS[1]
      local current_time = tonumber(ARGV[1])
      local window_ms = tonumber(ARGV[2]) * 1000
      local limit = tonumber(ARGV[3])
      local window_start = current_time - window_ms

      -- Clean old entries
      redis.call('ZREMRANGEBYSCORE', key, '-inf', window_start)

      -- Check current count
      local current_count = redis.call('ZCARD', key)

      if current_count < limit then
        -- Add current request
        redis.call('ZADD', key, current_time, current_time)
        redis.call('EXPIRE', key, math.ceil(window_ms / 1000) + 1)
        return {1, limit - current_count - 1, current_time + window_ms}
      else
        -- Get oldest entry to calculate reset time
        local oldest = redis.call('ZRANGE', key, 0, 0, 'WITHSCORES')
        local reset_time = tonumber(oldest[2]) + window_ms
        return {0, 0, reset_time}
      end
    """

    case PrismaticStorageRedis.eval_script(@adapter, script, [key], [current_time, window_seconds, limit]) do
      {:ok, [1, remaining, reset_time]} -> {:ok, %{allowed: true, remaining: remaining, reset_time: reset_time}}
      {:ok, [0, 0, reset_time]} -> {:error, %{rate_limit_exceeded: true, reset_time: reset_time}}
      error -> error
    end
  end
end

# Usage
case MyApp.RateLimiter.check_rate_limit("api:user:123", 100, 3600) do
  {:ok, remaining} -> IO.puts("Request allowed. #{remaining} requests remaining.")
  {:error, :rate_limit_exceeded} -> IO.puts("Rate limit exceeded. Try again later.")
end
```

### Session Management

```elixir
defmodule MyApp.SessionStore do
  @adapter PrismaticStorageRedis.new([
    key_prefix: "session:",
    default_ttl: 86_400  # 24 hours
  ])

  def create_session(user_id, data \\ %{}) do
    session_id = generate_session_id()
    session_data = %{
      user_id: user_id,
      data: data,
      created_at: DateTime.utc_now(),
      last_accessed: DateTime.utc_now()
    }

    case PrismaticStorageRedis.put(@adapter, session_id, session_data) do
      :ok -> {:ok, session_id}
      error -> error
    end
  end

  def get_session(session_id) do
    case PrismaticStorageRedis.get(@adapter, session_id) do
      {:ok, session_data} ->
        # Update last accessed time
        updated_session = Map.put(session_data, :last_accessed, DateTime.utc_now())
        PrismaticStorageRedis.put(@adapter, session_id, updated_session)
        {:ok, session_data}

      error -> error
    end
  end

  def update_session(session_id, updates) do
    case get_session(session_id) do
      {:ok, session_data} ->
        updated_data = Map.merge(session_data.data, updates)
        updated_session = %{session_data | data: updated_data, last_accessed: DateTime.utc_now()}
        PrismaticStorageRedis.put(@adapter, session_id, updated_session)

      error -> error
    end
  end

  def destroy_session(session_id) do
    PrismaticStorageRedis.delete(@adapter, session_id)
  end

  def cleanup_expired_sessions do
    # This is handled automatically by Redis TTL
    # But we can also implement custom cleanup logic
    cutoff_time = DateTime.add(DateTime.utc_now(), -86_400 * 7)  # 7 days ago

    # Use SCAN to find old sessions (if not using TTL)
    # Implementation would depend on your specific needs
    :ok
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(32) |> Base.url_encode64() |> binary_part(0, 32)
  end
end
```

### Real-time Features

```elixir
defmodule MyApp.Realtime do
  @adapter PrismaticStorageRedis.new([])

  # Real-time chat
  def join_chat_room(room_id, user_id) do
    room_key = "chat_room:#{room_id}:users"
    PrismaticStorageRedis.set_add(@adapter, room_key, user_id)
    PrismaticStorageRedis.expire(@adapter, room_key, 3600)  # Room expires in 1 hour if inactive

    # Subscribe to room messages
    PrismaticStorageRedis.subscribe(@adapter, ["chat:#{room_id}"], fn :message, message ->
      send_message_to_user(user_id, message)
    end)
  end

  def send_chat_message(room_id, user_id, message) do
    message_data = %{
      user_id: user_id,
      message: message,
      timestamp: DateTime.utc_now()
    }

    # Store message in list (for history)
    history_key = "chat_room:#{room_id}:history"
    PrismaticStorageRedis.list_push(@adapter, history_key, message_data)
    PrismaticStorageRedis.list_trim(@adapter, history_key, 0, 99)  # Keep last 100 messages

    # Broadcast to room subscribers
    PrismaticStorageRedis.publish(@adapter, "chat:#{room_id}", message_data)
  end

  # Live presence tracking
  def track_user_presence(user_id, status \\ "online") do
    presence_key = "presence:#{user_id}"
    presence_data = %{
      status: status,
      last_seen: DateTime.utc_now(),
      node: node()
    }

    PrismaticStorageRedis.put(@adapter, presence_key, presence_data, ttl: 300)  # 5 minute TTL

    # Notify subscribers of presence change
    PrismaticStorageRedis.publish(@adapter, "presence_updates", %{
      user_id: user_id,
      status: status,
      timestamp: DateTime.utc_now()
    })
  end

  def get_online_users do
    # Use SCAN to find all presence keys
    case PrismaticStorageRedis.scan_keys(@adapter, "presence:*") do
      {:ok, keys} ->
        case PrismaticStorageRedis.get_batch(@adapter, keys) do
          {:ok, presence_data} ->
            online_users = Enum.map(presence_data, fn {key, data} ->
              user_id = String.replace_prefix(key, "presence:", "")
              {user_id, data}
            end)
            {:ok, online_users}

          error -> error
        end

      error -> error
    end
  end

  # Real-time notifications
  def send_notification(user_id, notification) do
    notification_data = %{
      id: generate_notification_id(),
      type: notification.type,
      title: notification.title,
      body: notification.body,
      data: notification.data || %{},
      created_at: DateTime.utc_now(),
      read: false
    }

    # Store notification
    notification_key = "notifications:#{user_id}:#{notification_data.id}"
    PrismaticStorageRedis.put(@adapter, notification_key, notification_data, ttl: 86_400 * 30)  # 30 days

    # Add to user's notification list
    user_notifications_key = "user_notifications:#{user_id}"
    PrismaticStorageRedis.list_push(@adapter, user_notifications_key, notification_data.id)
    PrismaticStorageRedis.list_trim(@adapter, user_notifications_key, 0, 499)  # Keep last 500

    # Send real-time notification
    PrismaticStorageRedis.publish(@adapter, "notifications:#{user_id}", notification_data)
  end

  defp generate_notification_id do
    System.unique_integer([:positive]) |> Integer.to_string()
  end
end
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticStorageRedisTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageRedis,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Observable
    ]

  setup do
    # Use separate database for tests
    adapter = PrismaticStorageRedis.new([
      host: "localhost",
      port: 6379,
      database: 15,  # Use test database
      key_prefix: "test:"
    ])

    # Clean up test data
    on_exit(fn ->
      PrismaticStorageRedis.flush_db(adapter)
    end)

    {:ok, adapter: adapter}
  end

  test "basic put/get operations", %{adapter: adapter} do
    assert :ok = PrismaticStorageRedis.put(adapter, "key1", "value1")
    assert {:ok, "value1"} = PrismaticStorageRedis.get(adapter, "key1")
  end

  test "TTL expiration", %{adapter: adapter} do
    # Set short TTL
    assert :ok = PrismaticStorageRedis.put(adapter, "key1", "value1", ttl: 1)
    assert {:ok, "value1"} = PrismaticStorageRedis.get(adapter, "key1")

    # Wait for expiration
    Process.sleep(1100)
    assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, "key1")
  end

  test "atomic operations", %{adapter: adapter} do
    # Test increment
    assert {:ok, 1} = PrismaticStorageRedis.increment(adapter, "counter", 1)
    assert {:ok, 6} = PrismaticStorageRedis.increment(adapter, "counter", 5)
    assert {:ok, 3} = PrismaticStorageRedis.decrement(adapter, "counter", 3)
  end

  test "pub/sub messaging", %{adapter: adapter} do
    # Subscribe to messages
    test_pid = self()
    {:ok, _sub_id} = PrismaticStorageRedis.subscribe(adapter, ["test_channel"], fn :message, message ->
      send(test_pid, {:received_message, message})
    end)

    # Wait for subscription to be established
    Process.sleep(10)

    # Publish message
    :ok = PrismaticStorageRedis.publish(adapter, "test_channel", %{type: "test", data: "hello"})

    # Verify message received
    assert_receive {:received_message, %{"type" => "test", "data" => "hello"}}, 1000
  end

  test "advanced data structures", %{adapter: adapter} do
    # Test lists
    assert :ok = PrismaticStorageRedis.list_push(adapter, "queue", "item1")
    assert :ok = PrismaticStorageRedis.list_push(adapter, "queue", "item2")
    assert {:ok, "item1"} = PrismaticStorageRedis.list_pop(adapter, "queue")
    assert {:ok, 1} = PrismaticStorageRedis.list_length(adapter, "queue")

    # Test sets
    assert :ok = PrismaticStorageRedis.set_add(adapter, "tags", "elixir")
    assert :ok = PrismaticStorageRedis.set_add(adapter, "tags", "redis")
    assert {:ok, true} = PrismaticStorageRedis.set_member?(adapter, "tags", "elixir")
    assert {:ok, false} = PrismaticStorageRedis.set_member?(adapter, "tags", "python")

    # Test sorted sets
    assert :ok = PrismaticStorageRedis.sorted_set_add(adapter, "scores", "player1", 100)
    assert :ok = PrismaticStorageRedis.sorted_set_add(adapter, "scores", "player2", 200)
    assert {:ok, [{"player2", 200.0}, {"player1", 100.0}]} =
           PrismaticStorageRedis.sorted_set_range(adapter, "scores", 0, -1, with_scores: true)
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticStorageRedisIntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  setup_all do
    # Ensure Redis is running
    case :gen_tcp.connect('localhost', 6379, []) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        :ok
      {:error, _} ->
        raise "Redis not available for integration tests"
    end
  end

  test "high throughput operations" do
    adapter = PrismaticStorageRedis.new([
      host: "localhost",
      port: 6379,
      database: 14,
      pool_size: 20
    ])

    # Generate large dataset
    large_dataset = for i <- 1..10_000 do
      {"item:#{i}", %{id: i, data: "test_data_#{i}", timestamp: DateTime.utc_now()}}
    end

    # Measure batch insert performance
    {insert_time, :ok} = :timer.tc(fn ->
      PrismaticStorageRedis.put_batch(adapter, large_dataset)
    end)

    IO.puts("Inserted 10,000 items in #{insert_time / 1_000} ms")

    # Measure batch read performance
    keys = Enum.map(1..10_000, &"item:#{&1}")
    {read_time, {:ok, results}} = :timer.tc(fn ->
      PrismaticStorageRedis.get_batch(adapter, keys)
    end)

    IO.puts("Read 10,000 items in #{read_time / 1_000} ms")
    assert length(results) == 10_000

    # Performance assertions
    assert insert_time < 5_000_000  # Less than 5 seconds
    assert read_time < 2_000_000    # Less than 2 seconds

    # Cleanup
    PrismaticStorageRedis.flush_db(adapter)
  end

  test "pub/sub performance and reliability" do
    adapter = PrismaticStorageRedis.new([])
    messages_received = :ets.new(:messages, [:public])
    test_pid = self()

    # Subscribe to test channel
    {:ok, _sub_id} = PrismaticStorageRedis.subscribe(adapter, ["perf_test"], fn :message, message ->
      :ets.insert(messages_received, {System.monotonic_time(), message})
      if :ets.info(messages_received, :size) >= 1000 do
        send(test_pid, :test_complete)
      end
    end)

    # Wait for subscription
    Process.sleep(50)

    # Publish 1000 messages rapidly
    {publish_time, _} = :timer.tc(fn ->
      for i <- 1..1000 do
        PrismaticStorageRedis.publish(adapter, "perf_test", %{id: i, data: "message_#{i}"})
      end
    end)

    # Wait for all messages to be received
    receive do
      :test_complete -> :ok
    after
      5000 -> raise "Not all messages received within timeout"
    end

    final_count = :ets.info(messages_received, :size)
    IO.puts("Published 1000 messages in #{publish_time / 1_000} ms")
    IO.puts("Received #{final_count} messages")

    assert final_count == 1000
    assert publish_time < 1_000_000  # Less than 1 second

    :ets.delete(messages_received)
  end
end
```

## Performance

### Benchmarks

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Single GET | ~0.1-1ms | ~10K-100K ops/sec |
| Single SET | ~0.1-1ms | ~10K-100K ops/sec |
| Batch GET (1000) | ~5-20ms | ~50K-200K ops/sec |
| Batch SET (1000) | ~10-30ms | ~30K-100K ops/sec |
| List Operations | ~0.1-1ms | ~10K-50K ops/sec |
| Pub/Sub Messages | ~0.5-2ms | ~5K-50K msgs/sec |
| Lua Script Execution | ~0.2-5ms | ~1K-10K scripts/sec |

### Performance Optimization

```elixir
# Optimize connection pool for high throughput
config = [
  pool_size: 50,           # More connections for high concurrency
  max_overflow: 20,        # Allow temporary overflow
  timeout: 1000,           # Faster timeout for high-speed operations

  # Pipeline operations when possible
  enable_pipelining: true,
  pipeline_batch_size: 100,

  # Use faster serialization for simple data
  serializer: :erlang,     # Faster than JSON for Elixir terms

  # Optimize for network
  socket_opts: [
    :binary,
    {:nodelay, true},      # Disable Nagle algorithm
    {:send_timeout, 1000},
    {:recv_timeout, 1000}
  ]
]

adapter = PrismaticStorageRedis.new(config)
```

## Production Considerations

### High Availability

```elixir
# Redis Sentinel configuration for HA
config :prismatic_storage_redis,
  sentinel_mode: true,
  sentinels: [
    %{host: "sentinel1.example.com", port: 26379},
    %{host: "sentinel2.example.com", port: 26379},
    %{host: "sentinel3.example.com", port: 26379}
  ],
  master_name: "mymaster",
  sentinel_password: "sentinel_password"
```

### Monitoring and Alerting

- **Memory usage**: Monitor Redis memory consumption
- **Connection pool**: Track active connections and pool health
- **Command latency**: Monitor slow commands and operations
- **Replication lag**: Monitor master-slave replication delay
- **Pub/sub performance**: Track message publishing and delivery rates

### Security

- **Authentication**: Use strong passwords and AUTH command
- **SSL/TLS**: Enable encryption for data in transit
- **Network security**: Restrict Redis access to application servers
- **Command restrictions**: Disable dangerous commands in production
- **Regular updates**: Keep Redis updated with security patches

### Backup and Recovery

- **RDB snapshots**: Configure automatic point-in-time snapshots
- **AOF logging**: Enable append-only file for durability
- **Backup strategies**: Regular backups to external storage
- **Disaster recovery**: Plan for Redis instance failures and data recovery

## Dependencies

- `prismatic_storage_core` - Core trait system and protocols
- `redix` - Redis client for Elixir
- `jason` - JSON encoding/decoding
- `poolboy` or `nimble_pool` - Connection pooling

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Unified storage interface
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[Redis Documentation](https://redis.io/documentation)** - Official Redis documentation
- **[Redix Documentation](https://hexdocs.pm/redix/)** - Elixir Redis client docs

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage Redis provides powerful distributed caching and real-time messaging capabilities with the reliability and performance of Redis._

