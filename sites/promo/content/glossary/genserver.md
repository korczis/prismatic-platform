+++
title = "GenServer"
weight = 37
[extra]
category = "elixir"
description = "OTP generic server behaviour for building stateful processes"
related_terms = ["otp", "supervision-tree", "ets", "behaviour", "registry-otp", "backpressure", "beam", "supervisor", "telemetry", "message-passing"]
+++

## Definition

GenServer is an OTP behaviour that abstracts the common client-server interaction pattern into a generic module. It provides a standardized interface for synchronous calls (`handle_call`), asynchronous casts (`handle_cast`), and info message handling (`handle_info`), while managing process state, crash recovery, and lifecycle callbacks. Every stateful entity in an OTP application should be backed by a GenServer process. The behaviour handles mailbox processing, timeout management, and code change callbacks, letting developers focus on business logic rather than concurrency primitives.

## Context in Prismatic

Within the Prismatic Platform, GenServer is the fundamental building block for stateful components across all 89 umbrella applications. The StackConversation GenServer (1,128 lines) manages stack-based conversation state with ETS-backed persistence. The SessionLifecycle GenServer (905 lines) manages session hooks with circuit breaker patterns. Quality Floor Guardian, Agent Registry, SEADF subsystems, and PrismaticSupervisor's DomainSupervisor all use GenServer processes under supervision trees. The platform's OTP-first mandate means every piece of mutable state has its own GenServer process, never shared mutable state.

## Key Characteristics

- **Three Callback Modes**: `handle_call` (synchronous), `handle_cast` (asynchronous), and `handle_info` (system messages) cover all interaction patterns
- **Supervised Lifecycle**: GenServers run under Supervision Trees with automatic restart on crash, enabling fault-tolerant stateful systems
- **ETS Backing**: Many platform GenServers persist state to ETS tables for durability across process restarts
- **Platform Ubiquity**: Used throughout all 89 applications for stateful components from quality monitoring to agent coordination

## Related Terms

- [OTP](@/glossary/otp.md) - Framework providing GenServer and other standard behaviours
- [Supervision Tree](@/glossary/supervision-tree.md) - Process monitoring ensuring GenServer fault tolerance
- [ETS](@/glossary/ets.md) - In-memory storage often backing GenServer state for durability
- [Behaviour](@/glossary/behaviour.md) - The callback mechanism that GenServer implements
- [Telemetry](@/glossary/telemetry.md) - Metrics and events emitted by GenServer processes
- [Message Passing](@/glossary/message-passing.md) - Communication model underlying GenServer interactions

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
