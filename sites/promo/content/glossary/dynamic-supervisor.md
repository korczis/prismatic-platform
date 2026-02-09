+++
title = "DynamicSupervisor"
weight = 28
[extra]
category = "otp"
description = "OTP supervisor that starts child processes on demand at runtime, enabling dynamic process creation for agents, sessions, and task workers."
related_terms = ["supervision-tree", "otp", "genserver", "registry-otp", "supervisor"]
+++

## Definition

DynamicSupervisor is an [OTP](@/glossary/otp.md) behavior for supervising processes that are started dynamically at runtime rather than declared statically in a supervision tree. Unlike a standard Supervisor that starts a fixed set of children at boot, DynamicSupervisor begins with zero children and spawns them on demand via `DynamicSupervisor.start_child/2`.

This pattern is essential for systems where the number of concurrent workers is unknown at compile time -- web socket connections, user sessions, background jobs, and in the Prismatic context, dynamically spawned agent instances.

## Context in Prismatic

DynamicSupervisors are used throughout the Prismatic Platform for runtime process management. The agent execution layer spawns agent instances under DynamicSupervisors, allowing the platform to scale from zero to hundreds of concurrent agent processes based on workload. Session management, investigation workflows, and parallel intelligence gathering all use DynamicSupervisors.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Runtime Spawning** | Children started via `start_child/2`, not at supervisor boot |
| **Strategy** | Always `:one_for_one` -- each child independent |
| **Max Children** | Configurable limit to prevent resource exhaustion |
| **Restart** | Failed children restarted according to their child spec |

## Related Terms

- [Supervision Tree](@/glossary/supervision-tree.md) - DynamicSupervisor is a node in the tree
- [OTP](@/glossary/otp.md) - The framework providing this behavior
- [GenServer](@/glossary/genserver.md) - Typical child process type

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
