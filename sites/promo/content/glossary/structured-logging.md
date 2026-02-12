+++
title = "Structured Logging"
weight = 35
[extra]
category = "quality"
description = "Logging practice using machine-parseable formats with consistent key-value metadata"
related_terms = ["observability", "telemetry", "distributed-tracing", "metrics", "zero-warning-policy"]
+++

## Definition

Structured logging is the practice of emitting log entries as machine-parseable data structures (typically JSON) with consistent key-value fields rather than free-form text strings. Structured logs enable automated analysis, filtering, aggregation, and alerting by log management systems. Each entry includes standardized metadata such as timestamp, severity level, correlation IDs, and context-specific fields.

## Context in Prismatic

The Prismatic Platform uses Elixir's Logger with structured metadata across all umbrella apps. Log entries include module, function, line number, and domain-specific context (agent name, session ID, quality score). The zero-warning policy ensures clean log output by treating warnings as errors during compilation, keeping runtime logs focused on meaningful operational events rather than noise.

## Key Characteristics

- **Machine-Parseable**: JSON or key-value format enables automated analysis and alerting
- **Consistent Schema**: Standardized fields across all apps ensure uniform log processing
- **Correlation Support**: Request and session IDs enable tracing events across process boundaries

## Related Terms

- [Observability](@/glossary/observability.md) - Logging is one of the three observability pillars
- [Telemetry](@/glossary/telemetry.md) - Complementary numeric instrumentation alongside structured logs
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Trace IDs embedded in structured log entries
- [Zero-Warning Policy](@/glossary/zero-warning-policy.md) - Clean compilation enabling clean runtime logs

## See Also

- [Architecture](@/architecture/_index.md) - Logging architecture
- [Technologies](@/technologies/_index.md) - Elixir Logger configuration
