defmodule Prismatic.Repo.Migrations.CreateProvenanceAssertions do
  @moduledoc """
  Creates the provenance_assertions table (ADR-028 Provenance Spine, Workstream 2).

  Append-only store for derived claims (assertions) extracted from raw
  provenance artifacts. Each assertion links to its evidence by
  `artifact_hash` (the SHA-256 content hash of the raw payload) rather than
  a foreign key, because artifacts may live in `provenance_artifacts` OR be
  mirrored from `dd_fetch_records` (which carries the same lowercase 64-hex
  SHA-256 `content_hash`).

  Append-only semantics: rows carry inserted_at only (no updated_at) and are
  never updated or deleted by application code.

  Moved from `apps/prismatic_web/priv/repo/migrations/` with its original version
  (#1938; the full reason is in `20260223120000_create_osint_tool_runs.exs`).
  `create_if_not_exists` keeps the run from failing on a database that already holds
  the table without this version in `schema_migrations`.
  """

  use Ecto.Migration

  def change do
    create_if_not_exists table(:provenance_assertions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :artifact_hash, :string, size: 64, null: false
      add :subject_entity_ref, :string, size: 512, null: false
      add :predicate, :string, null: false
      add :object, :map, null: false
      add :confidence, :float, null: false
      add :extractor, :string, null: false
      add :extracted_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create_if_not_exists index(:provenance_assertions, [:artifact_hash])
    create_if_not_exists index(:provenance_assertions, [:subject_entity_ref])
    create_if_not_exists index(:provenance_assertions, [:predicate])
    create_if_not_exists index(:provenance_assertions, [:extracted_at])
  end
end
