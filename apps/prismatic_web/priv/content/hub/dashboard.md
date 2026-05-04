+++
title = "Analytics Dashboard"
description = "Direct entry to the platform Analytics Dashboard at /dashboard — real-time Chart.js metrics, BEAM telemetry, and operational KPIs. See Analytics Hub for full feature catalog."
weight = 11
redirect_url = "/dashboard"

[extra]
category = "platform-redirect"
tags = ["dashboard", "analytics", "real-time", "chartjs", "telemetry", "kpi"]
platform_path = "/dashboard"
redirect_from = ["analytics/dashboard"]
author = "Tomas Korcak (korczis)"
reading_time = "3 min"
date_created = "2026-02-23"
date_modified = "2026-05-04"
keywords = ["Analytics", "Dashboard", "Real-time", "Chart.js", "BEAM telemetry", "p99 latency", "throughput", "Prismatic Platform"]
quality_score = 80
see_also = ["hub/analytics", "hub/_index", "technologies/_index", "agents/_index"]
glossary_terms = ["telemetry", "p99", "p95", "real-time-systems", "phoenix-liveview", "chartjs"]
image = "/images/sections/hub.png"
image_alt = "Analytics Dashboard - Direct platform entry"

[taxonomies]
categories = ["platform"]
tags = ["dashboard", "analytics", "real-time"]
+++

# Analytics Dashboard — Direct Entry

This page is the canonical entry point for the platform's **Analytics Dashboard** at `/dashboard`. For the full feature catalog, drill-down workflows, and BEAM-level telemetry breakdown, see **[Analytics Dashboard Hub](@/hub/analytics.md)**.

## Direct Access

**[→ Open Dashboard](#platform-access)** — `{platform}/dashboard`

The Dashboard provides at-a-glance operational visibility:

- **Live BI metrics** with rolling 1-minute, 5-minute, and 1-hour windows
- **System health** (CPU, memory, scheduler utilization, process count)
- **Throughput and latency** (operations per second, p50/p95/p99 distribution)
- **Error rate** with error-class taxonomy (timeout, rate-limit, schema, auth, business-logic)
- **Per-adapter health** for all 123+ OSINT sources
- **Per-agent telemetry** for all 552 supervised agents

All charts are rendered with Chart.js and updated via Phoenix LiveView WebSocket pushes. There is no polling cadence — the UI reflects platform reality at the moment of observation.

## When to Use Each Surface

The Hub provides three related-but-distinct dashboards. They share the same underlying telemetry but optimize for different operator tasks:

| Surface | Path | Optimized For |
|---------|------|---------------|
| **[Analytics Dashboard](#platform-access)** | `/dashboard` | At-a-glance operational health |
| **[Analytics Hub](@/hub/analytics.md)** | `/hub/analytics` | Drill-down BI and capacity planning |
| **[Agent Registry](@/hub/agents.md)** | `/hub/agents` | Per-agent state and command dispatch |
| **[OSINT Toolbox](@/hub/osint.md)** | `/hub/osint/toolbox` | Per-source query dispatch |

## Dashboard Components (Quick Reference)

### Real-Time Monitoring Panel

- Live system health metrics (CPU / memory / scheduler / process count)
- Performance indicators with Chart.js (latency p50/p95/p99 + throughput)
- Resource utilization tracking (BEAM-level: scheduler utilization, ETS sizes, binary memory)
- Error rate with success/failure ratio and error-class breakdown

### Business Intelligence Panel

- Operations analytics (per-domain throughput, per-agent hours, per-investigation case load)
- Usage pattern analysis (peak hours, adapter mix, command-frequency distribution)
- Capacity planning metrics (projected utilization at current growth, headroom alerts)
- Performance benchmarking (this-window vs last-window vs same-window-previous-period)

### Interactive Visualizations

- Dynamic Chart.js components with click-to-drill-down behavior
- Drill-down data exploration (any chart point opens an underlying detail view)
- Historical trend analysis (rolling windows: 1m, 5m, 1h, 1d, 7d)
- Customizable metric displays (operator-saved layouts persist per-user)

## 🚀 Platform Access {#platform-access}

The Dashboard is available on the Prismatic Platform at `/dashboard`. Access requires authentication and configured platform endpoint — see **[Hub Overview](@/hub/_index.md)** for setup and authentication notes.

Authentication is handled by the platform's session store; once you authenticate to any Hub surface, the Dashboard is accessible without re-authentication. Per-user authorization controls which BI panels are visible (some financial / cost panels are admin-only).

## Threshold-Driven Visual State

The Dashboard does not just display numbers — it changes color and surfaces actionable hints when telemetry crosses operator-defined thresholds. The default color semantics:

- **Green** (nominal) — error rate < 0.1%, p99 latency within historical normal, queue depth < 50% of saturation
- **Yellow** (degraded) — error rate 0.1%–1%, p99 latency 1.5×–2× normal, queue depth 50%–80% of saturation. Visual hints suggest investigation but no action is forced.
- **Red** (alert) — error rate > 1%, p99 latency > 2× normal, queue depth > 80% saturation, or any circuit breaker in `:open` state. The affected panel jumps to the top of the dashboard with a one-line root-cause hint pulled from the `OrchestrationHealth` pattern tracker.

Thresholds are configurable per deployment via the platform's runtime configuration; there is no hardcoded SLA assumption in the dashboard itself.

## Comparison Mode

Every chart supports comparison mode: overlay the current rolling window against the same window 1 hour / 1 day / 7 days / 30 days ago. Comparison mode is essential for catching slow regressions — a 5% latency creep day-over-day is invisible on a single-window chart but obvious on a 7-day overlay. Comparisons preserve the original chart's drill-down behaviour, so an operator can click into a divergent segment and see what changed.

## Reference & Static Documentation

For static reference material:

- **[Technology Stack](@/technologies/_index.md)** — Elixir / OTP / Phoenix / Chart.js architecture
- **[Capabilities](@/capabilities/_index.md)** — what the platform can do at the capability level
- **[Hub Overview](@/hub/_index.md)** — full Hub map and navigation
- **[Glossary](@/glossary/_index.md)** — definitions for telemetry, p99, scheduler, ETS, etc.

For deeper analytics workflows (drill-down, threshold-alert configuration, capacity planning), see the dedicated **[Analytics Hub](@/hub/analytics.md)** page — it is the comprehensive feature reference for the dashboard surface.

---

**See also**: **[Analytics Hub](@/hub/analytics.md)** · **[Hub Overview](@/hub/_index.md)** · **[Technology Stack](@/technologies/_index.md)** · **[Agent Hub](@/hub/agents.md)**
