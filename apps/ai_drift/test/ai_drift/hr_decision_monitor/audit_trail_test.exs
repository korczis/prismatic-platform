defmodule AiDrift.HrDecisionMonitor.AuditTrailTest do
  @moduledoc """
  Tests for `AiDrift.HrDecisionMonitor.AuditTrail.AuditRecord`'s changeset,
  and documentation of the `fairness_analysis_quality` convention introduced
  alongside the FairnessAnalyzer fail-closed fix (see
  fairness_analyzer_test.exs / compliance_checker_test.exs).

  `AiDrift.HrDecisionMonitor.AuditTrail` itself is a GenServer backed by an
  Ecto-mapped `hr_decision_audit_records` table that has no migration
  anywhere in this app (`priv/repo/migrations`) — a separate, pre-existing
  infrastructure gap this fix does not address. GenServer-level coverage of
  `record_decision/3` and `generate_compliance_report/3` (including
  `analyze_bias_fairness_trends/1`'s insufficient-data bucketing) requires
  that table to exist first; only the DB-independent changeset behavior is
  covered here.
  """

  use ExUnit.Case, async: true

  alias AiDrift.HrDecisionMonitor.AuditTrail.AuditRecord

  @valid_attrs %{
    decision_id: "decision-123",
    decision_type: "hiring",
    analysis_data: %{
      "fairness_score" => 0.5,
      "fairness_analysis_quality" => "limited"
    },
    decision_data: %{"candidate_id" => "cand-123"},
    compliance_status: "violations",
    bias_score: 0.1,
    fairness_score: 0.5,
    created_at: DateTime.utc_now(),
    retention_date: Date.add(Date.utc_today(), 365)
  }

  describe "AuditRecord.changeset/2" do
    test "accepts a record whose analysis_data carries fairness_analysis_quality" do
      changeset = AuditRecord.changeset(%AuditRecord{}, @valid_attrs)

      assert changeset.valid?

      assert Ecto.Changeset.get_field(changeset, :analysis_data)["fairness_analysis_quality"] ==
               "limited"
    end

    test "is equally valid without fairness_analysis_quality (legacy-shaped analysis_data)" do
      legacy_attrs = %{
        @valid_attrs
        | analysis_data: %{"fairness_score" => 0.9}
      }

      changeset = AuditRecord.changeset(%AuditRecord{}, legacy_attrs)

      assert changeset.valid?
    end

    test "rejects a fairness_score outside 0.0-1.0" do
      changeset = AuditRecord.changeset(%AuditRecord{}, %{@valid_attrs | fairness_score: 1.5})

      refute changeset.valid?
      assert %{fairness_score: _} = errors_on(changeset)
    end

    test "requires decision_id, compliance_status, and both scores" do
      changeset = AuditRecord.changeset(%AuditRecord{}, %{})

      refute changeset.valid?

      errors = errors_on(changeset)
      assert Map.has_key?(errors, :decision_id)
      assert Map.has_key?(errors, :compliance_status)
      assert Map.has_key?(errors, :bias_score)
      assert Map.has_key?(errors, :fairness_score)
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
