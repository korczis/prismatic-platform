defmodule Prismatic.Repo.Migrations.AddFindingKindToErrorIntelligenceIncidents do
  @moduledoc """
  Generalizes `error_intelligence_incidents` from runtime-only error incidents into
  the canonical epistemic-maintenance Finding model (ADR-025, decision D4a).

  Adds a `finding_kind` discriminator so a single Incident schema can represent
  runtime errors AND non-runtime findings (test failures, compile failures, static
  analysis, doctrine violations, docs drift, duplication, dependency drift, dead
  code, broken links) produced by domain adapters.

  Additive and reversible:
  - New column `finding_kind` is non-null with default `"runtime_error"`, so every
    existing row backfills to its current semantics (a runtime error).
  - The `source` enum broadening is a code-only change (columns are plain `:string`,
    no DB CHECK constraint), so no migration is required for new source values.
  """

  use Ecto.Migration

  def change do
    alter table(:error_intelligence_incidents) do
      add :finding_kind, :string, size: 40, null: false, default: "runtime_error"
    end

    create index(:error_intelligence_incidents, [:finding_kind])
    create index(:error_intelligence_incidents, [:finding_kind, :status])
  end
end
