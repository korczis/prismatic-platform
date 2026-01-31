+++
title = "Event Sourcing"
weight = 4
[extra]
icon = "database"
color = "purple"
description = "Immutable event log as the source of truth for all state changes"
+++

## Overview

Prismatic Platform uses event sourcing as its core data architecture. Every state change is captured as an immutable event, enabling full auditability, time-travel debugging, and deterministic replay.

## Event Architecture

```
Command → Aggregate → Event → Store → Projections
   ↓                    ↓                    ↓
Validate          Immutable           Query Models
   ↓              Append-Only              ↓
Business Logic   Event Log          Read Optimized
```

## Core Concepts

### Events

Immutable facts about what happened:

```elixir
defmodule PrismaticEvents.AssetDiscovered do
  @enforce_keys [:asset_id, :domain, :discovered_at, :source]
  defstruct [
    :asset_id,
    :domain,
    :ip_addresses,
    :discovered_at,
    :source,
    :metadata
  ]
end
```

### Event Store

Append-only log with PostgreSQL:

| Column | Type | Purpose |
|--------|------|---------|
| `event_id` | UUID | Unique identifier |
| `stream_id` | UUID | Aggregate ID |
| `event_type` | String | Event module name |
| `data` | JSONB | Event payload |
| `metadata` | JSONB | Causation, correlation |
| `version` | Integer | Optimistic concurrency |
| `created_at` | Timestamp | Event timestamp |

### Projections

Materialized views for queries:

```elixir
defmodule PrismaticProjections.AssetProjector do
  use Commanded.Projections.Ecto

  project %AssetDiscovered{} = event, _metadata, fn multi ->
    Ecto.Multi.insert(multi, :asset, %Asset{
      id: event.asset_id,
      domain: event.domain,
      status: :active
    })
  end
end
```

## Benefits

### Full Auditability

Every change is recorded:

```elixir
# Query event history for any aggregate
events = EventStore.read_stream(asset_id)

# Result: Complete timeline
[
  %AssetDiscovered{...},
  %AssetScanned{...},
  %VulnerabilityFound{...},
  %AssetRemediated{...}
]
```

### Time-Travel Debugging

Replay events to reconstruct state at any point:

```elixir
# Rebuild state at specific version
state = Aggregate.rebuild(asset_id, up_to_version: 42)
```

### Deterministic Testing

Same events → Same state, always:

```elixir
test "asset lifecycle" do
  events = [
    %AssetDiscovered{asset_id: "123", domain: "example.com"},
    %VulnerabilityFound{asset_id: "123", cve: "CVE-2024-1234"}
  ]

  state = Aggregate.apply_events(%Asset{}, events)

  assert state.status == :vulnerable
  assert length(state.vulnerabilities) == 1
end
```

## Implementation

### Commanded Framework

Enterprise-grade CQRS/ES for Elixir:

```elixir
defmodule PrismaticApp do
  use Commanded.Application, otp_app: :prismatic

  router(PrismaticRouter)

  event_store(adapter: Commanded.EventStore.Adapters.EventStore)
end
```

### Subscription Handling

Real-time event processing:

```elixir
defmodule PrismaticSubscriptions.NotificationHandler do
  use Commanded.Event.Handler

  def handle(%VulnerabilityFound{severity: :critical} = event, _metadata) do
    Notifications.send_alert(event)
    :ok
  end
end
```

## Performance

| Metric | Value |
|--------|-------|
| Event append | < 5ms |
| Stream read (100 events) | < 10ms |
| Projection rebuild | ~1000 events/sec |
| Concurrent streams | Unlimited |
