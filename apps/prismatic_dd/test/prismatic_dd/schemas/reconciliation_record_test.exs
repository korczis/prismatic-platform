defmodule PrismaticDd.Schemas.ReconciliationRecordTest do
  @moduledoc """
  Tests for the ReconciliationRecord schema.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.ReconciliationRecord

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        outcome_record_id: Ecto.UUID.generate(),
        verdict_alignment: "aligned"
      }

      changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, attrs)
      assert changeset.valid?
    end

    test "rejects missing required fields" do
      changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, %{})
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :decision_case_id)
      assert Keyword.has_key?(changeset.errors, :outcome_record_id)
      assert Keyword.has_key?(changeset.errors, :verdict_alignment)
    end

    test "rejects invalid verdict_alignment" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        outcome_record_id: Ecto.UUID.generate(),
        verdict_alignment: "invalid_alignment"
      }

      changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid verdict alignments" do
      for alignment <- ~w(aligned partially_aligned misaligned indeterminate) do
        attrs = %{
          decision_case_id: Ecto.UUID.generate(),
          outcome_record_id: Ecto.UUID.generate(),
          verdict_alignment: alignment
        }

        changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, attrs)
        assert changeset.valid?, "Expected #{alignment} to be valid"
      end
    end

    test "accepts optional fields" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        outcome_record_id: Ecto.UUID.generate(),
        verdict_alignment: "misaligned",
        score_delta: 15.5,
        confidence_calibration: "overconfident",
        confidence_error: 0.25,
        evidence_analysis: %{"total_items" => 10},
        diagnostics: [%{"code" => "verdict_misaligned", "severity" => "critical"}],
        improvement_signals: [%{"category" => "scoring", "direction" => "recalibrate"}]
      }

      changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, attrs)
      assert changeset.valid?
    end

    test "rejects invalid confidence_calibration" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        outcome_record_id: Ecto.UUID.generate(),
        verdict_alignment: "aligned",
        confidence_calibration: "invalid_grade"
      }

      changeset = ReconciliationRecord.changeset(%ReconciliationRecord{}, attrs)
      refute changeset.valid?
    end
  end

  describe "from_report/1" do
    test "converts reconciliation report to attrs" do
      report = %{
        decision_case_id: Ecto.UUID.generate(),
        outcome_id: Ecto.UUID.generate(),
        verdict_alignment: :aligned,
        score_delta: 5.0,
        confidence_calibration: :well_calibrated,
        confidence_error: 0.05,
        evidence_analysis: %{total_items: 8},
        diagnostics: [
          %{code: :low_evidence_coverage, severity: :warning, message: "Low coverage", data: %{coverage: 0.3}}
        ],
        improvement_signals: [
          %{category: :evidence, direction: :add_coverage, target: "legal", magnitude: 0.5, reason: "Missing"}
        ]
      }

      attrs = ReconciliationRecord.from_report(report)
      assert attrs.decision_case_id == report.decision_case_id
      assert attrs.outcome_record_id == report.outcome_id
      assert attrs.verdict_alignment == "aligned"
      assert attrs.confidence_calibration == "well_calibrated"
      assert is_list(attrs.diagnostics)
      assert is_list(attrs.improvement_signals)
    end
  end
end
