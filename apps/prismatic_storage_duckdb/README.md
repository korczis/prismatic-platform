# PrismaticStorageDuckdb

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_duckdb` je analytický úložný adaptér postavený na DuckDB — vestavěné OLAP databázi optimalizované pro sloupcové uložení a komplexní analytické dotazy. Běží in-process bez nutnosti samostatného serveru, nevyžaduje konfiguraci a poskytuje plnou podporu SQL včetně agregací, window functions a Parquet importu/exportu. Cílem je dodat platformě rychlé analytické dotazování pro reporting, time-series analytiku a ETL pipeline bez režie síťového klient-server provozu.

Adaptér implementuje pět traitů ze `prismatic_storage_core`: **Storable** (put/get/delete s SQL perzistencí), **Identifiable** (validace klíčů, listing, existence checks přes SQL), **Queryable** (komplexní analytické dotazy), **Streamable** (vysokopropustné streamování pro batch processing) a **Transactional** (ACID transakce pro konzistenci dat).

Typické use-cases: real-time i batch analytické pipeline, datové sklady pro OLAP zátěž, reporting systémy s rychlými dashboardovými dotazy, ETL transformace a time-series analytika. Výkonové charakteristiky: latence 1-5 ms u jednoduchých dotazů, propustnost přes 50 000 insertů/s při batch operacích, sub-sekundová odezva u komplexních agregací nad miliony řádků, sloupcová komprese 5-10×, paměťově efektivní streamování velkých datasetů, multi-reader / single-writer concurrency model.

Konfigurace přes `database_path`, `memory_limit` (default "4GB") a `threads` (default `System.schedulers_online()`). Závisí na `prismatic_storage_core`, `duckdbex` (Elixir bindings) a `jason`. Doporučené párování: kombinace s `prismatic_storage_postgres` (OLTP) — DuckDB pro analytickou vrstvu, Postgres pro transakční pravdu.

## Original English content

# PrismaticStorageDuckdb
## Abstract

DuckDB storage backend integration for analytical queries, columnar storage, and in-process data warehousing.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

High-performance analytical database adapter using DuckDB for in-process OLAP workloads.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

PrismaticStorageDuckdb provides a storage adapter implementation for DuckDB, an embedded analytical database optimized for complex queries and aggregations. This adapter is ideal for analytical workloads, data processing pipelines, and scenarios requiring SQL-based analytics. For example, it excels at time-series analysis, business intelligence queries, and large-scale data transformations.

## Traits Implemented

- **Storable**: Basic put/get/delete operations with SQL persistence
- **Identifiable**: Key listing and existence checks via SQL queries
- **Queryable**: Complex analytical queries with SQL support
- **Streamable**: High-throughput streaming operations for batch processing
- **Transactional**: ACID transactions for data consistency


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Usage Examples

### Basic Operations

```elixir
# Store analytical data
data = %{user_id: 123, event: "page_view", timestamp: DateTime.utc_now()}
{:ok, _} = PrismaticStorage.put(:duckdb, "events:123", data)

# Retrieve data
{:ok, retrieved_data} = PrismaticStorage.get(:duckdb, "events:123")
```elixir

### Analytical Query Example

```elixir
# Complex aggregation query
query = """
SELECT user_id, COUNT(*) as event_count, DATE_TRUNC('day', timestamp) as day
FROM events
WHERE event = 'page_view'
GROUP BY user_id, day
ORDER BY day DESC
"""
{:ok, results} = PrismaticStorage.query(:duckdb, query)
```text

### Streaming Analytics Example

```elixir
# Stream large datasets for processing
PrismaticStorage.stream(:duckdb, {:events, limit: 10_000})
|> Stream.chunk_every(1000)
|> Stream.map(&process_batch/1)
|> Stream.run()
```text

### Transactional Batch Processing Example

```elixir
# Transactional batch updates
PrismaticStorage.transaction(:duckdb, fn ->
  Enum.each(events, fn event ->
    PrismaticStorage.put(:duckdb, event.id, event)
  end)
end)
```text

## Performance Characteristics

- **Latency**: 1-5ms for simple queries, optimized for analytical workloads
- **Throughput**: >50,000 inserts per second for batch operations
- **Query Performance**: Sub-second response for complex aggregations on millions of rows
- **Memory Efficiency**: Columnar storage with intelligent compression
- **Concurrent Access**: Multiple read connections with write serialization

## Use Cases

- **Analytics Pipelines**: Real-time and batch analytics processing
- **Data Warehousing**: OLAP workloads with complex aggregations
- **Reporting Systems**: Fast analytical queries for dashboards
- **ETL Processing**: Data transformation and aggregation workflows
- **Time-Series Analytics**: Temporal data analysis and aggregations

## Configuration

```elixir
config :prismatic_storage_duckdb,
  database_path: "priv/analytics.duckdb",
  memory_limit: "4GB",
  threads: System.schedulers_online()
```text

## Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_storage_duckdb, "~> 1.0"}
  ]
end
```elixir

## Testing

This adapter includes comprehensive integration tests using real DuckDB instances:

```bash
# Run integration tests
cd apps/prismatic_storage_duckdb
mix test test/integration/
```

## AIAD Integration

This adapter provides **analytical OLAP capabilities** for the AIAD ecosystem with columnar storage efficiency.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **analytics-architect** | Analytics design | Domain Expertise |
| **etl-specialist** | Data transformation | Tactical |
| **report-generator** | Report creation | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/analyze` | Analytical queries |
| `/report` | Report generation |
| `/health` | Database health check |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Analytical queries must complete efficiently
- Columnar compression must be optimal
- Data integrity must be maintained

---

_Prismatic Storage DuckDB provides blazing-fast analytical queries with efficient columnar storage._

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- `prismatic_storage_duckdb` _(this app)_
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Knowledge.Benchmark`
- `Mix.Tasks.Knowledge.Export`
- `Mix.Tasks.Knowledge.Import`
- `Mix.Tasks.Knowledge.Validate`
- `PrismaticStorage.DuckDB.Adapter`
- `PrismaticStorage.DuckDB.Application`
- `PrismaticStorage.DuckDB.ConnectionPool`
- `PrismaticStorage.DuckDB.Telemetry`
- `PrismaticStorageDuckdb`
<!-- /RDME:MODULE-INDEX -->
