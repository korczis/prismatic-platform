defmodule Prismatic.Repo.Migrations.AddProvenanceToOsintToolRuns do
  @moduledoc """
  Links osint_tool_runs to provenance_artifacts (ADR-028 Provenance Spine).

  Adds:
  - artifact_id: FK to the provenance artifact holding the raw tool response
  - content_hash: denormalized SHA-256 of the raw payload for fast lookup

  Both columns are nullable: legacy runs and runs executed in repo-less
  environments have no artifact.

  Moved from `apps/prismatic_web/priv/repo/migrations/` with its original version
  (#1938; the full reason is in `20260223120000_create_osint_tool_runs.exs`).

  ## Conditional DDL

  The columns and indexes use the `*_if_not_exists` forms. The foreign key cannot:
  `add_if_not_exists/3` with `references/2` emits an unconditional `ADD CONSTRAINT`,
  and PostgreSQL has no `ADD CONSTRAINT IF NOT EXISTS`. `up/0` therefore adds the
  plain column and creates `osint_tool_runs_artifact_id_fkey` in a `DO` block
  that first checks `pg_constraint`. The name and the `ON DELETE NO ACTION`
  behaviour are what `references(:provenance_artifacts, on_delete: :nothing)`
  produced in the original file.

  `down/0` is unconditional: it drops the constraint, both columns and their
  indexes even when `up/0` found them already present and added nothing, so
  rolling back past this version removes the provenance links on existing runs.
  A database that records this version without its objects never runs this file
  again; `20261021120000_ensure_osint_provenance_schema.exs` repairs it.
  """

  use Ecto.Migration

  @fk_name :osint_tool_runs_artifact_id_fkey

  def up do
    alter table(:osint_tool_runs) do
      add_if_not_exists :artifact_id, :binary_id, null: true
      add_if_not_exists :content_hash, :string, size: 64, null: true
    end

    execute("""
    DO $$
    BEGIN
      -- Any foreign key from osint_tool_runs(artifact_id) to provenance_artifacts
      -- counts, whatever its name (a structure load may have named it differently).
      IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'osint_tool_runs'::regclass
          AND (
            conname = '#{@fk_name}'
            OR (
              contype = 'f'
              AND confrelid = 'provenance_artifacts'::regclass
              AND conkey = ARRAY[(
                SELECT attnum FROM pg_attribute
                WHERE attrelid = 'osint_tool_runs'::regclass AND attname = 'artifact_id'
              )]
            )
          )
      ) THEN
        ALTER TABLE osint_tool_runs
          ADD CONSTRAINT #{@fk_name}
          FOREIGN KEY (artifact_id) REFERENCES provenance_artifacts (id);
      END IF;
    END
    $$
    """)

    create_if_not_exists index(:osint_tool_runs, [:artifact_id])
    create_if_not_exists index(:osint_tool_runs, [:content_hash])
  end

  def down do
    drop_if_exists index(:osint_tool_runs, [:content_hash])
    drop_if_exists index(:osint_tool_runs, [:artifact_id])
    drop_if_exists constraint(:osint_tool_runs, @fk_name)

    alter table(:osint_tool_runs) do
      remove_if_exists :content_hash, :string
      remove_if_exists :artifact_id, :binary_id
    end
  end
end
