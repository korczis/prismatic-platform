---
title: "Prismatic Storage Redis - Agent Specifications"
application: "prismatic_storage_redis"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, redis, distributed-cache, pub-sub, rate-limiting, sessions]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage Redis - Agent Deployment Guide

## Overview

**Prismatic Storage Redis** is a distributed caching and data structure adapter providing high-performance in-memory storage with persistence, pub/sub messaging, and advanced data structures. It implements the storage trait system with Redis-specific optimizations for distributed systems. This document specifies agent deployment patterns for Redis adapter development and distributed caching strategies.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for Redis adapter architecture
- **`/px_architecture_coordinator`** - Platform integration and consistency
- **`/backend_performance_engineer`** - Primary authority for distributed caching optimization

### Primary Agents (Tier 1 - Essential)

#### Distributed Systems Expertise
- **`/backend_performance_engineer`** - Lead agent for Redis optimization and caching strategies
  - **Focus**: Distributed caching patterns, performance optimization, connection pooling
  - **Authority**: Full authority over caching architecture
  - **Primary Responsibility**: Redis performance and distributed patterns

- **`/elixir_core_specialist`** - Redis client integration and OTP patterns
  - **Focus**: Redix client patterns, GenServer patterns, supervision
  - **Authority**: Full authority over Elixir/Redis integration

#### Storage Implementation
- **`/storage_architecture_expert`** - Trait implementation and adapter patterns
  - **Focus**: Trait compliance, Redis command mapping, data serialization
  - **Authority**: High authority over trait implementation

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive testing strategy
  - **Focus**: Distributed testing, failure scenarios, data consistency
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Connection handling, error recovery, race conditions
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Caching Strategies
- **`/cache_strategy_specialist`** - Cache eviction, TTL, and invalidation patterns
  - **Focus**: Cache warming, eviction policies, invalidation strategies
  - **Collaboration**: Works with backend_performance_engineer

#### Distributed Systems
- **`/distributed_systems_specialist`** - Cluster setup, replication, failover
  - **Focus**: Redis Cluster, Sentinel, replication topology
  - **Collaboration**: Works with backend_performance_engineer

#### Pub/Sub & Messaging
- **`/messaging_specialist`** - Redis pub/sub and stream patterns
  - **Focus**: Message patterns, stream processing, backpressure
  - **Collaboration**: Works with elixir_core_specialist

#### Documentation
- **`/technical_documentation_specialist`** - Redis adapter documentation
  - **Focus**: Caching patterns, Redis commands, best practices

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical Redis issues
- **`/hit_and_run_specialist`** - Quick cache optimization and fixes
- **`/search_and_destroy_commando`** - Connection leak and memory issue hunting

## Deployment Patterns

### Pattern 1: Distributed Caching Implementation

**Objective**: Implement distributed caching with automatic failover and replication

**Agent Coordination Workflow**:

1. **Architecture Design** (Supreme Command)
   ```
   /storage_core_architect → Define caching architecture
   /backend_performance_engineer → Design performance requirements
   ```

2. **Redis Configuration** (Primary Agents)
   ```
   /backend_performance_engineer → Design connection pooling and pipeline strategy
   /distributed_systems_specialist → Design cluster/sentinel configuration
   /elixir_core_specialist → Design client integration patterns
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement Redix client integration
   /backend_performance_engineer → Implement caching strategies
   /cache_strategy_specialist → Implement eviction and TTL policies
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Test failover and replication
   /qa_review_specialist → Review connection handling and error recovery
   ```

**Example Scenario**: Implementing distributed session storage with Redis

```elixir
# Led by /backend_performance_engineer and /elixir_core_specialist
defmodule PrismaticStorageRedis.SessionStore do
  use GenServer

  @moduledoc """
  Distributed session storage with automatic failover.
  Optimized by /backend_performance_engineer
  """

  def start_link(opts) do
    redis_urls = Keyword.get(opts, :redis_urls, [])
    session_ttl = Keyword.get(opts, :session_ttl, 3600)

    state = %{
      connections: [],
      session_ttl: session_ttl,
      current_master: 0
    }

    GenServer.start_link(__MODULE__, {redis_urls, state}, name: __MODULE__)
  end

  def init({redis_urls, state}) do
    # Connect to all Redis instances (master + replicas)
    connections = Enum.map(redis_urls, fn url ->
      {:ok, conn} = Redix.start_link(url,
        socket_opts: [:inet6],
        sync_connect: false,
        exit_on_disconnection: false
      )
      conn
    end)

    # Monitor connections for failover
    Process.send_after(self(), :health_check, 1000)

    {:ok, %{state | connections: connections}}
  end

  def put_session(session_id, session_data, opts \\ []) do
    GenServer.call(__MODULE__, {:put, session_id, session_data, opts})
  end

  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get, session_id})
  end

  def delete_session(session_id) do
    GenServer.call(__MODULE__, {:delete, session_id})
  end

  def handle_call({:put, session_id, data, opts}, _from, state) do
    ttl = Keyword.get(opts, :ttl, state.session_ttl)
    key = session_key(session_id)
    serialized = :erlang.term_to_binary(data)

    # Use pipeline for atomic operations
    commands = [
      ["SET", key, serialized],
      ["EXPIRE", key, ttl]
    ]

    result = with_redis_master(state, fn conn ->
      case Redix.pipeline(conn, commands) do
        {:ok, ["OK", 1]} ->
          :telemetry.execute(
            [:prismatic_storage_redis, :session, :created],
            %{size: byte_size(serialized), ttl: ttl},
            %{session_id: session_id}
          )
          :ok

        {:error, reason} ->
          {:error, reason}
      end
    end)

    {:reply, result, state}
  end

  def handle_call({:get, session_id}, _from, state) do
    key = session_key(session_id)

    # Read from replica for load distribution
    result = with_redis_replica(state, fn conn ->
      case Redix.command(conn, ["GET", key]) do
        {:ok, nil} -> {:error, :not_found}
        {:ok, serialized} ->
          data = :erlang.binary_to_term(serialized)
          {:ok, data}
        {:error, reason} -> {:error, reason}
      end
    end)

    {:reply, result, state}
  end

  # Automatic failover logic
  def handle_info(:health_check, state) do
    new_state = check_connections(state)
    Process.send_after(self(), :health_check, 5000)
    {:noreply, new_state}
  end

  defp with_redis_master(state, fun) do
    master_conn = Enum.at(state.connections, state.current_master)

    case fun.(master_conn) do
      {:error, %Redix.ConnectionError{}} ->
        # Master failed, try next connection
        new_state = %{state | current_master: rem(state.current_master + 1, length(state.connections))}
        with_redis_master(new_state, fun)

      result ->
        result
    end
  end

  defp session_key(session_id), do: "session:#{session_id}"
end
```

### Pattern 2: Rate Limiting Implementation

**Objective**: Implement distributed rate limiting with Redis

**Agent Coordination Workflow**:

1. **Algorithm Design** (Performance + Architecture)
   ```
   /backend_performance_engineer → Design rate limiting algorithm
   /distributed_systems_specialist → Design distributed counter strategy
   ```

2. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement rate limiter with Redix
   /backend_performance_engineer → Optimize for high throughput
   ```

3. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test rate limit accuracy and distribution
   /backend_performance_engineer → Benchmark throughput
   ```

**Example: Token Bucket Rate Limiter**

```elixir
# Optimized by /backend_performance_engineer
defmodule PrismaticStorageRedis.RateLimiter do
  @moduledoc """
  Distributed rate limiter using token bucket algorithm.
  Implements sliding window for accurate rate limiting.
  """

  def check_rate_limit(key, max_requests, window_seconds) do
    now = System.system_time(:second)
    window_start = now - window_seconds

    # Lua script for atomic rate limit check
    lua_script = """
    local key = KEYS[1]
    local now = tonumber(ARGV[1])
    local window_start = tonumber(ARGV[2])
    local max_requests = tonumber(ARGV[3])
    local window_seconds = tonumber(ARGV[4])

    -- Remove old entries outside the window
    redis.call('ZREMRANGEBYSCORE', key, '-inf', window_start)

    -- Count current requests in window
    local current = redis.call('ZCARD', key)

    if current < max_requests then
      -- Add new request
      redis.call('ZADD', key, now, now)
      redis.call('EXPIRE', key, window_seconds)
      return {1, max_requests - current - 1}
    else
      -- Rate limit exceeded
      return {0, 0}
    end
    """

    case Redix.command(:redix, [
      "EVAL", lua_script, 1, key,
      now, window_start, max_requests, window_seconds
    ]) do
      {:ok, [1, remaining]} ->
        {:ok, %{allowed: true, remaining: remaining}}

      {:ok, [0, 0]} ->
        {:error, :rate_limit_exceeded}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### Pattern 3: Pub/Sub Messaging

**Objective**: Implement pub/sub messaging for real-time communication

**Agent Coordination Workflow**:

1. **Messaging Design** (Messaging + Architecture)
   ```
   /messaging_specialist → Design pub/sub patterns
   /elixir_core_specialist → Design GenServer integration
   ```

2. **Implementation** (Primary)
   ```
   /elixir_core_specialist → Implement pub/sub client
   /messaging_specialist → Implement message routing
   ```

3. **Testing** (Quality)
   ```
   /qa_testing_specialist → Test message delivery and ordering
   /qa_review_specialist → Review error handling
   ```

**Example: Real-time Event Broadcasting**

```elixir
# Led by /messaging_specialist and /elixir_core_specialist
defmodule PrismaticStorageRedis.PubSub do
  use GenServer

  @moduledoc """
  Redis pub/sub for real-time event broadcasting.
  """

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def subscribe(channel) do
    GenServer.call(__MODULE__, {:subscribe, channel})
  end

  def publish(channel, message) do
    GenServer.call(__MODULE__, {:publish, channel, message})
  end

  def init(opts) do
    redis_url = Keyword.get(opts, :redis_url)

    # Separate connection for pub/sub (required by Redis)
    {:ok, pub_conn} = Redix.start_link(redis_url)
    {:ok, sub_conn} = Redix.PubSub.start_link(redis_url)

    {:ok, %{
      pub_conn: pub_conn,
      sub_conn: sub_conn,
      subscriptions: %{}
    }}
  end

  def handle_call({:subscribe, channel}, {pid, _}, state) do
    case Redix.PubSub.subscribe(state.sub_conn, channel, self()) do
      {:ok, ref} ->
        subscriptions = Map.put(state.subscriptions, channel, %{
          ref: ref,
          subscribers: MapSet.new([pid])
        })

        {:reply, :ok, %{state | subscriptions: subscriptions}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:publish, channel, message}, _from, state) do
    serialized = :erlang.term_to_binary(message)

    result = Redix.command(state.pub_conn, ["PUBLISH", channel, serialized])

    :telemetry.execute(
      [:prismatic_storage_redis, :pubsub, :published],
      %{size: byte_size(serialized)},
      %{channel: channel}
    )

    {:reply, result, state}
  end

  # Handle incoming messages from Redis
  def handle_info({:redix_pubsub, _from, _ref, :message, %{channel: channel, payload: payload}}, state) do
    message = :erlang.binary_to_term(payload)

    # Notify all subscribers
    case Map.get(state.subscriptions, channel) do
      %{subscribers: subscribers} ->
        Enum.each(subscribers, fn pid ->
          send(pid, {:redis_message, channel, message})
        end)

      nil ->
        :ok
    end

    {:noreply, state}
  end
end
```

### Pattern 4: Production Troubleshooting

**Objective**: Diagnose and fix Redis performance issues in production

**Agent Coordination Workflow**:

1. **Rapid Assessment** (Tactical)
   ```
   /storage_commando → Initial triage
   /backend_performance_engineer → Strategic guidance
   ```

2. **Diagnostics** (Specialists)
   ```
   /backend_performance_engineer → Analyze Redis metrics (SLOWLOG, INFO)
   /distributed_systems_specialist → Check cluster health
   /elixir_core_specialist → Analyze client patterns
   ```

3. **Resolution** (Tactical + Core)
   ```
   /hit_and_run_specialist → Emergency optimization
   /backend_performance_engineer → Proper fix
   ```

4. **Verification** (Quality + Operations)
   ```
   /qa_testing_specialist → Regression testing
   /devops_operations_engineer → Production monitoring
   ```

## Usage Examples

### Example 1: Distributed Lock Implementation

**Scenario**: Implement distributed locks for resource coordination

**Agent Deployment**:

```mermaid
graph TD
    A[/distributed_systems_specialist] -->|Design| B[Lock Algorithm]
    C[/elixir_core_specialist] -->|Implement| B
    D[/backend_performance_engineer] -->|Optimize| B
    B -->|Test| E[/qa_testing_specialist]
```

**Implementation** (led by `/distributed_systems_specialist`):

```elixir
defmodule PrismaticStorageRedis.Lock do
  @moduledoc """
  Distributed lock using Redis SET NX with automatic expiration.
  Implements Redlock algorithm for multi-master scenarios.
  """

  def acquire(key, ttl_ms \\ 10_000, retry_count \\ 3, retry_delay_ms \\ 100) do
    lock_key = "lock:#{key}"
    lock_value = generate_unique_value()

    acquire_with_retry(lock_key, lock_value, ttl_ms, retry_count, retry_delay_ms)
  end

  def release(key, lock_value) do
    lock_key = "lock:#{key}"

    # Lua script for atomic lock release
    lua_script = """
    if redis.call('GET', KEYS[1]) == ARGV[1] then
      return redis.call('DEL', KEYS[1])
    else
      return 0
    end
    """

    case Redix.command(:redix, ["EVAL", lua_script, 1, lock_key, lock_value]) do
      {:ok, 1} -> :ok
      {:ok, 0} -> {:error, :lock_not_owned}
      {:error, reason} -> {:error, reason}
    end
  end

  defp acquire_with_retry(_key, _value, _ttl, 0, _delay), do: {:error, :lock_acquisition_failed}

  defp acquire_with_retry(key, value, ttl, retry_count, retry_delay) do
    case Redix.command(:redix, ["SET", key, value, "NX", "PX", ttl]) do
      {:ok, "OK"} ->
        {:ok, value}

      {:ok, nil} ->
        # Lock already held, retry after delay
        Process.sleep(retry_delay)
        acquire_with_retry(key, value, ttl, retry_count - 1, retry_delay)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_unique_value do
    :crypto.strong_rand_bytes(16) |> Base.encode64()
  end

  # Helper for using lock with automatic release
  def with_lock(key, fun, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, 10_000)

    case acquire(key, ttl) do
      {:ok, lock_value} ->
        try do
          fun.()
        after
          release(key, lock_value)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### Example 2: Cache-Aside with Automatic Cache Warming

**Scenario**: Implement intelligent cache-aside pattern with background warming

**Agent Deployment**:

1. **Design** (`/backend_performance_engineer` + `/cache_strategy_specialist`)
   ```elixir
   defmodule PrismaticStorageRedis.CacheAside do
     @moduledoc """
     Intelligent cache-aside with automatic warming and statistics.
     """

     def fetch(key, fallback_fn, opts \\ []) do
       ttl = Keyword.get(opts, :ttl, 3600)
       warm_before_expire = Keyword.get(opts, :warm_before_expire, 60)

       case get_from_cache(key) do
         {:ok, value, remaining_ttl} when remaining_ttl > warm_before_expire ->
           # Cache hit with good TTL
           record_hit(key)
           {:ok, value}

         {:ok, value, remaining_ttl} ->
           # Cache hit but expiring soon - warm in background
           record_hit(key)
           Task.start(fn -> warm_cache(key, fallback_fn, ttl) end)
           {:ok, value}

         {:error, :not_found} ->
           # Cache miss - fetch and cache
           record_miss(key)
           fetch_and_cache(key, fallback_fn, ttl)
       end
     end

     defp get_from_cache(key) do
       pipeline = [
         ["GET", key],
         ["TTL", key]
       ]

       case Redix.pipeline(:redix, pipeline) do
         {:ok, [nil, _]} -> {:error, :not_found}
         {:ok, [serialized, ttl]} ->
           value = :erlang.binary_to_term(serialized)
           {:ok, value, ttl}
         {:error, reason} -> {:error, reason}
       end
     end

     defp fetch_and_cache(key, fallback_fn, ttl) do
       start_time = System.monotonic_time(:microsecond)

       case fallback_fn.() do
         {:ok, value} ->
           serialized = :erlang.term_to_binary(value)
           Redix.command(:redix, ["SETEX", key, ttl, serialized])

           latency = System.monotonic_time(:microsecond) - start_time

           :telemetry.execute(
             [:prismatic_storage_redis, :cache, :miss],
             %{latency: latency},
             %{key: key}
           )

           {:ok, value}

         error ->
           error
       end
     end
   end
   ```

## Coordination Workflows

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        PC[/px_architecture_coordinator]
    end

    subgraph Primary Agents
        BP[/backend_performance_engineer]
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
    end

    subgraph Supporting Agents
        CS[/cache_strategy_specialist]
        DS[/distributed_systems_specialist]
        MS[/messaging_specialist]
    end

    SC -->|Strategic Direction| BP
    PC -->|Trait Compliance| SA

    BP -->|Caching Strategy| EC
    SA -->|Trait Requirements| EC
    EC -->|Implementation| QT

    CS -.->|Eviction Policies| BP
    DS -.->|Cluster Setup| BP
    MS -.->|Pub/Sub| EC
```

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Backend Performance Engineer**: [../../.claude/agents/backend-performance-engineer.md](../../.claude/agents/backend-performance-engineer.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)
- **Storage Architecture Expert**: [../../.claude/agents/storage-architecture-expert.md](../../.claude/agents/storage-architecture-expert.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md) *(to be created)*
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Root Storage Docs**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)

## Best Practices

### When to Deploy Which Agents

#### Distributed Caching
- **Always**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Often**: `/cache_strategy_specialist`, `/distributed_systems_specialist`

#### Pub/Sub Messaging
- **Always**: `/messaging_specialist`, `/elixir_core_specialist`
- **Often**: `/backend_performance_engineer`, `/qa_testing_specialist`

#### Rate Limiting
- **Always**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Often**: `/distributed_systems_specialist`

#### Production Issues
- **Immediate**: `/storage_commando`, `/backend_performance_engineer`
- **Follow-up**: `/distributed_systems_specialist`, `/elixir_core_specialist`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/backend_performance_engineer` (Lead) → `/elixir_core_specialist` (Implementation)
