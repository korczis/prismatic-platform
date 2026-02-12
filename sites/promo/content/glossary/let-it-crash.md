+++
title = "Let It Crash"
weight = 16
[extra]
category = "architecture"
description = "OTP philosophy where processes are allowed to fail and supervisors handle recovery"
related_terms = ["fault-tolerance", "supervision-tree", "supervisor", "process-isolation", "otp"]
+++

## Definition

"Let it crash" is the core OTP design philosophy where processes are intentionally allowed to fail rather than defensively handling every possible error inline. Failed processes are restarted by their supervisors with clean state, eliminating corrupted state and simplifying error handling. This approach produces more robust systems than exhaustive defensive programming because recovery logic is centralized in supervisors rather than scattered throughout business logic.

## Context in Prismatic

The Prismatic Platform embraces "let it crash" across all 90+ umbrella apps. GenServers handling agent execution, storage operations, and quality monitoring are designed to crash on unexpected inputs rather than silently degrading. The PrismaticSupervisor module provides compositional supervision with dependency-aware restart ordering, ensuring that crashed processes are restarted in the correct sequence with their dependencies satisfied.

## Key Characteristics

- **Centralized Recovery**: Supervisors own restart logic, keeping business code focused on the happy path
- **Clean State Restart**: Crashed processes start fresh, eliminating corrupted or inconsistent state
- **Simplified Business Logic**: Functions handle expected cases; unexpected conditions trigger supervised crashes

## Related Terms

- [Fault Tolerance](@/glossary/fault-tolerance.md) - System property enabled by the let-it-crash philosophy
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical structure implementing crash recovery
- [Process Isolation](@/glossary/process-isolation.md) - Memory isolation that makes safe crashing possible
- [OTP](@/glossary/otp.md) - Framework providing the supervision infrastructure

## See Also

- [Architecture](@/architecture/_index.md) - Platform resilience design
- [Technologies](@/technologies/_index.md) - Elixir/OTP implementation
