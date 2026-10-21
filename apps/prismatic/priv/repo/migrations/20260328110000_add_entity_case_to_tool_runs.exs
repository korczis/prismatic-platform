defmodule Prismatic.Repo.Migrations.AddEntityCaseToToolRuns do
  @moduledoc """
  Adds entity_id and dd_case_id columns to osint_tool_runs table.

  Enables linking OSINT tool executions to DD entities and cases
  for contextual investigation and result enrichment.

  Moved from `apps/prismatic_web/priv/repo/migrations/` with its original version
  (#1938; the full reason is in `20260223120000_create_osint_tool_runs.exs`). The
  column and index additions are conditional so that a table which already carries
  them, without this version in `schema_migrations`, does not fail the run.

  `add_if_not_exists/3` has no automatic inverse in `change/0`, so `up/0` and
  `down/0` spell out both directions. `down/0` is unconditional: it drops the two
  columns and their indexes even when `up/0` found them already present and added
  nothing, so rolling back past this version removes `entity_id` and `dd_case_id`
  together with their data.

  A database that records this version without the columns (#1902) never runs
  this file again; `20261021120000_ensure_osint_provenance_schema.exs` repairs it.
  """

  use Ecto.Migration

  def up do
    alter table(:osint_tool_runs) do
      add_if_not_exists :entity_id, :binary_id
      add_if_not_exists :dd_case_id, :string, size: 256
    end

    create_if_not_exists index(:osint_tool_runs, [:entity_id])
    create_if_not_exists index(:osint_tool_runs, [:dd_case_id])
    create_if_not_exists index(:osint_tool_runs, [:entity_id, :tool_slug])
  end

  def down do
    drop_if_exists index(:osint_tool_runs, [:entity_id, :tool_slug])
    drop_if_exists index(:osint_tool_runs, [:dd_case_id])
    drop_if_exists index(:osint_tool_runs, [:entity_id])

    alter table(:osint_tool_runs) do
      remove_if_exists :dd_case_id, :string
      remove_if_exists :entity_id, :binary_id
    end
  end
end
