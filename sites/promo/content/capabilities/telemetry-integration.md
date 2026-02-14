+++
title = "Telemetry Integration"
weight = 12
[extra]
icon = "shield"
color = "blue"
description = "Comprehensive telemetry system for agent operations, system health, and quality metrics tracking"
+++

## Overview

[Telemetry](@/glossary/telemetry.md) Integration provides the foundational instrumentation layer for the entire Prismatic Platform. Every agent operation, system event, and quality metric is tracked through the [Elixir](@/glossary/elixir.md) `:telemetry` library with custom handlers and [ETS](@/glossary/ets.md)-backed aggregation.

## Telemetry Events

### Event Categories

| Category | Event Pattern | Data |
|----------|---------------|------|
| **Agent Operations** | `[:prismatic, :agent, :execute]` | Agent name, duration, result |
| **Quality [Metrics](@/glossary/metrics.md)** | `[:prismatic, :quality, :check]` | Domain, score, violations |
| **Session Lifecycle** | `[:prismatic_claude, :session_lifecycle, *]` | Phase, hooks, status |
| **Stack Conversation** | `[:prismatic_claude, :stack_conversation, *]` | Frame ops, checkpoints |
| **HTTP Requests** | `[:prismatic_web, :request, *]` | Path, status, duration |

### Implementation

```elixir
# Emitting telemetry events
:telemetry.execute(
  [:prismatic, :agent, :execute],
  %{duration: duration_ms},
  %{agent: agent_name, result: :ok}
)

# Handling telemetry events
:telemetry.attach(
  "prismatic-agent-handler",
  [:prismatic, :agent, :execute],
  &AgentTelemetryHandler.handle_event/4,
  %{}
)
```

## Aggregation

### Storage Backends

| Backend | Purpose | Retention |
|---------|---------|-----------|
| **ETS** | Real-time counters, gauges | Session lifetime |
| **[PostgreSQL](@/glossary/postgresql.md)** | Historical metrics | 90 days |
| **[LiveView](@/glossary/liveview.md)** | Dashboard visualization | Real-time |

## Integration

- Powers [Real-Time Monitoring](@/capabilities/real-time-monitoring.md)
- Feeds [Quality Gates](@/capabilities/quality-gates.md) metrics
- Tracked by [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md)
- Governed by [NO MERCY](@/capabilities/no-mercy.md) completeness requirements
