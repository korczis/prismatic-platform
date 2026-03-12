+++
title = "Rollback"
weight = 50

[extra]
description = "The process of reverting a system, database, or deployment to a previous known-good state when a change introduces errors, data corruption, or unacceptable behavior."
category = "architecture"
related_terms = ["schema-migration", "replication", "rpo", "rto", "wal", "release"]
tags = ["rollback", "deployment", "migration", "recovery", "database", "revert"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Rollback capability requires forward planning -- every migration must have a reverse, every deployment must be revertible, and every release must preserve backward compatibility."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Rollback", "deployment", "migration", "recovery", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Rollback - Prismatic Platform"
word_count = 870
see_also = ["architecture", "capabilities"]
+++

## Definition

A **rollback** is the process of reverting changes to restore a system to a previously known-good state. Rollbacks apply at multiple levels: database schema rollbacks undo migrations, application rollbacks redeploy a previous release version, transaction rollbacks discard uncommitted changes, and configuration rollbacks revert settings. The ability to rollback safely is a prerequisite for deploying changes with confidence.

Rollback capability is not automatic -- it must be designed into the system. Database migrations must include `down/0` functions that reverse the `up/0` changes. Deployments must maintain previous release artifacts. Configuration changes must be versioned and reversible. Without deliberate rollback design, the only recovery option is forward-fixing under pressure.

## Technical Deep Dive

Database rollbacks in Ecto use the migration system. Each migration module defines `up/0` (apply change) and `down/0` (reverse change). Running `mix ecto.rollback` executes the `down/0` function of the most recently applied migration. For complex migrations that involve data transformation, the `down/0` function may be lossy -- adding a column is easy to reverse, but splitting a column's data into two new columns cannot be perfectly reversed.

Application rollbacks on Fly.io use `fly deploy --image <previous-image>` to redeploy the previous container image. BEAM hot code upgrades support rollback through release handlers, but in practice, Prismatic Platform uses blue-green deployment for safer rollbacks.

Transaction-level rollbacks are handled by PostgreSQL's MVCC (Multi-Version Concurrency Control). Ecto's `Repo.transaction/2` automatically rolls back if the function returns `{:error, _}` or raises an exception, leaving the database unchanged.

## Usage in Prismatic Platform

The platform's deployment pipeline maintains the last 5 release artifacts on Fly.io, enabling rapid rollback without rebuilding. The CI/CD pipeline includes rollback verification -- every deployment is tested for clean rollback before being promoted to production.

Schema migrations in the DD pipeline (`dd_entities`, `dd_relationships`) always include `down/0` functions that reverse the schema change. The pre-commit hook verifies that all new migrations have both `up/0` and `down/0` defined.

## Code Examples

```elixir
defmodule PrismaticDd.Repo.Migrations.AddEntityAttributes do
  @moduledoc """
  Adds entity_attributes table with full rollback support.
  """

  use Ecto.Migration

  def up do
    create table(:dd_entity_attributes, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :entity_id, references(:dd_entities, type: :binary_id, on_delete: :delete_all), null: false
      add :key, :string, null: false
      add :value, :jsonb
      add :source, :string

      timestamps(type: :utc_datetime_usec)
    end

    create index(:dd_entity_attributes, [:entity_id])
    create unique_index(:dd_entity_attributes, [:entity_id, :key, :source])
  end

  def down do
    drop_if_exists index(:dd_entity_attributes, [:entity_id, :key, :source])
    drop_if_exists index(:dd_entity_attributes, [:entity_id])
    drop_if_exists table(:dd_entity_attributes)
  end
end

defmodule PrismaticStorage.SafeTransaction do
  @moduledoc """
  Wraps operations in transactions with automatic rollback on failure.
  """

  @spec execute(Ecto.Repo.t(), (() -> term())) :: {:ok, term()} | {:error, term()}
  def execute(repo, fun) do
    repo.transaction(fn ->
      case fun.() do
        {:ok, result} -> result
        {:error, reason} -> repo.rollback(reason)
      end
    end)
  end
end
```

## Best Practices

1. **Write `down/0` for every migration** -- migrations without rollback capability are a deployment risk.
2. **Test rollbacks in staging** -- run `mix ecto.rollback` in staging before deploying to production.
3. **Keep releases reversible** -- avoid breaking changes that make previous versions incompatible with the current database state.
4. **Use transactions for atomic operations** -- multi-step operations should either fully succeed or fully rollback.
5. **Maintain rollback artifacts** -- keep previous deployment images and release artifacts accessible for rapid recovery.

## Related Terms

- **Schema Migration** -- the mechanism through which database rollbacks are implemented
- **WAL** -- the write-ahead log that enables transaction-level rollback
- [RPO](@/glossary/rpo.md) -- recovery point objective that rollback timing determines
- [RTO](@/glossary/rto.md) -- recovery time objective that rollback speed affects

## See Also

- [Deployment Pipeline](/architecture/) -- CI/CD rollback procedures
- [Database Migrations](/capabilities/) -- migration rollback patterns

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
