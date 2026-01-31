+++
title = "Phoenix PubSub"
weight = 10
[extra]
icon = "lightning"
color = "pink"
description = "Real-time event broadcasting across distributed nodes"
+++

## Overview

Phoenix PubSub enables real-time communication between Prismatic components. Whether it's LiveView updates, agent coordination, or cross-node messaging, PubSub provides the backbone for reactive architecture.

## Architecture

```
Producer                          Consumers
   │                                  ↑
   ↓                                  │
Phoenix.PubSub.broadcast ───→ Phoenix.PubSub.subscribe
   │                                  │
   ↓                                  ↓
Local PubSub ←──────────────→ Distributed PubSub
   │            (pg2/Redis)           │
   ↓                                  ↓
Node A  ←─────── Cluster ───────→  Node B
```

## Configuration

### Local Development

```elixir
config :prismatic_platform, PrismaticPubSub,
  adapter: Phoenix.PubSub.PG2,
  pool_size: 4
```

### Production (Redis)

```elixir
config :prismatic_platform, PrismaticPubSub,
  adapter: Phoenix.PubSub.Redis,
  url: "redis://redis:6379",
  node_name: System.get_env("NODE_NAME")
```

## Topic Patterns

### Hierarchical Topics

```elixir
# Asset lifecycle events
"assets:discovered"
"assets:#{asset_id}:updated"
"assets:#{asset_id}:vulnerability:found"

# Agent events
"agents:started"
"agents:#{agent_id}:completed"
"agents:#{agent_id}:error"

# Security events
"security:rating:changed"
"security:alert:critical"
```

### Subscription Patterns

```elixir
defmodule PrismaticWeb.AssetLive do
  def mount(%{"id" => id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to specific asset updates
      Phoenix.PubSub.subscribe(PrismaticPubSub, "assets:#{id}:*")
    end

    {:ok, assign(socket, asset_id: id)}
  end

  def handle_info({:asset_updated, asset}, socket) do
    {:noreply, assign(socket, asset: asset)}
  end

  def handle_info({:vulnerability_found, vuln}, socket) do
    {:noreply, update(socket, :vulnerabilities, &[vuln | &1])}
  end
end
```

## Broadcasting

### Simple Broadcast

```elixir
Phoenix.PubSub.broadcast(
  PrismaticPubSub,
  "assets:discovered",
  {:asset_discovered, asset}
)
```

### Broadcast with Sender Exclusion

```elixir
# Don't send to the process that triggered the event
Phoenix.PubSub.broadcast_from(
  PrismaticPubSub,
  self(),
  "assets:#{asset_id}:updated",
  {:asset_updated, asset}
)
```

### Direct Process Message

```elixir
# Send to specific process via PubSub
Phoenix.PubSub.direct_broadcast(
  node(),
  PrismaticPubSub,
  "private:#{user_id}",
  {:notification, message}
)
```

## Event Types

| Category | Events | Consumers |
|----------|--------|-----------|
| Assets | discovered, updated, deleted | LiveView, Indexer |
| Agents | started, completed, error | Dashboard, Metrics |
| Security | rating_changed, alert | Notifications, Audit |
| Compliance | status_changed, violation | Reports, Alerts |

## Integration Patterns

### LiveView Real-Time Updates

```elixir
defmodule PrismaticWeb.PerimeterLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticPubSub, "perimeter:updates")
    end

    {:ok, assign(socket, assets: [], rating: nil)}
  end

  def handle_info({:asset_discovered, asset}, socket) do
    {:noreply, update(socket, :assets, &[asset | &1])}
  end

  def handle_info({:rating_updated, rating}, socket) do
    {:noreply, assign(socket, rating: rating)}
  end
end
```

### Agent Coordination

```elixir
defmodule PrismaticAgents.Coordinator do
  use GenServer

  def init(_) do
    Phoenix.PubSub.subscribe(PrismaticPubSub, "agents:*")
    {:ok, %{active: %{}, pending: []}}
  end

  def handle_info({:agent_completed, agent_id, result}, state) do
    new_state = handle_completion(state, agent_id, result)
    maybe_start_next(new_state)
  end
end
```

### Cross-Service Events

```elixir
defmodule PrismaticSearch.Sync do
  use GenServer

  def init(_) do
    Phoenix.PubSub.subscribe(PrismaticPubSub, "assets:*")
    {:ok, %{}}
  end

  def handle_info({:asset_discovered, asset}, state) do
    PrismaticSearch.index("assets", asset)
    {:noreply, state}
  end

  def handle_info({:asset_deleted, id}, state) do
    PrismaticSearch.delete("assets", id)
    {:noreply, state}
  end
end
```

## Telemetry

```elixir
:telemetry.attach_many(
  "pubsub-metrics",
  [
    [:phoenix, :pubsub, :broadcast, :stop],
    [:phoenix, :pubsub, :subscribe, :stop]
  ],
  fn event, measurements, metadata, _config ->
    Metrics.record(event, measurements, metadata)
  end,
  nil
)
```

## Performance

| Metric | Value |
|--------|-------|
| Broadcast latency (local) | < 100μs |
| Broadcast latency (cluster) | < 5ms |
| Max subscribers per topic | Unlimited |
| Max topics | Unlimited |
| Memory per subscription | ~200 bytes |
