+++
title = "Idempotency"
weight = 30
[extra]
category = "architecture"
description = "Property where repeating an operation produces the same result as executing it once"
related_terms = ["rest-api", "event-sourcing", "eventual-consistency", "fault-tolerance", "ecto"]
+++

## Definition

Idempotency is the property of an operation where executing it multiple times produces the same result as executing it once. In distributed systems, idempotency is essential for safe retries after network failures, message duplication, or partial processing. An idempotent operation can be safely retried without side effects, making systems more resilient to transient failures.

## Context in Prismatic

The Prismatic Platform enforces idempotency in critical paths including storage adapter operations, quality gate checks, and autoheal cycles. The SEADF healing framework is designed so that running `mix autoheal.cycle` multiple times converges to the same platform state. API endpoints follow REST idempotency conventions where PUT operations are inherently idempotent and POST operations use deduplication keys when needed.

## Key Characteristics

- **Safe Retries**: Failed operations can be retried without risk of duplicate side effects
- **Convergent State**: Repeated application of the same operation always produces the same final state
- **Distributed Safety**: Essential for correctness in systems with unreliable networks and message delivery

## Related Terms

- [REST API](@/glossary/rest-api.md) - HTTP methods with defined idempotency semantics
- [Event Sourcing](@/glossary/event-sourcing.md) - Event replay requires idempotent projection handlers
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model relying on idempotent convergence
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Idempotency enables safe recovery from failures

## See Also

- [Architecture](@/architecture/_index.md) - Platform reliability patterns
- [Technologies](@/technologies/_index.md) - Implementation approaches
