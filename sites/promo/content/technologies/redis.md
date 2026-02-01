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

Redis serves as the Prismatic Platform's external caching layer and distributed data structure store. While ETS handles in-process caching, Redis provides shared caching across multiple nodes, persistent session storage, rate limiting counters, and distributed locking -- capabilities essential for the platform's clustered deployment on Fly.io.

The Prismatic Platform uses Redis for API response caching (reducing database load by 80%+), distributed rate limiting (ensuring fair API usage across all nodes), session storage for web authentication, and as a backing store for Phoenix PubSub in multi-node deployments.

Redis's data structures -- strings, hashes, lists, sets, sorted sets, streams, and HyperLogLog -- provide purpose-built tools for each caching scenario, from simple key-value caches to complex leaderboard-style sorted sets for security rating rankings.

## Key Features

- **Sub-Millisecond Latency**: In-memory operations with ~0.1ms response times
- **Data Structures**: Strings, hashes, lists, sets, sorted sets, streams
- **Pub/Sub**: Message broadcasting for distributed event notification
- **Lua Scripting**: Atomic server-side scripting for complex operations
- **Persistence**: RDB snapshots and AOF for durability options
- **Clustering**: Built-in sharding and replication for horizontal scaling

## Platform Integration

Redis provides distributed caching and rate limiting.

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
end
```

## Configuration

```elixir
config :prismatic, :redis,
  url: System.get_env("REDIS_URL", "redis://localhost:6379"),
  pool_size: 5,
  ssl: Mix.env() == :prod
```

## Related Technologies

- [ETS](@/technologies/ets.md) - In-process memory cache
- [PostgreSQL](@/technologies/postgresql.md) - Persistent data store
- [Phoenix PubSub](@/technologies/pubsub.md) - Distributed messaging

## Related Apps

- [prismatic_api](@/apps/prismatic-api.md) - Response caching
- [prismatic_web](@/apps/prismatic-web.md) - Session storage
