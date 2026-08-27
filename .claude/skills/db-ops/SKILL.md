---
name: db-ops
description: Run Ecto migrations and rollbacks, seed data, back up and restore PostgreSQL, and check storage-adapter health across the platform's polyglot persistence layer. Use for any schema change, backup/restore, or database operational task.
argument-hint: [migrate | rollback | seed | backup | restore-drill | health]
disable-model-invocation: true
---

# /db-ops — Database Operations Hub

Single entry point for schema migrations, seeding, backup/restore, and storage-adapter
health across PostgreSQL and the platform's other storage backends. Absorbs the former
`backup` and `migrate-db` skills. Human-invoked only — migrations and restores are
irreversible or externally visible.

## Subcommand routing

| Input | Action |
|-------|--------|
| `/db-ops migrate` | Run pending Ecto migrations |
| `/db-ops rollback [--step=N]` | Roll back the last (or N) migrations |
| `/db-ops seed` | Run seed data |
| `/db-ops backup` | PostgreSQL backup |
| `/db-ops restore-drill` | Prove the backup restores cleanly (throwaway DB) |
| `/db-ops health` | Storage adapter health check |

---

## MIGRATIONS (Ecto)

```bash
mix ecto.create                     # Create database
mix ecto.migrate                    # Run pending migrations
mix ecto.rollback                   # Roll back last migration
mix ecto.rollback --step=3          # Roll back N steps
mix ecto.gen.migration add_thing    # Create a new migration
mix ecto.reset                      # Drop + create + migrate (dev/test only)
```

Migration directories are per-app: `apps/prismatic/priv/repo/migrations/`,
`apps/prismatic_web/priv/repo/migrations/`, `apps/prismatic_cer/priv/repo/migrations/`,
`apps/sparkline/priv/repo/migrations/`, plus root `priv/repo/migrations/` — check which
app owns the schema before generating a migration.

### Reversibility rule (repository invariant)

**Every migration must be reversible.** Prefer symmetric `up`/`down`, or a single
`change/0` that Ecto can invert automatically. If a migration cannot be inverted
mechanically (e.g. destructive data transforms), write an explicit `down/0` that
restores equivalent state, or split the irreversible step into a separate,
clearly-labeled migration reviewed on its own.

### Production index creation

Adding an index to a large, live table must not lock writes. Use
`@disable_ddl_transaction true` plus `concurrently: true`, matching real migrations in
this repo (e.g. `apps/prismatic/priv/repo/migrations/20260312145000_database_performance_revolution_indexes.exs`):

```elixir
defmodule Prismatic.Repo.Migrations.AddSomeIndex do
  use Ecto.Migration
  @disable_ddl_transaction true
  @disable_migration_lock true

  def change do
    create index(:investigations, [:status], concurrently: true)
  end
end
```

---

## SEED DATA

```bash
mix run priv/repo/seeds.exs          # standard Ecto seed entrypoint
```

Seed files live at `apps/*/priv/repo/seeds.exs` per app.

---

## BACKUP / RESTORE

Real, checksummed PostgreSQL backup tooling in `docs/infrastructure/postgres-backup/scripts/`:

```bash
scripts/10-backup.sh          # pg_dump -Fc (custom format) + globals, sha256-checksummed,
                               # keeps the 7 newest dumps, TimescaleDB-aware
scripts/20-restore-drill.sh   # restores the newest dump into a THROWAWAY db, verifies
                               # checksum + TimescaleDB pre/post-restore hooks, drops it after
scripts/30-schedule.sh        # installs a daily backup as a user systemd timer (03:30);
                               # the restore drill is deliberately NOT auto-scheduled
```

Run `20-restore-drill.sh` on a schedule (weekly / pre-release) — a backup that has never
been restored is not verified. Never point the restore drill at a real database; it
guards its target explicitly (`guard_restore_target`).

---

## STORAGE ADAPTER HEALTH

Platform storage is polyglot — `PrismaticStorage.Health` (`apps/prismatic_storage/lib/prismatic_storage/health.ex`)
provides per-adapter and system-wide checks:

```elixir
PrismaticStorage.Health.check_adapter(adapter)
PrismaticStorage.Health.check_all_adapters()
PrismaticStorage.Health.system_health_summary()
```

```bash
mix storage.validate               # contract-test coverage across all storage adapters
mix storage.validate --adapter ets
mix storage.validate --verbose
```

## Storage backends

| Backend | App | Use case |
|---------|-----|----------|
| **PostgreSQL** | `prismatic_storage_ecto` | Primary relational data (TimescaleDB extensions) |
| **ETS** | `prismatic_storage_ets` | In-memory cache, first tier |
| **DETS / Mnesia (Memento)** | in-process | Disk-backed and distributed cache tiers |
| **Cachex** | in-process | Application-level cache when ETS/DETS/Mnesia aren't enough |
| **Meilisearch** | `prismatic_storage_meilisearch` | Full-text search |
| **KuzuDB** | `prismatic_storage_kuzudb` | Graph relationships |
| **DuckDB** | `prismatic_storage_duckdb` | Analytical/columnar queries |

Caching escalates ETS -> DETS -> Mnesia/Memento -> Cachex as needs grow; there is no
Redis dependency in the active caching path.

## Key paths

- Storage core (traits/protocols): `apps/prismatic_storage_core/`
- Ecto adapter: `apps/prismatic_storage_ecto/`
- Migrations: `apps/*/priv/repo/migrations/`
- Backup scripts: `docs/infrastructure/postgres-backup/scripts/`
- Repos: search for `use Ecto.Repo` in source

---

## Rules

- Never run `mix ecto.reset` or `mix ecto.drop` outside dev/test.
- Every new migration must be reversible (see rule above) — no one-way `change/0` blocks
  on production-scale tables without a tested `down/0`.
- Concurrent index builds on production tables always use
  `@disable_ddl_transaction true` + `concurrently: true`.
- Verify a backup by restoring it (`20-restore-drill.sh`), not by trusting the dump file exists.
- Do not invoke this skill automatically — schema and data changes are human decisions.
