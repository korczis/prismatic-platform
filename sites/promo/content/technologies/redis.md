+++
title = "Redis"
weight = 32
[extra]
category = "database"
description = "In-memory data store for caching, session management, rate limiting, and pub/sub messaging"
url = "https://redis.io"
version = "7+"
icon = "redis"
color = "red"
+++

## Overview

Redis serves as the Prismatic Platform's external caching layer and distributed data structure store. While [ETS](@/technologies/ets.md) handles in-process caching, Redis provides shared caching across multiple nodes, persistent session storage, [rate limiting](@/glossary/rate-limiting.md) counters, and distributed locking -- capabilities essential for the platform's clustered deployment on [Fly.io](@/technologies/flyio.md).

The Prismatic Platform uses Redis for API response caching (reducing [PostgreSQL](@/technologies/postgresql.md) load by 80%+), distributed rate limiting (ensuring fair API usage across all nodes), session storage for web authentication, and as a backing store for [Phoenix PubSub](@/technologies/pubsub.md) in multi-node deployments where Distributed Erlang is unavailable.

Redis's data structures -- strings, hashes, lists, sets, sorted sets, streams, and HyperLogLog -- provide purpose-built tools for each caching scenario. The platform uses sorted sets for [security rating](@/glossary/security-rating.md) leaderboards, hashes for session data, strings with TTL for response caches, and HyperLogLog for unique visitor counting in the [Hawkeye visitor intelligence](@/apps/prismatic-visitor-intelligence.md) module.

## Key Features

- **Sub-Millisecond Latency**: In-memory operations with ~0.1ms response times for cache hits
- **Data Structures**: Strings, hashes, lists, sets, sorted sets, streams, and HyperLogLog
- **Pub/Sub**: Message broadcasting for distributed event notification across cluster nodes
- **Lua Scripting**: Atomic server-side scripting for complex multi-step operations like rate limiting
- **Persistence**: RDB snapshots and AOF (append-only file) for durability across restarts
- **Clustering**: Built-in sharding and replication for horizontal scaling in production
- **TTL Management**: Per-key expiration for automatic cache invalidation without manual cleanup

## Platform Integration

Redis provides distributed caching with automatic expiration and rate limiting with atomic Lua scripts.

```elixir
defmodule PrismaticApi.Cache.ResponseCache do
  @ttl_seconds 300

  def get_or_fetch(cache_key, fetch_fn) do
    case Redix.command(:redix, ["GET", cache_key]) do
      {:ok, nil} ->
        {:ok, result} = fetch_fn.()
        encoded = Jason.encode!(result)
        Redix.command(:redix, ["SETEX", cache_key, @ttl_seconds, encoded])
        {:ok, result}

      {:ok, cached} ->
        {:ok, Jason.decode!(cached)}
    end
  end

  def invalidate(pattern) do
    {:ok, keys} = Redix.command(:redix, ["KEYS", pattern])
    if keys != [], do: Redix.command(:redix, ["DEL" | keys])
    :ok
  end
end

defmodule PrismaticApi.RateLimiter do
  @rate_limit_script """
  local key = KEYS[1]
  local limit = tonumber(ARGV[1])
  local window = tonumber(ARGV[2])
  local current = redis.call('INCR', key)
  if current == 1 then
    redis.call('EXPIRE', key, window)
  end
  return current <= limit and 1 or 0
  """

  def check_rate(client_id, limit \\ 100, window_seconds \\ 60) do
    key = "rate:#{client_id}:#{div(System.system_time(:second), window_seconds)}"

    case Redix.command(:redix, ["EVAL", @rate_limit_script, 1, key, limit, window_seconds]) do
      {:ok, 1} -> :ok
      {:ok, 0} -> {:error, :rate_limited}
    end
  end
end
```

Redis also backs PubSub in environments where Distributed Erlang clustering is not available, such as when running behind certain load balancers.

## Configuration

```elixir
# Redis connection configuration
config :prismatic, :redis,
  url: System.get_env("REDIS_URL", "redis://localhost:6379"),
  pool_size: 5,
  ssl: Mix.env() == :prod

# Redis as PubSub adapter (alternative to PG2)
config :prismatic_web, PrismaticWeb.PubSub,
  adapter: Phoenix.PubSub.Redis,
  url: System.get_env("REDIS_URL")
```

## Best Practices

- **Set TTLs on all cache keys** -- unbounded caches grow until they consume all available memory
- **Use Lua scripts for atomic operations** -- rate limiting and conditional updates must be atomic to avoid race conditions across nodes
- **Prefer ETS for single-node caching** -- ETS has zero network overhead and is faster for local-only data
- **Monitor memory usage** -- configure `maxmemory-policy allkeys-lru` in production to evict least-recently-used keys under memory pressure
- **Use [connection pooling](@/glossary/connection-pooling.md)** -- the Redix library pool prevents connection exhaustion under concurrent load

## Related Technologies

- [ETS](@/technologies/ets.md) - In-process memory cache for single-node operations
- [PostgreSQL](@/technologies/postgresql.md) - Persistent relational data store
- [Phoenix PubSub](@/technologies/pubsub.md) - Distributed messaging with Redis adapter
- [Docker](@/technologies/docker.md) - Redis container in the development stack

## Related Apps

- [prismatic_api](@/apps/prismatic-api.md) - API response caching and rate limiting
- [prismatic_web](@/apps/prismatic-web.md) - Session storage and PubSub backing
- [prismatic_visitor_intelligence](@/apps/prismatic-visitor-intelligence.md) - HyperLogLog unique visitor counting
