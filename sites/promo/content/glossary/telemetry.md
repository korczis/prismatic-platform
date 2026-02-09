+++
title = "Telemetry"
weight = 44
[extra]
description = "Lightweight metrics and instrumentation library for BEAM applications"
category = "elixir"
related_terms = ["genserver", "otp", "quality-floor-guardian", "seadf", "timescaledb", "pubsub"]
+++

## Definition

Telemetry is a dynamic dispatching library for metrics and instrumentation in Elixir/Erlang applications. It provides a standardized way to emit events from library and application code, which can be consumed by any number of handlers for logging, metrics collection, or monitoring. Events are lightweight tuples of measurements and metadata attached to named event paths.

## Context

Within the Prismatic Platform, Telemetry is used extensively for observability across all 90 applications. The StackConversation GenServer emits `[:prismatic_claude, :stack_conversation, *]` events. The SessionLifecycle GenServer emits `[:prismatic_claude, :session_lifecycle, *]` events. Quality Floor Guardian monitors Telemetry events for anomaly detection. SEADF subsystems use Telemetry for ecosystem health metrics. Phoenix LiveView automatically instruments page loads and socket connections through Telemetry.

## See Also

- [GenServer](/glossary/genserver/) - Processes emitting Telemetry events
- [Quality Floor Guardian](/glossary/quality-floor-guardian/) - Consumes Telemetry for monitoring
- [SEADF](/glossary/seadf/) - Ecosystem monitoring via Telemetry
- [OTP](/glossary/otp/) - Framework providing Telemetry integration
