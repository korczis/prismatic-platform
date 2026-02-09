+++
title = "Registry (OTP)"
weight = 15
[extra]
category = "architecture"
description = "Process registry enabling name-based lookup and dispatch of dynamically created processes in OTP applications."
related_terms = ["dynamic-supervisor", "genserver", "agent"]
+++

## Definition

Registry is an OTP module that provides a decentralized, scalable process registry for Elixir applications. It allows processes to be registered under arbitrary keys, enabling name-based lookup without relying on global atoms. Registry supports both unique registrations (one process per key) and duplicate registrations (multiple processes per key for pub-sub patterns).

Registry partitions across schedulers for concurrent access, avoiding bottlenecks that affect simpler registration mechanisms.

## Context in Prismatic

The Prismatic Platform uses Registry extensively for managing dynamically spawned agent processes. When agents are created at runtime through DynamicSupervisor, they register under domain-specific keys in partitioned registries. This enables efficient lookup by agent type, domain, or task without maintaining external state. The pattern is critical for the 434-agent ecosystem where processes are frequently created and terminated.

## Key Characteristics

- **Unique or Duplicate**: Supports one-to-one and one-to-many key-process mappings
- **Partitioned**: Scales across CPU schedulers for concurrent access
- **Process-Linked**: Registrations auto-cleanup when processes terminate
- **Dispatch**: Built-in dispatch to registered processes by key pattern

## Related Terms

- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) - Runtime process creation paired with Registry
- [GenServer](@/glossary/genserver.md) - Common process type registered in Registry
- [Agent](@/glossary/agent.md) - Platform agents managed via Registry lookup

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
