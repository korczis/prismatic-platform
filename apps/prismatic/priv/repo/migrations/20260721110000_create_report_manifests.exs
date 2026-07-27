defmodule Prismatic.Repo.Migrations.CreateReportManifests do
  @moduledoc """
  ADR-028 Provenance Spine, Workstream 5 — signed export manifests.

  Generalizes the Catch manifest pattern (`catch_manifests`) for
  `epistemic_reports`: each manifest row carries the ordered list of
  {claim text, ir_result_id, artifact_hash} triples plus a content hash of
  the report core, signed with ED25519.

  Immutable by construction: `updated_at` is absent and the context module
  exposes no update/delete path. Unlike the Catch pipeline, a signing
  failure is an error — there is no silent hash fallback (ZERO pillar).
  The signer public key is stored on the row so `verify/1` works without
  external key distribution.
  """

  use Ecto.Migration

  def change do
    create table(:report_manifests, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")

      add :report_id, references(:epistemic_reports, type: :binary_id, on_delete: :restrict),
        null: false

      add :case_id, :binary_id, null: false
      add :version, :integer, null: false, default: 1
      add :body, :map, null: false
      add :report_content_hash, :string, size: 64, null: false
      add :signature, :text, null: false
      add :public_key, :text, null: false
      add :algorithm, :string, null: false, default: "ed25519"
      add :signed_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:report_manifests, [:report_id])
    create index(:report_manifests, [:case_id])
    create index(:report_manifests, [:report_content_hash])
  end
end
