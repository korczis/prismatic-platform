+++
title = "Outbox Pattern"
weight = 45
[extra]
category = "architecture"
description = "Reliable event publishing through transactional outbox table polling"
related_terms = ["event-sourcing", "ecto", "postgresql", "eventual-consistency", "cqrs", "data-pipeline"]
+++

## Definition

The Outbox pattern ensures reliable event publishing in distributed systems by writing events to an outbox table within the same database transaction as the business data change. A separate process polls the outbox table and publishes events to downstream consumers, guaranteeing at-least-once delivery without distributed transactions. This pattern solves the dual-write problem where updating a database and publishing an event cannot both succeed atomically without coordination. Events in the outbox include metadata for idempotent processing by consumers.

## Context in Prismatic

The Prismatic Platform leverages the Outbox pattern through Ecto and PostgreSQL for reliable cross-application event propagation across its 89 umbrella applications. State changes in Prismatic Perimeter's asset discovery write both the asset record and a discovery event to an outbox table within a single Ecto.Multi transaction. The outbox publisher process reads pending events and distributes them via PubSub to interested applications like the security rating engine and compliance assessor. This guarantees that every asset change triggers downstream processing without message loss.

## Key Characteristics

- **Transactional Guarantee**: Events and data changes commit atomically in a single database transaction
- **At-Least-Once Delivery**: Polling and acknowledgment ensure events are eventually published to consumers
- **Dual-Write Prevention**: Eliminates the failure mode where data saves but the event publish fails
- **Idempotent Consumers**: Event metadata enables consumers to safely process duplicate deliveries

## Related Terms

- [Event Sourcing](@/glossary/event-sourcing.md) - Event-centric architecture that the outbox pattern supports
- [Ecto](@/glossary/ecto.md) - Database toolkit managing outbox table transactions
- [PostgreSQL](@/glossary/postgresql.md) - Primary database hosting outbox tables
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model achieved through outbox event propagation
- [CQRS](@/glossary/cqrs.md) - Command-query separation where outbox publishes command-side events

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
