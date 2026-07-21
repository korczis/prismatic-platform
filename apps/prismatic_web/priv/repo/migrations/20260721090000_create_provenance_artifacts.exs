defmodule PrismaticWeb.Repo.Migrations.CreateProvenanceArtifacts do
  @moduledoc """
  Creates the provenance_artifacts table (ADR-028 Provenance Spine, Workstream 1).

  Content-addressable, append-only store for raw tool responses. Each artifact
  is keyed by the SHA-256 hash of its canonicalized raw payload, enabling
  deduplication, integrity verification, and chain-of-custody auditing.

  Append-only semantics: rows carry inserted_at only (no updated_at) and are
  never updated or deleted by application code.
  """

  use Ecto.Migration

  def change do
    create table(:provenance_artifacts, primary_key: false) do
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

    create unique_index(:provenance_artifacts, [:content_hash])
    create index(:provenance_artifacts, [:source_id])
    create index(:provenance_artifacts, [:request_fingerprint])
    create index(:provenance_artifacts, [:fetched_at])
  end
end
