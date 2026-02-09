+++
title = "Process Isolation"
weight = 31
[extra]
category = "otp"
description = "BEAM property ensuring each process has its own memory heap, garbage collector, and failure boundary, preventing one process from corrupting or crashing another."
related_terms = ["beam", "otp", "supervision-tree", "cluster"]
+++

## Definition

Process isolation is a fundamental property of the [BEAM](@/glossary/beam.md) virtual machine that guarantees each lightweight process operates with its own memory heap, garbage collector, and failure boundary. A crash, memory leak, or runaway computation in one process cannot corrupt the state of any other process. Data is shared between processes exclusively through message passing, which copies data into the receiving process's heap.

This isolation model is the foundation of Erlang/OTP's fault tolerance story: because processes cannot corrupt each other, the system can safely kill and restart a failed process without affecting the rest of the system. This is the technical basis for the "let it crash" philosophy.

## Context in Prismatic

Process isolation enables the Prismatic Platform's agent architecture to run 400+ autonomous agents concurrently without fear of cascading failures. Each agent runtime is a BEAM process -- if an agent encounters an unrecoverable error, its [Supervisor](@/glossary/supervision-tree.md) restarts it while all other agents continue operating. This isolation extends to database connections, web socket handlers, and background tasks.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Heap Isolation** | Each process allocates and garbage-collects independently |
| **Failure Containment** | Process crashes are contained to the failing process |
| **Copy Semantics** | Message passing copies data; no shared mutable state |
| **GC Independence** | Per-process GC means no global stop-the-world pauses |

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine providing process isolation
- [OTP](@/glossary/otp.md) - Framework leveraging isolation for fault tolerance
- [Supervision Tree](@/glossary/supervision-tree.md) - Recovery mechanism for isolated processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
