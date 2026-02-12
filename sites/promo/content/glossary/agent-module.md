+++
title = "Agent Module"
weight = 12
[extra]
category = "technology"
description = "Elixir module for simple state management around a process"
related_terms = ["genserver", "otp", "ets", "process-isolation", "beam", "supervision-tree"]
+++

## Definition

The Agent module in Elixir provides a simple abstraction for managing state within a process. It wraps a GenServer to offer a minimal API consisting of `Agent.get/2`, `Agent.update/2`, and `Agent.get_and_update/2`, hiding the GenServer callback boilerplate. Agents are suited for cases where the only requirement is to maintain and access state without complex message handling logic. They run as supervised or standalone processes on the BEAM virtual machine.

## Context in Prismatic

In the Prismatic Platform, Agent modules serve as lightweight state containers for configuration caches, runtime counters, and ephemeral state that does not warrant a full GenServer implementation. The platform's 89 umbrella applications use Agents for quick prototyping of stateful components before graduating to GenServer when message handling complexity grows. Quality DNA state snapshots and session-level accumulators are typical Agent use cases within the platform.

## Key Characteristics

- **Minimal API**: Three core functions (get, update, get_and_update) cover most state management needs
- **GenServer Wrapper**: Built on top of GenServer, inheriting OTP supervision and fault tolerance
- **Synchronous Access**: State reads and writes are serialized through the process mailbox, ensuring consistency
- **Prototype Friendly**: Ideal starting point for stateful components before evolving to full GenServer implementations

## Related Terms

- [GenServer](@/glossary/genserver.md) - Full-featured stateful process behaviour that Agent wraps
- [ETS](@/glossary/ets.md) - In-memory storage alternative for shared concurrent read access
- [OTP](@/glossary/otp.md) - Framework providing Agent and process supervision
- [Process Isolation](@/glossary/process-isolation.md) - BEAM model ensuring Agent state safety
- [Supervision Tree](@/glossary/supervision-tree.md) - Process hierarchy managing Agent lifecycles

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
