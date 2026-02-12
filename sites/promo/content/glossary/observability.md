+++
title = "Observability"
weight = 18
[extra]
category = "quality"
description = "Ability to understand a system's internal state from its external outputs and telemetry"
related_terms = ["telemetry", "structured-logging", "distributed-tracing", "metrics", "quality-floor-guardian"]
+++

## Definition

Observability is the degree to which a system's internal state can be inferred from its external outputs. The three pillars of observability are metrics (numeric measurements over time), logs (discrete event records), and traces (request flow across components). An observable system enables operators to diagnose novel problems without deploying new instrumentation, because sufficient telemetry data is already being emitted.

## Context in Prismatic

The Prismatic Platform achieves deep observability through Erlang/Elixir telemetry, structured event emission, and the Quality Floor Guardian. Every AIAD agent, session lifecycle hook, and storage adapter emits telemetry events under the `[:prismatic_*, ...]` namespace. The Quality DNA system provides cross-session observability of quality metrics. The platform's 13 quality domains are continuously monitored with automatic alerting when scores deviate from the 100/100 baseline.

## Key Characteristics

- **Three Pillars**: Metrics, logs, and traces provide complementary views of system behavior
- **Proactive Detection**: Quality Floor Guardian detects degradation before it impacts users
- **Cross-Session Continuity**: Quality DNA persists observability data across session boundaries

## Related Terms

- [Telemetry](@/glossary/telemetry.md) - Elixir library powering platform instrumentation
- [Structured Logging](@/glossary/structured-logging.md) - Machine-parseable event records for analysis
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Request flow tracking across services
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Autonomous quality monitoring system

## See Also

- [Architecture](@/architecture/_index.md) - Observability architecture
- [Technologies](@/technologies/_index.md) - Monitoring technology stack
