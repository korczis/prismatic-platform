+++
title = "Load Balancing"
weight = 41
[extra]
category = "architecture"
description = "Distributing incoming requests across multiple server instances to optimize throughput, reduce latency, and increase reliability through redundancy."
related_terms = ["distributed-system", "cluster", "fly-io", "rate-limiting", "api-gateway", "fault-tolerance", "beam", "backpressure", "connection-pooling"]
+++

## Definition

Load balancing is the practice of distributing incoming network traffic, computational work, or data processing across multiple server instances, CPU cores, or processing units to prevent any single resource from becoming a bottleneck. By spreading work evenly, load balancers improve system throughput, reduce response latency, and increase reliability through redundancy -- if one instance fails, traffic is redirected to healthy instances without service interruption. Load balancing operates at multiple layers of the network stack: Layer 4 (TCP/UDP transport), Layer 7 (HTTP/application), and internally within application runtimes.

The core challenge of load balancing is the selection algorithm -- how to choose which instance receives the next unit of work. Simple algorithms like round-robin distribute work evenly but ignore instance health and current load. Weighted algorithms account for heterogeneous instance capacities. Least-connections algorithms route to the instance handling the fewest active requests. Consistent hashing maps requests to instances deterministically, enabling cache affinity. Health-check-aware algorithms remove unhealthy instances from the pool and reintroduce them after recovery. The optimal algorithm depends on the workload characteristics: stateless HTTP APIs benefit from round-robin, WebSocket connections require sticky sessions or consistent hashing, and CPU-intensive tasks benefit from least-connections.

Modern cloud platforms provide load balancing as a managed service with global reach. Geographic load balancing routes users to the nearest healthy instance across multiple regions, minimizing network latency. Edge networks like Cloudflare, AWS CloudFront, and [Fly.io](@/glossary/fly-io.md)'s Anycast routing distribute traffic at the network edge, often before it reaches application servers. Within the [BEAM](@/glossary/beam.md) virtual machine, the scheduler itself acts as an internal load balancer, distributing process execution across available CPU cores through preemptive scheduling with reduction-based time budgets.

## Context in Prismatic

The Prismatic Platform employs load balancing at three distinct layers. At the edge, [Fly.io](@/glossary/fly-io.md)'s Anycast network provides geographic load balancing, routing users to the nearest healthy instance across deployment regions for minimum latency. At the application layer, the [BEAM](@/glossary/beam.md) scheduler naturally load-balances work across available CPU cores through its preemptive process scheduling -- each of the 434 agent processes receives fair CPU time regardless of workload. At the infrastructure layer, [connection pooling](@/glossary/connection-pooling.md) distributes database queries across PostgreSQL connection pools, and the PrismaticSupervisor coordinates process placement for optimal resource utilization across [cluster](@/glossary/cluster.md) nodes.

The platform's [API Gateway](@/glossary/api-gateway.md) (`PrismaticApi.Endpoint` on port 4004) handles request routing to the appropriate internal service, while [rate limiting](@/glossary/rate-limiting.md) prevents any single client from monopolizing capacity. The [backpressure](@/glossary/backpressure.md) mechanisms in [Broadway](@/glossary/broadway.md) pipelines provide internal load balancing for data processing, ensuring that producer speed does not overwhelm consumer capacity.

## Load Balancing Algorithms

| Algorithm | Description | Optimal For | Trade-off |
|-----------|-------------|------------|-----------|
| **Round Robin** | Sequential rotation through instances | Stateless, uniform requests | Ignores instance load |
| **Weighted Round Robin** | Round robin with capacity weights | Heterogeneous instances | Requires manual weight config |
| **Least Connections** | Route to instance with fewest active connections | Long-lived connections, variable processing time | Requires connection tracking |
| **Least Response Time** | Route to instance with lowest latency | Latency-sensitive APIs | Requires latency monitoring |
| **Consistent Hashing** | Hash-based deterministic routing | Cache affinity, session stickiness | Uneven distribution possible |
| **Random** | Random instance selection | Large instance pools, uniform requests | Statistically even, not guaranteed |
| **IP Hash** | Route based on client IP hash | Session persistence without cookies | Uneven with skewed IP distribution |
| **Resource-Based** | Route based on instance CPU/memory | Resource-intensive workloads | Requires health metric collection |

## BEAM Scheduler as Internal Load Balancer

The BEAM virtual machine's scheduler is one of the most sophisticated internal load balancers in any runtime:

```
BEAM Scheduler Architecture:

  CPU Core 1: Scheduler 1 --> [Process Run Queue]
  CPU Core 2: Scheduler 2 --> [Process Run Queue]
  CPU Core 3: Scheduler 3 --> [Process Run Queue]
  CPU Core N: Scheduler N --> [Process Run Queue]

  Work Stealing: When a scheduler's queue is empty,
  it steals processes from busy schedulers' queues.
```

| Feature | BEAM Scheduler | Traditional Thread Pool |
|---------|---------------|------------------------|
| **Scheduling Unit** | Lightweight process (~2KB) | OS thread (~1MB stack) |
| **Preemption** | Reduction-based (guaranteed fairness) | Cooperative or OS-preemptive |
| **Work Stealing** | Automatic across schedulers | Manual implementation required |
| **Per-Unit Cost** | ~2KB memory, ~3us creation | ~1MB memory, ~1ms creation |
| **Max Concurrent** | Millions of processes | Thousands of threads |
| **GC Impact** | Per-process (no stop-the-world) | Global GC pauses |

```elixir
# BEAM scheduler distributes agent processes across all cores
defmodule PrismaticAgents.Spawner do
  @moduledoc "Spawn agent processes across BEAM schedulers."

  @spec spawn_agents(non_neg_integer()) :: [pid()]
  def spawn_agents(count) do
    # Each agent gets its own BEAM process
    # The scheduler automatically distributes across CPU cores
    for _i <- 1..count do
      {:ok, pid} = DynamicSupervisor.start_child(
        PrismaticAgents.DynamicSupervisor,
        {PrismaticAgents.Worker, []}
      )
      pid
    end
  end
end

# Check scheduler utilization
:scheduler.utilization(1000)
# Returns per-scheduler CPU utilization over 1 second
```

## Geographic Load Balancing

[Fly.io](@/glossary/fly-io.md)'s Anycast network provides geographic load balancing for the Prismatic Platform:

```
User (Prague) ----> Fly.io Edge (Frankfurt) ----> Prismatic Instance (EU)
User (NYC)    ----> Fly.io Edge (Newark)    ----> Prismatic Instance (US)
User (Tokyo)  ----> Fly.io Edge (Tokyo)     ----> Prismatic Instance (APAC)
```

| Feature | Fly.io Edge Balancing | Traditional DNS Balancing |
|---------|----------------------|--------------------------|
| **Routing** | Anycast (network-level) | DNS round robin |
| **Failover** | Automatic, sub-second | TTL-dependent (seconds to minutes) |
| **Health Checks** | Active TCP/HTTP probes | External monitoring required |
| **TLS Termination** | At edge | At origin or separate LB |
| **Sticky Sessions** | Cookie or header based | Not natively supported |
| **WebSocket Support** | Full duplex pass-through | Limited |

## Connection Pooling as Load Balancing

[Connection pooling](@/glossary/connection-pooling.md) distributes database queries across a pool of persistent connections:

```elixir
# Ecto connection pool configuration
config :prismatic, PrismaticStorage.Repo,
  pool_size: 20,              # 20 connections distributed across queries
  queue_target: 50,           # Target queue time (ms)
  queue_interval: 1_000       # Queue monitoring interval

# DBConnection checkout distributes work across pool
# Each query gets the next available connection
# Overloaded pools trigger backpressure (queue_target exceeded)
```

| Pool Strategy | Description | Use Case |
|--------------|-------------|----------|
| **FIFO** | First available connection | Default, fairest distribution |
| **LIFO** | Most recently used connection | Cache-warm connections |
| **Random** | Random connection selection | Large pools with uniform queries |

## Health-Based Load Balancing

Effective load balancing requires health monitoring to avoid routing traffic to degraded instances:

| Health Check | Method | Frequency | Failure Action |
|-------------|--------|-----------|---------------|
| **TCP** | SYN/ACK probe | Every 5s | Remove from pool |
| **HTTP** | GET /health endpoint | Every 10s | Remove from pool |
| **Application** | Custom health function | Every 30s | Reduce weight |
| **Deep** | Database + cache + dependencies | Every 60s | Remove from pool |

```elixir
defmodule PrismaticWeb.HealthController do
  @moduledoc "Health check endpoint for load balancer probes."
  use PrismaticWeb, :controller

  @spec check(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def check(conn, _params) do
    checks = %{
      database: check_database(),
      ets_cache: check_ets(),
      agents: check_agent_supervisor()
    }

    status = if Enum.all?(checks, fn {_, v} -> v == :ok end), do: 200, else: 503
    json(conn, %{status: status_text(status), checks: checks})
  end
end
```

## Load Balancing Patterns

### Blue-Green Deployment Load Balancing

During deployments, the load balancer routes traffic between old (blue) and new (green) instances:

| Phase | Blue (Old) | Green (New) | Traffic Split |
|-------|-----------|-------------|---------------|
| **Pre-deploy** | 100% | 0% | All to blue |
| **Deploy** | 100% | 0% (starting) | All to blue |
| **Verify** | 50% | 50% | Split traffic |
| **Switch** | 0% | 100% | All to green |
| **Rollback** | 100% | 0% | Revert if needed |

### Internal Service Load Balancing

Within the platform, services communicate through internal load balancing:

| Communication | Balancing Mechanism | Protocol |
|--------------|-----------------------|----------|
| **Agent-to-Agent** | Registry-based routing | [Message Passing](@/glossary/message-passing.md) |
| **App-to-Database** | Connection pool (DBConnection) | PostgreSQL protocol |
| **App-to-Cache** | ETS partitioning | Direct memory access |
| **App-to-Search** | Finch connection pool | HTTP |
| **Cross-Node** | Distribution protocol | BEAM distribution |

## Monitoring and Metrics

| Metric | Measurement | Alert Threshold |
|--------|-------------|----------------|
| **Request Distribution** | Requests per instance per minute | > 2x variance between instances |
| **Response Time** | p50/p95/p99 latency per instance | p99 > 500ms |
| **Active Connections** | Current connections per instance | > 80% of pool size |
| **Error Rate** | 5xx responses per instance | > 1% of requests |
| **Scheduler Utilization** | Per-scheduler CPU usage | > 90% sustained |
| **Queue Depth** | Pending requests in load balancer | > 100 queued |

## Related Terms

- [Distributed System](@/glossary/distributed-system.md) - Systems requiring load distribution across nodes
- [Cluster](@/glossary/cluster.md) - BEAM cluster with distributed process scheduling
- [Fly.io](@/glossary/fly-io.md) - Edge network providing geographic load balancing
- [Rate Limiting](@/glossary/rate-limiting.md) - Complementary traffic control preventing overload
- [API Gateway](@/glossary/api-gateway.md) - Entry point where application-level routing decisions occur
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Resilience enabled by multi-instance distribution
- [BEAM](@/glossary/beam.md) - VM with built-in scheduler-based load balancing
- [Backpressure](@/glossary/backpressure.md) - Flow control complementing load balancing
- [Connection Pooling](@/glossary/connection-pooling.md) - Database load distribution across connections
- [Consensus Algorithm](@/glossary/consensus-algorithm.md) - Leader election for load balancer coordination

## See Also

- [Architecture](@/architecture/_index.md) - Infrastructure and deployment architecture
- [Technologies](@/technologies/_index.md) - Deployment and hosting infrastructure

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)