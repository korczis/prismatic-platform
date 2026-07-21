defmodule Prismatic.Repo.Migrations.AddCustodyChainLinks do
  @moduledoc """
  ADR-028 Provenance Spine, Workstream 3 — FK chain of custody.

  Adds custody link columns so every evidence item and report claim can be
  walked back to the raw artifact that produced it:

  - `dd_evidence_items`: `tool_run_id` / `fetch_record_id` / `artifact_hash`
    (logical references, no DB-level FK: `osint_tool_runs` and
    `provenance_artifacts` are created by `prismatic_web` migrations, so a
    hard constraint here would create a cross-migration-path ordering
    dependency — integrity is enforced at the changeset layer and by the
    custody-walk acceptance test)
  - `ir_results`: `artifact_hashes` array linking analysis inputs to raw
    artifacts
  - `epistemic_reports`: structured `claims` array; each claim carries
    `ir_result_id` + `artifact_hash` custody keys (changeset-validated)

  Existing rows are grandfathered (columns nullable / default empty); the
  ratchet applies to new writes only via changeset validation.
  """

  use Ecto.Migration

  def change do
    alter table(:dd_evidence_items) do
      add :tool_run_id, :binary_id
      add :fetch_record_id, :binary_id
      add :artifact_hash, :string, size: 64
    end

    create index(:dd_evidence_items, [:tool_run_id])
    create index(:dd_evidence_items, [:artifact_hash])

    alter table(:ir_results) do
      add :artifact_hashes, {:array, :string}, default: [], null: false
    end

    alter table(:epistemic_reports) do
      add :claims, {:array, :map}, default: [], null: false
    end
  end
end
