+++
title = "Saga Pattern"
weight = 51
[extra]
category = "architecture"
description = "Distributed transaction coordination through compensating actions"
related_terms = ["event-sourcing", "cqrs", "eventual-consistency", "circuit-breaker", "genserver", "supervision-tree"]
+++

## Definition

The Saga pattern manages distributed transactions across multiple services by breaking them into a sequence of local transactions, each with a corresponding compensating action for rollback. Unlike traditional two-phase commit, sagas maintain eventual consistency without distributed locks. There are two coordination approaches: choreography (services react to events) and orchestration (a central coordinator directs the sequence). When any step fails, previously completed steps execute their compensating actions in reverse order to restore system consistency.

## Context in Prismatic

The Prismatic Platform applies the Saga pattern for multi-step operations spanning its 89 umbrella applications. EASM discovery workflows in Prismatic Perimeter coordinate DNS enumeration, certificate scanning, and service fingerprinting as saga steps with compensating cleanup actions. Agent coordination across the 434 runtime agents uses orchestrated sagas for complex multi-agent operations. The platform's GenServer-based process model naturally supports saga orchestration, with each step managed by a supervised process that can trigger compensation on failure.

## Key Characteristics

- **Compensating Actions**: Each forward step has a defined rollback action for failure recovery
- **Eventual Consistency**: System reaches consistent state through completed or fully compensated sagas
- **No Distributed Locks**: Eliminates coordination bottlenecks of two-phase commit protocols
- **Orchestration vs Choreography**: Central coordinator or event-driven patterns manage step sequencing

## Related Terms

- [Event Sourcing](@/glossary/event-sourcing.md) - Event log enabling saga replay and compensation tracking
- [CQRS](@/glossary/cqrs.md) - Command-query separation complementing saga write coordination
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model that sagas achieve across services
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Failure detection triggering saga compensation paths
- [GenServer](@/glossary/genserver.md) - Process abstraction implementing saga orchestrator logic

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
