+++
title = "Observer"
weight = 52
[extra]
category = "otp"
description = "Erlang/OTP graphical system monitoring tool providing real-time visibility into processes, ETS tables, application trees, and system metrics on the BEAM VM."
related_terms = ["observability", "metrics", "beam", "supervisor", "distributed-tracing", "structured-logging", "process-isolation", "dynamic-supervisor"]
+++

## Definition

Observer is a graphical monitoring and debugging tool included in the Erlang/OTP standard library that provides real-time visibility into the internals of a running [BEAM](@/glossary/beam.md) virtual machine. Launched via `:observer.start()` in an IEx session, Observer displays live information about system resources (CPU, memory, I/O), individual processes (state, message queue length, memory usage, reductions), ETS tables (size, memory, access patterns), application supervision trees (hierarchical process view), and network connections to other BEAM nodes. It is the primary tool for understanding what a BEAM system is doing at runtime without adding instrumentation to application code.

Observer provides what no logging or [metrics](@/glossary/metrics.md) system can: a complete, live view of every process in the system, its current state, and its relationships to other processes. In a system like Prismatic with hundreds of concurrent agent processes, Observer reveals which processes consume the most memory, which have growing message queues (indicating potential bottlenecks), which are linked or monitored by which [supervisors](@/glossary/supervisor.md), and whether the scheduler is distributing work evenly across CPU cores. This level of introspection is unique to the BEAM platform -- no equivalent tool exists for JVM, V8, or CPython runtimes.

For production systems where a graphical desktop is unavailable, Phoenix LiveDashboard provides a web-based alternative with similar capabilities, accessible through a browser. LiveDashboard integrates with Telemetry events and [Ecto](@/glossary/ecto.md) query logging, providing production-safe [observability](@/glossary/observability.md) without the overhead or security implications of exposing Observer remotely. Both tools complement [structured logging](@/glossary/structured-logging.md) and [distributed tracing](@/glossary/distributed-tracing.md) in the platform's observability stack.

## Context in Prismatic

In the Prismatic Platform, Observer serves as the primary debugging and performance analysis tool during development and staging. With 90 umbrella applications, 434 agent processes, and complex supervision hierarchies, Observer provides the only practical way to visualize the entire system's process architecture in real-time. Developers use Observer to identify memory leaks in long-running agent processes, detect message queue buildup in [Broadway](@/glossary/broadway.md) pipelines, verify that [Dynamic Supervisors](@/glossary/dynamic-supervisor.md) are correctly managing agent lifecycles, and ensure that ETS table memory usage remains within expected bounds.

In production on [Fly.io](@/glossary/fly-io.md), Phoenix LiveDashboard replaces Observer as the primary monitoring interface. LiveDashboard is configured on the `PrismaticWeb.Endpoint` (port 4000) behind admin authentication, providing process inspection, ETS monitoring, and system metrics through a web interface. The platform's Telemetry events feed both LiveDashboard and external [metrics](@/glossary/metrics.md) collectors for comprehensive [observability](@/glossary/observability.md).

## Observer Interface Tabs

Observer organizes system information into specialized tabs:

| Tab | Information | Key Use Cases |
|-----|------------|--------------|
| **System** | CPU usage, memory allocation, I/O statistics, scheduler utilization | Overall system health assessment |
| **Load Charts** | Real-time graphs of scheduler usage, memory, and I/O | Identifying load trends and spikes |
| **Memory Allocators** | BEAM memory allocator statistics by type | Memory leak investigation |
| **Applications** | Supervision tree visualization for each OTP application | Process hierarchy understanding |
| **Processes** | List of all processes with sortable columns | Finding problematic processes |
| **Ports** | File descriptors, sockets, and driver ports | Connection leak detection |
| **Table Viewer** | ETS and Mnesia table inspector | Cache analysis, data verification |
| **Trace Overview** | Erlang trace configuration | Runtime debugging |

## Process Inspection

The Processes tab is the most frequently used feature, providing detailed information about every process in the system:

| Column | Description | Diagnostic Value |
|--------|-------------|-----------------|
| **Pid** | Process identifier | Unique process reference |
| **Name/Registered** | Registered name (if any) | Identify named processes |
| **Reds** | Reductions (work units) | CPU usage indicator |
| **Memory** | Process heap + stack size | Memory consumption |
| **MsgQ** | Message queue length | Bottleneck detection (growing = problem) |
| **Current Function** | Currently executing function | What the process is doing right now |
| **Initial Call** | Function that started the process | Process type identification |

```elixir
# Launch Observer in development
iex> :observer.start()

# Process inspection via code (when Observer GUI is unavailable)
iex> Process.info(pid, [:memory, :message_queue_len, :reductions, :current_function])
[
  memory: 2688,
  message_queue_len: 0,
  reductions: 1523,
  current_function: {:gen_server, :loop, 7}
]

# Find processes with large message queues (potential bottlenecks)
iex> for pid <- Process.list(),
...>     {:message_queue_len, len} = Process.info(pid, :message_queue_len),
...>     len > 100 do
...>   {pid, len, Process.info(pid, :registered_name)}
...> end
```

## Application Supervision Tree Visualization

Observer renders OTP application supervision trees graphically, showing the parent-child relationships between supervisors and workers:

```
PrismaticWeb.Application (Supervisor)
  |-- PrismaticWeb.Endpoint (Supervisor)
  |     |-- Bandit.PhoenixAdapter
  |     |-- Phoenix.PubSub.Supervisor
  |     |-- Phoenix.LiveView.Socket.Pool
  |
  |-- PrismaticAgents.Supervisor (Supervisor)
  |     |-- PrismaticAgents.DynamicSupervisor
  |     |     |-- Agent.Worker #PID<0.412.0>
  |     |     |-- Agent.Worker #PID<0.413.0>
  |     |     |-- ... (434 agent processes)
  |     |
  |     |-- PrismaticAgents.Registry
  |
  |-- PrismaticStorage.Supervisor (Supervisor)
        |-- PrismaticStorage.Repo (Ecto pool)
        |-- PrismaticStorage.ETS.Manager
        |-- PrismaticStorage.Cache.Server
```

Each process in the tree is clickable, revealing detailed state information, linked processes, monitored processes, and the process dictionary.

## ETS Table Inspection

The Table Viewer tab provides detailed information about all ETS tables in the system:

| Table Property | Description | Diagnostic Value |
|---------------|-------------|-----------------|
| **Name** | Table identifier | Identify table purpose |
| **Size** | Number of entries | Data volume tracking |
| **Memory** | Memory consumed (words) | Memory usage monitoring |
| **Type** | set, ordered_set, bag, duplicate_bag | Access pattern understanding |
| **Protection** | public, protected, private | Concurrent access analysis |
| **Owner** | Process owning the table | Lifecycle management |
| **Read/Write Concurrency** | Optimization flags | Performance tuning |

```elixir
# List all ETS tables with size and memory
iex> for table <- :ets.all() do
...>   info = :ets.info(table)
...>   {info[:name], info[:size], info[:memory] * :erlang.system_info(:wordsize)}
...> end |> Enum.sort_by(&elem(&1, 2), :desc) |> Enum.take(10)
```

## LiveDashboard: Web-Based Alternative

Phoenix LiveDashboard provides Observer-like functionality through a web interface, suitable for production environments:

```elixir
# In router.ex
import Phoenix.LiveDashboard.Router

scope "/" do
  pipe_through [:browser, :admin_auth]

  live_dashboard "/dashboard",
    metrics: PrismaticWeb.Telemetry,
    ecto_repos: [PrismaticStorage.Repo],
    env_keys: ["PHX_HOST", "DATABASE_URL"],
    allow_destructive_actions: false
end
```

| Feature | Observer | LiveDashboard |
|---------|---------|---------------|
| **Access** | Desktop GUI (wx) | Web browser |
| **Environment** | Development, local | Development + Production |
| **Process List** | Full process table | Full process table |
| **Supervision Trees** | Graphical tree view | Expandable tree view |
| **ETS Tables** | Table viewer with data | Table viewer with data |
| **Metrics** | System-level charts | Telemetry-based custom metrics |
| **Ecto** | Not integrated | Query log, pool status |
| **Custom Pages** | Not extensible | Plugin system for custom pages |
| **Security** | Local access only | Authentication, admin-only access |
| **Performance Impact** | Moderate (GUI rendering) | Low (server-side rendering) |

## Diagnostic Workflows

### Identifying Memory Leaks

```
1. Observer -> Processes tab -> Sort by Memory (descending)
2. Identify processes with unexpectedly high memory
3. Click process -> State tab -> Examine state size
4. Check for growing lists, large binaries, or accumulated state
5. Observer -> Memory Allocators -> Check for binary fragmentation
```

### Finding Bottleneck Processes

```
1. Observer -> Processes tab -> Sort by MsgQ (descending)
2. Any process with MsgQ > 0 may be a bottleneck
3. MsgQ growing over time = producer faster than consumer
4. Solutions: add backpressure, increase consumer count, optimize processing
```

### Scheduler Analysis

```
1. Observer -> Load Charts tab -> Scheduler utilization
2. All schedulers near 100% = CPU-bound (need more cores or optimization)
3. One scheduler high, others idle = work not distributed (fix with Task.async)
4. Uneven distribution = possible dirty scheduler monopolization
```

## Remote Observer

Observer can connect to remote BEAM nodes for debugging distributed systems:

```elixir
# On the remote node (enable distribution)
# Start with: iex --sname remote@host --cookie secret

# On the local machine
iex> Node.connect(:"remote@host")
iex> :observer.start()
# Select remote node from Observer's "Nodes" menu
```

| Remote Method | Use Case | Security |
|--------------|----------|----------|
| **Direct connect** | Same network, development | Cookie-based auth |
| **SSH tunnel** | Production debugging | SSH authentication |
| **LiveDashboard** | Production monitoring | Web auth (recommended) |

## Related Terms

- [Observability](@/glossary/observability.md) - Broader discipline of system monitoring and understanding
- [Metrics](@/glossary/metrics.md) - Quantitative measurements collected from running systems
- [BEAM](@/glossary/beam.md) - Virtual machine that Observer introspects
- [Supervisor](@/glossary/supervisor.md) - Process hierarchy visualized by Observer
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) - Runtime process management inspectable in Observer
- [Structured Logging](@/glossary/structured-logging.md) - Complementary text-based diagnostics
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Cross-service request tracking
- [Process Isolation](@/glossary/process-isolation.md) - BEAM property enabling per-process monitoring
- [Broadway](@/glossary/broadway.md) - Data pipeline whose stages are visible in Observer
- [Connection Pooling](@/glossary/connection-pooling.md) - Database pools monitorable through Observer

## See Also

- [Architecture](@/architecture/_index.md) - Platform observability architecture
- [Technologies](@/technologies/_index.md) - Monitoring and debugging tools

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)