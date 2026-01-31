+++
title = "Phoenix LiveView"
weight = 1
[extra]
icon = "lightning"
color = "emerald"
description = "Real-time dashboards with server-rendered reactivity"
+++

## Overview

Phoenix LiveView powers all Prismatic dashboards with real-time, server-rendered interactivity. No JavaScript framework required - the BEAM VM handles state management, WebSocket connections, and DOM patching.

## Architecture

```
Browser ←──WebSocket──→ LiveView Process (BEAM)
   ↓                          ↓
DOM Patch ←───────────── State Change
   ↑                          ↑
Events ──────────────────→ handle_event/3
```

## Key Features

### Server-Side State

All UI state lives in the Erlang process:

```elixir
defmodule PrismaticWeb.PerimeterLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      PrismaticPerimeter.subscribe()
    end

    {:ok, assign(socket,
      assets: [],
      security_rating: nil,
      loading: true
    )}
  end

  def handle_info({:asset_discovered, asset}, socket) do
    # Real-time update when new asset found
    {:noreply, update(socket, :assets, &[asset | &1])}
  end
end
```

### Minimal JavaScript

LiveView sends only DOM diffs over WebSocket:

| Traditional SPA | LiveView |
|-----------------|----------|
| Full React/Vue bundle | ~30KB LiveView JS |
| Client-side state | Server-side state |
| API calls + rendering | Direct DOM patches |
| Complex state sync | Single source of truth |

## Dashboard Examples

### Perimeter Dashboard

Real-time attack surface monitoring at `/perimeter`:

- Asset discovery progress
- Security rating changes
- Compliance status updates
- Vulnerability alerts

### M&A Dashboard

Deal pipeline tracking at `/ma`:

- Deal stage progression
- Due diligence status
- Risk flag alerts
- Report generation

### Agent Dashboard

Agent coordination at `/agents`:

- Active agent count
- Mission progress
- Resource utilization
- Error monitoring

## Performance

### BEAM VM Benefits

| Feature | Benefit |
|---------|---------|
| Process isolation | One crash doesn't affect others |
| Hot code reloading | Zero-downtime updates |
| Preemptive scheduling | Fair resource distribution |
| Garbage collection | Per-process, no global pause |

### WebSocket Efficiency

```
Traditional polling: 60 requests/minute × N users
LiveView: 1 WebSocket × N users + only diff data
```

## Integration

### Telemetry

```elixir
# LiveView telemetry events
:telemetry.attach_many(
  "live-view-metrics",
  [
    [:phoenix, :live_view, :mount, :stop],
    [:phoenix, :live_view, :handle_event, :stop],
    [:phoenix, :live_view, :handle_info, :stop]
  ],
  &handle_telemetry/4,
  nil
)
```

### PubSub

Real-time updates via Phoenix PubSub:

```elixir
# Publisher
PrismaticPerimeter.broadcast(:asset_discovered, asset)

# Subscriber (LiveView)
def handle_info({:asset_discovered, asset}, socket) do
  {:noreply, update(socket, :assets, &[asset | &1])}
end
```

## Components

### Live Components

Reusable, stateful components:

| Component | Purpose |
|-----------|---------|
| `SecurityRatingCard` | Display A-F rating |
| `AssetTable` | Sortable, filterable assets |
| `TimelineChart` | Real-time metrics |
| `AlertFeed` | Live alert stream |

### Function Components

Stateless, fast rendering:

```elixir
def rating_badge(assigns) do
  ~H"""
  <span class={["badge", rating_class(@rating)]}>
    <%= @rating.grade %>
  </span>
  """
end
```
