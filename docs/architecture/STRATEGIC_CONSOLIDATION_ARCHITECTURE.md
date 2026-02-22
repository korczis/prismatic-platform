# Strategic Consolidation Architecture -- Prismatic Platform

**Version**: 1.0.0
**Date**: 2026-01-28
**Status**: Implementation Ready
**Scope**: Cross-Domain Integration for 79 Umbrella Apps

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Gap Analysis](#2-gap-analysis)
3. [Architecture Overview](#3-architecture-overview)
4. [Layer 1: API Gateway](#4-layer-1-api-gateway)
5. [Layer 2: Enhanced Event Bus](#5-layer-2-enhanced-event-bus)
6. [Layer 3: Unified Telemetry](#6-layer-3-unified-telemetry)
7. [File Structure](#7-file-structure)
8. [Migration Plan](#8-migration-plan)
9. [Agent Coordination Enhancement](#9-agent-coordination-enhancement)
10. [Performance Optimization Opportunities](#10-performance-optimization-opportunities)
11. [Deployment Strategy](#11-deployment-strategy)

---

## 1. Executive Summary

The Prismatic Platform (79 apps, 100/100 quality, 393 agents, ~2.3M LOC) achieves
excellence within individual domains but has 7 integration gaps that limit
cross-domain coordination. This architecture addresses the 3 most critical gaps
through a non-invasive integration layer placed in `prismatic_core`:

| Layer | Module | Purpose | Risk |
|-------|--------|---------|------|
| Gateway | `PrismaticCore.Integration.Gateway` | Circuit-broken cross-domain calls | LOW |
| EventBus | `PrismaticCore.Integration.EventBus` | Persistent event sourcing | LOW |
| UnifiedTelemetry | `PrismaticCore.Integration.UnifiedTelemetry` | Aggregated observability | LOW |

**Key constraint**: Zero breaking changes. All existing Phoenix.PubSub topics,
`:telemetry` events, and HTTP routes continue working unchanged.

---

## 2. Gap Analysis

### 7 Integration Gaps Identified

| # | Gap | Severity | Impact | Addressed |
|---|-----|----------|--------|-----------|
| G1 | No unified routing across domains | HIGH | Cross-domain calls fail silently | Gateway |
| G2 | PubSub events lack structure/persistence | HIGH | Events lost, no replay, no audit | EventBus |
| G3 | 598+ telemetry patterns uncoordinated | MEDIUM | No single pane of glass | UnifiedTelemetry |
| G4 | Circuit breaker per-domain missing | HIGH | Cascade failures possible | Gateway |
| G5 | No cross-domain event correlation | MEDIUM | Investigation workflows fragmented | EventBus |
| G6 | Agent-to-domain routing unoptimized | MEDIUM | Manual agent-app wiring | Gateway + Agents |
| G7 | Blackboard-PubSub integration shallow | LOW | MCP coordination limited | EventBus |

### Current Integration Topology

```
                   Phoenix.PubSub (4 instances)
                        |
    +---------+---------+---------+---------+
    |         |         |         |         |
  PrismaticWeb  AgentPubSub  KernelPubSub  (cross-platform)
  80+ topics   15+ topics   20+ topics    50+ topics
    |                 |              |
    v                 v              v
  HTTP/WS         Agent Orchestrator  Kernel Self-Heal
  (single endpoint)   (393 agents)    (quality gates)

  PROBLEM: No structured bridge between these 4 PubSub domains
  PROBLEM: No circuit protection on cross-app calls
  PROBLEM: 598+ telemetry events with no aggregation layer
```

---

## 3. Architecture Overview

### Target State

```
                   External Traffic
                        |
              PrismaticWeb.Endpoint
              (unchanged - HTTP/WS entry)
                        |
              PrismaticWeb.Router
              (unchanged - all existing routes)
                        |
         +-----------------------------+
         |  PrismaticCore.Integration  |   <-- NEW LAYER
         |  (Facade)                   |
         |                             |
         |  +---------+  +----------+  |
         |  | Gateway |  | EventBus |  |
         |  | (circ.  |  | (persist |  |
         |  |  break) |  |  events) |  |
         |  +----+----+  +----+-----+  |
         |       |             |        |
         |  +----+-------------+-----+  |
         |  | UnifiedTelemetry       |  |
         |  | (598+ event patterns)  |  |
         |  +------------------------+  |
         +-----------------------------+
                  |         |
         +-------+---------+--------+
         |       |         |        |
    Phoenix.PubSub  :telemetry  ETS (persistence)
    (4 existing    (598+        (replay buffers,
     instances)    patterns)    dead letters)
         |         |            |
    +----+----+----+----+------+----+
    |    |    |    |    |    |    |    |
   App1 App2 ... App79  Agents  MCP  Blackboard
```

### Design Principles

1. **Additive only** -- zero modifications to existing modules
2. **Opt-in consumption** -- apps call integration layer when they need it
3. **Backward compatible** -- raw PubSub and :telemetry continue working
4. **OTP native** -- supervision tree, GenServer, ETS, no external deps
5. **Performance first** -- ETS for reads, cast for writes, bounded buffers
6. **Observable** -- the integration layer itself emits telemetry

---

## 4. Layer 1: API Gateway

### Purpose

Wrap cross-domain function calls with circuit breakers, timeouts, retry,
and health-aware routing. Prevents cascade failures when one domain degrades.

### Architecture Diagram

```
  Caller (any module in any app)
       |
  Gateway.call(:osint, {Mod, :fun, [args]}, opts)
       |
  +----v----+
  | Check   |
  | Circuit |---> OPEN? ---> {:error, :circuit_open} or fallback
  | State   |
  +----+----+
       |
  CLOSED or HALF_OPEN
       |
  +----v----+
  | Execute |---> Task.async + Task.yield(timeout)
  | with    |
  | Timeout |
  +----+----+
       |
  SUCCESS: record_success --> reset failure count
  FAILURE: record_failure --> increment failure count
       |                      (if >= threshold -> OPEN circuit)
  TIMEOUT: record_failure --> retry if retries_left > 0
       |
  Result to caller
```

### Circuit Breaker States

```
   +--------+   failure_count >= threshold   +------+
   | CLOSED |------------------------------> | OPEN |
   +--------+                                +------+
       ^                                         |
       |                                         | recovery_timeout elapsed
       |                                         v
       |      success                     +-----------+
       +----------------------------------| HALF_OPEN |
       |      (resets failure count)      +-----------+
       |                                         |
       |      failure                            |
       +--- (remains HALF_OPEN) <----------------+
```

### Domain Catalog (23 domains)

| Domain | Key Modules | Circuit Sensitivity |
|--------|-------------|-------------------|
| `osint` | PrismaticOsintCore | Standard (5 failures) |
| `agents` | PrismaticAgents | Relaxed (10 failures) |
| `bifurcation` | PrismaticBifurcation | Standard |
| `blackboard` | PrismaticBlackboard | Tight (3 failures) |
| `signals` | PrismaticSignals | Standard |
| `storage` | PrismaticStorageCore | Tight |
| `telemetry` | PrismaticTelemetry | Relaxed |
| `mcp` | PrismaticMcp | Standard |
| `safety` | PrismaticSafety | Tight |
| `nabla` | PrismaticNabla | Standard |
| `web` | PrismaticWeb | Relaxed |
| `hawkeye` | PrismaticHawkeye | Standard |
| `perimeter` | PrismaticPerimeter | Tight |
| `compliance` | PrismaticCompliance | Standard |
| `audit` | PrismaticAudit | Standard |
| `detection` | PrismaticDetectionEngine | Standard |
| `algorithms` | PrismaticAlgorithms | Standard |
| `modalities` | PrismaticModalities | Standard |
| `monte_carlo` | PrismaticMonteCarlo | Relaxed |
| `lean` | PrismaticLean | Standard |
| `deduction` | PrismaticDeduction | Standard |
| `tracking` | PrismaticTracking | Standard |
| `crawler` | PrismaticCrawler | Standard |

### Usage Examples

```elixir
# Basic cross-domain call
{:ok, result} = PrismaticCore.Integration.call(
  :osint,
  {PrismaticOsintCore.Investigation, :run, [target, options]}
)

# With circuit breaker fallback
{:ok, result} = PrismaticCore.Integration.call(
  :bifurcation,
  {PrismaticBifurcation.Detector, :detect, [signal]},
  timeout: 60_000,
  retry: 2,
  fallback: fn -> {:ok, %{type: :unknown, confidence: 0.0}} end
)

# Check domain health before expensive operation
case PrismaticCore.Integration.domain_health(:storage) do
  {:ok, %{circuit_state: :closed}} ->
    proceed_with_storage_operation()
  {:ok, %{circuit_state: :open}} ->
    use_fallback_storage()
  _ ->
    :error
end
```

### File

`/Users/korczis/dev/prismatic-platform/apps/prismatic_core/lib/prismatic_core/integration/gateway.ex`

---

## 5. Layer 2: Enhanced Event Bus

### Purpose

Extend Phoenix.PubSub with structured envelopes, domain scoping, persistence
for replay, dead-letter handling, and cross-domain correlation IDs.

### Architecture Diagram

```
Producer App                          Consumer App
(any of 79 apps)                     (any of 79 apps)
     |                                     |
  EventBus.emit/4                    EventBus.subscribe/1
     |                                     |
  +--v-----------+                   +-----v-------+
  | Build        |                   | Phoenix     |
  | Envelope     |                   | PubSub      |
  | (id, ts,     |                   | Subscriber  |
  |  domain,     |                   +-----+-------+
  |  correlation)|                         |
  +--+-----------+                   {:integration_event, envelope}
     |                                     |
  +--v-----------+                   Handler processes envelope
  | Broadcast    |                   (if handler crashes...)
  | to topics:   |                         |
  | integration  |                   +-----v-------+
  | :domain      |                   | Dead Letter |
  | integration  |                   | Queue       |
  | :domain      |                   | (captured,  |
  | :event_type  |                   |  not lost)  |
  +--+-----------+                   +-------------+
     |
  +--v-----------+
  | Persist to   |
  | ETS Buffer   |
  | (replay-     |
  |  capable)    |
  +--+-----------+
     |
  Cleanup after TTL
```

### Envelope Schema

```elixir
%{
  id: "evt_a1b2c3d4_12345",          # Unique event ID
  version: "1.0.0",                   # Schema version (for evolution)
  domain: :bifurcation,              # Source domain
  event_type: :detection_complete,   # Event type
  payload: %{                        # Domain-specific data
    type: :hopf,
    confidence: 0.92,
    source_signal: "signal_001"
  },
  source: "PrismaticBifurcation.Detector",  # Source module
  correlation_id: "session_xyz",     # Cross-domain correlation
  timestamp: ~U[2026-01-28 12:00:00Z],
  metadata: %{                       # Additional context
    priority: :high,
    agent_id: "bifurcation-detector-1"
  }
}
```

### Topic Naming Convention

```
integration:<domain>                 -- all events from domain
integration:<domain>:<event_type>    -- specific event type

Examples:
  integration:bifurcation
  integration:bifurcation:detection_complete
  integration:osint
  integration:osint:investigation_started
  integration:agents
  integration:agents:task_completed
```

### Cross-Domain Event Flow Example

```
                    correlation_id: "inv_123"
                           |
  OSINT App               EventBus              Bifurcation App
  emit(:osint,    ------> [persist] --------->  subscribe(:osint)
  :investigation_          |                    receive envelope
   started,               [buffer]              detect bifurcation
   payload)                                     |
                                               emit(:bifurcation,
                                               :detection_complete,
                                               payload,
                                               correlation: "inv_123")
                                                |
  Agents App              EventBus              |
  subscribe(     <------- [persist] <-----------+
  :bifurcation)            |
  receive envelope        [buffer]
  assign agent task        |
  |                       Dead Letter Queue
  emit(:agents,           (if handler fails)
  :task_assigned,
  payload,
  correlation: "inv_123")
```

### File

`/Users/korczis/dev/prismatic-platform/apps/prismatic_core/lib/prismatic_core/integration/event_bus.ex`

---

## 6. Layer 3: Unified Telemetry

### Purpose

Aggregate the 598+ telemetry events from 79 apps into a single observable
surface with per-domain summaries, percentile distributions, and OTLP-ready export.

### Architecture Diagram

```
  App1        App2        App79       Gateway     EventBus
  :telemetry  :telemetry  :telemetry  :telemetry  :telemetry
  .execute()  .execute()  .execute()  .execute()  .execute()
       \          |          /            |           /
        \         |         /             |          /
  +------+--------+---------+-------------+---------+-------+
  |           UnifiedTelemetry.handle_telemetry_event        |
  |                                                          |
  |  +------------------+  +-------------------+             |
  |  | ETS Raw Buffer   |  | ETS Aggregations  |             |
  |  | (bounded,        |  | (1min, 5min, 1hr) |             |
  |  |  per-domain)     |  | (p50, p95, p99)   |             |
  |  +--------+---------+  +--------+----------+             |
  |           |                      |                        |
  |  +--------v---------------------v----------+             |
  |  | Domain Summaries                         |             |
  |  | - event_count per domain                 |             |
  |  | - unique_events per domain               |             |
  |  | - avg_latency_ms                         |             |
  |  | - error_rate                             |             |
  |  | - last_event_at                          |             |
  |  +----+--------------------+----------------+             |
  |       |                    |                              |
  +-------+--------------------+------------------------------+
          |                    |
    Phoenix.PubSub         Export API
    (live dashboards)      (OTLP / Prometheus / JSON)
```

### Known Event Prefix Mapping

| Prefix | Domain | Source Apps |
|--------|--------|------------|
| `[:prismatic]` | platform | prismatic, prismatic_core |
| `[:phoenix]` | web | prismatic_web, prismatic_hawkeye_web |
| `[:ecto]` | database | prismatic_web (Repo) |
| `[:prismatic_agents]` | agents | prismatic_agents |
| `[:prismatic_bifurcation]` | bifurcation | prismatic_bifurcation |
| `[:prismatic_storage]` | storage | prismatic_storage_* |
| `[:blackboard]` | blackboard | prismatic_blackboard |
| `[:mcp]` | mcp | prismatic_mcp |
| `[:prismatic_signals]` | signals | prismatic_signals |

### Aggregation Windows

| Window | Interval | Retention | Use Case |
|--------|----------|-----------|----------|
| Raw | N/A | 10K per domain | Debugging, drill-down |
| 1 minute | 60s | 60 buckets | Real-time dashboards |
| 5 minutes | 300s | 288 buckets (24h) | Trend analysis |
| 1 hour | 3600s | 168 buckets (7d) | Capacity planning |

### Metrics Exposed

```elixir
# Per-domain summary
%{
  domain: :bifurcation,
  event_count: 12_345,
  unique_events: 18,
  avg_latency_ms: 45.2,
  error_rate: 0.003,
  last_event_at: ~U[2026-01-28 12:00:00Z],
  recent_sample_size: 500
}

# Aggregated metric (per bucket)
%{
  event: [:prismatic, :gateway, :call_success],
  domain: :osint,
  window: :minute,
  count: 42,
  sum: 1890.5,
  min: 12.0,
  max: 230.0,
  avg: 45.0,
  p50: 38.0,
  p95: 180.0,
  p99: 220.0,
  bucket_start: 1706443200000,
  bucket_end: 1706443260000
}
```

### File

`/Users/korczis/dev/prismatic-platform/apps/prismatic_core/lib/prismatic_core/integration/unified_telemetry.ex`

---

## 7. File Structure

```
apps/prismatic_core/lib/prismatic_core/
+-- integration.ex                          # Facade module (public API)
+-- integration/
    +-- supervisor.ex                       # Supervisor (rest_for_one)
    +-- gateway.ex                          # Circuit-broken cross-domain calls
    +-- event_bus.ex                        # Persistent event sourcing
    +-- unified_telemetry.ex               # Aggregated observability

docs/architecture/
+-- STRATEGIC_CONSOLIDATION_ARCHITECTURE.md # This document
```

### What Was NOT Changed

Every existing file is untouched. Specifically:

- `apps/prismatic_web/lib/prismatic_web/endpoint.ex` -- no changes
- `apps/prismatic_web/lib/prismatic_web/router.ex` -- no changes
- `apps/prismatic_telemetry/lib/prismatic_telemetry.ex` -- no changes
- `apps/prismatic_blackboard/lib/prismatic_blackboard.ex` -- no changes
- `apps/prismatic_blackboard/lib/prismatic_blackboard/coordination.ex` -- no changes
- `apps/prismatic_blackboard/lib/prismatic_blackboard/distributed.ex` -- no changes
- `apps/prismatic_agents/lib/prismatic_agents/orchestrator.ex` -- no changes
- `apps/prismatic_signals/lib/prismatic_signals.ex` -- no changes
- All 150+ PubSub topics -- no changes
- All 598+ telemetry events -- no changes
- All HTTP routes -- no changes

---

## 8. Migration Plan

### Phase 1: Foundation (Week 1)

| Step | Action | Risk | Rollback |
|------|--------|------|----------|
| 1.1 | Add integration supervisor to `prismatic_core` application.ex | NONE | Remove child |
| 1.2 | Verify compilation (mix compile --warnings-as-errors) | NONE | Revert files |
| 1.3 | Add integration tests for Gateway, EventBus, UnifiedTelemetry | NONE | Remove tests |
| 1.4 | Deploy to staging with integration layer disabled | NONE | Config toggle |

### Phase 2: Gateway Adoption (Week 2)

| Step | Action | Risk | Rollback |
|------|--------|------|----------|
| 2.1 | Enable gateway on staging | LOW | Config toggle |
| 2.2 | Migrate 3 highest-traffic cross-domain calls to use gateway | LOW | Revert callers |
| 2.3 | Monitor circuit breaker behavior for 48 hours | LOW | Reset circuits |
| 2.4 | Migrate remaining cross-domain calls incrementally | LOW | Per-call revert |

### Phase 3: EventBus Adoption (Week 3)

| Step | Action | Risk | Rollback |
|------|--------|------|----------|
| 3.1 | Enable event bus on staging | LOW | Config toggle |
| 3.2 | Add event bus emissions alongside existing PubSub broadcasts | NONE | Remove emissions |
| 3.3 | Subscribe investigation workflows to event bus | LOW | Revert subscriptions |
| 3.4 | Validate replay and dead-letter functionality | NONE | N/A |

### Phase 4: Telemetry Unification (Week 4)

| Step | Action | Risk | Rollback |
|------|--------|------|----------|
| 4.1 | Enable unified telemetry on staging | LOW | Config toggle |
| 4.2 | Verify 598+ events are captured without duplicates | LOW | Detach handlers |
| 4.3 | Connect LiveDashboard to unified telemetry feed | NONE | Remove connection |
| 4.4 | Export to Prometheus/OTLP endpoint | LOW | Disable exporter |

### Phase 5: Production Rollout (Week 5)

| Step | Action | Risk | Rollback |
|------|--------|------|----------|
| 5.1 | Deploy to production with integration layer enabled | LOW | Config disable |
| 5.2 | Monitor for 72 hours | LOW | Circuit reset |
| 5.3 | Announce integration API to all agent teams | NONE | N/A |
| 5.4 | Document migration guide for remaining manual integrations | NONE | N/A |

### Zero-Downtime Guarantee

The integration layer is additive:
- Deployed as new modules in existing `prismatic_core` app
- Enabled via configuration flag (`enabled: true/false`)
- Does not modify any existing behavior
- Can be disabled at runtime without restart via config change + supervisor stop

---

## 9. Agent Coordination Enhancement

### Current State

393 agents coordinate through:
- `PrismaticAgents.Orchestrator` (GenServer, PubSub events)
- `PrismaticAgents.Mycelium` (capability-based routing)
- `PrismaticBlackboard.Coordination` (topic registry, consensus)
- `Prismatic.MCP.Client` (MCP tool execution)

### Integration Layer Enhancement

With the new integration layer, agents gain:

#### 9.1 Cross-Domain Task Routing via Gateway

```elixir
# Before: direct module calls (no protection)
result = PrismaticOsintCore.investigate(target, opts)

# After: circuit-protected cross-domain call
{:ok, result} = PrismaticCore.Integration.call(
  :osint,
  {PrismaticOsintCore, :investigate, [target, opts]},
  timeout: 60_000,
  retry: 2,
  fallback: fn -> {:ok, :degraded_result} end
)
```

#### 9.2 Agent-to-Agent Events via EventBus

```elixir
# Agent completes a task and notifies interested parties
PrismaticCore.Integration.emit_event(
  :agents,
  :task_completed,
  %{
    agent_id: "osint-specialist",
    task_type: :domain_analysis,
    target: "example.com",
    result_summary: %{findings: 12, confidence: 0.89}
  },
  correlation_id: investigation_id,
  source: "PrismaticAgents.Orchestrator"
)

# Bifurcation detector subscribes and auto-triggers
PrismaticCore.Integration.subscribe(:agents)
# Receives: {:integration_event, %{event_type: :task_completed, ...}}
```

#### 9.3 MCP Blackboard Integration

```elixir
# MCP tools can emit integration events for broader consumption
defmodule PrismaticMcp.Tools.Integration do
  def handle_tool_result(tool_name, result) do
    PrismaticCore.Integration.emit_event(
      :mcp,
      :tool_executed,
      %{tool: tool_name, result: result},
      source: "PrismaticMcp.Tools"
    )
  end
end
```

#### 9.4 Multi-Agent Workflow with Correlation

```elixir
defmodule MyWorkflow do
  def investigate(target) do
    correlation = "inv_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"

    # Step 1: OSINT gathering
    {:ok, osint} = PrismaticCore.Integration.call(
      :osint,
      {PrismaticOsintCore, :gather, [target]},
      timeout: 120_000
    )

    PrismaticCore.Integration.emit_event(
      :osint, :gathering_complete, osint,
      correlation_id: correlation
    )

    # Step 2: Bifurcation analysis
    {:ok, bifurcation} = PrismaticCore.Integration.call(
      :bifurcation,
      {PrismaticBifurcation, :analyze, [osint.signals]}
    )

    PrismaticCore.Integration.emit_event(
      :bifurcation, :analysis_complete, bifurcation,
      correlation_id: correlation
    )

    # Step 3: Replay entire investigation by correlation
    events = PrismaticCore.Integration.replay(:osint, since: 300_000)
             ++ PrismaticCore.Integration.replay(:bifurcation, since: 300_000)

    investigation_events =
      Enum.filter(events, & &1.correlation_id == correlation)

    {:ok, %{osint: osint, bifurcation: bifurcation, events: investigation_events}}
  end
end
```

---

## 10. Performance Optimization Opportunities

### 10.1 Gateway Call Overhead

| Path | Latency | Notes |
|------|---------|-------|
| Direct apply/3 | 0 | Baseline |
| Gateway.call/3 (happy path) | ~0.1ms | GenServer.call + Task.async |
| Gateway.call/3 (circuit open) | ~0.01ms | Instant rejection |
| Gateway.call/3 (timeout) | configurable | Task.yield timeout |

**Optimization**: For ultra-hot paths (>10K calls/sec), bypass the gateway
and use direct apply/3. The gateway is designed for cross-domain coordination
calls, not intra-module hot loops.

### 10.2 EventBus Throughput

| Operation | Throughput | Notes |
|-----------|-----------|-------|
| emit/4 | >50K events/sec | PubSub broadcast + ETS insert |
| subscribe/1 | Instant | Phoenix.PubSub.subscribe |
| replay/2 | ~10K events/sec | ETS scan + filter |

**Optimization**: The ETS replay buffer uses `:ordered_set` for timestamp-
ordered iteration. For very high volume domains, configure smaller
`buffer_size` to keep scans fast.

### 10.3 Telemetry Collection

| Operation | Overhead | Notes |
|-----------|----------|-------|
| Handler callback | ~0.01ms | GenServer.cast (non-blocking) |
| Aggregation (1min) | ~5ms | Background, does not block handlers |
| Export | ~10ms | On-demand, JSON serialization |

**Optimization**: The handler uses `GenServer.cast` so it never blocks the
caller. Aggregation runs on a 60-second timer in the background.

### 10.4 Memory Budget

| Component | Est. Memory | Configuration |
|-----------|-------------|---------------|
| Gateway state | ~50KB | 23 domains * ~2KB each |
| EventBus buffer | ~100MB max | 10K events * ~10KB avg * domains |
| Dead letter queue | ~10MB max | 1K entries * ~10KB avg |
| Telemetry raw buffer | ~100MB max | 10K per domain * domains * ~500B |
| Telemetry aggregations | ~5MB | 1K aggregation buckets * ~5KB |

Total worst-case: ~215MB (configurable downward via buffer_size parameters)

---

## 11. Deployment Strategy

### Prerequisites

- Elixir 1.19+ (already in use)
- Phoenix.PubSub (already in use: Prismatic.PubSub)
- :telemetry library (already in use)
- No new external dependencies

### Configuration

```elixir
# config/config.exs
config :prismatic_core, PrismaticCore.Integration.Supervisor,
  enabled: true

config :prismatic_core, PrismaticCore.Integration.Gateway,
  circuit_breaker: %{
    failure_threshold: 5,
    recovery_timeout_ms: 30_000,
    half_open_max_calls: 3
  },
  default_timeout_ms: 15_000,
  health_check_interval_ms: 10_000

config :prismatic_core, PrismaticCore.Integration.EventBus,
  pubsub: Prismatic.PubSub,
  persistence: :ets,
  buffer_size: 10_000,
  buffer_ttl_ms: 3_600_000,
  dead_letter_max: 1_000

config :prismatic_core, PrismaticCore.Integration.UnifiedTelemetry,
  attach_patterns: :auto,
  max_metrics_per_domain: 10_000,
  export_interval_ms: 10_000,
  pubsub_topic: "telemetry:unified"
```

### Staging Validation Checklist

- [ ] `mix compile --warnings-as-errors --force` passes
- [ ] `mix credo --strict` passes
- [ ] Integration supervisor starts without errors
- [ ] Gateway.call/3 works for 3+ domains
- [ ] EventBus.emit/4 delivers to subscribers
- [ ] EventBus.replay/2 returns buffered events
- [ ] UnifiedTelemetry captures :telemetry events
- [ ] UnifiedTelemetry.export/0 returns valid data
- [ ] No increase in memory > 50MB over baseline
- [ ] No increase in p99 latency for existing operations
- [ ] All 3,377 existing tests still pass

### Production Monitoring

After deployment, monitor:

1. **Circuit breaker state** -- `PrismaticCore.Integration.health().open_circuits`
2. **Event bus buffer** -- `PrismaticCore.Integration.event_bus_metrics().buffer_utilization`
3. **Dead letter growth** -- `PrismaticCore.Integration.event_bus_metrics().dead_letter_count`
4. **Telemetry capture rate** -- `PrismaticCore.Integration.telemetry_summary().total_events`
5. **Memory usage** -- `:erlang.memory(:total)` before and after

---

*Document version 1.0.0 | Generated for Prismatic Platform strategic consolidation*
*79 apps | 393 agents | 598+ telemetry patterns | Zero breaking changes*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
