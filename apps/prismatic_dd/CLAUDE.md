# CLAUDE.md - Prismatic DD (Due Diligence)

**Version**: 2.0.0 (Client/Loader Pipeline)
**Last Updated**: 2026-02-23

## Overview

`prismatic_dd` provides Due Diligence infrastructure for the Prismatic Platform. It manages entity investigations, case management, bulk entity processing, and integration with OSINT sources and PowerGraph for comprehensive intelligence analysis.

## Architecture

### Supervision Tree

```
PrismaticDd.Application
└── PrismaticDd.Supervisor (:one_for_one)
    ├── PrismaticDd.SourceRegistry (GenServer) - ETS-based self-registering source registry
    ├── PrismaticDd.Entity.Store (GenServer) - entity persistence (legacy ETS)
    ├── PrismaticDd.Graph.Store (GenServer) - relationship graph (legacy ETS)
    ├── PrismaticDd.Case.Store (GenServer) - case metadata (legacy ETS)
    ├── Registry (PrismaticDd.SessionRegistry) - process registry for sessions
    ├── PrismaticDd.SessionSupervisor (DynamicSupervisor) - investigation sessions
    ├── Task.Supervisor (PrismaticDd.TaskSupervisor) - async pipeline operations
    └── PrismaticDd.Scheduler (GenServer) - periodic refresh scheduling
```

### Client/Loader Pipeline (NEW)

Two-phase PostgreSQL-backed entity loading pipeline replacing the legacy Bulk system:

```
┌──────────────────────────────────────────────────────────┐
│                    DD PIPELINE                            │
│                                                          │
│  ┌─────────┐    ┌──────────────┐    ┌──────────────┐   │
│  │ Source   │───>│   Client     │───>│   Loader     │   │
│  │ Registry │    │ (fetch raw)  │    │ (normalize + │   │
│  │ (ETS)   │    │              │    │  persist)    │   │
│  └─────────┘    └──────┬───────┘    └──────┬───────┘   │
│       ▲                │                    │            │
│       │          dd_fetch_records     dd_entities       │
│  @after_compile        │            dd_relationships    │
│       │                │            dd_entity_attributes│
│  ┌─────────┐    ┌──────┴───────┐    ┌──────┴───────┐   │
│  │ Sources  │    │  LoadRun     │    │  Scheduler   │   │
│  │ (use     │    │  tracking    │    │  (periodic   │   │
│  │  Source) │    │              │    │   refresh)   │   │
│  └─────────┘    └──────────────┘    └──────────────┘   │
│                                                          │
│              PubSub: "dd:pipeline"                       │
└──────────────────────────────────────────────────────────┘
```

#### Pipeline Phases

| Phase | Module | Purpose | Storage |
|-------|--------|---------|---------|
| **Fetch** | `PrismaticDd.Client` | Downloads raw data from OSINT adapters | `dd_fetch_records` |
| **Load** | `PrismaticDd.Loader` | Normalizes raw data → entities + relationships | `dd_entities`, `dd_relationships` |
| **Schedule** | `PrismaticDd.Scheduler` | Periodic fetch+load cycles per group | In-memory timers |

#### Self-Registering Sources (Metaprogramming)

Sources auto-register via `use PrismaticDd.Source` + `register_source/1` macro + `@after_compile` hook:

```elixir
defmodule PrismaticDd.Sources.ForbesCz do
  use PrismaticDd.Source

  register_source(%{
    slug: "forbes-cz",
    name: "Forbes Czech Republic",
    description: "Top 100 wealthiest Czechs",
    group: :forbes,
    entity_type: :person,
    estimated_count: 100,
    refresh_interval_hours: 168,
    adapter_module: PrismaticOsintSources.Adapters.Czech.ForbesCz,
    tags: ["czech", "wealth", "business"]
  })

  @impl true
  def fetch(opts), do: ...

  @impl true
  def normalize(raw_data), do: ...

  @impl true
  def extract_relationships(raw_data, entity_id), do: ...
end
```

**Registration flow**: `use Source` → `register_source/1` → `@after_compile` → `SourceRegistry.register_source/2` → ETS

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDd` | Main facade - create/manage entities, cases, investigations |
| `PrismaticDd.Source` | Behaviour + macro for self-registering DD data sources |
| `PrismaticDd.SourceRegistry` | ETS-based GenServer for source metadata (sub-ms lookups) |
| `PrismaticDd.Client` | Fetcher - downloads raw data, stores in `dd_fetch_records` |
| `PrismaticDd.Loader` | Persister - normalizes + upserts entities, diff detection |
| `PrismaticDd.Scheduler` | Periodic refresh with configurable intervals per group |
| `PrismaticDd.Repo` | DD-specific Ecto operations (upsert, diff, batch) |
| `PrismaticDd.Entity` | DD entity schema (person/company) |
| `PrismaticDd.Case` | Investigation case management |
| `PrismaticDd.Investigation` | OSINT investigation orchestration |
| `PrismaticDd.Persistence` | Entity/case persistence layer |
| `PrismaticDd.TargetResolver` | Entity resolution and deduplication |

### Registered Sources

| Module | Slug | Group | Entity Type | Est. Count |
|--------|------|-------|-------------|------------|
| `Sources.ForbesCz` | `forbes-cz` | `:forbes` | person | ~100 |
| `Sources.Parliament` | `parliament` | `:parliament` | person | ~200 |
| `Sources.Senate` | `senate` | `:senate` | person | ~81 |
| `Sources.LocalGov` | `local-gov` | `:local_gov` | person | ~200 |
| `Sources.Isds` | `isds` | `:isds` | mixed | ~5,000 |

### PostgreSQL Fortress Tables

| Table | Purpose | Key Columns |
|-------|---------|-------------|
| `dd_entities` | Normalized entities | UUID PK, `source_group`, `source_id`, `content_hash`, `identifiers` (JSONB), `attributes` (JSONB) |
| `dd_relationships` | Entity relationships | UUID PK, `from_entity_id`, `to_entity_id`, `type`, `attributes` (JSONB) |
| `dd_fetch_records` | Raw fetched data | UUID PK, `source_group`, `source_id`, `raw_data` (JSONB), `content_hash`, `fetch_version`, `status` |
| `dd_load_runs` | Pipeline run tracking | UUID PK, `source_group`, `phase`, `status`, `stats` (JSONB), timestamps |
| `dd_entity_attributes` | Multi-source attributes | UUID PK, `entity_id`, `key`, `value` (JSONB), `source`, `confidence` |

**Diff detection**: Content hashes on `dd_fetch_records` vs `dd_entities` enable skip-unchanged optimization.

### Ecto Schemas

| Schema | Table | Key Features |
|--------|-------|-------------|
| `Schemas.EntityRecord` | `dd_entities` | UUID PK, content hash computation, JSONB identifiers/attributes |
| `Schemas.RelationshipRecord` | `dd_relationships` | FK to entities, polymorphic type, JSONB attributes |
| `Schemas.FetchRecord` | `dd_fetch_records` | Content hash computation, status lifecycle (pending→loaded/skipped/failed) |
| `Schemas.LoadRun` | `dd_load_runs` | Phase tracking (fetch/load), version sequencing, stats aggregation |
| `Schemas.EntityAttribute` | `dd_entity_attributes` | Multi-source attributes with confidence scores |

### DD Repo (PostgreSQL Operations)

`PrismaticDd.Repo` wraps `Prismatic.Repo` with DD-specific operations:

| Operation | Function | Description |
|-----------|----------|-------------|
| Entity upsert | `upsert_entity/1` | Insert or update by source_group + source_id, content hash diff |
| Entity query | `find_entity_by_source/2`, `entities_by_group/2`, `entity_counts/0` | Lookup + aggregation |
| Relationship upsert | `upsert_relationship/1` | Insert or update by from+to+type |
| Fetch records | `bulk_insert_fetch_records/1`, `pending_fetch_records/2` | Batch insert, conflict skip |
| Diff detection | `diff_fetch_records/1` | Compare fetch hashes vs entity hashes |
| Load runs | `create_load_run/1`, `update_load_run/2`, `list_load_runs/1` | Pipeline tracking |
| Attributes | `upsert_attribute/1` | Multi-source attribute management |

### Capital DD Framework

| Module | Purpose |
|--------|---------|
| `PrismaticDd.Capital` | Capital market DD workflows |
| `PrismaticDd.ExecutiveFrame` | Executive background analysis |
| `PrismaticDd.IntakeCase` | Intake case processing |
| `PrismaticDd.Session` | DD session management |
| `PrismaticDd.SessionSupervisor` | OTP supervision for DD sessions |

### Legacy Bulk Processing Pipeline

The legacy bulk processing system loads entities via `System.cmd("mix", ...)` + ETS checkpoints. Being superseded by the Client/Loader pipeline.

| Module | Purpose |
|--------|---------|
| `PrismaticDd.Bulk.CheckpointStore` | GenServer with ETS + JSON persistence |
| `PrismaticDd.Bulk.GroupProcessor` | Per-entity processing with `Task.async_stream` |
| `PrismaticDd.Bulk.Orchestrator` | Master orchestrator, sequential groups |
| `PrismaticDd.Bulk.PowerGraphBridge` | DD→PowerGraph entity bridging |
| `PrismaticDd.Bulk.InfluenceScorer` | PageRank + community detection |

### Entity Groups

| Group | Source Adapter | Est. Entities |
|-------|---------------|---------------|
| `:forbes` | `ForbesCz` | ~100 |
| `:parliament` | `Parliament` | ~200 |
| `:senate` | `Senate` | ~81 |
| `:local_gov` | `LocalGovernment` | ~200 |
| `:isds` | `Isds` (SOAP/DataBox) | ~5,000 |
| `:sanctions` | `EUSanctions`, `OfacSdn`, `UnSanctions` | ~100 |
| `:pep` | `OpenSanctions` | ~2,000 |
| `:top_firms` | `HlidacStatu.list_top_contractors/1` | ~10,000 |
| `:ares_sweep` | `ARES` | ~20,000 |
| `:isir` | `ISIR` | ~5,000 |
| `:court_parties` | `Justice` | ~5,000 |

## Usage

### Client/Loader Pipeline

```elixir
# Fetch raw data for a source group
{:ok, run} = PrismaticDd.Client.fetch_group(:forbes)

# Load fetched data into entities
{:ok, run} = PrismaticDd.Loader.load_group(:forbes)

# Full pipeline (fetch + load) via Scheduler
PrismaticDd.Scheduler.trigger(:forbes)

# Dry run (preview without side effects)
{:ok, run} = PrismaticDd.Client.fetch_group(:parliament, dry_run: true)
{:ok, stats} = PrismaticDd.Loader.load_group(:parliament, dry_run: true)

# Force reload (ignore content hash diff)
{:ok, run} = PrismaticDd.Loader.load_group(:senate, force: true)

# Fetch all groups
{:ok, runs} = PrismaticDd.Client.fetch_all()

# Scheduler control
PrismaticDd.Scheduler.pause()
PrismaticDd.Scheduler.resume()
{:ok, status} = PrismaticDd.Scheduler.status()
```

### Source Registry

```elixir
# List all registered sources
{:ok, sources} = PrismaticDd.SourceRegistry.list_sources()

# Sources by group
{:ok, sources} = PrismaticDd.SourceRegistry.sources_by_group(:forbes)

# Get group list with counts
{:ok, groups} = PrismaticDd.SourceRegistry.get_groups()

# Lookup by slug
{:ok, {module, config}} = PrismaticDd.SourceRegistry.get_source("forbes-cz")
```

### Repo Operations

```elixir
# Entity counts by group
PrismaticDd.Repo.entity_counts()
# => [%{source_group: "forbes", count: 100}, ...]

# Diff detection
PrismaticDd.Repo.diff_fetch_records("parliament")
# => %{"source_id_1" => :new, "source_id_2" => :unchanged, "source_id_3" => :changed}

# Pipeline runs
PrismaticDd.Repo.list_load_runs(source_group: "forbes", limit: 10)
```

## LiveView Dashboard

**Route**: `/hub/dd/pipeline`

Dense real-time dashboard with:
- Source group grid (10 groups, color-coded, entity counts)
- Pipeline controls (fetch/load/full per group or all)
- Scheduler status (pause/resume, next run times)
- Grid + table view modes
- Real-time PubSub updates via "dd:pipeline" topic
- Selected group detail panel

**All DD routes** (under `/hub` scope):
- `/hub/dd` - DD Dashboard (overview)
- `/hub/dd/cases` - Case list with filtering and sorting
- `/hub/dd/cases/new` - Create new investigation case
- `/hub/dd/cases/:id` - Case detail with tabs (overview, entities, graph, timeline)
- `/hub/dd/cases/:case_id/investigate` - Iterative investigation workflow
- `/hub/dd/entities` - Entity management
- `/hub/dd/graph` - Interactive relationship explorer
- `/hub/dd/investigate` - Quick investigation entry point
- `/hub/dd/pipeline` - Pipeline dashboard
- `/hub/dd/capital` - Capital DD intake
- `/hub/dd/bulk` - Legacy bulk processing

**REST API** (port 4004):
- `GET /api/v1/dd/cases` - List all cases
- `POST /api/v1/dd/cases` - Create case
- `GET /api/v1/dd/cases/:id` - Get case
- `PUT /api/v1/dd/cases/:id` - Update case
- `DELETE /api/v1/dd/cases/:id` - Delete case
- `GET /api/v1/dd/entities` - List entities
- `GET /api/v1/dd/relationships` - List relationships

## Configuration

```elixir
config :prismatic_dd, :scheduler,
  enabled: true,
  intervals: %{
    sanctions: 1,        # hours
    parliament: 24,
    senate: 24,
    forbes: 168,         # 7 days
    local_gov: 168,
    isds: 168,           # 7 days (SOAP/DataBox)
    top_firms: 24,
    ares_sweep: 24,
    isir: 24,
    court_parties: 24,
    pep: 24
  }

config :prismatic_dd, :repo, Prismatic.Repo
```

## Mix Tasks

### Bulk Seeding (Legacy)

```bash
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
mix dd.seed.all [--groups forbes,parliament,...] [--skip-pagerank] [--report-only]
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

- `prismatic` - Main platform, Ecto Repo
- `prismatic_osint_core` - OSINT behaviours and schemas
- `prismatic_osint_sources` - Source adapters (ARES, Justice, ForbesCz, etc.)
- `prismatic_power_graph` - Entity graph storage
- `prismatic_osint_business_financial` - Business intelligence

## Testing

```bash
# All DD tests
mix test apps/prismatic_dd/test/

# Bulk processing tests (329 tests)
mix test apps/prismatic_dd/test/prismatic_dd/bulk/

# Pipeline tests
mix test apps/prismatic_dd/test/prismatic_dd/client_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/loader_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/scheduler_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/source_registry_test.exs
mix test apps/prismatic_dd/test/prismatic_dd/repo_test.exs
```

## Links

- **[Main Documentation](../../CLAUDE.md)** - Platform architecture
- **[Web Interface](../prismatic_web/CLAUDE.md)** - LiveView dashboards
- **[OSINT Core](../prismatic_osint_core/CLAUDE.md)** - Core behaviours
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[PowerGraph](../prismatic_power_graph/CLAUDE.md)** - Graph storage

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
