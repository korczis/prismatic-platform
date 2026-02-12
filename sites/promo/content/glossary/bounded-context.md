+++
title = "Bounded Context"
weight = 23
[extra]
category = "architecture"
description = "Explicit boundary within which a domain model is defined and consistent"
related_terms = ["domain-driven-design", "umbrella-application", "microservices", "protocol", "behaviour"]
+++

## Definition

A bounded context is a strategic DDD pattern that defines an explicit boundary around a domain model where all terms, rules, and relationships are internally consistent. Different bounded contexts may use the same terminology with different meanings, and communication between contexts occurs through well-defined interfaces rather than shared internal models.

## Context in Prismatic

Each Prismatic umbrella app functions as a bounded context. The `prismatic_perimeter` context defines "asset" as an external attack surface element, while `prismatic_storage_core` defines it as a storable entity. These contexts communicate through Elixir protocols and behaviours defined in `prismatic_storage_core`, which acts as the shared kernel providing traits and contracts without imposing domain-specific semantics.

## Key Characteristics

- **Model Isolation**: Each context maintains its own domain model without leaking internal representations
- **Explicit Interfaces**: Cross-context communication uses protocols, behaviours, and message passing
- **Independent Evolution**: Contexts can evolve their internal models without breaking other contexts

## Related Terms

- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Strategic methodology defining bounded contexts
- [Umbrella Application](@/glossary/umbrella-application.md) - Elixir implementation of context boundaries
- [Protocol](@/glossary/protocol.md) - Cross-context interface contracts in Elixir
- [Behaviour](@/glossary/behaviour.md) - Callback-based contracts between contexts

## See Also

- [Architecture](@/architecture/_index.md) - Context boundary design
- [Apps](@/apps/_index.md) - Individual bounded context implementations
