+++
title = "Domain-Driven Design"
weight = 24
[extra]
category = "architecture"
description = "Software design approach aligning code structure with business domain boundaries"
related_terms = ["bounded-context", "cqrs", "umbrella-application", "microservices", "event-sourcing"]
+++

## Definition

Domain-Driven Design (DDD) is a software design methodology that places the core business domain at the center of architectural decisions. It emphasizes ubiquitous language shared between developers and domain experts, strategic decomposition into bounded contexts, and tactical patterns like aggregates, entities, and value objects to model complex business logic faithfully.

## Context in Prismatic

The Prismatic Platform's umbrella architecture directly reflects DDD principles. Each of the 90+ apps represents a bounded context with explicit boundaries: `prismatic_perimeter` owns the EASM domain, `prismatic_safety` owns quality enforcement, `prismatic_agents` owns the agent lifecycle. Cross-context communication uses well-defined protocols and behaviours rather than shared mutable state, enforcing aggregate boundaries at the OTP process level.

## Key Characteristics

- **Ubiquitous Language**: Domain terminology is consistent across code, documentation, and AIAD agent definitions
- **Strategic Decomposition**: Complex domains are split into bounded contexts with explicit interface contracts
- **Tactical Patterns**: Aggregates, entities, and value objects map naturally to Elixir structs and GenServer state

## Related Terms

- [Bounded Context](@/glossary/bounded-context.md) - Primary decomposition unit in DDD
- [Umbrella Application](@/glossary/umbrella-application.md) - Elixir mechanism implementing bounded contexts
- [CQRS](@/glossary/cqrs.md) - Pattern frequently used within DDD architectures
- [Microservices](@/glossary/microservices.md) - Deployment pattern aligned with bounded contexts

## See Also

- [Architecture](@/architecture/_index.md) - Platform domain architecture
- [Apps](@/apps/_index.md) - Bounded context implementations
