+++
title = "CQRS"
weight = 26
[extra]
category = "architecture"
description = "Command Query Responsibility Segregation separates read and write models for scalability"
related_terms = ["event-sourcing", "domain-driven-design", "eventual-consistency", "rest-api", "ecto"]
+++

## Definition

Command Query Responsibility Segregation (CQRS) is an architectural pattern that separates the data model used for writing (commands) from the model used for reading (queries). This separation allows each side to be independently optimized, scaled, and evolved. Commands mutate state through validated operations while queries retrieve denormalized, read-optimized projections.

## Context in Prismatic

The Prismatic Platform applies CQRS principles in its storage layer architecture. Write operations flow through validated command paths with full quality gate enforcement, while read-optimized views are served from ETS caches and Meilisearch indices. The Prismatic API auto-discovers facade functions and routes GET requests to query paths and POST requests to command paths, embodying CQRS at the HTTP layer.

## Key Characteristics

- **Separate Models**: Write-side enforces invariants and business rules; read-side optimizes for query performance
- **Independent Scaling**: Read and write workloads scale independently based on actual demand patterns
- **Projection Flexibility**: Multiple read projections can be maintained from the same event stream

## Related Terms

- [Event Sourcing](@/glossary/event-sourcing.md) - Natural companion pattern providing the event log
- [Domain-Driven Design](@/glossary/domain-driven-design.md) - Strategic design approach that motivates CQRS
- [REST API](@/glossary/rest-api.md) - HTTP interface reflecting command/query separation
- [ETS](@/glossary/ets.md) - In-memory store powering read-side projections

## See Also

- [Architecture](@/architecture/_index.md) - Platform design patterns
- [Apps](@/apps/_index.md) - Umbrella application structure
