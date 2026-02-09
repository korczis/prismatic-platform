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

BEAM (Bogdan/Bjorn's Erlang Abstract Machine) is the virtual machine at the heart of the Erlang and Elixir ecosystems. Originally developed at Ericsson for telecommunications infrastructure, BEAM provides the runtime environment that makes [OTP](@/glossary/otp.md) possible. It is designed from the ground up for concurrency, fault tolerance, and soft real-time operation.

BEAM's defining characteristic is its process model: it can run millions of lightweight, isolated processes simultaneously, each with its own heap and garbage collector. These processes communicate exclusively through message passing, eliminating shared-state concurrency bugs. The scheduler is preemptive and reduction-based, ensuring no single process can monopolize CPU time.

## Context in Prismatic

The Prismatic Platform runs entirely on BEAM, which hosts all 90 umbrella applications, 400+ autonomous agents, and the complete supervision tree hierarchy. BEAM's process isolation model maps directly to the platform's agent architecture -- each agent runtime is a BEAM process, crash-isolated from every other agent.

Key BEAM features exploited by the platform include hot code reloading for zero-downtime deployments, distribution primitives for multi-node clustering, and the scheduler's fairness guarantees for consistent agent response times under load.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Process Model** | Lightweight processes (2KB initial heap) with isolated memory and GC |
| **Scheduling** | Preemptive, reduction-based with per-process time budgets |
| **Message Passing** | Asynchronous, copy-based (no shared memory between processes) |
| **Fault Isolation** | Process crashes cannot corrupt other processes |
| **Hot Code Reload** | Module replacement at runtime without stopping the system |
| **Distribution** | Transparent communication across networked BEAM nodes |
| **Soft Real-Time** | Bounded-latency garbage collection (per-process, incremental) |

## Related Terms

- [OTP](@/glossary/otp.md) - Framework of behaviors and design principles built on BEAM
- [GenServer](@/glossary/genserver.md) - Primary OTP behavior running as a BEAM process
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical process management on BEAM
- [PVM](@/glossary/pvm.md) - Prismatic's platform VM layer built atop BEAM

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
- [Architecture](@/architecture/_index.md) - Platform architecture
