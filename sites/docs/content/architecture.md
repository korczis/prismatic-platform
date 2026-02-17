+++
title = "Architecture"
template = "base.html"
+++

# Platform Architecture

Prismatic is built as an **Elixir Umbrella** project, leveraging the BEAM virtual machine for massive concurrency and fault tolerance.

## Umbrella Structure

The codebase is divided into specialized applications:

- `prismatic_core`: Shared behaviors and domain models.
- `prismatic_agents`: The runtime and registry for 393+ agents.
- `prismatic_orchestrator`: Event-sourced workflow engine.
- `prismatic_storage`: Trait-based storage abstraction layer.

## Event Sourcing

All state transitions in the platform are recorded as discrete events. This ensures:

1. **Auditability**: Every decision made by an agent is traceable.
2. **Reproducibility**: System state can be reconstructed from the event log.
3. **Analytics**: Real-time insights into agent performance and system health.

## Trait-Based Storage

Inspired by Rust's trait system, we use Elixir protocols and behaviors to define compile-time verified storage contracts.

- **Polymorphism**: Switch between PostgreSQL, Redis, or Meilisearch without changing business logic.
- **Type Safety**: Associated types ensure adapter configurations are validated at compile time.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
