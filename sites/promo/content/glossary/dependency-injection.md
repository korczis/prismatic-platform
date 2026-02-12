+++
title = "Dependency Injection"
weight = 29
[extra]
category = "architecture"
description = "Design pattern providing dependencies externally rather than creating them internally"
related_terms = ["adapter-pattern", "behaviour", "protocol", "bounded-context", "property-based-testing"]
+++

## Definition

Dependency injection (DI) is a design pattern where a component receives its dependencies from external sources rather than creating them internally. This inversion of control enables loose coupling, easier testing (dependencies can be replaced with test doubles), and flexible configuration. In functional languages like Elixir, DI is typically achieved through module attributes, configuration, and behaviour callbacks rather than constructor injection.

## Context in Prismatic

The Prismatic Platform implements dependency injection through Elixir behaviours and application configuration. Storage adapters are injected via the behaviour pattern -- code depends on the `PrismaticStorageCore` behaviour, and the concrete adapter (ETS, Ecto, Meilisearch) is selected through configuration. The PrismaticSupervisor uses behaviour-based registry backends (ETS for dev, Horde for prod) with runtime switching, exemplifying DI at the infrastructure level.

## Key Characteristics

- **Behaviour-Based**: Elixir behaviours define contracts; concrete implementations are injected via config
- **Environment Switching**: Different implementations for dev (ETS), test (mock), and prod (Horde/Ecto)
- **Testability**: Dependencies are easily replaced with test implementations for isolated unit testing

## Related Terms

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Pattern providing interchangeable implementations via DI
- [Behaviour](@/glossary/behaviour.md) - Elixir mechanism defining injectable dependency contracts
- [Protocol](@/glossary/protocol.md) - Type-based dispatch complementing behaviour-based injection
- [Property-Based Testing](@/glossary/property-based-testing.md) - Testing approach benefiting from injectable dependencies

## See Also

- [Architecture](@/architecture/_index.md) - Dependency management architecture
- [Technologies](@/technologies/_index.md) - Elixir dependency patterns
