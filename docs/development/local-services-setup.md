# Lokální backing services — PostgreSQL 18 + TimescaleDB + Meilisearch

**Verze**: 1.0.0
**Poslední aktualizace**: 2026-08-15
**Platí pro**: lokální vývojářskou stanici (macOS / Apple Silicon / Homebrew)

> 🇨🇿 **Účel**: Tento dokument popisuje kanonické nastavení lokálních služeb, na kterých
> umbrella závisí při `iex -S mix phx.server`. Cílem je **jeden** Postgres cluster
> spravovaný Homebrew (žádné soubežné Postgres.app / postgresql@16 / postgresql@17),
> TimescaleDB dostupné jako rozšíření a Meilisearch vyladěný pro lokální vývoj.
> Kompletní provisioning je skriptovaný — ruční kroky nejsou potřeba.

---

## TL;DR

```bash
scripts/dev/provision-local-services.sh   # idempotentní provisioning
mix ecto.migrate
iex -S mix phx.server
```

Ověření bez zápisu: `scripts/dev/provision-local-services.sh --check`

---

## 🇨🇿 Proč tato podoba (rozhodnutí a jejich důvody)

Historicky na stanici koexistovaly **čtyři** Postgres instalace: Postgres.app
(verze 13–17), `postgresql@16` a `postgresql@17` z Homebrew. Na portu 5432 běžela
Postgres.app, zatímco obě brew služby byly ve stavu `error` — a `psql` v `PATH`
ukazovalo na Postgres.app, takže CLI a služba mohly mířit jinam. To je přesně ta
třída nejasností, kterou doktrína NMND zakazuje: prostředí, které o sobě lže.

Nová podoba je záměrně nudná: **jeden cluster, jeden vlastník, jedna cesta.**

| Rozhodnutí | Důvod |
|---|---|
| PostgreSQL 18 (Homebrew, keg-only) | Nejnovější stabilní řada; TimescaleDB 2.29 ji podporuje |
| Bootstrap superuser `postgres` | `config/dev.exs` očekává `username: "postgres"` — cluster tedy odpovídá konfiguraci beze změny kódu |
| ICU locale `en-US`, UTF8 | Shoduje se s předchozím clusterem → žádné změny řazení/collation |
| `include_dir = 'conf.d'` | `timescaledb-tune` lze kdykoli spustit znovu, aniž přepíše projektové ladění |
| `trust` v `pg_hba.conf` | Cluster poslouchá jen na localhost; nulové tření pro vývoj (viz níže) |
| Meilisearch bez master key | `config/dev.exs` má `api_key` fallback `nil` — konfigurace a realita se shodují |

---

## Component versions

| Component | Version | Managed by |
|---|---|---|
| PostgreSQL | 18.4 | `brew services` (`postgresql@18`, keg-only) |
| TimescaleDB | 2.29.1 | `timescale/tap` (source build) |
| Meilisearch | 1.43.1 | `brew services` |

Paths:

| Item | Path |
|---|---|
| PG data directory | `$HOMEBREW_PREFIX/var/postgresql@18` |
| PG project tuning | `$HOMEBREW_PREFIX/var/postgresql@18/conf.d/prismatic.conf` |
| PG host-based auth | `$HOMEBREW_PREFIX/var/postgresql@18/pg_hba.conf` |
| PG log | `$HOMEBREW_PREFIX/var/log/postgresql@18.log` |
| Meilisearch config | `$HOMEBREW_PREFIX/var/config.toml` |
| Meilisearch data | `$HOMEBREW_PREFIX/var/meilisearch/data.ms` |
| Meilisearch log | `$HOMEBREW_PREFIX/var/log/meilisearch.log` |

---

## PostgreSQL tuning

`timescaledb-tune` was run against a deliberately understated budget
(`--memory=8GB --cpus=8`) rather than the machine's full 24 GB. The cluster shares
the box with the BEAM, umbrella compiles and browsers; handing Postgres 25% of real
RAM would starve the dev loop this tuning exists to protect (FAST pillar).

Resulting headline settings: `shared_buffers=2GB`, `effective_cache_size=6GB`,
`maintenance_work_mem=1GB`, `max_connections=300`, `max_locks_per_transaction=256`.

`max_connections=300` is deliberately generous: the umbrella starts several Ecto
repos, each with its own pool, and **multiple worktree sessions run concurrently**
against this one cluster (see the Worktree OS doctrine). The stock 100 exhausts fast.

### Project overrides (`conf.d/prismatic.conf`)

| Setting | Value | Rationale |
|---|---|---|
| `listen_addresses` | `localhost` | Never reachable off-box (SEAL) |
| `shared_preload_libraries` | `timescaledb,pg_stat_statements` | `pg_stat_statements` **must** be preloaded; migrations `CREATE EXTENSION` it |
| `synchronous_commit` | `off` | Large win for test-suite churn; dev data is disposable |
| `fsync` | `on` | Deliberately kept on — `fsync=off` risks an unrecoverable cluster, which is a far worse trade than losing the last few dev transactions |
| `wal_compression` | `on` | Cheap on Apple Silicon, less disk churn |
| `log_min_duration_statement` | `500ms` | Slow-query evidence for the PERF pillar |

### `pg_hba.conf` — local development posture

`initdb` is run with `--auth-host=scram-sha-256`, and the provisioning script
then **replaces** `pg_hba.conf` so all local connections use `trust`. This is not
cosmetic: without it every `psql -h localhost` call in the script's own database
and extension setup would prompt for a password and stall.

Two consequences worth stating explicitly:

1. **`trust` means the password is ignored, not required.** The
   `password: "postgres"` in `config/dev.exs` keeps working verbatim — Postgres
   simply never checks it. No code change, no `PGPASSWORD` in scripts, `psql` just
   connects.
2. **Non-local connections are `reject`ed outright**, not merely unauthenticated.
   That is defence in depth: if `listen_addresses` is ever widened by accident, the
   HBA rules still refuse the connection instead of falling through to a weaker rule.

The pristine `initdb` version is preserved at `pg_hba.conf.initdb-orig`.

> ⚠️ This posture is correct **only** because the cluster is localhost-bound on a
> single-user workstation. Never transplant this file to staging or production.

---

## Meilisearch tuning

Configuration lives at `$HOMEBREW_PREFIX/var/config.toml`, **generated by the
provisioning script**. It is read because the Homebrew LaunchAgent sets
`WorkingDirectory=$HOMEBREW_PREFIX/var` and Meilisearch loads `./config.toml`
from its cwd. **This is intentional**: `brew services` regenerates the plist on
every restart, so tuning placed in the plist would be silently lost. The config
file survives.

> The script overwrites this file on every run. Hand edits will be lost — change
> the heredoc in `scripts/dev/provision-local-services.sh` instead.

| Setting | Value | Rationale |
|---|---|---|
| `env` | `development` | No master key required; matches `api_key: nil` in dev config |
| `http_payload_size_limit` | `512 MiB` | `Prismatic.OSINT.SourcesInitializer` bulk-loads ~27K sources in one batch; the 100 MB default can be exceeded |
| `max_indexing_memory` | `4 GiB` | Default is ⅔ of RAM (~16 GiB) — far too greedy next to the BEAM |
| `max_indexing_threads` | `4` | Leaves cores for umbrella compiles during indexing |
| `schedule_snapshot` | `false` | Dev indexes are rebuilt by the indexers; snapshots are waste |
| `no_analytics` | `true` | No telemetry off-box |
| `experimental_enable_metrics` | `true` | Exposes `/metrics` for local OTEL work |

Verify the config is actually being read — `/metrics` returns `200` only when
`experimental_enable_metrics` was picked up:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:7700/metrics   # expect 200
```

---

## 🇨🇿 TimescaleDB — důležitá změna chování

Migrace v repozitáři **samy detekují** dostupnost rozšízení a dosud se přeskakovaly,
protože TimescaleDB nebyl nainstalován:

- `20250930215050_enable_timescaledb_and_convert_analytics.exs` — dotazuje se na
  `pg_available_extensions`, jinak vypíše `⚠️ TimescaleDB extension not available. Skipping...`
- `20250930215114_create_continuous_aggregates.exs` — dotazuje se na `pg_extension`

Po této instalaci **detekce uspěje** a migrace skutečně vytvoří hypertables,
compression policies a continuous aggregates. To je záměr — dva dosud latentní
`time_bucket()` dotazy tím přestávají být minou:

- `apps/prismatic/lib/prismatic/agents/schema/agent_metric.ex:185`
- `apps/prismatic/lib/prismatic/visitor_intelligence.ex:149`

Na čistém Postgresu by obojí selhalo s `function time_bucket does not exist`.

Výjimka: hypertables v `20260224000001_create_ai_drift_schema.exs` zůstávají za
přepínačem `ENABLE_TIMESCALEDB=true` (výchozí vypnuto) — ten se instalací nemění.

---

## Databases

Provisioned by the script; extension sets differ per database.

| Database | Extensions | Required for boot? |
|---|---|---|
| `prismatic_dev` | `uuid-ossp`, `pg_trgm`, `btree_gin`, `pg_stat_statements`, `pgcrypto`, `timescaledb` | ✅ yes |
| `ai_drift_dev` | `uuid-ossp`, `pgcrypto`, `btree_gin`, `pg_trgm` | ✅ yes |
| `prismatic_ir_pvm_dev` | `uuid-ossp`, `pgcrypto`, `btree_gin`, `pg_trgm` | ✅ yes |
| `hawkeye_dev` | as above | ⛔ only with `START_PRISMATIC_HAWKEYE=true` |
| `sparkline_dev` | `citext`, `pgcrypto` | ⛔ only with `SPARKLINE_DATABASE_URL` set |
| `prismatic_web_dev` | as `prismatic_dev` | ⛔ alias repo, not separately started |

`*_test` counterparts are created for each.

---

## 🇨🇿 Co je volitelné (a degraduje elegantně)

Tyto služby **neblokují** start aplikace — pokud neběží, aplikace nastartuje:

- **Meilisearch** — indexery selžou tiše, `SourcesInitializer` zaloguje ERROR
  (`osint_sources_load: loaded 0`) a pokračuje se stavem `:loaded_empty`
- **Redis, Ollama** — asynchronní reconnect, jen hlučné logy
- **KuzuDB** (`KUZU_ENABLED`), **DuckDB** — ve výchozím stavu se nespouští

Naproti tomu **PostgreSQL blokuje**: `Prismatic.Repo` je první dítě
`InfrastructureSupervisor` v režimu `:rest_for_one`, takže jeho selhání shodí start.

### Optional: Meilisearch-backed glossary

`Prismatic.Glossary.GlossaryIndexer` starts **only** when `MEILISEARCH_HOST` is
set (`application_supervisor.ex:235`). It keys off `MEILISEARCH_HOST`
specifically — `MEILISEARCH_URL` does **not** enable it. Left unset by default:

```bash
MEILISEARCH_HOST=http://localhost:7700 iex -S mix phx.server
```

---

## Ports

`mix phx.server` starts every endpoint in the umbrella. Any `:eaddrinuse` aborts
the boot — this is the most common non-database failure, especially with
concurrent worktree sessions.

| Port | Endpoint |
|---|---|
| 4000 | `PrismaticWeb.Endpoint` (`PORT`) |
| 4002 | `SparklineWeb.Endpoint` |
| 4004 | `PrismaticApi.Endpoint` (no env override) |
| 4005 | `PerimeterWeb.Endpoint` (`PERIMETER_PORT`) |
| 4006 | `PrismaticPerimeterWeb.Endpoint` (`PERIMETER_WEB_PORT`) |
| 4007 | `AppIdeWeb.Endpoint` (`APP_IDE_PORT`) |

For parallel worktrees use `source scripts/worktree-env.sh`, which assigns an
isolated `PHX_PORT` / `MIX_BUILD_PATH` per worktree.

---

## Troubleshooting

```bash
brew services list | grep -E 'postgresql@18|meilisearch'   # both should be `started`
tail -50 $HOMEBREW_PREFIX/var/log/postgresql@18.log
tail -50 $HOMEBREW_PREFIX/var/log/meilisearch.log
```

**Meilisearch refuses to start after a version bump.** Its data directory is
version-pinned; a minor upgrade yields
`Your database version (x) is incompatible with your current engine version (y)`.
Dev indexes are disposable, so the fix is to discard and let the indexers rebuild:

```bash
brew services stop meilisearch && rm -rf $HOMEBREW_PREFIX/var/meilisearch/data.ms && brew services start meilisearch
```

**`psql: command not found`** — `postgresql@18` is keg-only. `~/.zshrc` prepends
`$HOMEBREW_PREFIX/opt/postgresql@18/bin`; open a new shell or re-source it.

**`function time_bucket does not exist`** — TimescaleDB is not active in that
database: `CREATE EXTENSION IF NOT EXISTS timescaledb;`

---

## Related

- [Git Worktree Operating System](git-worktree-operating-system.md) — parallel session isolation
- [`scripts/dev/provision-local-services.sh`](../../scripts/dev/provision-local-services.sh)
