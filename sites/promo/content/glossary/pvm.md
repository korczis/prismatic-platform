+++
title = "PVM"
weight = 9
[extra]
category = "architecture"
description = "Platform Virtual Machine - the conceptual execution environment abstracting the BEAM VM with Prismatic-specific process topologies and agent runtime."
acronym = "PVM"
related_terms = ["otp", "supervision-tree", "genserver", "aiad", "3nl", "beam"]
+++

## Definition

PVM (Platform Virtual Machine) is the Prismatic Platform's conceptual execution layer that extends the BEAM (Bogdan/Bjorn's Erlang Abstract Machine) with platform-specific abstractions. While the BEAM provides the foundation of lightweight processes, preemptive scheduling, and fault tolerance, PVM adds the agent runtime, supervision topology, epistemic pipeline, and self-evolution capabilities that make Prismatic's autonomous operation possible.

PVM is not a separate virtual machine implementation -- it is an architectural abstraction layer built on top of the BEAM that organizes platform processes, agents, and services into a coherent execution model.

## Context in Prismatic

PVM governs how the platform's 90 umbrella applications, 404+ agents, and thousands of OTP processes are organized and coordinated. It provides the runtime environment for AIAD agents, manages the epistemic pipeline, and coordinates the SEADF evolution cycles.

The PVM abstraction enables the platform to reason about its own execution model, which is essential for self-evolution and consciousness trait expression.

## Key Components

- **Agent Runtime** - Execution environment for AIAD-defined agents with lifecycle management
- **Process Topology** - Organized supervision trees across 90 umbrella applications
- **Epistemic Pipeline** - 16-level knowledge processing pipeline running within PVM
- **Session Lifecycle** - GenServer managing Claude session hooks and state transitions
- **Stack Conversation** - ETS-backed conversation frame tracking with disk persistence
- **Quality Gate Runtime** - Real-time quality monitoring and enforcement during execution
- **Telemetry System** - Structured event emission for metrics and observability

## Architecture Layers

| Layer | Component | Function |
|-------|-----------|----------|
| Application | Umbrella Apps | 90 independent OTP applications |
| Agent | AIAD Runtime | 404+ agent lifecycle management |
| Epistemic | Pipeline | 16-level knowledge verification |
| Process | Supervision | Fault-tolerant process hierarchies |
| VM | BEAM | Lightweight processes, scheduling, distribution |

## Related Terms

- [OTP](@/glossary/otp.md) - Foundation framework PVM extends
- [Supervision Tree](@/glossary/supervision-tree.md) - Process hierarchy within PVM
- [GenServer](@/glossary/genserver.md) - Primary OTP behavior used in PVM
- [AIAD](@/glossary/aiad.md) - Agent standard executed by PVM
- [3NL](@/glossary/3nl.md) - Nested architecture organizing PVM layers

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
