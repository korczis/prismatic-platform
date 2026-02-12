+++
title = "Telemetry"
weight = 44
[extra]
description = "Lightweight metrics and instrumentation library for BEAM applications"
category = "elixir"
related_terms = ["genserver", "otp", "quality-floor-guardian", "seadf", "timescaledb", "pubsub"]
+++

## Definition

Telemetry is a dynamic dispatching library for metrics and instrumentation in Elixir/Erlang applications. It provides a standardized way to emit events from library and application code, which can be consumed by any number of handlers for logging, metrics collection, or monitoring. Events are lightweight tuples of measurements and metadata attached to named event paths, enabling zero-overhead instrumentation.

## Context in Prismatic

Within the Prismatic Platform, Telemetry is used extensively for observability across all 90 applications. The StackConversation GenServer emits `[:prismatic_claude, :stack_conversation, *]` events. The SessionLifecycle GenServer emits `[:prismatic_claude, :session_lifecycle, *]` events. Quality Floor Guardian monitors Telemetry events for anomaly detection. SEADF subsystems use Telemetry for ecosystem health metrics. Phoenix LiveView automatically instruments page loads and socket connections.

## Key Characteristics

- **Dynamic Dispatch**: Events routed to any number of handlers without compile-time coupling
- **Zero Overhead**: Unhandled events have negligible performance cost in production
- **Standardized Events**: Named event paths with measurements and metadata enable consistent instrumentation
- **Cross-Application**: Events flow seamlessly across umbrella application boundaries

## Related Terms

- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Consumes Telemetry events for quality monitoring
- [SEADF](@/glossary/seadf.md) - Ecosystem monitoring powered by Telemetry data
- [GenServer](@/glossary/genserver.md) - Processes emitting Telemetry events
- [OTP](@/glossary/otp.md) - Framework providing Telemetry integration
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Auto-instrumented through Telemetry

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
