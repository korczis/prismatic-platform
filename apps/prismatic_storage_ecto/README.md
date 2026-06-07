# PrismaticStorageEcto — PostgreSQL adaptér s ACID transakcemi

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_ecto` je **produkční PostgreSQL adaptér** pro Prismatic Storage, postavený nad Ecto ORM. Poskytuje plnou ACID konzistenci, schémové migrace verzované v gitu, foreign-key relace, transakce s automatickým rollbackem a typovou bezpečnost přes Ecto changesety. Toto je páteřní úložiště pro veškerá data, která musí přežít restart, vyžadují relační dotazy přes JOINy nebo potřebují garantovanou atomicitu napříč více tabulkami.

**Použití na platformě:** uživatelské účty a session management, M&A deal pipeline (deal → entity → finding → evidence relace), DD investigation case storage, audit logy regulovaných operací (CER/NIS2 compliance), finanční záznamy a strukturovaný obsah s vazbami. Implementuje pět ze šesti storage traits — chybí pouze `Observable` (notifikace změn), pro které se používá ETS nebo Phoenix.PubSub.

**Výkonové charakteristiky:** 2–10 ms pro jednoduché dotazy, 10–100 ms pro komplexní JOINy, propustnost přes 20 000 INSERT/s s prepared statements, plná souběžnost čtení i zápisu díky PostgreSQL MVCC, automatické query caching. Connection pooling řešen DBConnection s konfigurovatelnou velikostí poolu (default 10).

**Operační kontext:** Tento adaptér je **strategicky preferován pro perzistenci** — když je třeba rozhodnout "kam to uložit", odpověď je obvykle Ecto, pokud nemáme specifický důvod pro graf (KuzuDB), fulltext (Meilisearch) nebo cache (ETS). Migrace se spouštějí přes `mix ecto.migrate`, hot-reload konfigurace přes `PrismaticStorage.Config.update_adapter_config/2`. Doctrine NMND vyžaduje, aby všechny migrace byly reverzibilní (down/2 implementováno).

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Original English content

# PrismaticStorageEcto
## Abstract

Ecto storage abstraction layer providing SQL database integration, migrations, and relational data management.

Production-grade PostgreSQL storage adapter using Ecto for ACID transactions and relational data management.

---

## Overview

PrismaticStorageEcto provides a robust storage adapter implementation for PostgreSQL through Ecto, Elixir's premier database wrapper. This adapter offers full ACID transaction support, schema migrations, and optimized query performance for production applications. For example, it's perfect for web applications requiring persistent user data, e-commerce platforms, and enterprise systems with complex business logic.

## Traits Implemented

- **Storable**: Persistent put/get/delete operations with PostgreSQL storage
- **Identifiable**: Primary key management and existence checks
- **Queryable**: Complex relational queries with Ecto Query DSL
- **Streamable**: Efficient streaming operations for large datasets
- **Transactional**: Full ACID transaction support with rollback capabilities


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
# Store structured data
user_data = %{name: "John Doe", email: "john@example.com", created_at: DateTime.utc_now()}
{:ok, _} = PrismaticStorage.put(:ecto, "users:123", user_data)

# Retrieve data
{:ok, user} = PrismaticStorage.get(:ecto, "users:123")
```elixir

### Query Example with Ecto DSL

```elixir
# Complex relational query
query = from u in "users",
        where: u.active == true,
        order_by: [desc: u.created_at],
        limit: 100

{:ok, active_users} = PrismaticStorage.query(:ecto, query)
```text

### Streaming Large Datasets Example

```elixir
# Stream large result sets efficiently
PrismaticStorage.stream(:ecto, {:users, active: true})
|> Stream.chunk_every(1000)
|> Stream.map(&process_user_batch/1)
|> Stream.run()
```text

### Transaction Example

```elixir
# Multi-table atomic operations
PrismaticStorage.transaction(:ecto, fn ->
  {:ok, _} = PrismaticStorage.put(:ecto, "users:123", user_data)
  {:ok, _} = PrismaticStorage.put(:ecto, "profiles:123", profile_data)
  {:ok, _} = PrismaticStorage.put(:ecto, "settings:123", settings_data)
end)
```text

### Advanced Query Example

```elixir
# Join queries with aggregations
query = """
SELECT u.name, COUNT(o.id) as order_count, SUM(o.total) as total_spent
FROM users u
LEFT JOIN orders o ON u.id = o.user_id
WHERE u.created_at >= $1
GROUP BY u.id, u.name
HAVING COUNT(o.id) > 0
ORDER BY total_spent DESC
"""

{:ok, results} = PrismaticStorage.query(:ecto, {query, [DateTime.add(DateTime.utc_now(), -30, :day)]})
```text

## Performance Characteristics

- **Latency**: 2-10ms for simple queries, 10-100ms for complex joins
- **Throughput**: >20,000 inserts per second with prepared statements
- **Connection Pooling**: Configurable connection pool with DBConnection
- **Query Optimization**: Automatic prepared statements and query caching
- **Concurrent Access**: Full read/write concurrency with MVCC

## Use Cases

- **Web Applications**: User data, session management, application state
- **Enterprise Systems**: Business data with complex relationships
- **Financial Applications**: Transaction processing with ACID guarantees
- **Content Management**: Structured content with relational integrity
- **Analytics**: Structured data analysis with SQL capabilities

## Configuration

```elixir
config :prismatic_storage_ecto, PrismaticStorageEcto.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_dev",
  pool_size: 20,
  timeout: 60_000,
  ownership_timeout: 60_000
```text

## Schema Migrations

```elixir
# Create migration
mix ecto.gen.migration create_storage_table

# Run migrations
mix ecto.migrate
```elixir

## Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_storage_ecto, "~> 1.0"},
    {:ecto_sql, "~> 3.0"},
    {:postgrex, "~> 0.15"}
  ]
end
```text

## Testing

This adapter includes comprehensive integration tests using real PostgreSQL instances:

```bash
# Run integration tests
cd apps/prismatic_storage_ecto
mix test test/integration/
```

## AIAD Integration

This adapter provides **ACID-compliant persistent storage** for the AIAD ecosystem.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **database-architect** | Schema design | Domain Expertise |
| **migration-specialist** | Data migrations | Tactical |
| **query-optimizer** | Query performance | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/migrate` | Database migrations |
| `/analyze` | Query analysis |
| `/health` | Connection health check |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- All transactions must complete or fully rollback
- Schema migrations must be reversible
- Connection pool health strictly monitored

---

_Prismatic Storage Ecto provides enterprise-grade PostgreSQL persistence with full ACID compliance._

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
- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_tracking`](../prismatic_tracking/README.md)
- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- `prismatic_storage_ecto` _(this app)_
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

- `PrismaticStorageEcto`
- `PrismaticStorageEcto.Application`
<!-- /RDME:MODULE-INDEX -->
