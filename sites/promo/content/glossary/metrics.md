+++
title = "Metrics"
weight = 37
[extra]
category = "quality"
description = "Numeric measurements collected over time to quantify system behavior and performance"
related_terms = ["observability", "telemetry", "structured-logging", "quality-gates", "quality-dna"]
+++

## Definition

Metrics are numeric measurements collected at regular intervals or on specific events to quantify system behavior, performance, and health. Common metric types include counters (monotonically increasing values), gauges (point-in-time values), and histograms (distributions of values). Metrics are the most storage-efficient observability pillar, enabling long-term trend analysis, alerting, and capacity planning.

## Context in Prismatic

The Prismatic Platform tracks metrics across 13 quality domains, maintaining a perfect 100/100 quality score. The Quality DNA system persists metric snapshots across sessions, enabling trend analysis of compilation warnings, Credo violations, Dialyzer issues, typespec coverage, and test pass rates. The Quality Floor Guardian continuously monitors these metrics and triggers automatic evolution when scores deviate from baselines.

## Key Characteristics

- **13 Quality Domains**: Compilation, Credo, Dialyzer, typespecs, memory safety, performance, and more tracked as metrics
- **Cross-Session Persistence**: Quality DNA stores metric history enabling trend analysis across sessions
- **Automatic Response**: Quality Floor Guardian triggers alerts and healing based on metric thresholds

## Related Terms

- [Observability](@/glossary/observability.md) - Metrics are one of the three observability pillars
- [Telemetry](@/glossary/telemetry.md) - Library emitting metric events from Elixir applications
- [Quality Gates](@/glossary/quality-gates.md) - Metric-based enforcement thresholds
- [Quality DNA](@/glossary/quality-dna.md) - Cross-session metric persistence system

## See Also

- [Architecture](@/architecture/_index.md) - Metrics architecture
- [Technologies](@/technologies/_index.md) - Measurement infrastructure
