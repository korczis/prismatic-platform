+++
title = "Bulkhead Pattern"
weight = 18
[extra]
category = "architecture"
description = "Failure isolation through resource compartmentalization preventing cascade failures"
related_terms = ["circuit-breaker", "supervision-tree", "fault-tolerance", "process-isolation", "let-it-crash", "backpressure"]
+++

## Definition

The Bulkhead pattern isolates system components into independent compartments so that a failure in one compartment does not cascade to others. Named after ship hull bulkheads that contain flooding to individual compartments, the pattern applies resource limits (thread pools, connection pools, process budgets) to prevent a failing component from consuming all shared resources. Bulkheads complement circuit breakers: while circuit breakers stop requests to failing services, bulkheads ensure a failing service cannot starve healthy services of resources.

## Context in Prismatic

The Prismatic Platform implements bulkhead isolation at multiple levels through OTP's process model. Each of the 89 umbrella applications runs under its own supervision tree, creating natural bulkheads that prevent failures in one application from affecting others. The PrismaticSupervisor's DomainSupervisor groups related applications into isolated domains. Connection pools for PostgreSQL, Redis, and Meilisearch use separate pool configurations per application. The Ollama inference pipeline uses bounded task supervisors as bulkheads, preventing a flood of AI requests from consuming all BEAM schedulers.

## Key Characteristics

- **Resource Isolation**: Dedicated resource pools per component prevent cross-component starvation
- **Failure Containment**: Component failures are confined to their compartment, preserving system health
- **Independent Scaling**: Compartmentalized resources can be tuned independently per component's load profile
- **OTP Natural Fit**: BEAM process isolation and supervision trees inherently provide bulkhead semantics

## Related Terms

- [Circuit Breaker](@/glossary/circuit-breaker.md) - Complementary pattern that stops requests to failing services
- [Supervision Tree](@/glossary/supervision-tree.md) - OTP hierarchy providing natural bulkhead boundaries
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System property that bulkheads help achieve
- [Process Isolation](@/glossary/process-isolation.md) - BEAM isolation model underlying bulkhead implementation
- [Let It Crash](@/glossary/let-it-crash.md) - Philosophy that bulkheads make safe by containing crash impact

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
