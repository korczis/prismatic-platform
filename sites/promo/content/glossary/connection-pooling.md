+++
title = "Connection Pooling"
weight = 49
[extra]
category = "storage"
description = "Managed database connection reuse for performance and resource efficiency"
related_terms = ["adapter-pattern", "ets", "genserver", "supervision-tree", "redis", "duckdb", "postgresql", "ecto", "circuit-breaker"]
+++

## Definition

Connection pooling is a resource management technique in which a set of pre-established database connections is maintained and reused across multiple client requests, rather than creating and destroying a connection for each individual operation. A pool manager allocates idle connections to requesting processes, tracks their usage, enforces timeouts, and returns connections to the pool after use. This eliminates the significant overhead of connection establishment -- TCP handshake, TLS negotiation, authentication exchange, and server-side session initialization -- transforming per-request costs into a one-time pool initialization cost.

In database-backed applications, connection pooling is not merely an optimization but a necessity. Database servers impose hard limits on concurrent connections (PostgreSQL's default `max_connections` is 100), and each connection consumes server-side memory (typically 5-10 MB per PostgreSQL connection for work_mem, temp_buffers, and session state). Without pooling, a high-concurrency application would either exhaust connection limits (causing connection refusals) or require the database server to allocate excessive memory (causing OOM conditions or swap thrashing). Connection pooling bounds resource consumption to a configurable maximum while multiplexing application-level concurrency across a smaller set of persistent connections.

The Elixir ecosystem addresses connection pooling through the `DBConnection` library, which provides a behaviour-based pooling framework that integrates with [Ecto](@/glossary/ecto.md), Redix, and other database client libraries. DBConnection's pool is implemented as a set of supervised processes, leveraging OTP's fault tolerance to automatically recover from connection failures, handle process crashes, and maintain pool health without manual intervention.

## Connection Lifecycle

Understanding the lifecycle of a pooled connection is essential for proper configuration and debugging.

### Without Pooling (Per-Request)

```
Request 1: [TCP connect → TLS → Auth → Query → Close] = ~50ms overhead
Request 2: [TCP connect → TLS → Auth → Query → Close] = ~50ms overhead
Request 3: [TCP connect → TLS → Auth → Query → Close] = ~50ms overhead
Total overhead: ~150ms for 3 requests
```

### With Pooling (Reused Connections)

```
Pool init:  [TCP connect → TLS → Auth] × pool_size  (one-time cost)
Request 1:  [Checkout → Query → Checkin]              = ~0.1ms overhead
Request 2:  [Checkout → Query → Checkin]              = ~0.1ms overhead
Request 3:  [Checkout → Query → Checkin]              = ~0.1ms overhead
Total overhead: ~0.3ms for 3 requests (500x reduction)
```

### Checkout/Checkin Lifecycle

| Phase | Description | Duration | Failure Mode |
|-------|-------------|----------|--------------|
| **Checkout** | Pool allocates idle connection to requesting process | Microseconds (idle available) or blocks (all busy) | Timeout if pool exhausted |
| **Validation** | Optional health check (ping) before use | < 1ms | Connection recycled if unhealthy |
| **Execution** | Client performs database operations | Variable | Connection marked as failed |
| **Checkin** | Connection returned to idle pool | Microseconds | Automatic on process exit |
| **Recycling** | Connection destroyed and replaced after max lifetime | Background | Transparent to clients |

## DBConnection Architecture

DBConnection is the standard Elixir library for connection pooling, providing a behaviour that database adapters implement. It serves as the pooling layer for Ecto (PostgreSQL, MySQL), Redix (Redis), and other database clients.

```elixir
# DBConnection behaviour - implemented by database adapters
defmodule MyDB.Connection do
  @behaviour DBConnection

  @impl true
  def connect(opts) do
    host = Keyword.fetch!(opts, :hostname)
    port = Keyword.get(opts, :port, 5432)
    # Establish TCP connection, perform auth handshake
    {:ok, %{socket: socket, buffer: <<>>}}
  end

  @impl true
  def checkout(state) do
    # Prepare connection for use (e.g., set session params)
    {:ok, state}
  end

  @impl true
  def checkin(state) do
    # Clean up after use (e.g., reset session state)
    {:ok, state}
  end

  @impl true
  def ping(state) do
    # Health check - verify connection is alive
    {:ok, state}
  end

  @impl true
  def disconnect(_error, state) do
    # Close the underlying TCP connection
    :ok = :gen_tcp.close(state.socket)
    :ok
  end
end
```

### Pool Implementation

DBConnection uses a queue-based pool where checkout requests are served in FIFO order when all connections are busy.

```
Pool (size=5):
  ┌─────────────────────────────────────┐
  │  Idle: [conn1, conn2, conn3]        │
  │  Busy: [conn4 → ProcA, conn5 → ProcB] │
  │  Queue: [ProcC waiting, ProcD waiting] │
  └─────────────────────────────────────┘

  ProcA completes → conn4 returned to idle
  ProcC dequeued → conn4 checked out to ProcC
```

## Pool Sizing Strategies

Choosing the correct pool size is critical: too small causes checkout timeouts and request queuing, too large wastes database server resources and may exceed `max_connections`.

### Sizing Formula

A practical starting point for PostgreSQL pool sizing:

```
pool_size = (2 × cpu_cores) + spindle_count
```

For SSD-based systems (no spindles), the simplified formula is:

```
pool_size = 2 × cpu_cores + 1
```

### Factors Affecting Pool Size

| Factor | Impact | Recommendation |
|--------|--------|----------------|
| **Query duration** | Longer queries hold connections longer | Increase pool for slow queries |
| **Concurrency** | More concurrent processes need more connections | pool_size >= expected concurrent queries |
| **Transaction scope** | Transactions hold connections for their duration | Minimize transaction scope |
| **DB max_connections** | Hard server-side limit (sum of all pools) | Sum of all pool sizes < max_connections |
| **Memory per connection** | ~5-10MB per PostgreSQL connection | Balance pool size vs server memory |
| **Network latency** | Remote databases increase checkout duration | Increase pool for high-latency links |

### Prismatic Multi-Pool Configuration

The Prismatic Platform operates 89 umbrella applications, each potentially configuring its own pool. The total connection budget must be managed across all applications.

```elixir
# Per-app pool configuration in config/config.exs
config :prismatic_perimeter, PrismaticPerimeter.Repo,
  pool_size: 10,
  queue_target: 50,    # Target queue time (ms)
  queue_interval: 1000  # Queue measurement interval (ms)

config :prismatic_storage_ecto, PrismaticStorage.Ecto.Repo,
  pool_size: 20,       # Larger pool for central storage
  queue_target: 50,
  queue_interval: 1000

config :prismatic_web, PrismaticWeb.Repo,
  pool_size: 15,       # Moderate pool for web requests
  queue_target: 100,
  queue_interval: 1000
```

### Queue Management

DBConnection implements adaptive queue management using `queue_target` and `queue_interval` parameters. If the median checkout time exceeds `queue_target` within `queue_interval`, the pool enters a degraded mode and begins rejecting new checkout requests to prevent cascading latency.

| Parameter | Default | Purpose |
|-----------|---------|---------|
| `pool_size` | 10 | Maximum concurrent connections |
| `queue_target` | 50ms | Target checkout queue time |
| `queue_interval` | 1000ms | Measurement window for queue health |
| `idle_interval` | 1000ms | How often to ping idle connections |
| `pool_overflow` | 0 | Additional connections allowed beyond pool_size |
| `timeout` | 15000ms | Maximum time to wait for checkout |

## NimblePool

For non-database connection pools (HTTP clients, gRPC channels), the Prismatic Platform uses NimblePool, a lightweight pool implementation from the Elixir core team that provides lower overhead than DBConnection for simpler use cases.

```elixir
defmodule PrismaticOsint.HttpPool do
  @behaviour NimblePool

  @impl true
  def init_worker(pool_state) do
    {:ok, conn} = Mint.HTTP.connect(:https, pool_state.host, 443)
    {:ok, conn, pool_state}
  end

  @impl true
  def handle_checkout(:checkout, {_pid, _ref}, conn, pool_state) do
    {:ok, conn, conn, pool_state}
  end

  @impl true
  def handle_checkin(conn, _old_conn, pool_state) do
    {:ok, conn, pool_state}
  end

  @impl true
  def terminate_worker(_reason, conn, pool_state) do
    Mint.HTTP.close(conn)
    {:ok, pool_state}
  end
end
```

### DBConnection vs NimblePool

| Dimension | DBConnection | NimblePool |
|-----------|-------------|------------|
| **Use case** | Database connections | General resource pooling |
| **Transaction support** | Full (begin/commit/rollback) | None |
| **Prepared statements** | Supported | N/A |
| **Overhead** | Moderate (full lifecycle) | Minimal |
| **Queue management** | Adaptive (queue_target) | Simple FIFO |
| **Ecosystem integration** | Ecto, Redix, etc. | Finch, custom pools |

## Multi-Backend Pool Architecture

The Prismatic Platform's [adapter pattern](@/glossary/adapter-pattern.md) means multiple storage backends each maintain independent connection pools, supervised within the OTP application tree.

```
Application Supervisor
├── PostgreSQL Pool (DBConnection, pool_size: 20)
│   ├── Connection 1..20
│   └── Queue Manager
├── Redis Pool (Redix, pool_size: 5)
│   ├── Connection 1..5
│   └── Sentinel Monitor
├── HTTP Client Pool (NimblePool via Finch, pool_size: 50)
│   ├── Connection 1..50 (keep-alive)
│   └── Per-Host Sub-Pools
└── Meilisearch Pool (HTTP, pool_size: 5)
    └── Connection 1..5
```

Each pool is supervised independently, meaning a PostgreSQL connection failure triggers pool recovery without affecting Redis or HTTP pools. This isolation is a direct consequence of [process isolation](@/glossary/process-isolation.md) in the BEAM runtime.

## Fault Tolerance and Recovery

Connection pools in Elixir benefit from OTP's supervision model for automatic failure recovery.

| Failure Scenario | Pool Behavior | Recovery Mechanism |
|-----------------|---------------|-------------------|
| Single connection crash | Connection removed from pool | Supervisor restarts connection process |
| Database server restart | All connections fail | Pool detects via ping, reconnects |
| Network partition | Connections timeout | Connections recycled, new ones established |
| Pool process crash | Entire pool restarts | Supervisor restarts pool with initial configuration |
| Client process crash | Checked-out connection orphaned | DBConnection monitors client process, auto-checkin on exit |

The client process monitoring is particularly important: if a process checks out a connection and then crashes (due to an unhandled exception, for example), DBConnection detects the process exit via monitoring and automatically returns the connection to the pool. This prevents connection leaks that plague connection pool implementations in languages without process monitoring.

## Monitoring and Diagnostics

Connection pool health is a critical operational concern. The Prismatic Platform monitors pool metrics through Telemetry events emitted by DBConnection.

| Metric | Description | Alert Threshold |
|--------|-------------|-----------------|
| `pool.checkout.duration` | Time waiting for a connection | > 100ms (P95) |
| `pool.checkout.queue_time` | Time spent in queue specifically | > 50ms (P95) |
| `pool.size` | Current pool utilization (busy/idle) | > 90% busy sustained |
| `pool.timeouts` | Checkout timeout count | > 0 per minute |
| `pool.disconnects` | Connection failure count | > 5 per minute |
| `pool.idle_time` | How long connections sit idle | < 1s (pool oversized) |

```elixir
# Telemetry handler for pool monitoring
:telemetry.attach(
  "pool-monitor",
  [:prismatic, :repo, :query],
  fn _name, measurements, metadata, _config ->
    if measurements.queue_time > 50_000_000 do  # 50ms in native time
      Logger.warning("Pool queue time elevated",
        repo: metadata.repo,
        queue_time_ms: System.convert_time_unit(measurements.queue_time, :native, :millisecond)
      )
    end
  end,
  nil
)
```

## Connection Pooling Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| Pool size = max_connections | No room for admin connections | Reserve 10-20% for admin/monitoring |
| Long-held transactions | Starves other processes | Minimize transaction scope, use advisory locks |
| No checkout timeout | Process blocks indefinitely | Set explicit timeout (15s default) |
| Pooling for ETS | Unnecessary overhead (no connections) | Use [ETS](@/glossary/ets.md) directly (no pool needed) |
| Same pool size for all apps | Over/under provisioning | Tune per-app based on actual concurrency |
| Ignoring pool metrics | Silent degradation | Monitor checkout times and queue depth |

## Related Terms

- [PostgreSQL](@/glossary/postgresql.md) - Primary relational database requiring connection pooling
- [Ecto](@/glossary/ecto.md) - Database wrapper integrating with DBConnection pooling
- [Redis](@/glossary/redis.md) - Cache and pub/sub backend using Redix connection pools
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction where each adapter manages its own connection pool
- [ETS](@/glossary/ets.md) - In-memory storage that avoids connection overhead entirely
- [GenServer](@/glossary/genserver.md) - Process model underlying pool management and connection tracking
- [Supervisor](@/glossary/supervisor.md) - Fault tolerance ensuring connection pools recover from failures
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Complementary pattern preventing cascading failures from database outages
- [Process Isolation](@/glossary/process-isolation.md) - BEAM property enabling independent pool failure recovery
- [Observability](@/glossary/observability.md) - Monitoring infrastructure for pool health metrics

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture and multi-backend storage topology
- [Technologies](@/technologies/_index.md) - Technology stack details for database and caching backends
- [Apps](@/apps/_index.md) - Umbrella applications with per-app pool configurations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)