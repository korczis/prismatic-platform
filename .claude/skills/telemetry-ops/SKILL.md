---
name: telemetry-ops
description: Telemetry and observability - events, metrics, spans, dashboard configuration, alerting
argument-hint: [OPERATION] [--events] [--metrics] [--app=name] [--dashboard]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: infrastructure
---

## Telemetry & Observability for Prismatic Platform

Manage telemetry events, metrics collection, and observability across the platform.

## Core Operations

### View Telemetry Events
```bash
# List all telemetry events
/telemetry-ops --events

# Events for specific app
/telemetry-ops --events --app=prismatic_web

# Metrics overview
/telemetry-ops --metrics
```

### Add Telemetry to Module
```bash
# Instrument a module with telemetry
/telemetry-ops instrument PrismaticPerimeter.SecurityRating

# Add custom metric
/telemetry-ops add-metric --name=security_scan_duration --type=histogram
```

### Telemetry Event Structure

```elixir
# Standard event pattern
:telemetry.execute(
  [:prismatic, :perimeter, :scan],
  %{duration: duration, count: count},
  %{domain: domain, scan_type: type}
)
```

### Key Telemetry Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:prismatic, :web, :request]` | duration, status | path, method |
| `[:prismatic, :db, :query]` | duration, rows | table, operation |
| `[:prismatic, :perimeter, :scan]` | duration, findings | domain, scan_type |
| `[:prismatic, :osint, :investigation]` | duration, sources | target, depth |
| `[:prismatic, :claude, :session_lifecycle]` | duration | event_type |
| `[:prismatic, :claude, :stack_conversation]` | frame_count | operation |

### Dashboard Configuration
```bash
# Check LiveDashboard
/telemetry-ops --dashboard
```

Phoenix LiveDashboard at `/dashboard` (dev only) provides:
- Request metrics
- System info (memory, CPU, processes)
- ETS table info
- Socket info

### Performance Monitoring

```elixir
# Attach telemetry handler
:telemetry.attach(
  "prismatic-perf-monitor",
  [:prismatic, :web, :request, :stop],
  &PrismaticTelemetry.handle_event/4,
  %{threshold: 250}  # Alert if > 250ms
)
```

### Alerting Rules

| Metric | Warning | Critical |
|--------|---------|----------|
| Page load | > 188ms (75%) | > 250ms |
| DB query | > 75ms | > 100ms |
| Memory | > 80% | > 90% |
| Error rate | > 1% | > 5% |

## Key Paths

- **Telemetry app**: `apps/prismatic_telemetry/`
- **Event handlers**: `apps/prismatic_telemetry/lib/`
- **Phoenix telemetry**: `apps/prismatic_web/lib/prismatic_web/telemetry.ex`
- **Config**: `config/config.exs` (telemetry section)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
