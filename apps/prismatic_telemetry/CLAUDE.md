# CLAUDE.md - Prismatic Telemetry

## Overview

`prismatic_telemetry` provides unified telemetry, metrics, and observability for the Prismatic Platform using the Erlang `:telemetry` library.

## Purpose

- **Metrics Collection** - Counters, gauges, histograms, summaries
- **Event Handling** - Subscribe to and process telemetry events
- **Distributed Tracing** - Request tracing across services
- **Health Monitoring** - System health checks and alerts
- **Performance Profiling** - Identify bottlenecks and latency

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticTelemetry` | Main API |
| `PrismaticTelemetry.Metrics` | Metrics definitions |
| `PrismaticTelemetry.Handlers` | Event handlers |
| `PrismaticTelemetry.Reporter` | Metrics reporting |

## Usage

```elixir
# Emit a telemetry event
:telemetry.execute(
  [:prismatic, :request, :stop],
  %{duration: 150},
  %{path: "/api/users", status: 200}
)

# Define metrics
PrismaticTelemetry.Metrics.define([
  counter("prismatic.request.count"),
  summary("prismatic.request.duration"),
  last_value("prismatic.system.memory")
])

# Attach handler
PrismaticTelemetry.attach("my-handler",
  [:prismatic, :request, :stop],
  &MyHandler.handle_event/4
)
```

## Standard Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:prismatic, :request, :start]` | `system_time` | `path`, `method` |
| `[:prismatic, :request, :stop]` | `duration` | `path`, `status` |
| `[:prismatic, :query, :stop]` | `duration`, `rows` | `source` |
| `[:prismatic, :cache, :hit]` | - | `key` |

## Dependencies

- `telemetry` - Core telemetry library
- `telemetry_metrics` - Metrics definitions
- `telemetry_poller` - Periodic measurements

## Testing

```bash
cd apps/prismatic_telemetry
mix test
```

## Configuration

```elixir
config :prismatic_telemetry,
  reporters: [
    {TelemetryMetricsPrometheus, port: 9568}
  ],
  poll_interval: 10_000
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
