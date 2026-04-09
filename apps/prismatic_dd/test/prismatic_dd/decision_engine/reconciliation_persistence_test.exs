defmodule PrismaticDd.DecisionEngine.ReconciliationPersistenceTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.ReconciliationReportRecord

  describe "convergence hardening (2026-04-09): taxonomy mapping" do
    test "all atom alignments produced by Reconciliation map to schema-allowed strings" do
      atom_outputs = [:aligned, :partially_aligned, :misaligned, :indeterminate]

      mapping = fn
        :aligned -> "aligned"
        :partially_aligned -> "partial"
        :misaligned -> "misaligned"
        :indeterminate -> "unknown"
      end

      allowed = ReconciliationReportRecord.verdict_alignments()

      for atom <- atom_outputs do
        mapped = mapping.(atom)
        assert mapped in allowed

        cs =
          ReconciliationReportRecord.changeset(%ReconciliationReportRecord{}, %{
            case_id: Ecto.UUID.generate(),
            verdict_alignment: mapped,
            score_delta: 0.0,
            confidence_calibration: "well_calibrated",
            confidence_error: 0.0
          })

        assert cs.valid?, "changeset rejected canonical mapping for #{atom}"
      end
    end

    test "regression: raw to_string of atom outputs would FAIL changeset validation" do
      cs =
        ReconciliationReportRecord.changeset(%ReconciliationReportRecord{}, %{
          case_id: Ecto.UUID.generate(),
          verdict_alignment: to_string(:partially_aligned),
          score_delta: 0.0,
          confidence_calibration: "well_calibrated",
          confidence_error: 0.0
        })

      refute cs.valid?
      assert List.keyfind(cs.errors, :verdict_alignment, 0)
    end
  end
end
