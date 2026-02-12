+++
title = "Fault Tolerance"
weight = 15
[extra]
category = "architecture"
description = "System ability to continue operating correctly despite component failures"
related_terms = ["let-it-crash", "supervision-tree", "circuit-breaker", "otp", "self-healing"]
+++

## Definition

Fault tolerance is a system design property ensuring continued correct operation even when individual components fail. Rather than preventing all failures, fault-tolerant systems detect failures rapidly, isolate their impact, and recover automatically. This philosophy is central to the BEAM VM and OTP framework, where process isolation and supervision hierarchies provide fault tolerance by design.

## Context in Prismatic

The Prismatic Platform achieves fault tolerance through OTP supervision trees, process isolation, and the SEADF self-healing framework. Every stateful component runs as an isolated GenServer under supervision. The Quality Floor Guardian monitors platform health and triggers automatic recovery when degradation is detected. Circuit breakers in the SessionLifecycle prevent cascading failures from flaky external dependencies.

## Key Characteristics

- **Process Isolation**: Failures in one process cannot corrupt the memory or state of another process
- **Automatic Recovery**: Supervisors restart failed processes with clean state according to configured strategies
- **Graceful Degradation**: Non-critical subsystems can fail without bringing down the entire platform

## Related Terms

- [Let It Crash](@/glossary/let-it-crash.md) - OTP philosophy enabling fault tolerance through supervised failure
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical structure managing process lifecycles
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Pattern preventing cascading failures across boundaries
- [Self-Healing](@/glossary/self-healing.md) - Automated recovery from detected degradation

## See Also

- [Architecture](@/architecture/_index.md) - Platform resilience architecture
- [Technologies](@/technologies/_index.md) - BEAM VM fault tolerance capabilities
