defmodule Prismatic.Repo.Migrations.CreateOsintToolRuns do
  @moduledoc """
  Creates the `osint_tool_runs` table backing `PrismaticOsintCore.Schemas.ToolRun`.

  ## Why this file lives here (#1938)

  This migration, and the four layered on it (`20260328110000`, `20260721090000`,
  `20260721090500`, `20260721091000`), used to sit under
  `apps/prismatic_web/priv/repo/migrations/`. No runner ever loads that directory:
  `PrismaticWeb.Repo` is a `defdelegate` stub over `Prismatic.Repo`, whose
  `otp_app: :prismatic` resolves the migration path to
  `apps/prismatic/priv/repo/migrations/`, and both `Prismatic.Release.migrate/0` and
  `PrismaticWeb.Release.migrate/0` call `Ecto.Migrator.run/3` with that default path.
  The tables were therefore created nowhere, and every `ToolRunStore` /
  `ProvenanceArtifacts` write failed with `undefined_table`.

  The original version number is kept: a database that ran the old file through an
  explicit `--migrations-path` already records it in `schema_migrations` and skips
  it. A database that holds the table without the version record (created by hand
  or by a structure load) is handled by `create_if_not_exists`, which makes the
  migration a no-op there instead of failing on `duplicate_table`.

  Keeping the version also means a database that records it, or any of the four
  later versions, never runs these files again, even when it lacks some of their
  objects (#1902 records `20260328110000` without its columns).
  `20261021120000_ensure_osint_provenance_schema.exs` carries a new version and
  repairs that state.
  """

  use Ecto.Migration

  def change do
    create_if_not_exists table(:osint_tool_runs, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :tool_slug, :string, null: false
      add :tool_module, :string
      add :user_id, :string
      add :query, :text
      add :params, :map, default: %{}
      add :status, :string, null: false, default: "pending"
      add :result, :map
      add :error, :text
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime

      timestamps()
    end

    create_if_not_exists index(:osint_tool_runs, [:tool_slug])
    create_if_not_exists index(:osint_tool_runs, [:user_id])
    create_if_not_exists index(:osint_tool_runs, [:status])
    create_if_not_exists index(:osint_tool_runs, [:tool_slug, :user_id])
    create_if_not_exists index(:osint_tool_runs, [:inserted_at])
  end
end
