+++
title = "Prismatic Telemetry"
weight = 14
[extra]
icon = "activity"
color = "orange"
description = "Observability infrastructure with metrics, events, and distributed tracing"
category = "Infrastructure"
files = "180"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic [Telemetry](@/glossary/telemetry.md) provides the platform's [observability](@/glossary/observability.md) infrastructure, built on the Erlang `:telemetry` library. It captures [metrics](@/glossary/metrics.md), events, and traces across all 90 applications in the umbrella, enabling [real-time monitoring](@/capabilities/real-time-monitoring.md), performance analysis, and operational intelligence.

Every significant operation in the platform emits telemetry events -- from [storage adapter](/apps/prismatic-storage/) operations to [agent executions](/apps/prismatic-agents/), [session lifecycle](/apps/prismatic-claude/) hooks, and [security team](/apps/prismatic-dark/) simulations. This creates a comprehensive observability layer without coupling application code to specific monitoring backends.

## Key Features

### Event-Based Metrics

```elixir
# Emit a custom telemetry event
:telemetry.execute(
  [:prismatic, :osint, :query],
  %{duration: 1_250_000, result_count: 42},
  %{source: :shodan, query: "org:Example"}
)

# Attach a handler for monitoring
:telemetry.attach(
  "osint-query-monitor",
  [:prismatic, :osint, :query],
  fn event, measurements, metadata, _config ->
    Logger.info("OSINT query to #{metadata.source}: #{measurements.duration}ns")
  end,
  nil
)
```

### Metric Types

```elixir
defmodule PrismaticTelemetry.Metrics do
  import Telemetry.Metrics

  def metrics do
    [
      # Counters
      counter("prismatic.osint.query.count",
        tags: [:source],
        description: "Total OSINT queries"
      ),

      # Distributions (histograms)
      distribution("prismatic.osint.query.duration",
        unit: {:native, :millisecond},
        tags: [:source],
        description: "OSINT query latency distribution"
      ),

      # Summaries
      summary("prismatic.storage.operation.duration",
        unit: {:native, :microsecond},
        tags: [:adapter, :operation],
        description: "Storage operation latency"
      ),

      # Last value gauges
      last_value("prismatic.safety.quality_score",
        description: "Current platform quality score"
      ),

      last_value("prismatic.agents.active_count",
        description: "Currently active agent count"
      )
    ]
  end
end
```

### Platform Event Catalog

| Namespace | Events | Examples |
|-----------|--------|---------|
| `prismatic.osint.*` | [OSINT](@/glossary/osint.md) queries, results, errors | query duration, result count |
| `prismatic.storage.*` | Adapter operations | read/write latency, cache hits |
| `prismatic.agents.*` | Agent execution lifecycle | dispatch, completion, errors |
| `prismatic.claude.*` | Session and stack events | frame creation, hook execution |
| `prismatic.safety.*` | Quality monitoring | score changes, gate results |
| `prismatic.perimeter.*` | [EASM](@/glossary/easm.md) operations | discovery, rating, compliance |
| `prismatic.dark.*` | Security simulations | scenario execution, findings |
| `prismatic.web.*` | HTTP request lifecycle | latency, status codes |

### Reporter Integration

```elixir
# Configuration for multiple reporter backends
config :prismatic_telemetry,
  reporters: [
    {TelemetryMetricsPrometheus, metrics: PrismaticTelemetry.Metrics.metrics()},
    {TelemetryMetricsStatsd, metrics: PrismaticTelemetry.Metrics.metrics()},
    {PrismaticTelemetry.ConsoleReporter, metrics: PrismaticTelemetry.Metrics.metrics()}
  ]
```

## Architecture

```
Application Code → :telemetry.execute/3
                        ↓
                   Event Router (registered handlers)
                        ↓
              ┌─────────┼─────────┐
              ↓         ↓         ↓
         Prometheus   StatsD   Console
         Reporter    Reporter  Reporter
              ↓         ↓         ↓
          Grafana    Datadog    Logs
```

### OTP Integration

```elixir
# PrismaticTelemetry starts as part of the supervision tree
defmodule PrismaticTelemetry.Application do
  use Application

  def start(_type, _args) do
    children = [
      {PrismaticTelemetry.Supervisor, []},
      {TelemetryMetricsPrometheus, metrics: PrismaticTelemetry.Metrics.metrics()},
      PrismaticTelemetry.EventLogger
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| All 90 apps | Event emission from every application |
| [Prismatic Web](/apps/prismatic-web/) | Dashboard metric visualization |
| [Prismatic Safety](/apps/prismatic-safety/) | Quality score monitoring |
| [Prismatic Claude](/apps/prismatic-claude/) | Session lifecycle telemetry |

## Dashboards

### Key Operational Metrics
- OSINT query throughput and latency
- Storage adapter performance comparison
- Agent execution success rates
- Quality score trends
- HTTP request performance
- Active user sessions

### Alert Rules
```elixir
# Example alert configuration
%{
  name: "high_osint_latency",
  metric: "prismatic.osint.query.duration",
  condition: :p99_above,
  threshold: 5_000,  # 5 seconds
  window: :timer.minutes(5),
  action: :alert_ops_team
}
```

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages metric-based alerting rules and anomaly detection
- [CI/CD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Enforces telemetry coverage requirements in CI/CD pipelines
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews telemetry event design and reporter backend topology

## Related Capabilities

- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Platform-wide observability infrastructure spanning all 90 applications
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Sub-second event processing with multi-backend reporter integration
- [Quality Gates](@/capabilities/quality-gates.md) -- Quality score monitoring and performance regression detection via telemetry

## Production Status

**Status**: Production Core - Always Active
**Event Volume**: 10K+ events per minute
**Reporter Backends**: Prometheus, StatsD, Console
**Metric Coverage**: All 90 applications instrumented
**Alert Latency**: Sub-second event processing
