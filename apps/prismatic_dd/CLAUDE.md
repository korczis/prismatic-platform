# CLAUDE.md - Prismatic DD (Due Diligence)

## Overview

`prismatic_dd` provides Due Diligence infrastructure for the Prismatic Platform. It manages entity investigations, case management, bulk entity processing, and integration with OSINT sources and PowerGraph for comprehensive intelligence analysis.

## Architecture

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDd` | Main facade - create/manage entities, cases, investigations |
| `PrismaticDd.Entity` | DD entity schema (person/company) |
| `PrismaticDd.Case` | Investigation case management |
| `PrismaticDd.Investigation` | OSINT investigation orchestration |
| `PrismaticDd.SourceRegistry` | Available OSINT source registry |
| `PrismaticDd.Persistence` | Entity/case persistence layer |
| `PrismaticDd.TargetResolver` | Entity resolution and deduplication |

### Capital DD Framework

| Module | Purpose |
|--------|---------|
| `PrismaticDd.Capital` | Capital market DD workflows |
| `PrismaticDd.ExecutiveFrame` | Executive background analysis |
| `PrismaticDd.IntakeCase` | Intake case processing |
| `PrismaticDd.Session` | DD session management |
| `PrismaticDd.SessionSupervisor` | OTP supervision for DD sessions |

### Bulk Processing Pipeline

The bulk processing system loads large numbers of Czech entities (50k+) into DD + PowerGraph, runs OSINT investigations, sanctions screening, and computes influence scores.

#### Core Modules

| Module | Purpose | Key Functions |
|--------|---------|--------------|
| `PrismaticDd.Bulk.CheckpointStore` | GenServer with ETS + JSON persistence for resumable operations | `start_link/1`, `set_status/3`, `get_status/2`, `pending_entities/1`, `save_checkpoint/1` |
| `PrismaticDd.Bulk.GroupProcessor` | Per-entity processing pipeline using `Task.async_stream` | `process_group/3` (main entry), `build_dd_entity_attrs/2` |
| `PrismaticDd.Bulk.Orchestrator` | Master orchestrator - runs groups sequentially, triggers PageRank | `run/1`, `run_group/2`, `status/0` |
| `PrismaticDd.Bulk.PowerGraphBridge` | Maps DD entities to PowerGraph entities, extracts relationships | `bridge_entity/2`, `bridge_relationships/2`, `extract_relationships_from_osint/1` |
| `PrismaticDd.Bulk.InfluenceScorer` | PageRank + community detection after bulk load | `score_all/1`, `compute_pagerank/2`, `detect_communities/2` |

#### Processing Flow

```
Source Adapter (seed list)
  → GroupProcessor.process_group/3
    → create DD entity (PrismaticDd.create_person/create_company)
    → create PowerGraph entity (PrismaticPowerGraph.create_czech_person/company)
    → run OSINT investigation (optional)
    → sanctions screening (optional)
    → update checkpoint
  → Orchestrator aggregates results
  → InfluenceScorer runs PageRank + community detection
```

#### Entity Groups

| Group | Source Adapter | Est. Entities |
|-------|---------------|---------------|
| `:forbes` | `ForbesCz` | ~100 |
| `:parliament` | `Parliament` | ~200 |
| `:senate` | `Senate` | ~81 |
| `:local_gov` | `LocalGovernment` | ~200 |
| `:sanctions` | `EUSanctions`, `OfacSdn`, `UnSanctions` | ~100 |
| `:pep` | `OpenSanctions` | ~2,000 |
| `:top_firms` | `HlidacStatu.list_top_contractors/1` | ~10,000 |
| `:ares_sweep` | `ARES` | ~20,000 |
| `:isir` | `ISIR` | ~5,000 |
| `:court_parties` | `Justice` | ~5,000 |

#### Checkpoint Store

ETS-backed with JSON persistence at `priv/dd_bulk/checkpoints/<group>.json`:

```elixir
# Status lifecycle per entity
:pending -> :loaded -> :investigated -> :scored | :failed

# Resume from checkpoint
PrismaticDd.Bulk.CheckpointStore.pending_entities(:forbes)
```

## Mix Tasks

### Bulk Seeding

```bash
# Individual group
mix dd.seed.forbes [--dry-run] [--limit N] [--skip-osint] [--resume] [--concurrency N]
mix dd.seed.parliament
mix dd.seed.senate
mix dd.seed.local_gov
mix dd.seed.top_firms
mix dd.seed.sanctions
mix dd.seed.pep
mix dd.seed.ares_sweep
mix dd.seed.isir
mix dd.seed.court_parties

# Master orchestrator (all groups)
mix dd.seed.all [--groups forbes,parliament,...] [--skip-pagerank] [--report-only]

# Status
mix dd.seed.status [--group forbes] [--json]
```

### Common Options

| Option | Description |
|--------|-------------|
| `--dry-run` | Preview without processing |
| `--limit N` | Process only first N entities |
| `--skip-osint` | Skip OSINT investigation (load only) |
| `--skip-sanctions` | Skip sanctions screening |
| `--resume` | Resume from checkpoint |
| `--concurrency N` | Parallel workers (default: 3) |

## Dependencies

- `prismatic_osint_core` - OSINT behaviours and schemas
- `prismatic_osint_sources` - Source adapters (ARES, Justice, etc.)
- `prismatic_power_graph` - Entity graph storage
- `prismatic_osint_business_financial` - Business intelligence

## Testing

```bash
# All DD tests
mix test apps/prismatic_dd/test/

# Bulk processing tests (329 tests)
mix test apps/prismatic_dd/test/prismatic_dd/bulk/

# Individual test files
mix test apps/prismatic_dd/test/prismatic_dd/bulk/checkpoint_store_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/bulk/group_processor_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/bulk/power_graph_bridge_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/bulk/orchestrator_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/bulk/influence_scorer_test.exs
```

## Links

- **[Main Documentation](../../CLAUDE.md)** - Platform architecture
- **[OSINT Core](../prismatic_osint_core/CLAUDE.md)** - Core behaviours
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[PowerGraph](../prismatic_power_graph/CLAUDE.md)** - Graph storage

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
