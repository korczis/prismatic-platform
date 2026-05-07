---
name: MLOC — Migration Locality
pillar: MLOC
authority: P0 (BLOCKING — pre-commit + CI)
scope: apps/*/priv/repo/migrations/*.exs
created: 2026-05-07
last_updated: 2026-05-07
related_pillars: [HYGIENE, NWB, RDME]
related_policies:
  - .aiad/policies/cdup-component-duplication-prevention.policy.md
  - .aiad/policies/burl-base-url-hygiene.policy.md
  - .aiad/policies/ect-ecto-best-practices.policy.md
enforcement:
  - pre-commit: .githooks/pre-commit.d/49-mloc-migration-locality-check (BLOCKING)
  - mix-task: mix check.doctrines --pillar mloc (CI parity)
  - canonical-dir: apps/prismatic/priv/repo/migrations/
---

# MLOC — Migration Locality

> 🇨🇿 **Manažerské shrnutí**: Před zavedením tohoto pilíře byly Ecto migrace
> rozeseté po více umbrella aplikacích, přestože většina z nich cílila na
> jednu fyzickou databázi spravovanou modulem `Prismatic.Repo`. Aplikace
> jako `prismatic_web` deklarovaly `ecto_repos: [Prismatic.Repo]` a měly
> vlastní `priv/repo/migrations/`, takže `mix ecto.migrate` zapisoval do
> hlavní databáze ze dvou různých adresářů — což vedlo k osmi případům
> divergentních duplicitních migrací (stejný timestamp, různý obsah).
> MLOC zakazuje umisťovat NOVÉ migrační soubory do `priv/repo/migrations/`
> aplikace, která nedefinuje skutečný `use Ecto.Repo` (ne pouhý
> `defdelegate` stub a ne chybějící modul).

## Proclaimed Claim

> A new migration file (`apps/<X>/priv/repo/migrations/<timestamp>_<name>.exs`)
> is FORBIDDEN unless `apps/<X>/lib/` contains a module that uses
> `use Ecto.Repo` directly. Apps whose `<X>.Repo` only delegates to
> `Prismatic.Repo` (or that do not define a Repo module at all) MUST place
> their migrations in `apps/prismatic/priv/repo/migrations/`.

## Why this matters

Audit catalogued 2026-05-07:

- **8 duplicate basenames** across `prismatic_web`, `prismatic`, `prismatic_cer`,
  `ai_drift`, `prismatic_ir_pvm`. Every duplicate had divergent content. The
  most dangerous cases:
  - `20250930215050_enable_timescaledb_and_convert_analytics.exs` — the
    `prismatic_web` copy is an empty no-op stub; the `prismatic` copy enables
    TimescaleDB. Whichever path's `mix ecto.migrate` ran first decided the prod
    schema state.
  - `20251006005507_create_agent_registry_table.exs` — the `prismatic_web` copy
    creates the table with eight fewer columns (no `parent_agent_id`,
    `hierarchy_level`, `total_executions` …).
  - `20260311222316_add_deleted_at_to_investigations.exs` — exists in three
    apps (`prismatic`, `ai_drift`, `prismatic_ir_pvm`); two of those three are
    empty `def change do end` stubs.
- **74 migrations** live in directories whose owning app has no real
  `use Ecto.Repo` module (`prismatic_web`, `prismatic_cer`, `prismatic_audit`,
  `prismatic_kernel`). They are de facto orphaned — `mix ecto.migrate`
  invoked from those apps still targets `Prismatic.Repo`'s database, so
  the file's location encodes nothing about which DB it actually mutates.

The structural problem: an umbrella app's `priv/repo/migrations/` is only
meaningful when that app defines a real Ecto.Repo. When it doesn't, the
directory is a misleading shovel that produces silent schema drift.

## Banned situation (regex — canonical, cited by hook)

The pre-commit hook fails when:

| # | Condition | Detection |
|---|-----------|-----------|
| 1 | A new file `apps/<X>/priv/repo/migrations/*.exs` is staged with `git diff --cached --diff-filter=A` | path glob match |
| 2 | AND `apps/<X>/lib/**/*.ex` contains no line matching `^[[:space:]]*use[[:space:]]+Ecto\.Repo` | recursive grep |
| 3 | AND the migration's first 5 lines do not contain `# MLOC_OK: <reason ≥10 chars>` | head + grep |

## Allowed pattern

Place new migrations in the canonical location:

```
apps/prismatic/priv/repo/migrations/<YYYYMMDDHHMMSS>_<name>.exs
```

If a new umbrella app genuinely owns a separate physical database, define a
real Repo module and start it under the app's supervisor before adding any
migration file:

```elixir
# apps/my_app/lib/my_app/repo.ex
defmodule MyApp.Repo do
  use Ecto.Repo,
    otp_app: :my_app,
    adapter: Ecto.Adapters.Postgres
end
```

Plus `config :my_app, ecto_repos: [MyApp.Repo]` in the app config and a
matching `MyApp.Repo` child spec in `MyApp.Application`.

## Whitelist annotation

For genuinely transitional cases (e.g. a cross-app migration during a
documented schema move), add at the top of the migration file (within
the first five lines):

- `# MLOC_OK: <reason ≥10 chars explaining the transitional intent>`
- The reason MUST NOT contain `TODO`, `FIXME`, `TBD`, or `LATER`.
- The annotation is per-file. The hook silently accepts and the doctrine
  reviewer evaluates the choice during PR review.

## Bypass mechanisms

Three escalating layers, mirroring the CZE/BURL precedent:

| Layer | Mechanism | When |
|---|---|---|
| 1 | `# MLOC_OK: <reason>` in migration head | Genuine cross-app or transitional migration |
| 2 | `[skip-mloc]` in the commit subject | One-off WIP commit being pushed for review |
| 3 | `MLOC_BYPASS=1 git commit ...` | Emergency hot-fix path |

All three are visible in audit (file content / commit log / shell history).
None mute the CI `mix check.doctrines --pillar mloc` full-scan, which
remains the source of truth for repo-wide compliance.

## Existing legitimate exceptions (pre-MLOC orphans)

74 migrations across `prismatic_web`, `prismatic_cer`, `prismatic_audit`, and
`prismatic_kernel` predate this policy. They are NOT auto-rejected — the
hook only inspects newly-ADDED files in staged mode. The full-scan mode
(`mix check.doctrines --pillar mloc`) reports them as outstanding work,
tracked separately under the migration-consolidation initiative.

The convergence target:

| Directory | Current count | Target | Reason |
|---|---|---|---|
| `apps/prismatic/priv/repo/migrations/` | 102 | 102+ | CANONICAL — keep |
| `apps/prismatic_web/priv/repo/migrations/` | 54 | 0 | `PrismaticWeb.Repo` is a delegating stub |
| `apps/prismatic_cer/priv/repo/migrations/` | 2 | 0 | `PrismaticCer.Repo` is a delegating stub |
| `apps/prismatic_audit/priv/repo/migrations/` | 1 | 0 | No Repo module exists |
| `apps/prismatic_kernel/priv/repo/migrations/` | 1 | 0 | No Repo module exists |
| `apps/sparkline/priv/repo/migrations/` | 19 | 19+ | `Sparkline.Repo` real, isolated DB |
| `apps/prismatic_ir_pvm/priv/repo/migrations/` | 11 | 11+ | `PrismaticIrPvm.Repo` real |
| `apps/prismatic_prisc/priv/repo/migrations/` | 5 | 5+ | `PrismaticPrisc.Repo` real |
| `apps/prismatic_hawkeye/priv/repo/migrations/` | 2 | 2+ | `PrismaticHawkeye.Repo` real |
| `apps/ai_drift/priv/repo/migrations/` | 1 | 1+ | `AiDrift.Repo` real (uses `migration_source:`) |

## Enforcement

### 1. Pre-commit hook (BLOCKING)

`.githooks/pre-commit.d/49-mloc-migration-locality-check` inspects staged
ADDED files and rejects any migration placed under an app without a real
`use Ecto.Repo`. Uses `git diff --cached --diff-filter=A` so modifications
to existing migrations are out of scope (NWB pillar handles that case).

### 2. Mix task (CI parity)

`mix check.doctrines --pillar mloc` runs the same check in full-scan mode
across the entire tree, returning a `{:violations, [...]}` list for every
migration in an illegitimate directory. Wired into the umbrella's `:mloc`
pillar by `apps/prismatic/lib/mix/tasks/check/doctrines/mloc.ex`.

### 3. mix.exs precommit alias

`mix.exs:500` includes `mloc` in the comma-separated pillar list passed to
`check.doctrines --changed`, making it BLOCKING in the standard `mix check.precommit`
flow.

## See also

- Audit report: `2026-05-07` orchestration session output
- Sibling locality pillars: `.aiad/policies/cdup-component-duplication-prevention.policy.md`,
  `.aiad/policies/burl-base-url-hygiene.policy.md`
- Ecto best practices: `.aiad/policies/ect-ecto-best-practices.policy.md`
- Pre-commit dispatcher: `.githooks/pre-commit` (Layer 6 = doctrine pillars)
