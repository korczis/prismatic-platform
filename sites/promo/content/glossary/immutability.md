+++
title = "Immutability"
weight = 27
[extra]
category = "architecture"
description = "Property where data cannot be modified after creation, ensuring referential transparency"
related_terms = ["pure-function", "event-sourcing", "elixir", "pattern-matching", "pipe-operator"]
+++

## Definition

Immutability is the property where data structures cannot be modified after creation. Instead of mutating existing data, operations produce new data structures. Immutability eliminates entire categories of bugs related to shared mutable state, race conditions, and temporal coupling. In functional programming languages like Elixir, all data is immutable by default, and "updates" always create new copies with the desired changes.

## Context in Prismatic

Elixir's immutable-by-default semantics permeate the entire Prismatic Platform. All data flowing through GenServers, Broadway pipelines, and storage adapters is immutable. The Stack-Based Conversation Mode enforces frame immutability -- once created, conversation frames cannot be modified. Event logs, quality DNA snapshots, and AIAD agent specifications are all treated as immutable records, with changes tracked as new versions.

## Key Characteristics

- **Concurrency Safety**: Immutable data can be freely shared between processes without locks or synchronization
- **Referential Transparency**: Functions over immutable data always return the same result for the same inputs
- **Audit Trail**: Immutable records naturally provide complete history since nothing is ever overwritten

## Related Terms

- [Pure Function](@/glossary/pure-function.md) - Functions that depend only on immutable inputs
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern leveraging immutable event logs
- [Elixir](@/glossary/elixir.md) - Language with immutability as a core design principle
- [Pattern Matching](@/glossary/pattern-matching.md) - Destructuring technique working with immutable data

## See Also

- [Architecture](@/architecture/_index.md) - Immutability in platform design
- [Technologies](@/technologies/_index.md) - Functional programming foundations
