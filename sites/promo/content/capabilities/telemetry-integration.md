+++
title = "Telemetry Integration"
weight = 12
[extra]
icon = "shield"
color = "blue"
description = "Comprehensive telemetry system for agent operations, system health, and quality metrics tracking"
+++

## Overview

[Telemetry](@/glossary/telemetry.md) Integration provides the foundational instrumentation layer for the entire Prismatic Platform. Every agent operation, system event, and quality metric is tracked through the [Elixir](@/glossary/elixir.md) `:telemetry` library with custom handlers and [ETS](@/glossary/ets.md)-backed aggregation. This is not bolted-on monitoring -- telemetry is woven into the platform's execution fabric, emitting structured events at every significant state transition across all 99 [umbrella](@/glossary/umbrella-application.md) applications.

The Erlang `:telemetry` library provides the event emission and handler attachment mechanism. The Prismatic Platform extends this foundation with domain-specific event schemas, hierarchical handler chains, multi-backend aggregation, and [LiveView](@/glossary/liveview.md)-powered real-time visualization. The result is a telemetry system where adding observability to a new module requires a single `:telemetry.execute/3` call, with all downstream aggregation, storage, and visualization handled automatically.

## Erlang Telemetry Library Foundation

The `:telemetry` library (maintained by the [BEAM](@/glossary/beam.md) community) provides a lightweight, composable instrumentation API. The Prismatic Platform uses it as the universal event bus for all observable operations.

### Core Concepts

| Concept | Description | Platform Usage |
|---------|-------------|---------------|
| **Event** | Named tuple identifying what happened | `[:prismatic, :agent, :execute, :stop]` |
| **Measurements** | Numeric values (duration, count, size) | `%{duration: 142, result_count: 5}` |
| **Metadata** | Context (who, what, where) | `%{agent: "red-commander", domain: :security}` |
| **Handler** | Function called when event fires | ETS aggregation, PubSub broadcast, logging |
| **Span** | Start/stop event pair for duration tracking | Agent operation timing, HTTP request duration |

### Event Lifecycle

```elixir
# 1. Span-based instrumentation (automatic start/stop events)
:telemetry.span(
  [:prismatic, :agent, :execute],
  %{agent: agent_name},
  fn ->
    result = Agent.execute(agent_name, operation)
    {result, %{result_count: length(result.findings)}}
  end
)
# Emits: [:prismatic, :agent, :execute, :start]
# Emits: [:prismatic, :agent, :execute, :stop]  (with duration)
# Emits: [:prismatic, :agent, :execute, :exception] (on failure)
```

## Telemetry Events

### Event Hierarchy

The platform organizes telemetry events in a hierarchical namespace that mirrors the application structure:

| Category | Event Pattern | Measurements | Metadata |
|----------|---------------|-------------|----------|
| **Agent Operations** | `[:prismatic, :agent, :execute, :*]` | Duration, result count | Agent name, tier, domain, result |
| **Quality [Metrics](@/glossary/metrics.md)** | `[:prismatic, :quality, :check, :*]` | Score, violation count | Domain, check type, severity |
| **Session Lifecycle** | `[:prismatic_claude, :session_lifecycle, :*]` | Duration, hook count | Phase, session ID, hook results |
| **Stack Conversation** | `[:prismatic_claude, :stack_conversation, :*]` | Frame count, depth | Operation type, frame ID |
| **HTTP Requests** | `[:prismatic_web, :request, :*]` | Duration, response size | Path, method, status code |
| **Storage Operations** | `[:prismatic_storage, :operation, :*]` | Duration, record count | Adapter, operation type, table |
| **OSINT Collection** | `[:prismatic_osint, :collect, :*]` | Duration, source count | Provider, query type, result count |
| **[EASM](@/glossary/easm.md) Scanning** | `[:prismatic_perimeter, :scan, :*]` | Duration, asset count | Target, scan type, findings |
| **Healing Operations** | `[:prismatic_safety, :autoheal, :*]` | Duration, fix count | Level, pattern type, outcome |

### Custom Event Implementation

```elixir
# Defining a telemetry handler module
defmodule PrismaticTelemetry.AgentHandler do
  @moduledoc "Handles telemetry events from agent operations"

  def handle_event(
    [:prismatic, :agent, :execute, :stop],
    %{duration: duration},
    %{agent: agent_name, result: result},
    _config
  ) do
    # Update ETS counters
    :ets.update_counter(:agent_metrics, {agent_name, :total_ops}, 1)
    :ets.update_counter(:agent_metrics, {agent_name, :total_duration}, duration)

    # Track success/failure
    result_key = if result == :ok, do: :success, else: :failure
    :ets.update_counter(:agent_metrics, {agent_name, result_key}, 1)

    # Broadcast to LiveView dashboards
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "telemetry:agents",
      {:agent_metric, agent_name, duration, result}
    )
  end

  def handle_event(
    [:prismatic, :agent, :execute, :exception],
    %{duration: duration},
    %{agent: agent_name, kind: kind, reason: reason},
    _config
  ) do
    :ets.update_counter(:agent_metrics, {agent_name, :exceptions}, 1)
    Logger.error("Agent #{agent_name} exception: #{kind} - #{inspect(reason)}")

    # Trigger self-healing assessment
    PrismaticSafety.QualityFloorGuardian.report_anomaly(agent_name, :exception, reason)
  end
end
```

### Handler Registration

```elixir
# Application startup: attach all telemetry handlers
defmodule PrismaticTelemetry.Application do
  def start(_type, _args) do
    :telemetry.attach_many("prismatic-agent-handlers", [
      [:prismatic, :agent, :execute, :start],
      [:prismatic, :agent, :execute, :stop],
      [:prismatic, :agent, :execute, :exception]
    ], &PrismaticTelemetry.AgentHandler.handle_event/4, %{})

    :telemetry.attach_many("prismatic-quality-handlers", [
      [:prismatic, :quality, :check, :stop],
      [:prismatic, :quality, :gate, :stop]
    ], &PrismaticTelemetry.QualityHandler.handle_event/4, %{})

    # ... additional handler registrations
  end
end
```

## Aggregation and Storage

### Multi-Backend Architecture

Raw telemetry events are processed through a tiered storage architecture optimized for different query patterns:

| Backend | Purpose | Retention | Query Pattern |
|---------|---------|-----------|--------------|
| **[ETS](@/glossary/ets.md)** | Real-time counters, gauges, recent events | Session lifetime | Current state, live dashboards |
| **[PostgreSQL](@/glossary/postgresql.md)** | Historical metrics, time-series rollups | 90 days | Trend analysis, capacity planning |
| **[LiveView](@/glossary/liveview.md)** | Dashboard visualization | Real-time | Human monitoring and investigation |
| **[Structured Logs](@/glossary/structured-logging.md)** | Full event trace with context | 30 days | Incident investigation, debugging |

### Time-Series Rollup Pipeline

```
Raw Events (ETS) --> 1-min Rollup (ETS) --> 5-min Rollup (PG) --> Hourly (PG) --> Daily (PG)
     |                    |                      |                    |              |
  Instant            Counters              Aggregates          Summaries       Long-term
  Access             + Rates               + Percentiles       + Trends        Archives
```

### ETS Table Structure

```elixir
# Real-time agent metrics table
:ets.new(:agent_metrics, [:named_table, :public, :set, read_concurrency: true])

# Entries:
# {{"blue-commander", :total_ops}, 15234}
# {{"blue-commander", :success}, 15201}
# {{"blue-commander", :failure}, 33}
# {{"blue-commander", :total_duration}, 2145000}  # microseconds
# {{"blue-commander", :last_duration}, 142}        # microseconds
# {{"blue-commander", :exceptions}, 0}
```

## Dashboard Integration

### LiveView Real-Time Dashboards

The [LiveView](@/glossary/liveview.md) dashboards subscribe to [PubSub](@/glossary/channel.md) topics and update in real time as telemetry events flow through the system:

| Dashboard | Telemetry Source | Update Frequency | Key Metrics |
|-----------|-----------------|-------------------|-------------|
| **Quality Overview** | `[:prismatic, :quality, :*]` | Per check | Score, violations, domains |
| **Agent Operations** | `[:prismatic, :agent, :*]` | Per operation | Op count, latency, success rate |
| **System Health** | `[:prismatic, :system, :*]` | Every 10s | Memory, CPU, processes, schedulers |
| **Perimeter** | `[:prismatic_perimeter, :*]` | Per scan | Assets, ratings, compliance |
| **OSINT Pipeline** | `[:prismatic_osint, :*]` | Per collection | Sources, entities, freshness |

### Performance Monitoring

| Metric | Collection Method | Alert Threshold |
|--------|-------------------|----------------|
| **Agent p95 latency** | `:telemetry.span` duration | > 500ms |
| **Quality gate duration** | Span-based timing | > 30s |
| **ETS table size** | `:ets.info/2` periodic check | > 1M entries |
| **Process count** | `:erlang.system_info(:process_count)` | > 100K |
| **Scheduler utilization** | `:scheduler_wall_time` | > 80% sustained |
| **Memory usage** | `:erlang.memory/0` | > 70% of system |
| **GC frequency** | Process GC telemetry | > 100/s per process |

## Metrics Collection Patterns

### Counter Pattern

```elixir
# Increment counter on event
:telemetry.execute([:prismatic, :osint, :query], %{count: 1}, %{source: "shodan"})
```

### Gauge Pattern

```elixir
# Report current value
:telemetry.execute([:prismatic, :system, :memory], %{bytes: :erlang.memory(:total)}, %{})
```

### Histogram Pattern

```elixir
# Report value for distribution analysis
:telemetry.execute([:prismatic, :storage, :query], %{duration: query_ms}, %{adapter: :ecto})
```

### Summary Pattern

```elixir
# Report with multiple measurements
:telemetry.execute([:prismatic, :pipeline, :stage], %{
  duration: stage_ms,
  input_count: input_count,
  output_count: output_count,
  error_count: error_count
}, %{stage: :normalization, pipeline: :osint})
```

## Integration

- Powers [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) with event-driven data
- Feeds [Quality Gates](@/capabilities/quality-gates.md) metrics for pass/fail decisions
- Tracked by [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) for anomaly detection
- Governed by [NO MERCY](@/capabilities/no-mercy.md) completeness requirements -- no uninstrumented operations
- Supports [AIAD Compliance](@/capabilities/aiad-compliance.md) through agent operation tracking
- Enables [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) pipeline performance monitoring
- Feeds [Color Teams](@/capabilities/color-teams.md) [Blue Team](@/glossary/blue-team.md) drift detection with behavioral baselines
- Visualized through [LiveView](@/glossary/liveview.md) dashboards with [TailwindCSS](@/glossary/tailwindcss.md) styling
