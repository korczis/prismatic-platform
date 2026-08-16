defmodule AiDrift.HrDecisionMonitor.AuditTrailTest do
  @moduledoc """
  Tests for `AiDrift.HrDecisionMonitor.AuditTrail.AuditRecord`'s changeset,
  documentation of the `fairness_analysis_quality` convention introduced
  alongside the FairnessAnalyzer fail-closed fix (see
  fairness_analyzer_test.exs / compliance_checker_test.exs), and regression
  coverage for the P0 fix to `AuditTrail.get_audit_signing_key/0`.

  `get_audit_signing_key/0` previously fell back to a hardcoded literal
  ("default_audit_key_change_in_production") unconditionally whenever
  `config :ai_drift, :audit_signing_key` was unset — reachable in prod. HR
  decision audit records are legally load-bearing (GDPR/EEOC/SOX); a known
  literal signing key means anyone with repo read access could forge
  "tamper-evident" audit trail entries. The tests in the last describe block
  below assert the key is genuinely sourced from config, not a literal.

  `AiDrift.HrDecisionMonitor.AuditTrail` itself is a GenServer backed by an
  Ecto-mapped `hr_decision_audit_records` table that has no migration
  anywhere in this app (`priv/repo/migrations`) — a separate, pre-existing
  infrastructure gap this fix does not address. GenServer-level coverage of
  `record_decision/3` and `generate_compliance_report/3` (including
  `analyze_bias_fairness_trends/1`'s insufficient-data bucketing) requires
  that table to exist first; only the DB-independent changeset behavior and
  the signing-key resolution are covered here.
  """

  # async: false — the signing-key describe block below mutates the global
  # :ai_drift, :audit_signing_key Application env.
  use ExUnit.Case, async: false

  alias AiDrift.HrDecisionMonitor.AuditTrail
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

  describe "get_audit_signing_key/0" do
    setup do
      original = Application.get_env(:ai_drift, :audit_signing_key)

      on_exit(fn ->
        case original do
          nil -> Application.delete_env(:ai_drift, :audit_signing_key)
          key -> Application.put_env(:ai_drift, :audit_signing_key, key)
        end
      end)

      :ok
    end

    test "returns exactly what is configured, not a baked-in literal" do
      Application.put_env(:ai_drift, :audit_signing_key, "regression-signing-key-alpha")
      assert AuditTrail.__test_get_audit_signing_key__() == "regression-signing-key-alpha"

      Application.put_env(:ai_drift, :audit_signing_key, "regression-signing-key-beta")
      assert AuditTrail.__test_get_audit_signing_key__() == "regression-signing-key-beta"
    end

    test "an unset key falls back to an insecure dev/test default, never the historical production literal" do
      Application.delete_env(:ai_drift, :audit_signing_key)

      refute AuditTrail.__test_get_audit_signing_key__() ==
               "default_audit_key_change_in_production"
    end

    test "a non-binary configured key is rejected, not treated as a valid signing key" do
      Application.put_env(:ai_drift, :audit_signing_key, 12_345)

      refute AuditTrail.__test_get_audit_signing_key__() == 12_345
    end

    test "raises outside dev/test when no key is configured — the actual fail-closed guarantee" do
      assert_raise RuntimeError, ~r/:audit_signing_key not configured/, fn ->
        AuditTrail.__test_missing_key_fallback_raises__()
      end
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
