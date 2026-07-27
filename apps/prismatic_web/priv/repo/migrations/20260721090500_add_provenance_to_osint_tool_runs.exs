defmodule PrismaticWeb.Repo.Migrations.AddProvenanceToOsintToolRuns do
  @moduledoc """
  Links osint_tool_runs to provenance_artifacts (ADR-028 Provenance Spine).

  Adds:
  - artifact_id: FK to the provenance artifact holding the raw tool response
  - content_hash: denormalized SHA-256 of the raw payload for fast lookup

  Both columns are nullable: legacy runs and runs executed in repo-less
  environments have no artifact.
  """

  use Ecto.Migration

  def change do
    alter table(:osint_tool_runs) do
      add :artifact_id,
          references(:provenance_artifacts, type: :binary_id, on_delete: :nothing),
          null: true

      add :content_hash, :string, size: 64, null: true
    end

    create index(:osint_tool_runs, [:artifact_id])
    create index(:osint_tool_runs, [:content_hash])
  end
end
