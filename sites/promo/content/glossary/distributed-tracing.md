+++
title = "Distributed Tracing"
weight = 36
[extra]
category = "quality"
description = "Technique tracking request flow across multiple services and processes with correlation IDs"
related_terms = ["observability", "structured-logging", "telemetry", "metrics", "distributed-system"]
+++

## Definition

Distributed tracing is an observability technique that tracks the flow of a single request as it traverses multiple services, processes, and components. Each operation in the request path is recorded as a span with timing data, and spans are linked by a shared trace ID to form a complete request tree. This enables identification of latency bottlenecks, failure points, and dependency chains in distributed architectures.

## Context in Prismatic

The Prismatic Platform implements distributed tracing through Elixir telemetry spans. Each significant operation -- agent execution, storage adapter calls, quality gate checks, and API dispatch -- emits telemetry start/stop events with span metadata. The SessionLifecycle GenServer propagates session context through hook chains, enabling end-to-end trace reconstruction from API request through agent execution to storage write.

## Key Characteristics

- **Span Hierarchy**: Parent-child span relationships reveal the complete call tree of a request
- **Latency Analysis**: Per-span timing data identifies exactly where time is spent in the processing pipeline
- **Cross-Process Correlation**: Trace IDs propagate through message passing to link spans across OTP processes

## Related Terms

- [Observability](@/glossary/observability.md) - Tracing is one of the three observability pillars
- [Structured Logging](@/glossary/structured-logging.md) - Logs enriched with trace IDs for correlation
- [Telemetry](@/glossary/telemetry.md) - Elixir instrumentation library emitting trace spans
- [Distributed System](@/glossary/distributed-system.md) - Systems where tracing provides cross-node visibility

## See Also

- [Architecture](@/architecture/_index.md) - Tracing architecture
- [Technologies](@/technologies/_index.md) - Telemetry implementation
