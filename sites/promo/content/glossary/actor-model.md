+++
title = "Actor Model"
weight = 40
[extra]
description = "Concurrent computation model where actors are the universal primitives of computation"
category = "elixir"
related_terms = ["beam", "process-isolation", "message-passing", "genserver", "otp", "elixir", "erlang", "supervision-tree", "concurrent-programming", "fault-tolerance", "mailbox", "pid"]
+++

## Definition and Overview

The actor model is a mathematical model of concurrent computation first proposed by Carl Hewitt, Peter Bishop, and Richard Steiger in 1973. In this model, the fundamental unit of computation is the actor -- an independent entity that can receive messages, make local decisions, create new actors, send messages to other actors, and determine how to respond to the next message received. Actors encapsulate both state and behavior, communicating exclusively through asynchronous message passing with no shared memory between them.

The actor model provides a natural way to reason about concurrent and distributed systems because it eliminates entire categories of concurrency bugs by design. There are no locks, no mutexes, no semaphores, and no shared mutable state. Each actor processes messages sequentially from its mailbox, maintaining internal consistency without coordination primitives. This makes actor-based systems inherently composable -- combining two correct actors always produces a correct system, a property that does not hold for lock-based concurrent programs.

The BEAM virtual machine, which runs Erlang and Elixir, is the most mature and widely-deployed implementation of actor model principles in production systems. BEAM processes are lightweight actors (approximately 2KB initial memory) that communicate through message passing, are isolated from each other (one process crashing cannot corrupt another), and are managed by sophisticated schedulers that provide soft real-time guarantees. The BEAM can run millions of concurrent processes on modern hardware, making it practical to model every independent concern in a system as a separate actor.

## Technical Deep Dive

### Core Actor Properties

Every actor in the model has three fundamental capabilities when processing a message:

| Capability | Description | BEAM Implementation |
|-----------|-------------|---------------------|
| **Send** | Send messages to other actors | `send/2`, `GenServer.cast/2`, `GenServer.call/2` |
| **Create** | Create new actors | `spawn/1`, `Task.start/1`, `DynamicSupervisor.start_child/2` |
| **Become** | Change behavior for next message | State updates in `handle_call/3`, `handle_cast/2` |

### Message Passing Semantics

Actor model message passing is fundamentally asynchronous and unordered between different sender-receiver pairs:

- **Asynchronous**: The sender does not block waiting for the receiver to process the message
- **Buffered**: Messages are stored in the receiver's mailbox until processed
- **Ordered per-pair**: Messages from actor A to actor B arrive in send order, but messages from A and C to B may interleave
- **At-most-once delivery**: In local systems, messages are delivered exactly once; in distributed systems, at-most-once semantics apply

### Process Isolation

BEAM processes implement strong isolation guarantees:

- **Memory isolation**: Each process has its own heap; garbage collection is per-process
- **Failure isolation**: A crashing process cannot corrupt another process's state
- **Scheduling isolation**: No process can monopolize the scheduler (preemptive scheduling with reduction counting)
- **I/O isolation**: Blocking I/O in one process does not block others

### Supervision and Fault Tolerance

The actor model naturally supports fault tolerance through supervision hierarchies. In OTP, supervisor processes monitor worker processes and restart them according to configurable strategies:

- **one_for_one**: Restart only the failed child
- **one_for_all**: Restart all children if any fails
- **rest_for_one**: Restart the failed child and all children started after it

This creates self-healing systems where transient failures are automatically recovered without manual intervention.

## Prismatic Platform Implementation

The Prismatic Platform uses the actor model pervasively:

- **Agent System**: Each of the 530+ AIAD agents runs as an independent BEAM process
- **OSINT Collectors**: Each data source adapter runs in its own supervised process
- **Storage Adapters**: ETS, Ecto, Meilisearch, and KuzuDB adapters use GenServer processes
- **Web Sessions**: Each LiveView session is a separate process with its own state
- **Telemetry**: Event collection and aggregation through dedicated process trees

## Historical Context

The actor model has evolved significantly since its introduction in 1973:

1. **1973**: Hewitt, Bishop, and Steiger publish the original actor model paper
2. **1986**: Gul Agha's dissertation formalizes actor semantics
3. **1986**: Ericsson begins developing Erlang, heavily influenced by actor concepts
4. **1998**: Erlang becomes open source, bringing actor model to broader audience
5. **2012**: Jose Valim creates Elixir, modernizing the BEAM platform with actor model at its core
6. **2010s**: Akka (JVM), Orleans (.NET), and other frameworks bring actor concepts to mainstream platforms

## Related Concepts

- [BEAM](@/glossary/beam.md) -- Virtual machine implementing actor model
- [Process Isolation](@/glossary/process-isolation.md) -- Isolation guarantees in BEAM
- [Message Passing](@/glossary/message-passing.md) -- Communication mechanism between actors
- [GenServer](@/glossary/genserver.md) -- OTP behavior for generic server actors
- [Supervision Tree](@/glossary/supervision-tree.md) -- Hierarchical fault tolerance
- [Concurrent Programming](@/glossary/concurrent-programming.md) -- Broader concurrency paradigms
