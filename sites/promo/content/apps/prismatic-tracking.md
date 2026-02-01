+++
title = "Prismatic Tracking"
weight = 51
[extra]
icon = "map-pin"
color = "green"
description = "Entity tracking and change monitoring across intelligence sources"
category = "Intelligence"
files = "155"
status = "Production"
+++

## Overview

Prismatic Tracking provides continuous entity monitoring and change tracking across all intelligence sources. It maintains entity state snapshots, detects meaningful changes, and generates alerts when tracked entities exhibit notable behavior or status changes.

## Key Features

### Entity Monitoring
- Multi-source entity state tracking
- Configurable monitoring profiles per entity type
- Priority-based scheduling for monitoring cycles
- Resource-aware monitoring with load balancing

### Change Detection
- State diff computation between snapshots
- Semantic significance scoring for changes
- Historical change pattern analysis
- Anomalous change detection

### Alerting
- Severity-based alert generation
- Configurable alert rules per entity
- Alert routing to appropriate handlers
- Alert lifecycle management

## Usage

```elixir
# Start tracking an entity
{:ok, tracker} = PrismaticTracking.track(%{
  entity: "example.com",
  sources: [:shodan, :censys, :dns],
  profile: :high_priority,
  notify: [:email, :webhook]
})

# Get tracking history
{:ok, history} = PrismaticTracking.history("example.com",
  from: ~D[2025-12-01])

# List significant changes
{:ok, changes} = PrismaticTracking.changes("example.com",
  significance: :high)
```
