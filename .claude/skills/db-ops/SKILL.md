---
name: db-ops
description: Database operations - migrations, rollbacks, seeds, health checks, query analysis across PostgreSQL/ETS/KuzuDB
argument-hint: [OPERATION] [--repo=name] [--step=N] [--seed] [--analyze]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: platform-ops
---

## Database Operations for Prismatic Platform

Multi-backend database management across PostgreSQL, ETS, Redis, Meilisearch, and KuzuDB.

## Core Operations

### Migrations
```bash
# Run pending migrations
/db-ops migrate

# Rollback last migration
/db-ops rollback

# Rollback N steps
/db-ops rollback --step=3

# Create new migration
/db-ops create-migration add_security_ratings

# Migration status
/db-ops status
```

### Seed Data
```bash
# Run seeds
/db-ops seed

# Seed specific repo
/db-ops seed --repo=PrismaticDD.Repo
```

### Health Check
```bash
# Check all database connections
/db-ops health

# Analyze slow queries
/db-ops analyze
```

### Query Analysis
```bash
# EXPLAIN ANALYZE for slow queries
/db-ops explain "SELECT * FROM investigations WHERE status = 'active'"
```

## Key Commands

```bash
mix ecto.migrate                    # Run migrations
mix ecto.rollback                   # Rollback last
mix ecto.rollback --step=N          # Rollback N steps
mix ecto.gen.migration NAME         # Create migration
mix ecto.create                     # Create database
mix ecto.drop                       # Drop database (DESTRUCTIVE)
mix ecto.reset                      # Drop + create + migrate
mix ecto.dump                       # Dump schema
mix ecto.load                       # Load schema
```

## Storage Backends

| Backend | App | Use Case |
|---------|-----|----------|
| **PostgreSQL** | prismatic_storage_ecto | Primary relational data |
| **ETS** | prismatic_storage_ets | Fast in-memory cache |
| **Redis** | prismatic_storage_redis | Distributed cache |
| **Meilisearch** | prismatic_storage_meilisearch | Full-text search |
| **KuzuDB** | prismatic_storage_kuzudb | Graph relationships |

## Key Paths

- **Storage core**: `apps/prismatic_storage_core/` (traits, protocols)
- **Ecto adapter**: `apps/prismatic_storage_ecto/`
- **Migrations**: `apps/*/priv/repo/migrations/`
- **Seeds**: `apps/*/priv/repo/seeds.exs`
- **Repos**: Search for `use Ecto.Repo` in source

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
