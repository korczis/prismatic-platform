---
name: telemetry-ops
description: Work with the platform's :telemetry events, Phoenix LiveDashboard metrics, and observability modules (alerting, anomaly detection, crash-loop detection). Use when adding instrumentation to a module or investigating a metrics/dashboard gap.
argument-hint: [events | dashboard | instrument <module>]
---

# /telemetry-ops — Telemetry & Observability

Manage `:telemetry` events, metrics collection, and observability across the platform.
Metrics are defined in `apps/prismatic_web/lib/prismatic_web/telemetry.ex`; the
`prismatic_telemetry` app (`apps/prismatic_telemetry/`) layers alerting, anomaly
detection, and crash-loop detection on top.

## Standard event pattern

```elixir
:telemetry.execute(
  [:prismatic, :perimeter, :scan],
  %{duration: duration, count: count},
  %{domain: domain, scan_type: type}
)
```

## Real metrics already wired (`PrismaticWeb.Telemetry`)

| Metric | Type | Notes |
|--------|------|-------|
| `phoenix.endpoint.stop.duration` | summary | request duration |
| `phoenix.router_dispatch.stop.duration` | summary | per-route dispatch time |
| `phoenix.socket_connected.duration` | summary | LiveView socket connect |
| `prismatic.repo.query.total_time` / `.query_time` / `.queue_time` | summary | Ecto query timing breakdown |
| `vm.memory.total` | summary | BEAM memory, byte->kilobyte |
| `vm.total_run_queue_lengths.total/.cpu/.io` | summary | scheduler load |
| `ops.operations.created.total` / `.updated.total` / `.deleted.total` | counter | ops-domain activity |
| `ops.executions.started.total` / `.completed.total` / `.failed.total` | counter | playbook execution outcomes |
| `ops.execution.duration` | summary (ms) | playbook execution time |
| `ops.operations.by_taxonomy` | distribution | buckets `[1,5,10,25,50,100]` |

Full list: `apps/prismatic_web/lib/prismatic_web/telemetry.ex`, `metrics/0`.

## Adding instrumentation to a module

1. Emit the event at the call site with `:telemetry.execute/3` (pattern above) —
   namespace as `[:prismatic, :<domain>, :<action>]`.
2. Register a `summary/counter/distribution` for it in `PrismaticWeb.Telemetry.metrics/0`
   if it should show up on the dashboard.
3. If it needs alerting or anomaly detection rather than just a dashboard number, wire
   it through `apps/prismatic_telemetry/lib/prismatic_telemetry/alert_manager.ex` or
   `anomaly_detector.ex` instead of hand-rolling a threshold check.

## Attaching a handler directly

```elixir
:telemetry.attach(
  "prismatic-perf-monitor",
  [:prismatic, :web, :request, :stop],
  &PrismaticTelemetry.handle_event/4,
  %{threshold: 250}
)
```

## Dashboard

Phoenix LiveDashboard is mounted at `/dashboard` (dev-only by default;
`import Phoenix.LiveDashboard.Router` + `live_dashboard("/dashboard", metrics: PrismaticWeb.Telemetry)`
in the router):

- Request metrics, VM info (memory/CPU/processes), ETS table info, socket info.

`prismatic_telemetry` also ships its own `DashboardLive`
(`apps/prismatic_telemetry/lib/prismatic_telemetry/dashboard_live.ex`) for
platform-level observability beyond LiveDashboard's per-request view.

## Performance SLA thresholds (repository invariant)

| Metric | Warning | Critical |
|--------|---------|----------|
| Page load | > 188ms (75% of budget) | > 250ms |
| DB query | > 75ms | > 100ms |
| Memory | > 80% | > 90% |
| Error rate | > 1% | > 5% |

## Key paths

- Phoenix telemetry/metrics: `apps/prismatic_web/lib/prismatic_web/telemetry.ex`
- Observability app: `apps/prismatic_telemetry/` (alert_manager, anomaly_detector,
  crash_loop_detector, error_tracker, event_aggregator, prometheus_reporter)
- Config: `config/config.exs` (telemetry section)

## Rules

- Namespace new events `[:prismatic, :<domain>, :<action>]` — don't invent a
  different top-level prefix.
- Register a metric before assuming it's visible on the dashboard; emitting an event
  alone does not chart it.
- Route alerting/anomaly logic through `prismatic_telemetry`'s existing modules rather
  than duplicating threshold logic per-caller.
