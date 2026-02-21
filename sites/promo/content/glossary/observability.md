+++
title = "Observability"
weight = 18
[extra]
category = "quality"
description = "Ability to understand a system's internal state from its external outputs and telemetry"
related_terms = ["structured-logging", "distributed-tracing", "metrics", "observability"]
+++

## Definition

Observability is the degree to which a system's internal state can be inferred from its external outputs. Originating from control theory, the concept was adopted by software engineering to describe systems that emit sufficient telemetry data to enable operators to diagnose novel, previously unseen problems without deploying new instrumentation. An observable system does not merely report known failure modes; it provides the raw data necessary to investigate unknown failure modes, performance anomalies, and emergent behaviors that were not anticipated during design.

The three pillars of observability are [metrics](@/glossary/metrics.md) (numeric measurements aggregated over time), [structured logs](@/glossary/structured-logging.md) (discrete event records with machine-parseable metadata), and [distributed traces](@/glossary/distributed-tracing.md) (request flow graphs across services and processes). Each pillar provides a different lens through which to understand system behavior: metrics answer "what is happening at an aggregate level," logs answer "what happened in this specific event," and traces answer "what was the complete path of this specific request." Together, they enable operators to navigate from high-level anomaly detection (metrics alerting on elevated error rates) to specific diagnosis (traces showing which service is slow) to root cause analysis (logs revealing the exact error in the failing component).

Observability differs from traditional monitoring in a fundamental way. Monitoring checks for known conditions ("is CPU above 90%?", "are error rates above threshold?") and fires alerts when those conditions are met. Observability provides the data and tools to investigate conditions that were never anticipated -- the unknown unknowns. In complex distributed systems like the Prismatic Platform, the space of possible failure modes is too large to enumerate in advance; observability provides the general-purpose diagnostic capability needed to handle this complexity.

## The Three Pillars

| Pillar | Data Type | Granularity | Storage Cost | Best For |
|--------|----------|-------------|-------------|---------|
| **[Metrics](@/glossary/metrics.md)** | Numeric time series (counters, gauges, histograms) | Aggregated | Low | Alerting, dashboards, trend analysis, capacity planning |
| **[Structured Logs](@/glossary/structured-logging.md)** | Discrete event records (JSON/key-value) | Per-event | Medium | Event investigation, audit trails, debugging specific occurrences |
| **[Distributed Traces](@/glossary/distributed-tracing.md)** | Span trees with timing and metadata | Per-request | High | Request path analysis, latency debugging, dependency mapping |

### How the Pillars Connect

```
Alert: Error rate spike (METRIC)
    |
    v
Filter: errors in last 5 minutes (LOGS)
    |
    v
Inspect: trace_id from error log entry (TRACE)
    |
    v
Diagnose: slow database span in trace tree
    |
    v
Root Cause: missing index on assets table
```

## Elixir Telemetry Foundation

The Elixir ecosystem's observability story is built on the `:telemetry` library, which provides a lightweight, low-overhead event dispatch mechanism:

```elixir
# Emitting telemetry events (instrumentation)
defmodule StorageAdapter do
  def query(adapter, query_spec) do
    start_time = System.monotonic_time()

    result = adapter.execute(query_spec)

    :telemetry.execute(
      [:prismatic, :storage, :query],
      %{duration: System.monotonic_time() - start_time},
      %{adapter: adapter.name(), query: query_spec.type, result: elem(result, 0)}
    )

    result
  end
end

# Attaching handlers (consumption)
defmodule TelemetrySetup do
  def setup do
    :telemetry.attach_many(
      "prismatic-metrics",
      [
        [:prismatic, :storage, :query],
        [:prismatic, :agent, :execute],
        [:prismatic, :quality, :check]
      ],
      &handle_event/4,
      nil
    )
  end

  defp handle_event(event_name, measurements, metadata, _config) do
    # Route to metrics system
    MetricsCollector.record(event_name, measurements, metadata)

    # Route to structured logging
    Logger.info("Telemetry event",
      event: inspect(event_name),
      duration_ms: div(measurements.duration, 1_000_000),
      metadata: metadata
    )
  end
end
```

## Implementation in Prismatic Platform

The Prismatic Platform achieves deep observability through a multi-layered instrumentation strategy:

- **Telemetry Events**: Every significant operation emits telemetry events under the `[:prismatic_*, ...]` namespace. Agent execution, storage adapter calls, quality gate checks, API dispatch, and session lifecycle hooks all produce telemetry data.
- **Quality Floor Guardian**: An autonomous monitoring system that continuously tracks 13 quality domains (Dialyzer, Credo, compilation, typespecs, memory safety, performance, and more). The Guardian detects quality score degradation and triggers automatic evolution before issues impact the platform.
- **Quality DNA**: A cross-session persistence system that stores quality metric snapshots across sessions. This enables trend analysis of compilation warnings, Credo violations, Dialyzer issues, and test pass rates over the platform's complete operational history.
- **13 Quality Domains**: Each domain is a named metric with continuous monitoring:

| Domain | Metric | Current Status |
|--------|--------|---------------|
| Dialyzer | Type violation count | 0 (perfect) |
| Credo | Style/complexity violation count | 0 (perfect) |
| Compilation | Warning count | 0 (perfect) |
| DateTime Precision | Time handling violation count | 0 (perfect) |
| Guard Functions | Missing guard count | 0 (perfect) |
| @impl Coverage | Missing annotation count | 0 (perfect) |
| Memory Safety | Leak risk count | 0 (perfect) |
| Performance | Anti-pattern count | 0 (perfect) |
| Regression Prevention | Missing test count | 0 (perfect) |
| Timing Patterns | Process.sleep count | 0 (perfect) |
| TODO Management | Outstanding TODO count | 0 (perfect) |
| Typespec Coverage | Missing @spec count | 0 (perfect) |
| Unsafe Map Access | map.key usage count | 0 (perfect) |

- **Session Lifecycle Telemetry**: The SessionLifecycle GenServer emits events at `[:prismatic_claude, :session_lifecycle, *]`, providing visibility into session start, hook execution, and session end operations.
- **[NABLA](@/glossary/nabla-infinity.md) Epistemic Observability**: The epistemic framework provides observability into the platform's reasoning processes -- [belief graph](@/glossary/belief-graph.md) state, [confidence scores](@/glossary/confidence-scoring.md), [Trinity Gate](@/glossary/trinity-gate.md) verdicts, and axiom compliance.

## Observability Maturity Model

| Level | Description | Prismatic Status |
|-------|-------------|-----------------|
| **L0: Unobservable** | No instrumentation, debugging by logs-only | N/A |
| **L1: Basic Monitoring** | Health checks, uptime monitoring | Exceeded |
| **L2: Metric Alerting** | Threshold-based alerts on key metrics | Exceeded |
| **L3: Structured Observability** | Three pillars implemented, correlation possible | Current |
| **L4: Predictive Observability** | Anomaly detection, trend-based alerting | Quality Floor Guardian |
| **L5: Self-Healing Observability** | Automatic remediation based on observed state | Autoheal/Autoevolve |

## Observability vs. Monitoring

| Aspect | Observability | Monitoring |
|--------|--------------|-----------|
| **Approach** | Explore unknown unknowns | Check known conditions |
| **Data Model** | Rich, high-cardinality telemetry | Predefined metrics and thresholds |
| **Query Pattern** | Ad-hoc investigation | Predefined dashboards and alerts |
| **Failure Modes** | Handles novel, unanticipated failures | Detects anticipated failure modes |
| **Cost** | Higher (more data, more storage) | Lower (focused data collection) |
| **Value** | Diagnose problems never seen before | Detect known problems quickly |

## Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| **Metrics without context** | Alert fires but no way to investigate | Include trace_id in metric labels; link to logs |
| **Logs without correlation** | Cannot reconstruct request flow | Add request_id and trace_id to all log entries |
| **Traces without metrics** | No aggregate view of system health | Derive metrics from trace data (request count, latency) |
| **Alert fatigue** | Too many alerts, real issues ignored | Use multi-signal alerting; suppress noisy alerts |
| **Observability as afterthought** | Instrumentation added only after incidents | Build observability into every new component from day one |

## Related Terms

- [Structured Logging](@/glossary/structured-logging.md) - Machine-parseable event records forming the logging pillar
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Request flow tracking forming the tracing pillar
- [Metrics](@/glossary/metrics.md) - Numeric measurements forming the metrics pillar
- [Autoheal](@/glossary/autoheal.md) - Self-healing triggered by observability data
- [Autoevolve](@/glossary/autoevolve.md) - Autonomous evolution driven by quality observability
- [QDP](@/glossary/qdp.md) - Quality debt metric tracked through observability infrastructure
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Pattern using observability signals to prevent cascade failures
- [Broadway](@/glossary/broadway.md) - Pipeline with built-in telemetry for observability
- [Ecto](@/glossary/ecto.md) - Database layer with query-level telemetry instrumentation
- [Cluster](@/glossary/cluster.md) - Distributed observability across cluster nodes

## See Also

- [Architecture](@/architecture/_index.md) - Platform observability architecture
- [Technologies](@/technologies/_index.md) - Telemetry and monitoring technology stack
- [Capabilities](@/capabilities/_index.md) - Operational visibility and self-healing capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)