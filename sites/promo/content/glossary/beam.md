+++
title = "BEAM"
weight = 22
[extra]
category = "otp"
description = "Bogdan/Bjorn's Erlang Abstract Machine - the virtual machine that executes Erlang and Elixir code, providing lightweight processes, preemptive scheduling, and fault tolerance."
acronym = "BEAM"
related_terms = ["otp", "genserver", "supervision-tree", "pvm", "elixir", "hot-code-reload", "cluster", "ecto", "message-passing", "phoenix", "postgresql", "process-isolation", "umbrella"]
+++

## Definition

BEAM (Bogdan/Bjorn's Erlang Abstract Machine) is the virtual machine at the heart of the Erlang and Elixir ecosystems. Originally developed at Ericsson in the late 1990s as a successor to the earlier JAM (Joe's Abstract Machine), BEAM provides the runtime environment that makes the entire [OTP](@/glossary/otp.md) framework possible. It was designed from the ground up for concurrency, fault tolerance, and soft real-time operation in telecommunications systems where downtime was measured in minutes per year, not hours.

BEAM's defining characteristic is its process model: it can run millions of lightweight, isolated processes simultaneously, each with its own heap and garbage collector. These processes communicate exclusively through [message passing](@/glossary/message-passing.md), eliminating shared-state concurrency bugs that plague thread-based runtimes. The scheduler is preemptive and reduction-based, ensuring no single process can monopolize CPU time -- a property that makes BEAM uniquely suited to building systems where responsiveness matters more than raw throughput.

Unlike the JVM or CPython, BEAM was never designed to be a general-purpose computing platform. Its architecture embodies a specific philosophy: processes are cheap, failures are expected, and the system must continue operating even when individual components crash. This philosophy, formalized in the [let it crash](@/glossary/let-it-crash.md) doctrine, means that BEAM applications are structured around [supervision trees](@/glossary/supervision-tree.md) that automatically restart failed processes rather than attempting to handle every possible error condition defensively.

## Historical Background

The story of BEAM begins at Ericsson's Computer Science Laboratory in the mid-1980s, where Joe Armstrong, Robert Virding, and Mike Williams set out to build a programming language suited to telecommunications switching systems. These systems demanded extreme reliability (five nines -- 99.999% uptime), concurrent handling of hundreds of thousands of simultaneous phone calls, and the ability to upgrade software without interrupting service.

The first Erlang implementation ran on a Prolog interpreter, which was far too slow for production use. The JAM (Joe's Abstract Machine) followed as the first compiled bytecode VM for Erlang. In 1998, Bogdan Hausman created BEAM as a complete reimplementation, incorporating a threaded code interpreter and native code compilation via HiPE (High Performance Erlang). The name "BEAM" originally stood for "Bogdan's Erlang Abstract Machine," later humorously reinterpreted as "Bjorn's Erlang Abstract Machine" after Bjorn Gustavsson took over its maintenance.

Ericsson deployed BEAM-based systems in production throughout the late 1990s, most famously in the AXD 301 ATM switch, which achieved nine nines of reliability (99.9999999% uptime). When Ericsson briefly banned Erlang internally in 1998, the language was open-sourced, enabling its adoption beyond telecommunications into messaging systems (WhatsApp, RabbitMQ), databases (CouchDB, Riak), and ultimately web applications through [Phoenix](@/glossary/phoenix.md) and Elixir.

## Architecture and Internals

BEAM's architecture consists of several cooperating subsystems that together deliver its unique runtime characteristics. Understanding these internals is essential for writing performant Elixir applications and diagnosing production issues.

### Scheduler Architecture

BEAM runs one scheduler per CPU core by default, with each scheduler managing its own run queue of processes. The schedulers use a work-stealing algorithm: when a scheduler's run queue is empty, it steals processes from other schedulers' queues. This provides automatic load balancing across cores without programmer intervention.

Each process receives a budget of approximately 4,000 "reductions" (roughly equivalent to function calls) before being preempted and placed at the back of the run queue. This reduction-based preemption is fundamentally different from time-based preemption used by OS thread schedulers -- it ensures that even long-running computations cannot starve other processes, providing bounded latency guarantees.

| Scheduler Component | Description |
|---------------------|-------------|
| **Run Queues** | Per-scheduler FIFO queues with priority levels (max, high, normal, low) |
| **Reduction Budget** | ~4,000 reductions per scheduling quantum |
| **Work Stealing** | Idle schedulers steal from busy schedulers' queues |
| **Dirty Schedulers** | Dedicated schedulers for CPU-intensive and I/O operations that would block normal schedulers |
| **Async Thread Pool** | Configurable thread pool for NIF-based I/O operations |

### Process Model

BEAM processes are not operating system threads. They are lightweight entities managed entirely within the VM, with a starting memory footprint of approximately 2-3 KB (including a small heap, a stack, a process control block, and a mailbox). A single BEAM instance can comfortably run millions of concurrent processes on commodity hardware.

```elixir
# Spawning a million processes takes less than a second on modern hardware
processes = for _ <- 1..1_000_000 do
  spawn(fn ->
    receive do
      :stop -> :ok
    end
  end)
end

# Each process is fully isolated with its own:
# - Heap (garbage collected independently)
# - Stack
# - Mailbox (message queue)
# - Process dictionary
# - Reduction counter
# - Links and monitors
```

## Memory Model

BEAM's memory model is built around per-process heaps. Each process has its own heap that is garbage collected independently using a generational copying collector. This design has profound implications for system behavior:

| Memory Property | Consequence |
|----------------|-------------|
| **Per-Process GC** | Garbage collection pauses affect only one process, never the whole system |
| **Copy-on-Send** | Messages are deep-copied into the receiving process's heap (no shared references) |
| **Generational Collection** | Young generation collected frequently, old generation collected rarely |
| **Bounded Pause Times** | GC pauses are proportional to individual process heap size, not total system memory |
| **Large Binary Optimization** | Binaries over 64 bytes are stored in a shared reference-counted heap |
| **Process Termination** | All memory reclaimed instantly when a process terminates |

The copy-on-send semantics mean that processes truly share nothing. While this introduces a copying overhead for message passing, it eliminates an entire class of concurrency bugs and enables the [fault isolation](@/glossary/process-isolation.md) that BEAM is famous for: when a process crashes, only its own heap is affected.

## Distribution and Clustering

BEAM includes built-in support for transparent distribution across networked nodes. When two BEAM nodes connect (typically over TCP), processes on different nodes can send messages to each other using the same syntax as local message passing. The distribution layer handles serialization, network transport, and node monitoring automatically.

```elixir
# Connect two BEAM nodes
Node.connect(:"app@node2.example.com")

# Send a message to a process on a remote node
send({:registered_name, :"app@node2.example.com"}, {:hello, "from node1"})

# Monitor a remote process -- get notified if it crashes or the node disconnects
Process.monitor({:registered_name, :"app@node2.example.com"})
```

Distribution is foundational for BEAM [clustering](@/glossary/cluster.md). In a cluster, [Phoenix PubSub](@/glossary/pubsub.md) messages propagate across nodes, [supervisors](@/glossary/supervisor.md) can manage processes on remote nodes, and libraries like Horde provide distributed process registries for automatic failover. The Prismatic Platform exploits this capability for multi-node deployments on [Fly.io](@/glossary/fly-io.md), where the WireGuard mesh network provides the transport layer for Erlang distribution.

## Hot Code Loading

One of BEAM's most distinctive features is its ability to replace running code without stopping the system. BEAM maintains two versions of each module simultaneously (the "current" and the "old" version), allowing processes executing the old version to finish while new processes use the updated code.

```elixir
# BEAM maintains two versions of each module:
# - "current" version: used for all new function calls
# - "old" version: processes currently executing this code continue until they make
#   a fully-qualified (Module.function) call, at which point they switch to "current"

# In practice, OTP release upgrades use appup/relup files to orchestrate
# code changes across supervision trees, handling state migration between versions.
```

This mechanism was originally designed for telecommunications systems that could never go offline. While modern deployment practices (blue-green deployments, rolling restarts) have reduced the need for in-place [hot code loading](@/glossary/hot-code-reload.md), it remains valuable for long-running BEAM processes that maintain important state, such as connection handlers or stateful agents.

## Why Prismatic Chose BEAM

The Prismatic Platform runs entirely on BEAM, which hosts all 90 umbrella applications, 400+ autonomous agents, and the complete supervision tree hierarchy. The choice of BEAM was driven by several architectural requirements that aligned precisely with BEAM's strengths:

| Requirement | BEAM Solution |
|-------------|---------------|
| **400+ concurrent agents** | Each agent is a BEAM process; millions possible without resource contention |
| **Fault isolation** | Agent crashes cannot corrupt other agents or the platform core |
| **Real-time dashboards** | [LiveView](@/glossary/liveview.md) processes maintain WebSocket connections with sub-millisecond event handling |
| **Zero-downtime deploys** | Hot code reload and rolling restarts via OTP releases |
| **Multi-node clustering** | Native distribution for [Fly.io](@/glossary/fly-io.md) edge deployment |
| **OSINT pipeline processing** | [GenStage](@/glossary/genstage.md) and [Broadway](@/glossary/broadway.md) pipelines with backpressure |
| **Soft real-time guarantees** | Preemptive scheduling ensures consistent response times under load |

The per-process garbage collection model is particularly important for the platform's agent architecture. When one of the 400+ agents experiences a spike in memory usage due to processing a large OSINT dataset, the GC pause affects only that agent's process. All other agents, the web dashboard, and the API continue operating with their normal latency characteristics.

## Comparison with Other Runtimes

Understanding BEAM's trade-offs relative to other runtimes helps clarify when it is -- and is not -- the right choice:

| Property | BEAM | JVM | Go | Node.js |
|----------|------|-----|----|---------|
| **Concurrency Model** | Actor processes (millions) | OS threads + virtual threads | Goroutines (millions) | Event loop (single-threaded) |
| **Preemptive Scheduling** | Yes (reduction-based) | Yes (OS-level) | Yes (cooperative + preemptive) | No (cooperative) |
| **Fault Isolation** | Per-process | Per-thread (shared heap) | Per-goroutine (shared heap) | None (single process) |
| **GC Impact** | Per-process (microseconds) | Global stop-the-world (milliseconds) | Global (sub-millisecond) | Global (V8, milliseconds) |
| **Distribution** | Built-in | Libraries (Akka, Hazelcast) | Libraries (custom) | Libraries (custom) |
| **Hot Code Loading** | Native | Class reloading (limited) | No | No |
| **Raw CPU Throughput** | Moderate | High | High | Moderate |

BEAM sacrifices raw single-threaded performance for unmatched fault isolation, predictable latency, and built-in distribution.

## Diagnostic and Observability Tools

BEAM ships with powerful runtime introspection tools that are invaluable for debugging production systems:

```elixir
# Observer: graphical tool for inspecting the runtime
:observer.start()

# Process information
Process.info(pid, [:memory, :message_queue_len, :reductions, :status])

# System-wide metrics
:erlang.memory()           # Memory breakdown by category
:erlang.system_info(:process_count)  # Number of active processes
:erlang.statistics(:run_queue)       # Total run queue length (load indicator)

# Per-scheduler statistics
:erlang.statistics(:scheduler_wall_time)  # CPU utilization per scheduler
```

The [Observer](@/glossary/observer.md) tool provides a graphical interface for examining process hierarchies, message queues, ETS tables, and memory allocation in real-time. The `:recon` library (often included in production deployments) adds advanced diagnostics including process leak detection, port analysis, and scheduler utilization tracking.

## Related Terms

- [OTP](@/glossary/otp.md) - Framework of behaviors and design principles built on BEAM
- [GenServer](@/glossary/genserver.md) - Primary OTP behavior running as a BEAM process
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical process management on BEAM
- [PVM](@/glossary/pvm.md) - Prismatic's platform VM layer built atop BEAM
- [Process Isolation](@/glossary/process-isolation.md) - BEAM's per-process crash containment
- [Hot Code Reload](@/glossary/hot-code-reload.md) - Runtime module replacement without restart
- [Message Passing](@/glossary/message-passing.md) - Inter-process communication mechanism
- [Phoenix](@/glossary/phoenix.md) - Web framework leveraging BEAM's concurrency model
- [Cluster](@/glossary/cluster.md) - Multi-node BEAM deployment
- [Broadway](@/glossary/broadway.md) - Data processing pipelines on BEAM
- [GenStage](@/glossary/genstage.md) - Demand-driven pipeline stages on BEAM
- [Let It Crash](@/glossary/let-it-crash.md) - Error handling philosophy enabled by BEAM

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
- [Architecture](@/architecture/_index.md) - Platform architecture
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System reliability through BEAM primitives
- [Distributed System](@/glossary/distributed-system.md) - Multi-node system design

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)