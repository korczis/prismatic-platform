+++
title = "Real-Time Monitoring"
weight = 11
[extra]
icon = "shield"
color = "emerald"
description = "Continuous real-time monitoring of platform health, quality metrics, and agent operations"
+++

## Overview

Real-Time Monitoring provides continuous observation of platform health, quality [metrics](@/glossary/metrics.md), agent operations, and system performance. Built on [Elixir](@/glossary/elixir.md)/[OTP](@/glossary/otp.md) [telemetry](@/glossary/telemetry.md), it enables immediate detection and response to any deviation from expected behavior. The monitoring infrastructure spans every layer of the platform -- from individual [GenServer](@/glossary/behaviour.md) process health to aggregate quality scores across the entire 99-application [umbrella](@/glossary/umbrella-application.md).

Unlike traditional monitoring systems that poll at fixed intervals, the Prismatic Platform leverages the [BEAM](@/glossary/beam.md) virtual machine's built-in observability and the `:telemetry` library to emit events at the point of occurrence. This event-driven architecture means anomalies are detected within milliseconds of occurrence, not at the next polling cycle.

## Monitoring Domains

| Domain | Metrics | Frequency | Dashboard |
|--------|---------|-----------|-----------|
| **Quality Score** | Compilation, [Credo](@/glossary/credo.md), [Dialyzer](@/glossary/dialyzer.md), tests | Continuous | Quality Floor Guardian |
| **Agent Health** | Operation count, success rate, latency | Per-operation | Agent Operations |
| **System Resources** | Memory, CPU, process count, [ETS](@/glossary/ets.md) tables | Every 10s | System Overview |
| **Pipeline Status** | CI/CD stages, deployment health | Per-commit | Deployment Monitor |
| **Security Posture** | [Color team](@/capabilities/color-teams.md) signals, drift detection | Continuous | Security Dashboard |
| **[EASM](@/glossary/easm.md) Surface** | Asset discovery, [security ratings](@/glossary/security-rating.md), compliance | Per-scan | [Perimeter](@/apps/prismatic-perimeter.md) Dashboard |
| **[OSINT](@/glossary/osint.md) Operations** | Source availability, collection rate, freshness | Per-query | Intelligence Overview |
| **Storage Health** | Adapter latency, connection pools, replication lag | Every 5s | Storage Monitor |

## Architecture

### LiveView Dashboard Infrastructure

The monitoring dashboards are built with [Phoenix LiveView](@/glossary/liveview.md), providing true real-time updates without polling or manual refresh. LiveView's server-rendered approach means dashboard state is always consistent with actual platform state.

```
Source Events --> Telemetry Handlers --> ETS Aggregation --> PubSub Broadcast --> LiveView Render
     |                 |                    |                     |                    |
  :telemetry      Handler Module       Time-series           Phoenix.PubSub       Real-time
  .execute()      + ETS Counters       Rollup (1m/5m/1h)    Topic Broadcast      DOM Patch
```

### Telemetry Event Flow

Every monitored operation emits structured [telemetry](@/glossary/telemetry.md) events through a consistent pipeline:

```elixir
# 1. Event emission at source
:telemetry.execute(
  [:prismatic, :agent, :execute, :stop],
  %{duration: System.monotonic_time() - start_time},
  %{agent: "red-commander", operation: :scenario_generate, result: :ok}
)

# 2. Handler aggregation in ETS
defmodule PrismaticTelemetry.AgentHandler do
  def handle_event([:prismatic, :agent, :execute, :stop], measurements, metadata, _config) do
    :ets.update_counter(:agent_metrics, {metadata.agent, :count}, 1)
    :ets.insert(:agent_metrics, {{metadata.agent, :last_duration}, measurements.duration})
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "agent:metrics", {:updated, metadata.agent})
  end
end

# 3. LiveView receives PubSub and patches DOM
def handle_info({:updated, agent_name}, socket) do
  {:noreply, assign(socket, :agent_stats, fetch_agent_stats(agent_name))}
end
```

### Alert Thresholds

| Level | Condition | Response | Automation |
|-------|-----------|----------|------------|
| **INFO** | Metric within normal range | Log only | None |
| **WARNING** | Threshold approaching (90%) | Alert + investigation | [Blue Team](@/glossary/blue-team.md) notification |
| **CRITICAL** | Threshold breached (95%) | Auto-healing triggered | [Self-healing](@/glossary/self-healing.md) L1-L3 |
| **EMERGENCY** | System degradation (99%) | Block + escalate | Full [autoheal](@/glossary/autoheal.md) cycle + commit block |

### Threshold Configuration

Each monitoring domain has configurable thresholds that follow the [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) pattern:

| Domain | Warning | Critical | Emergency |
|--------|---------|----------|-----------|
| **Quality Score** | < 99/100 | < 98/100 | < 95/100 |
| **Agent Success Rate** | < 99% | < 95% | < 90% |
| **Response Latency** | > 500ms p95 | > 1s p95 | > 5s p95 |
| **Memory Usage** | > 70% | > 85% | > 95% |
| **[ETS](@/glossary/ets.md) Table Size** | > 1M entries | > 5M entries | > 10M entries |
| **Process Count** | > 100K | > 250K | > 500K |

## Observer and BEAM Integration

The platform extends standard [BEAM](@/glossary/beam.md) observability tools with custom instrumentation:

| Tool | Platform Enhancement | Use Case |
|------|---------------------|----------|
| **`:observer`** | Custom panels for agent topology | Development debugging |
| **`:recon`** | Automated process leak detection | Production diagnostics |
| **`:sys.get_state/1`** | GenServer state inspection with audit logging | Incident investigation |
| **`:erlang.system_info/1`** | Trend analysis with historical comparison | Capacity planning |
| **`:scheduler_wall_time`** | Scheduler utilization alerts | Performance monitoring |

## EASM Real-Time Scoring

The [Perimeter](@/apps/prismatic-perimeter.md) module's External Attack Surface Management integrates directly with the monitoring infrastructure for continuous security posture assessment:

```
Asset Discovery --> Vulnerability Scan --> Risk Scoring --> Rating Calculation --> Dashboard
      |                  |                    |                  |                   |
   DNS/Cert          CVE Match           Evidence-based      A-F Grade          LiveView
   Enumeration       Port Analysis       NABLA Scoring       300-900 Score      Real-time
```

| EASM Metric | Update Frequency | Visualization |
|-------------|-----------------|---------------|
| **Attack Surface Size** | Per discovery cycle | Asset count timeline |
| **Security Grade** | Per assessment | A-F badge with trend |
| **Compliance Status** | Per regulatory check | NIS2/ZKB checklist |
| **Vulnerability Count** | Per scan | Severity distribution |
| **Certificate Expiry** | Daily | Countdown timers |

## Metrics Collection Architecture

### Time-Series Aggregation

Raw telemetry events are aggregated into time-series buckets for historical analysis and trend detection:

| Aggregation Window | Storage | Retention | Use Case |
|--------------------|---------|-----------|----------|
| **Raw events** | [ETS](@/glossary/ets.md) | 5 minutes | Real-time dashboards |
| **1-minute rollups** | ETS | 1 hour | Short-term trends |
| **5-minute rollups** | [PostgreSQL](@/glossary/postgresql.md) | 7 days | Daily reporting |
| **1-hour rollups** | PostgreSQL | 90 days | Capacity planning |
| **Daily summaries** | PostgreSQL | 1 year | Long-term trends |

### Structured Logging Integration

All monitoring events emit [structured logs](@/glossary/structured-logging.md) in JSON format for correlation with external log aggregation systems:

```elixir
Logger.info("Agent operation completed",
  agent: "blue-drift-detector",
  operation: :drift_scan,
  duration_ms: 142,
  result: :ok,
  findings: 0,
  telemetry_event: [:prismatic, :agent, :execute, :stop]
)
```

## Integration

- Powers [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) detection and response
- Feeds [Quality Gates](@/capabilities/quality-gates.md) validation with real-time metrics
- Monitored by [Color Teams](@/capabilities/color-teams.md) for security posture assessment
- Built on [Telemetry Integration](@/capabilities/telemetry-integration.md) event infrastructure
- Enforces [NO MERCY](@/capabilities/no-mercy.md) zero-tolerance quality standards
- Supports [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) with operational metrics
- Integrates with [AIAD Compliance](@/capabilities/aiad-compliance.md) for agent health tracking
