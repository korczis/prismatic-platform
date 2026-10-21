defmodule Prismatic.Repo.Migrations.CreateProvenanceArtifacts do
  @moduledoc """
  Creates the provenance_artifacts table (ADR-028 Provenance Spine, Workstream 1).

  Content-addressable, append-only store for raw tool responses. Each artifact
  is keyed by the SHA-256 hash of its canonicalized raw payload, enabling
  deduplication, integrity verification, and chain-of-custody auditing.

  Append-only semantics: rows carry inserted_at only (no updated_at) and are
  never updated or deleted by application code.

  Moved from `apps/prismatic_web/priv/repo/migrations/` with its original version
  (#1938; the full reason is in `20260223120000_create_osint_tool_runs.exs`).
  `create_if_not_exists` keeps the run from failing on a database that already holds
  the table without this version in `schema_migrations`.
  """

  use Ecto.Migration

  def change do
    create_if_not_exists table(:provenance_artifacts, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :content_hash, :string, size: 64, null: false
      add :raw_data, :map, null: false
      add :raw_headers, :map
      add :http_status, :integer
      add :source_url, :string, size: 2048
      add :request_fingerprint, :string, size: 64, null: false
      add :source_id, :string, null: false
      add :entity_ref, :string
      add :fetched_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create_if_not_exists unique_index(:provenance_artifacts, [:content_hash])
    create_if_not_exists index(:provenance_artifacts, [:source_id])
    create_if_not_exists index(:provenance_artifacts, [:request_fingerprint])
    create_if_not_exists index(:provenance_artifacts, [:fetched_at])
  end
end
