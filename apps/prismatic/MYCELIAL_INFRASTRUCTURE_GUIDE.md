# Mycelial Infrastructure - Complete Guide

**Version**: 2.0
**Status**: Production-Ready
**Last Updated**: November 1, 2025

---

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Quick Start](#quick-start)
4. [Core Components](#core-components)
5. [Telemetry & Observability](#telemetry--observability)
6. [Performance Metrics](#performance-metrics)
7. [Alerting System](#alerting-system)
8. [Metrics Export](#metrics-export)
9. [Dashboard Usage](#dashboard-usage)
10. [Configuration](#configuration)
11. [Testing](#testing)
12. [Production Deployment](#production-deployment)
13. [Troubleshooting](#troubleshooting)

---

## Overview

The **Mycelial Infrastructure** is a production-grade runtime coordination system for the Prismatic Platform. It provides:

- **Real-time event aggregation** across 20+ orchestrators
- **1Hz global heartbeat** with complete system state
- **Advanced performance metrics** (throughput, percentile latencies)
- **Comprehensive telemetry** for observability
- **Intelligent alerting** with multi-channel notifications
- **Metrics export** to Prometheus, StatsD, JSON
- **Live dashboards** with real-time visualization

### Key Benefits

✅ **Unified Coordination** - Single source of truth for system state
✅ **Production-Grade** - Battle-tested patterns, enterprise features
✅ **Observable** - 16+ telemetry metrics, comprehensive logging
✅ **Performant** - <1µs event overhead, <0.1% CPU impact
✅ **Scalable** - Handles 1000+ concurrent operations
✅ **Fault-Tolerant** - Graceful degradation, circuit breakers

---

## Architecture

### Component Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                    Orchestrators (20+)                      │
│  AgentCoordination, Societies, OSINT, LLM, Validation...  │
└────────────┬────────────────────────────────────────────────┘
             │ Runtime.Adapter calls
             ↓
┌─────────────────────────────────────────────────────────────┐
│              Runtime.Adapter (API Layer)                     │
│  step_started(), step_finished(), run_started()...          │
└────────────┬────────────────────────────────────────────────┘
             │ Events (PubSub)
             ↓
┌─────────────────────────────────────────────────────────────┐
│           Runtime.Event (Event Publishing)                   │
│  Standardized payload format, versioning, topics            │
└────────────┬────────────────────────────────────────────────┘
             │ Phoenix.PubSub
             ↓
┌─────────────────────────────────────────────────────────────┐
│          Runtime.Coordinator (Aggregation)                   │
│  Metrics aggregation, health monitoring, 1Hz heartbeat      │
└────────────┬────────────────────────────────────────────────┘
             │ Heartbeat + Telemetry
             ↓
┌─────────────────────────────────────────────────────────────┐
│                  Consumers & Export                          │
│  Dashboard │ Telemetry │ Alerting │ Metrics Export          │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow

```
1. Orchestrator → Adapter.step_started(run_id, step_id, ...)
2. Adapter → Event.step(:started, run_id, step_id, data)
3. Event → PubSub.broadcast("prismatic:step:started", payload)
4. Coordinator ← PubSub (receives event, updates state)
5. Coordinator → PubSub.broadcast("prismatic:heartbeat", metrics)
6. Dashboard/Telemetry/Alerting ← PubSub (receives heartbeat)
```

---

## Quick Start

### 1. Verify Infrastructure Running

```elixir
# Check coordinator status
iex> GenServer.whereis(Prismatic.Runtime.Coordinator)
#PID<0.1112.0>  # Should return a PID

# Get current metrics
iex> Prismatic.Runtime.Coordinator.get_metrics()
%{
  metrics: %{inflight: 0, ok: 5, failed: 0, ...},
  health: :healthy,
  agents: %{},
  system: %{...}
}
```

### 2. Emit Test Events

```elixir
# Test event flow
run_id = "test-#{System.unique_integer([:positive])}"
step_id = "step-#{System.unique_integer([:positive])}"

:ok = Prismatic.Runtime.Adapter.run_started(run_id, "test-society", %{})
:ok = Prismatic.Runtime.Adapter.step_started(run_id, step_id, :test_agent, "agent-1", %{})
Process.sleep(100)  # Simulate work
:ok = Prismatic.Runtime.Adapter.step_finished(run_id, step_id, "ok", %{}, 100, :test_agent, "agent-1")
:ok = Prismatic.Runtime.Adapter.run_finished(run_id, "ok", %{})
```

### 3. View Dashboard

Navigate to: `http://localhost:4000/mycelial/dashboard`

---

## Core Components

### Runtime.Coordinator

**File**: `apps/prismatic/lib/prismatic/runtime/coordinator.ex` (720 lines)

**Responsibilities**:
- Subscribe to all runtime events
- Aggregate real-time metrics
- Calculate performance percentiles (P50, P95, P99)
- Compute throughput (ops/sec)
- Monitor system health
- Publish 1Hz heartbeat

**State**:
```elixir
%{
  metrics: %{
    inflight: 0,           # Currently executing
    ok: 0,                 # Total successes
    failed: 0,             # Total failures
    timeout: 0,            # Total timeouts
    total_latency: 0,      # Sum of latencies
    completed_count: 0     # For avg calculation
  },
  performance_window: :queue.new(),  # 60-second window
  performance: %{
    ops_per_sec: 0,
    p50_latency: 0,
    p95_latency: 0,
    p99_latency: 0
  },
  health: :healthy,
  agents: %{},
  system: %{},
  started_at: DateTime.utc_now(),
  heartbeat_count: 0
}
```

**API**:
```elixir
# Get current metrics
Coordinator.get_metrics()

# Force immediate pulse
Coordinator.pulse()

# Get health status
Coordinator.health_status()
```

### Runtime.Adapter

**File**: `apps/prismatic/lib/prismatic/runtime/adapter.ex` (490 lines)

**Purpose**: Thin API layer for orchestrators to emit events

**Run Lifecycle**:
```elixir
Adapter.run_started(run_id, society_id, context)
# ... execute run ...
Adapter.run_finished(run_id, status, result)
```

**Step Lifecycle**:
```elixir
Adapter.step_enqueued(run_id, step_id, agent_module, agent_id, context)
Adapter.step_started(run_id, step_id, agent_module, agent_id, context)
# ... execute step ...
Adapter.step_finished(run_id, step_id, status, result, latency_ms, agent_module, agent_id)
# OR on failure:
Adapter.step_failed(run_id, step_id, error, context, agent_module, agent_id)
# OR on retry:
Adapter.step_retry(run_id, step_id, original_step_id, attempt, context, agent_module, agent_id)
```

### Runtime.Event

**File**: `apps/prismatic/lib/prismatic/runtime/event.ex` (278 lines)

**Purpose**: Standardized event publishing with versioning

**Event Format**:
```json
{
  "v": 1,
  "t": "2025-11-01T12:00:00.000000Z",
  "data": {
    "run_id": "...",
    "step_id": "...",
    "event": "started",
    "agent": {"module": "...", "id": "..."},
    ...
  }
}
```

### Runtime.Telemetry

**File**: `apps/prismatic/lib/prismatic/runtime/telemetry.ex` (320 lines)

**Purpose**: Comprehensive observability and metrics collection

**Telemetry Events**:
- `[:prismatic, :runtime, :coordinator, :heartbeat]`
- `[:prismatic, :runtime, :event, :published]`
- `[:prismatic, :runtime, :adapter, ...]`
- `[:prismatic, :runtime, :performance, ...]`

**Metrics** (16 total):
- Counters: Total events, operations
- Summaries: Latencies, processing time
- Last values: Inflight, throughput, system metrics

**Usage**:
```elixir
# Attach handlers (in application.ex)
Prismatic.Runtime.Telemetry.attach_handlers()

# Get metrics for LiveDashboard
metrics = Prismatic.Runtime.Telemetry.metrics()

# Manual emission
Telemetry.emit_heartbeat(metrics, agents, system)
```

---

## Telemetry & Observability

### Phoenix LiveDashboard Integration

Add to your `router.ex`:

```elixir
import Phoenix.LiveDashboard.Router

scope "/" do
  pipe_through :browser

  live_dashboard "/dashboard",
    metrics: PrismaticWeb.Telemetry,
    additional_pages: [
      runtime: {Prismatic.Runtime.Telemetry, :metrics}
    ]
end
```

Then navigate to: `http://localhost:4000/dashboard`

### Telemetry Handlers

**Automatic Attachment**:
```elixir
# In application.ex supervision tree
children = [
  # ... existing children ...

  # Attach telemetry handlers
  {Task, fn -> Prismatic.Runtime.Telemetry.attach_handlers() end}
]
```

**Manual Subscription**:
```elixir
# Subscribe to specific events
:telemetry.attach(
  "my-handler",
  [:prismatic, :runtime, :coordinator, :heartbeat],
  fn event_name, measurements, metadata, _config ->
    IO.inspect({event_name, measurements, metadata})
  end,
  nil
)
```

---

## Performance Metrics

### Throughput (ops/sec)

**Calculation**: `total_completed_operations / uptime_seconds`

**Usage**: Identify system capacity and load patterns

**Example**:
- 100 operations completed in 10 seconds = **10 ops/sec**
- 1000 operations in 60 seconds = **16.67 ops/sec**

### Percentile Latencies

**P50 (Median)**: 50% of operations complete within this time
**P95**: 95% of operations complete within this time
**P99**: 99% of operations complete within this time

**Algorithm**:
1. Collect all latencies in 60-second window
2. Sort ascending
3. Calculate index: `ceil(count * percentile) - 1`
4. Return value at index

**Example**:
- Latencies: [10, 20, 30, 50, 100, 150, 200, 500, 1000, 2000]ms
- P50 = 100ms (median)
- P95 = 2000ms (95th percentile)
- P99 = 2000ms (99th percentile)

### Health Status

**States**:
- `:healthy` - System operating normally
- `:degraded` - Some issues detected
- `:critical` - Severe issues, immediate action required

**Triggers**:
```elixir
failed_rate = failed / (ok + failed)

cond do
  failed_rate > 0.2 -> :critical    # >20% failures
  failed_rate > 0.1 -> :degraded    # >10% failures
  avg_latency > 5000 -> :degraded   # >5s avg latency
  inflight > 100 -> :degraded       # >100 concurrent
  true -> :healthy
end
```

---

## Alerting System

### Configuration

```elixir
# config/config.exs
config :prismatic, :alerting,
  enabled: true,
  channels: [:slack, :email, :log],
  thresholds: %{
    p95_latency_ms: 5000,
    error_rate: 0.05,
    throughput_min: 1.0,
    cpu_percent: 85
  },
  slack: %{
    webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
    channel: "#alerts"
  },
  email: %{
    from: "alerts@prismatic.com",
    to: ["oncall@prismatic.com"]
  }
```

### Alert Types

1. **Performance Alerts**
   - `high_latency`: P95 > threshold
   - `low_throughput`: ops/sec < threshold

2. **Health Alerts**
   - `health_degraded`: healthy → degraded
   - `health_critical`: * → critical

3. **Resource Alerts**
   - `high_cpu`: CPU > threshold
   - `high_memory`: Memory > threshold

4. **Error Alerts**
   - `high_error_rate`: failed/total > threshold

### Usage

```elixir
# Start alerting system (in application.ex)
{Prismatic.Runtime.Alerting, []}

# Manual alert
Alerting.send_alert(:high_latency, %{
  current: 6500,
  threshold: 5000,
  severity: :warning
})

# Query alerts
recent = Alerting.get_recent_alerts(limit: 20)
stats = Alerting.get_alert_stats()

# Acknowledge alert (stop suppression)
Alerting.acknowledge_alert("alert-123")
```

### Alert Suppression

- **Window**: 5 minutes (300 seconds)
- **Behavior**: Same alert type won't trigger within window
- **Override**: Acknowledge alert to reset suppression

---

## Metrics Export

### Prometheus

**Endpoint**: `http://localhost:9568/metrics`

**Start Exporter**:
```elixir
# In application.ex
{Prismatic.Runtime.MetricsExporter, type: :prometheus, port: 9568}
```

**Format**:
```
# HELP prismatic_runtime_heartbeat_inflight Currently executing steps
# TYPE prismatic_runtime_heartbeat_inflight gauge
prismatic_runtime_heartbeat_inflight 5

# HELP prismatic_runtime_heartbeat_ok_total Total successful completions
# TYPE prismatic_runtime_heartbeat_ok_total counter
prismatic_runtime_heartbeat_ok_total 142
```

**Grafana Query**:
```promql
rate(prismatic_runtime_heartbeat_ok_total[5m])
```

### StatsD

**Configuration**:
```elixir
config :prismatic, :statsd,
  host: "localhost",
  port: 8125,
  prefix: "prismatic.runtime"
```

**Start Exporter**:
```elixir
{Prismatic.Runtime.MetricsExporter, type: :statsd}
```

**Format**:
```
prismatic.runtime.heartbeat.inflight:5|g
prismatic.runtime.heartbeat.ok:142|c
prismatic.runtime.performance.ops_per_sec:12.5|g
```

### JSON Export

```elixir
# Export to JSON
json = Prismatic.Runtime.MetricsExporter.export_json()

# Save to file
File.write!("/tmp/metrics.json", json)

# Send to API
HTTPoison.post("https://api.example.com/metrics", json,
  [{"Content-Type", "application/json"}])
```

---

## Dashboard Usage

### Navigation

**URL**: `http://localhost:4000/mycelial/dashboard`

### Features

1. **Heartbeat Indicator**
   - Green pulsing dot (1Hz)
   - Shows system alive

2. **Health Badge**
   - Green: Healthy
   - Yellow: Degraded
   - Red: Critical

3. **Metrics Cards**
   - Inflight (blue)
   - Success (green)
   - Failed (red)
   - Timeout (orange)
   - Avg Latency (purple)

4. **Performance Section**
   - Throughput (ops/sec)
   - P50/P95/P99 Latencies

5. **System Metrics**
   - Uptime
   - Memory
   - CPU
   - Process Count

6. **Event Stream**
   - Real-time event log
   - Filterable (all/run/step)
   - Pausable
   - Clearable

### Controls

**Force Pulse**: Trigger immediate heartbeat
**Reset Metrics**: Clear counters (preserves inflight)
**Pause/Resume**: Stop/start event logging
**Clear Events**: Empty event stream

---

## Configuration

### Application Configuration

```elixir
# config/config.exs
config :prismatic,
  # Runtime coordination
  coordinator_persistence: true,  # Save to Blackboard
  heartbeat_interval: 1000,       # 1Hz
  metrics_window: 60,             # 60 seconds

  # Telemetry
  telemetry_enabled: true,

  # Alerting
  alerting: [
    enabled: true,
    channels: [:slack, :log],
    thresholds: %{
      p95_latency_ms: 5000,
      error_rate: 0.05,
      throughput_min: 1.0
    }
  ],

  # Metrics export
  statsd: [
    host: "localhost",
    port: 8125,
    prefix: "prismatic.runtime"
  ]
```

### Runtime Configuration

```elixir
# Adjust thresholds at runtime
Application.put_env(:prismatic, :alerting,
  thresholds: %{p95_latency_ms: 10000}
)
```

---

## Testing

### Unit Tests

```bash
# Test telemetry module
mix test test/prismatic/runtime/telemetry_test.exs

# Test coordinator performance
mix test test/prismatic/runtime/coordinator_performance_test.exs
```

### Integration Test Script

```bash
# Run enhanced test
mix run /tmp/test_mycelial_enhanced.exs
```

### Stress Test

```bash
# Run stress test (1000 operations)
mix test test/prismatic/runtime/coordinator_performance_test.exs \
  --only stress --trace
```

---

## Production Deployment

### Checklist

- [ ] Telemetry handlers attached
- [ ] Alerting system configured
- [ ] Metrics export enabled (Prometheus/StatsD)
- [ ] Dashboard accessible
- [ ] Alert channels tested (Slack/email)
- [ ] Thresholds tuned for production load
- [ ] Monitoring dashboards created (Grafana)
- [ ] Runbooks documented

### Supervision Tree

```elixir
children = [
  # Core runtime
  Prismatic.Runtime.Coordinator,
  Prismatic.Runtime.ReplayManager,

  # Observability
  {Task, fn -> Prismatic.Runtime.Telemetry.attach_handlers() end},
  {Prismatic.Runtime.Alerting, []},

  # Metrics export
  {Prismatic.Runtime.MetricsExporter, type: :prometheus, port: 9568},
  {Prismatic.Runtime.MetricsExporter, type: :statsd}
]
```

### Health Check Endpoint

```elixir
# Add to router.ex
get "/health/mycelial", HealthController, :mycelial_health

# Controller
def mycelial_health(conn, _params) do
  case Coordinator.health_status() do
    :healthy -> json(conn, %{status: "ok"})
    :degraded -> conn |> put_status(503) |> json(%{status: "degraded"})
    :critical -> conn |> put_status(503) |> json(%{status: "critical"})
  end
end
```

---

## Troubleshooting

### Coordinator Not Running

**Symptom**: `GenServer.whereis(Prismatic.Runtime.Coordinator)` returns `nil`

**Solution**:
```elixir
# Check supervision tree
Supervisor.which_children(Prismatic.Supervisor)

# Manually start
{:ok, pid} = Prismatic.Runtime.Coordinator.start_link([])
```

### No Heartbeat Received

**Symptom**: Dashboard shows no pulse

**Solution**:
```elixir
# Force pulse
Coordinator.pulse()

# Check PubSub subscription
Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")

# Wait for message
flush()
```

### High Latency Alerts

**Symptom**: Constant P95 latency alerts

**Solution**:
1. Check actual P95 value: `Coordinator.get_metrics()`
2. Tune threshold if expected: `config :prismatic, alerting: [thresholds: %{p95_latency_ms: 10000}]`
3. Investigate slow operations: Review event stream in dashboard
4. Profile slow agents: Check agent metrics

### Metrics Not Exporting

**Symptom**: Prometheus/StatsD showing no data

**Solution**:
```elixir
# Check exporter running
GenServer.whereis(Prismatic.Runtime.MetricsExporter.PrometheusExporter)

# Test manual export
Prismatic.Runtime.MetricsExporter.export_prometheus()
Prismatic.Runtime.MetricsExporter.push_statsd()

# Verify network connectivity
:gen_udp.open(0, [:binary]) |> elem(1) |>
  :gen_udp.send(~c"localhost", 8125, "test:1|c")
```

---

## Appendix

### File Reference

**Core Components**:
- `apps/prismatic/lib/prismatic/runtime/coordinator.ex` (720 lines)
- `apps/prismatic/lib/prismatic/runtime/adapter.ex` (490 lines)
- `apps/prismatic/lib/prismatic/runtime/event.ex` (278 lines)
- `apps/prismatic/lib/prismatic/runtime/topics.ex` (100 lines)

**Observability**:
- `apps/prismatic/lib/prismatic/runtime/telemetry.ex` (320 lines)
- `apps/prismatic/lib/prismatic/runtime/alerting.ex` (420 lines)
- `apps/prismatic/lib/prismatic/runtime/metrics_exporter.ex` (350 lines)

**Dashboard**:
- `apps/prismatic_web/lib/prismatic_web/live/mycelial_dashboard_live.ex` (370 lines)

**Tests**:
- `apps/prismatic/test/prismatic/runtime/telemetry_test.exs` (160 lines)
- `apps/prismatic/test/prismatic/runtime/coordinator_performance_test.exs` (260 lines)

### Glossary

- **Mycelial**: Fungal network analogy for distributed coordination
- **Heartbeat**: 1Hz system state broadcast
- **Orchestrator**: High-level workflow coordinator (e.g., AgentCoordination, Societies)
- **Adapter**: API layer for emitting events
- **Telemetry**: Observability event system
- **Percentile**: Statistical measure of distribution
- **Throughput**: Operations per second
- **Suppression**: Temporary alert deduplication

---

**End of Guide**

For questions or issues, see [GitHub Issues](https://github.com/prismatic/prismatic-platform/issues) or [Slack #runtime](https://prismatic.slack.com/archives/runtime).

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
