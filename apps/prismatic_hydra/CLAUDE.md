# CLAUDE.md - Prismatic Hydra

## Overview

`prismatic_hydra` is the Continuous Intelligence Pipeline for the Prismatic Platform.
It provides auto-discovery of all 127 OSINT adapters, per-category scheduling policies,
and the bridge infrastructure connecting adapters to the Nexus entity resolution system.

**Status**: Phase 1 Complete - Foundation Ready
**Version**: 0.1.0
**Tests**: 57 tests, 0 failures, 0 warnings

## Purpose

PrismaticHydra bridges the gap between raw OSINT adapter capabilities and the
unified entity model in PrismaticNexus. It provides:

- **Adapter Registry** - Auto-discovers all 127 OSINT adapters at boot time
- **Adapter Spec** - Metadata and capability description for each adapter
- **Schedule Policy** - Per-category scheduling rules (rate, priority, TTL, backoff)

## Architecture

### Bridge Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Bridge.AdapterRegistry` | Discovers and catalogs all adapters from `PrismaticOsintSources.Adapters.*` |
| `PrismaticHydra.Bridge.AdapterSpec` | Adapter metadata struct (capabilities, rate limits, priority) |

### Schedule Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Schedule.Policy` | Per-category scheduling rules with backoff strategies |

### Adapter Categories (7)

| Category | Adapters | Priority | Poll Interval | Rate Limit |
|----------|----------|----------|---------------|------------|
| Czech | 34 | 2 | 6 hours | 60 rpm |
| Global | 85 | 5 | 24 hours | 30 rpm |
| Sanctions | 3 | 1 (highest) | 12 hours | 20 rpm |
| EU | 1 | 3 | 12 hours | 30 rpm |
| UK | 1 | 4 | 24 hours | 30 rpm |
| US | 1 | 4 | 24 hours | 30 rpm |
| Universal | 2 | 6 | 1 hour | 120 rpm |

### Discovery Process

1. At boot, scans all loaded modules matching `PrismaticOsintSources.Adapters.*`
2. Classifies by category based on namespace (Czech, Global, Sanctions, etc.)
3. Detects capabilities via `function_exported?/3` checks
4. Stores `AdapterSpec` structs in ETS for O(1) access

## Supervision Tree

```
PrismaticHydra.Supervisor
  PrismaticHydra.Supervision.PipelineSupervisor
    PrismaticHydra.Bridge.AdapterRegistry (GenServer + ETS)
```

## Usage

```elixir
# List all discovered adapters
PrismaticHydra.Bridge.AdapterRegistry.list_all()

# Filter by category
PrismaticHydra.Bridge.AdapterRegistry.list_by_category(:czech)

# Get scheduling policy
policy = PrismaticHydra.Schedule.Policy.for_category(:czech)
policy.poll_interval_seconds  # => 21600
policy.rate_limit_rpm         # => 60

# Check if data is stale
PrismaticHydra.Schedule.Policy.data_stale?(policy, last_seen)

# Compute backoff
PrismaticHydra.Schedule.Policy.compute_backoff(policy, attempt_number)
```

## Dependencies

- `jason` - JSON encoding
- `telemetry` - Metrics emission
- `prismatic_nexus` - Entity model (in umbrella)

## Testing

```bash
cd apps/prismatic_hydra && mix test
# 57 tests, 0 failures
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*
