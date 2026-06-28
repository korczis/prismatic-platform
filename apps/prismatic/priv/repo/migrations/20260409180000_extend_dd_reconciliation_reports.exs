defmodule Prismatic.Repo.Migrations.ExtendDdReconciliationReports do
  @moduledoc """
  Convergence hardening (2026-04-09): restore the audit chain between
  decision envelopes and their reconciliations, and surface the
  structural-vs-operator alignment disagreement explicitly at rest.

  Adds:
    - trace_id (string, indexed): links a reconciliation to the specific
      DecisionEnvelope that produced the verdict being graded. Without
      this, you can only ask "what reconciliations exist for this case",
      not "what reconciliation grades this specific envelope".
    - structural_alignment (string): the alignment computed from
      verdict↔actual_outcome, independent of the operator-supplied
      :correctness label. Lets analysts spot operator miscategorization.
    - alignment_disagreement (boolean, indexed): true when structural and
      operator alignments diverge. Indexable so dashboards can surface
      these without scanning the table.
  """

  use Ecto.Migration

  def change do
    alter table(:dd_reconciliation_reports) do
      add(:trace_id, :string)
      add(:structural_alignment, :string)
      add(:alignment_disagreement, :boolean, default: false, null: false)
    end

    create(index(:dd_reconciliation_reports, [:trace_id]))
    create(index(:dd_reconciliation_reports, [:alignment_disagreement]))
  end
end
