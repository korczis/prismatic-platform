# CLAUDE.md - Prismatic HydraNexus

## Overview

`prismatic_hydra_nexus` is the Coordination Layer bridging PrismaticHydra
(continuous intelligence pipeline) and PrismaticNexus (unified entity resolution).

**Status**: Phase 1 Complete - Foundation Ready
**Version**: 0.1.0
**Tests**: 29 tests, 0 failures, 0 warnings

## Purpose

PrismaticHydraNexus coordinates the data flow between intelligence gathering
and entity resolution. It provides:

- **Conductor** - Orchestrates adapter-to-entity data flow with metrics
- **EntityEmitter** - Transforms raw adapter output into canonical entities

## Architecture

### Coordination Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydraNexus.Coordination.Conductor` | Pipeline orchestration with metrics tracking |
| `PrismaticHydraNexus.Coordination.EntityEmitter` | Adapter output to entity transformation |

### Data Flow

```
Adapter Output (raw data)
    |
    v
Conductor.process_adapter_output/3
    |
    v
EntityEmitter.emit/3
    |-- detect entity type from raw data
    |-- extract name and identifiers
    |-- create Evidence with category-based confidence
    |-- create Canonical entity
    |
    v
Nexus Entity Store (ETS)
```

### Entity Type Detection

| Category | Detection Logic | Default Type |
|----------|----------------|--------------|
| Czech | `ico` key -> company, `jmeno` key -> person | company |
| Global | `domain` -> domain, `ip` -> ip_address, `email` -> email | organization |
| Sanctions | Always person | person |
| EU/UK/US | Always company | company |

### Confidence Assignment

| Category | Confidence |
|----------|-----------|
| Sanctions | 0.98 |
| Czech | 0.95 |
| EU/UK/US | 0.90 |
| Global | 0.75 |
| Universal | 0.70 |

## Supervision Tree

```
PrismaticHydraNexus.Supervisor
  PrismaticHydraNexus.Supervision.CoordinationSupervisor
    PrismaticHydraNexus.Coordination.Conductor (GenServer)
    PrismaticHydraNexus.Coordination.EntityEmitter (GenServer)
```

## Usage

```elixir
# Process raw adapter output
{:ok, count} = PrismaticHydraNexus.Coordination.Conductor.process_adapter_output(
  "czech_ares",
  :czech,
  %{name: "Navigara AI s.r.o.", ico: "21893641"}
)

# Check metrics
metrics = PrismaticHydraNexus.Coordination.Conductor.metrics()
metrics.entities_emitted  # => 1
metrics.adapters_processed  # => 1

# Direct entity emission
{:ok, entity} = PrismaticHydraNexus.Coordination.EntityEmitter.emit_entity(
  :company,
  "Test Corp",
  %{ico: "12345678"},
  "ares",
  :czech,
  %{raw: true}
)
```

## Dependencies

- `jason` - JSON encoding
- `telemetry` - Metrics emission
- `prismatic_nexus` - Entity model (in umbrella)
- `prismatic_hydra` - Adapter registry (in umbrella)

## Testing

```bash
cd apps/prismatic_hydra_nexus && mix test
# 29 tests, 0 failures
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
