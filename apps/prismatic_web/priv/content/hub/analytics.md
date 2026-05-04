+++
title = "Analytics Dashboard Hub"
description = "Real-time business intelligence and operational telemetry — Chart.js visualizations, BEAM scheduler metrics, agent throughput, OSINT query distribution, and threshold-based health monitoring."
weight = 10
redirect_url = "/dashboard"

[extra]
category = "platform-redirect"
tags = ["analytics", "dashboard", "bi", "metrics", "chartjs", "telemetry", "observability", "real-time"]
platform_path = "/dashboard"
static_equivalent = "/technologies/"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-05-04"
keywords = ["Analytics", "Dashboard", "Real-time", "Chart.js", "Phoenix LiveView", "Telemetry", "OTP", "BEAM", "scheduler utilization", "p99 latency", "Prismatic Platform"]
quality_score = 90
see_also = ["technologies/_index", "agents/_index", "capabilities/_index", "hub/_index"]
glossary_terms = ["telemetry", "observability", "p99", "p95", "scheduler", "ets", "genserver-mailbox", "broadway", "real-time-systems"]
image = "/images/sections/hub.png"
image_alt = "Analytics Dashboard Hub - Real-time BI and observability"

[taxonomies]
categories = ["platform"]
tags = ["analytics", "dashboard", "telemetry", "real-time"]
+++

# Analytics Dashboard Hub

The **Analytics Dashboard** is the real-time observability surface for the Prismatic Platform. It joins three independent metric streams into a single LiveView: BEAM-level runtime telemetry (the Erlang virtual machine the platform runs on), application-level operational metrics (agent throughput, OSINT query rates, investigation case volume), and business-level KPIs (operations per second, capacity utilization, SLA compliance).

Charts are rendered with Chart.js, fed by Phoenix LiveView pushes from the platform's `:telemetry`-instrumented internal events. Updates arrive over WebSockets within milliseconds of the event; there is no polling cadence and no fixed refresh window. Operators who need to debug a latency regression, trace a throughput drop, or capacity-plan can watch the system breathe in real time.

## 🚀 Interactive Dashboard

**[→ Access Analytics Dashboard](#platform-access)**

- **Real-time BI metrics** — operations per second, latency percentiles (p50/p95/p99), throughput, queue depth
- **Chart.js visualizations** — interactive charts with live data streaming, drill-down on any data point
- **System health overview** — CPU, memory, storage, network, scheduler utilization
- **Performance analytics** — response times, error rates, capacity utilization, regression detection
- **Per-adapter monitoring** — individual OSINT adapter health, rate-limit headroom, circuit-breaker state
- **Threshold alerts** — visual highlighting when error rate / latency / mailbox depth crosses configured thresholds
- **Comparison mode** — overlay current window against the same window a day / week / month ago

## 📊 What's Tracked

### Operations Metrics

The platform's request-processing path is instrumented at every supervisor boundary, so the dashboard can show throughput at any layer.

- **Throughput** — operations per second across all adapters / agents / endpoints. Rolling 1-minute, 5-minute, and 1-hour windows.
- **Latency distribution** — p50, p95, p99, p99.9 with histogram drill-down. Per-adapter and per-command breakouts.
- **Error rate** — success/failure ratio with error-class taxonomy (timeout, rate-limit-exceeded, schema-mismatch, network, auth-failure, business-logic).
- **Queue depth** — Broadway pipeline backlogs, GenServer mailbox sizes, ETS table cardinality. Sustained queue growth triggers a yellow alert; queue saturation triggers red.

### System Health (BEAM-level)

The BEAM virtual machine exposes its own metrics that no application-level instrumentation can match. The dashboard surfaces:

- **Scheduler utilization** — per-scheduler busy-time. Asymmetric utilization (one scheduler at 100%, others at 5%) usually means a hot GenServer that needs partitioning.
- **Process count** — total live processes. Sudden growth often indicates a leak in worker spawning or untrapped exits.
- **Memory** — total / processes / atom / binary / code / ETS. Binary growth is the classic leak indicator (large binaries pinned by long-lived processes).
- **Garbage collection** — minor / major collection counts and aggregate pause time. Long major-GC pauses correlate with latency spikes.
- **Reductions** — work done per unit time, the BEAM's native progress metric. Reduction-rate drops without throughput drop indicate a blocking-I/O issue.

### Database Performance

- **Query times** — per-query p50/p95/p99 with the slowest 10 queries surfaced
- **Connection pool** — checkout-wait time, in-flight queries, pool saturation events
- **Cache hit ratios** — Ecto query cache, ETS-backed read-through caches, OSINT result cache
- **Replication lag** — primary-to-replica delay (when read replicas are deployed)

### External Dependencies

- **Third-party service health** — uptime and response time for every OSINT source, court records API, payment gateway
- **Rate-limit headroom** — current window usage vs source-imposed cap; warns when headroom drops below 20%
- **Circuit-breaker state** — closed (healthy), half-open (probing), open (failing); recovery attempts logged

### Business Intelligence

- **Investigation case volume** — open / in-progress / closed cases per time window
- **OSINT query mix** — distribution of dispatches across adapters (which sources are most-used)
- **Agent hours consumed** — per-agent and per-domain wall-clock time
- **Capacity planning** — projected resource utilization at current growth rates
- **Cost analysis** — external API spend, infrastructure cost per investigation, cost per agent-hour

## 🔄 Hub vs Static Documentation

| Hub | Static Documentation |
|-----|---------------------|
| **Live data streaming** (sub-second) | **Architecture guides** (Elixir/OTP/Phoenix patterns) |
| **Real-time charts** (Chart.js) | **Technology stack docs** (48 technology entries) |
| **Drill-down analysis** | **Reference materials** (configuration, tuning) |
| **Threshold-driven alerts** | **Observability methodology** |
| **Per-adapter / per-agent breakouts** | **Static metric definitions** |

Use the Hub when something looks wrong — latency spike, error-rate jump, missing adapter, capacity concern. Use the **[static technology documentation](@/technologies/_index.md)** when designing your own observability stack or learning how this platform builds on Elixir's `:telemetry` and Phoenix LiveView for real-time UX.

## Workflow: Diagnosing a Latency Regression

1. Open the Analytics Dashboard: `{platform}/dashboard`
2. Spot the regression on the p99 latency chart (rolling 1-hour window)
3. Click into the affected timeframe — the dashboard zooms to that interval and overlays request count, error rate, and scheduler utilization
4. Drill from aggregate p99 → per-adapter p99 → identify the source contributing the worst tail latency
5. Cross-reference with the per-adapter rate-limit panel (is the source rate-limiting us?), circuit-breaker panel (was it open during the regression?), and external dependency health panel (is the source itself slow?)
6. Confirm the root cause; fix lives either in adapter code (rate-limit handling, retry strategy) or in the source's external behaviour
7. Watch the dashboard until the regression clears

## 🚀 Platform Access {#platform-access}

The interactive Analytics Dashboard runs at `/dashboard` on your configured Prismatic Platform deployment. See **[Hub overview](@/hub/_index.md)** for environment setup and authentication.

Need static reference instead? Visit **[Technology Stack](@/technologies/_index.md)** for architecture, or **[Hub Overview](@/hub/_index.md)** for the broader platform map.

---

**See also**: **[Hub Overview](@/hub/_index.md)** · **[Technology Stack](@/technologies/_index.md)** · **[Agent Hub](@/hub/agents.md)** · **[OSINT Hub](@/hub/osint.md)**
