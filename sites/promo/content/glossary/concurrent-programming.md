+++
title = "Concurrent Programming"
weight = 40
[extra]
description = "Programming paradigm for executing multiple computations simultaneously with coordination"
category = "elixir"
related_terms = ["actor-model", "beam", "process-isolation", "message-passing", "genserver", "otp", "elixir", "erlang", "parallel-computing", "fault-tolerance", "backpressure", "genstage"]
+++

## Definition and Overview

Concurrent programming is a paradigm where multiple computations execute during overlapping time periods, potentially interacting with each other through communication and synchronization mechanisms. Unlike sequential programming where operations execute one after another, concurrent programs can make progress on multiple tasks simultaneously -- either through true parallelism (multiple CPU cores executing different tasks at the same physical time) or through interleaving (a single core rapidly switching between tasks to give the appearance of simultaneous execution).

The distinction between concurrency and parallelism is fundamental. Concurrency is about dealing with many things at once -- it is a structural property of the program. Parallelism is about doing many things at once -- it is a runtime property of execution. A concurrent program may run on a single core (using time-slicing) or across many cores (using true parallelism). The BEAM virtual machine excels at both: its preemptive scheduler manages millions of lightweight processes across all available CPU cores, providing both structural concurrency and true parallelism.

Concurrent programming introduces challenges absent in sequential code: race conditions (outcomes depending on timing), deadlocks (circular waiting for resources), livelocks (processes continuously changing state without progress), and starvation (some processes never receiving resources). Different concurrency models address these challenges in different ways. The shared-memory model uses locks and synchronization primitives. The message-passing model (including the actor model) eliminates shared state entirely. The CSP (Communicating Sequential Processes) model uses channels for coordination.

## Technical Deep Dive

### Concurrency Models

| Model | Shared State | Communication | Coordination | Examples |
|-------|-------------|---------------|--------------|----------|
| **Shared Memory** | Yes | Through memory | Locks, mutexes, semaphores | Java threads, C pthreads |
| **Actor Model** | No | Message passing | Mailboxes, selective receive | Erlang/Elixir, Akka |
| **CSP** | No | Channels | Channel operations | Go goroutines, Clojure core.async |
| **STM** | Controlled | Through refs | Transactions | Haskell STM, Clojure refs |
| **Dataflow** | No | Data dependencies | Automatic | Flow-based programming |

### BEAM Concurrency

The BEAM VM provides a uniquely powerful concurrency model:

- **Lightweight Processes**: ~2KB initial memory, millions possible per node
- **Preemptive Scheduling**: No process can starve others (reduction-based preemption)
- **Per-Process GC**: Garbage collection never causes global pauses
- **Soft Real-Time**: Bounded latency guarantees across all processes
- **Distribution**: Transparent message passing across nodes in a cluster

### Common Concurrency Patterns in Elixir

#### Task-Based Parallelism

```elixir
# Run independent operations in parallel
tasks = [
  Task.async(fn -> fetch_user(id) end),
  Task.async(fn -> fetch_orders(id) end),
  Task.async(fn -> fetch_preferences(id) end)
]
[user, orders, prefs] = Task.await_many(tasks)
```

#### Pipeline Processing

GenStage and Broadway provide back-pressure aware pipeline processing:

```
Producer --> [ProducerConsumer] --> Consumer
(data source)  (transformation)    (side effects)
```

#### Supervision Trees

Hierarchical process management ensures fault tolerance:

```
Application
  |-- MainSupervisor
       |-- DatabasePool (poolboy)
       |-- CacheServer (GenServer)
       |-- WorkerSupervisor (DynamicSupervisor)
            |-- Worker 1
            |-- Worker 2
            |-- Worker N
```

### Concurrency vs Parallelism in Practice

| Scenario | Concurrency | Parallelism |
|----------|------------|-------------|
| Web server handling requests | Each request is a concurrent process | Requests execute on different cores |
| Data pipeline | Stages run concurrently | Independent items processed in parallel |
| UI + background work | UI and worker are concurrent | May or may not be parallel |
| Map-reduce | Map tasks are concurrent | Executed in parallel across nodes |

## Prismatic Platform Implementation

The Prismatic Platform leverages concurrent programming extensively:

- **530+ AIAD Agents**: Each agent runs as an independent concurrent process
- **OSINT Collection**: Parallel data gathering from 120+ sources with back-pressure
- **LiveView Sessions**: Each user session is a concurrent process with independent state
- **Storage Adapters**: Concurrent access to ETS, PostgreSQL, Meilisearch, and KuzuDB
- **Telemetry Pipeline**: Concurrent event collection and aggregation
- **Quality Gates**: Parallel execution of compilation, credo, dialyzer checks

## Historical Context

1. **1965**: Dijkstra introduces the concept of concurrent programming
2. **1973**: Hewitt proposes the actor model
3. **1978**: Hoare publishes CSP (Communicating Sequential Processes)
4. **1986**: Erlang development begins at Ericsson, actor-based concurrency
5. **1995**: Java brings threads to mainstream programming
6. **2009**: Go launches with goroutines and channels (CSP-inspired)
7. **2012**: Elixir brings modern syntax to BEAM concurrency

## Related Concepts

- [Actor Model](@/glossary/actor-model.md) -- Concurrency model used by BEAM
- [BEAM](@/glossary/beam.md) -- Virtual machine with built-in concurrency
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM process independence
- [Message Passing](@/glossary/message-passing.md) -- Inter-process communication
- [GenStage](@/glossary/genstage.md) -- Back-pressure aware pipelines
- [OTP](@/glossary/otp.md) -- Framework for concurrent applications
