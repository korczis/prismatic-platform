+++
title = "Telemetry & Metrics"
weight = 11
[extra]
icon = "database"
color = "blue"
description = "Full observability with Telemetry events, metrics, and distributed tracing"
+++

## Overview

Prismatic Platform uses Erlang's Telemetry library for comprehensive observability. Every significant operation emits telemetry events, enabling real-time dashboards, alerting, and performance analysis.

## Telemetry Architecture

```
Application Code
       │
       ↓ :telemetry.execute/3
   Telemetry Events
       │
       ↓ :telemetry.attach/4
   Event Handlers
       │
  ┌────┴────┬─────────┐
  ↓         ↓         ↓
Metrics  Logging   Tracing
  │         │         │
  ↓         ↓         ↓
Prometheus Logs    Jaeger
```

## Event Emission

### Standard Pattern

```elixir
defmodule PrismaticPerimeter.Discovery do
  def discover(domain) do
    start_time = System.monotonic_time()
    metadata = %{domain: domain}

    :telemetry.execute(
      [:prismatic, :perimeter, :discovery, :start],
      %{system_time: System.system_time()},
      metadata
    )

    result = do_discover(domain)

    :telemetry.execute(
      [:prismatic, :perimeter, :discovery, :stop],
      %{duration: System.monotonic_time() - start_time},
      Map.put(metadata, :result, result)
    )

    result
  end
end
```

### Using :telemetry.span/3

```elixir
def scan_asset(asset) do
  :telemetry.span(
    [:prismatic, :perimeter, :scan],
    %{asset_id: asset.id},
    fn ->
      result = perform_scan(asset)
      {result, %{vulnerabilities: length(result.vulnerabilities)}}
    end
  )
end
```

## Event Handlers

### Metrics Handler

```elixir
defmodule PrismaticTelemetry.Metrics do
  def attach do
    :telemetry.attach_many(
      "prismatic-metrics",
      [
        [:prismatic, :perimeter, :discovery, :stop],
        [:prismatic, :agents, :execution, :stop],
        [:prismatic, :storage, :query, :stop]
      ],
      &handle_event/4,
      nil
    )
  end

  defp handle_event([:prismatic, :perimeter, :discovery, :stop], measurements, metadata, _) do
    Metrics.histogram(
      "perimeter.discovery.duration",
      measurements.duration,
      tags: [domain: metadata.domain]
    )
  end
end
```

### Prometheus Reporter

```elixir
defmodule PrismaticTelemetry.PrometheusReporter do
  use Supervisor

  def metrics do
    [
      # Counters
      counter("prismatic.perimeter.discovery.count"),
      counter("prismatic.agents.execution.count"),

      # Histograms
      distribution("prismatic.perimeter.discovery.duration",
        buckets: [10, 50, 100, 500, 1000, 5000]
      ),

      # Gauges
      last_value("prismatic.agents.active.count"),
      last_value("prismatic.storage.pool.size")
    ]
  end
end
```

## Core Telemetry Events

### Perimeter Events

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `[:prismatic, :perimeter, :discovery, :stop]` | duration | domain, assets_found |
| `[:prismatic, :perimeter, :scan, :stop]` | duration | asset_id, vulns_found |
| `[:prismatic, :perimeter, :rating, :calculated]` | duration | domain, grade, score |

### Agent Events

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `[:prismatic, :agents, :execution, :start]` | system_time | agent_id, type |
| `[:prismatic, :agents, :execution, :stop]` | duration | agent_id, result |
| `[:prismatic, :agents, :error]` | - | agent_id, error |

### Storage Events

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `[:prismatic, :storage, :query, :stop]` | duration, rows | adapter, operation |
| `[:prismatic, :storage, :pool, :checkout]` | queue_time | adapter |

## Dashboard Metrics

### Key Performance Indicators

```elixir
defmodule PrismaticTelemetry.KPIs do
  def calculate do
    %{
      discovery_p99: get_percentile(:discovery_duration, 99),
      agent_success_rate: get_rate(:agent_success, :agent_total),
      active_assets: get_gauge(:active_assets),
      scan_throughput: get_rate(:scans, :minute)
    }
  end
end
```

### Real-Time Dashboard

```elixir
defmodule PrismaticWeb.MetricsLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(5000, :refresh_metrics)
    end

    {:ok, assign(socket, metrics: load_metrics())}
  end

  def handle_info(:refresh_metrics, socket) do
    {:noreply, assign(socket, metrics: load_metrics())}
  end
end
```

## Distributed Tracing

### OpenTelemetry Integration

```elixir
defmodule PrismaticTelemetry.Tracing do
  require OpenTelemetry.Tracer, as: Tracer

  def trace_discovery(domain) do
    Tracer.with_span "prismatic.perimeter.discovery" do
      Tracer.set_attribute("domain", domain)

      assets = discover_assets(domain)
      Tracer.set_attribute("assets_count", length(assets))

      Tracer.with_span "prismatic.perimeter.scan_all" do
        Enum.map(assets, &scan_asset/1)
      end
    end
  end
end
```

### Trace Context Propagation

```elixir
defmodule PrismaticAgents.TracedExecution do
  def execute_with_context(agent, context) do
    ctx = OpenTelemetry.Ctx.attach(context.otel_ctx)

    try do
      Tracer.with_span "agent.execute" do
        agent.execute()
      end
    after
      OpenTelemetry.Ctx.detach(ctx)
    end
  end
end
```

## Alerting

```elixir
defmodule PrismaticTelemetry.Alerts do
  def attach do
    :telemetry.attach(
      "critical-alerts",
      [:prismatic, :agents, :error],
      &handle_error/4,
      nil
    )
  end

  defp handle_error(_, _, %{severity: :critical} = metadata, _) do
    Notifications.send_alert(:pagerduty, metadata)
    Notifications.send_alert(:slack, metadata)
  end
end
```

## Performance

| Metric | Overhead |
|--------|----------|
| Event emission | < 1μs |
| Handler execution | Async, no blocking |
| Memory per event | ~200 bytes |
| Prometheus scrape | ~100ms for 10K metrics |
