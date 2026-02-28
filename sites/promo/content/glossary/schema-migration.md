+++
title = "Schema Migration"
weight = 50
[extra]
description = "Version-controlled database schema evolution using Ecto migrations for reproducible structural changes"
category = "database"
related_terms = ["point-in-time-recovery", "sequential-scan", "runtime", "semver", "process"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-24"
keywords = ["schema migration", "database", "Ecto", "DDL", "version control", "evolution", "glossary", "Prismatic Platform"]
tags = ["glossary", "database", "ecto", "infrastructure"]
quality_score = 78
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Schema Migration - Prismatic Platform"
+++

## Definition & Overview

A schema migration is a version-controlled transformation of a database schema that modifies its structure -- adding tables, altering columns, creating indexes, or changing constraints. Migrations are sequential, timestamped scripts that capture the evolution of the database schema alongside the application code. This ensures that database changes are reproducible, reversible, and synchronized with the code that depends on them.

In Elixir, Ecto provides the migration framework. Each migration is an Elixir module with `up/0` and `down/0` (or `change/0`) callbacks that define the forward and reverse transformations. Migrations are identified by timestamps and executed in order. The `schema_migrations` table in the database tracks which migrations have been applied, preventing re-execution and enabling incremental deployment.

The Prismatic Platform manages migrations across multiple repositories (DD Repo, main Repo, etc.), each with its own migration timeline. The platform's CI/CD pipeline runs migrations as part of the deployment process, and the PITR (Point-in-Time Recovery) system creates restore points before each migration batch, enabling rollback of migrations that introduce data corruption not addressable by the `down/0` callback.

## Technical Deep Dive

Ecto migrations define schema changes using a DSL that maps to SQL DDL statements. The `change/0` callback is preferred over separate `up/0` and `down/0` because Ecto can automatically infer the reverse transformation for most operations.

```elixir
defmodule PrismaticDd.Repo.Migrations.CreateDdEntities do
  use Ecto.Migration

  def change do
    create table(:dd_entities, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :entity_type, :string, null: false
      add :source, :string, null: false
      add :external_id, :string
      add :attributes, :map, default: %{}
      add :content_hash, :string
      add :pii_classifications, {:array, :map}, default: []

      timestamps(type: :utc_datetime_usec)
    end

    create index(:dd_entities, [:entity_type])
    create index(:dd_entities, [:source])
    create index(:dd_entities, [:external_id])
    create unique_index(:dd_entities, [:source, :external_id])
    create index(:dd_entities, [:content_hash])
  end
end
```

Complex migrations that cannot be automatically reversed require explicit `up/0` and `down/0` callbacks. Data migrations (transforming existing data) fall into this category and require careful implementation with batch processing for large tables.

```elixir
defmodule PrismaticDd.Repo.Migrations.AddSecurityRatingToEntities do
  use Ecto.Migration

  def up do
    alter table(:dd_entities) do
      add :security_rating, :map
      add :last_screened_at, :utc_datetime_usec
    end

    create index(:dd_entities, [:last_screened_at])

    flush()

    # Data migration: backfill security ratings for existing entities
    execute("""
    UPDATE dd_entities
    SET security_rating = '{"grade": "unrated", "score": null}'::jsonb
    WHERE security_rating IS NULL
    """)
  end

  def down do
    drop index(:dd_entities, [:last_screened_at])

    alter table(:dd_entities) do
      remove :security_rating
      remove :last_screened_at
    end
  end
end
```

The platform enforces migration safety rules to prevent dangerous operations on production databases. Rules include: never drop columns in the same deployment that removes the code reading them (use two-phase deployment), always add new columns as nullable or with defaults, never lock tables for extended periods, and always create indexes concurrently on large tables.

```elixir
defmodule PrismaticQuality.MigrationSafety do
  @moduledoc """
  Validates migration safety rules to prevent dangerous
  operations on production databases.
  """

  @dangerous_patterns [
    {~r/remove\s+:/, :column_removal, "Column removal requires two-phase deployment"},
    {~r/drop\s+table/, :table_drop, "Table drops require explicit approval"},
    {~r/modify\s+:.*null:\s*false/, :null_constraint, "Adding NOT NULL requires default value"},
    {~r/rename\s+table/, :table_rename, "Table renames require migration coordination"}
  ]

  @spec check(String.t()) :: {:ok, []} | {:error, [map()]}
  def check(migration_file) do
    content = File.read!(migration_file)

    warnings =
      @dangerous_patterns
      |> Enum.filter(fn {pattern, _, _} -> Regex.match?(pattern, content) end)
      |> Enum.map(fn {_, type, message} -> %{type: type, message: message, file: migration_file} end)

    case warnings do
      [] -> {:ok, []}
      warnings -> {:error, warnings}
    end
  end
end
```

## Architecture & Implementation

The Prismatic Platform manages migrations across multiple Ecto repositories. Each umbrella application that requires database access defines its own migrations directory and repository. The deployment pipeline runs migrations for all repositories in dependency order, ensuring that shared tables are created before dependent tables.

Migration versioning follows a timestamp-based scheme where the migration filename includes a UTC timestamp (e.g., `20260224120000_create_dd_entities.exs`). This natural ordering prevents conflicts when multiple developers create migrations concurrently -- timestamp collisions are effectively impossible.

The platform integrates migration execution with PITR restore points, creating a named checkpoint before each migration batch. This provides a guaranteed rollback path for migrations that corrupt data in ways that the `down/0` callback cannot reverse.

## Usage in Prismatic Platform

Migrations are created via `mix ecto.gen.migration` and executed via `mix ecto.migrate`. The deployment pipeline handles migration execution automatically, and the release module provides a `migrate/0` function for production environments.

```elixir
# Generate a new migration
# mix ecto.gen.migration create_dd_relationships -r PrismaticDd.Repo

# Run pending migrations
# mix ecto.migrate

# Rollback last migration
# mix ecto.rollback

# Check migration status
# mix ecto.migrations

# Production release migration
PrismaticPlatform.Release.migrate()
```

## Cross-References

- [Point-in-Time Recovery](@/glossary/point-in-time-recovery.md) - WAL-based restore protecting against migration failures
- **Sequential Scan** - Database operation pattern during migration data backfills
- [Runtime](@/glossary/runtime.md) - Execution phase where migrations run during deployment
- **Semver** - Versioning standard coordinated with migration releases
- [Process](@/glossary/process.md) - Ecto migration runner executing as a BEAM process

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
