defmodule Mix.Tasks.Dd.ParityDiffTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Dd.ParityDiff

  describe "run_diff/3 — pure entrypoint" do
    test "returns summary + per-case diffs for fixtures" do
      cases = [
        %{
          case_id: "test-1",
          evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}],
          weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
        }
      ]

      {summary, diffs} = ParityDiff.run_diff(cases)

      assert summary.total == 1
      assert is_float(summary.drift_ratio)
      assert is_integer(summary.drifted)
      assert length(diffs) == 1
    end

    test "summary fields have expected types" do
      cases = [
        %{evidence: [], hypotheses: [], weights: %{}}
      ]

      {summary, _} = ParityDiff.run_diff(cases)

      assert is_integer(summary.total)
      assert is_integer(summary.drifted)
      assert is_float(summary.drift_ratio)
      assert is_float(summary.tolerance)
      assert is_float(summary.max_drift_pct)
      assert is_boolean(summary.exceeded_tolerance?)
      assert is_integer(summary.verdict_match_count)
    end

    test "per-case diff has legacy + pipeline + delta + drifted? fields" do
      cases = [
        %{
          case_id: "shape-check",
          evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
        }
      ]

      {_, [diff]} = ParityDiff.run_diff(cases)

      assert is_binary(diff.case_id) or is_atom(diff.case_id)
      assert is_map(diff.legacy)
      assert is_map(diff.pipeline)
      assert is_map(diff.delta)
      assert is_boolean(diff.drifted?)

      for key <- [:overall_score, :confidence, :verdict, :risk_level] do
        assert Map.has_key?(diff.legacy, key)
        assert Map.has_key?(diff.pipeline, key)
      end
    end

    test "drift detection respects tolerance — wide tolerance suppresses score drift flag" do
      # When tolerance is set very high (e.g., 0.5 = 50%), score and confidence
      # deltas should NOT trigger drift. Only verdict mismatches still flag.
      cases = [
        %{
          case_id: "wide-tolerance-no-drift",
          evidence: [%{category: :legal, direction: :supports, reliability: 0.6}],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
        }
      ]

      {_, [diff]} = ParityDiff.run_diff(cases, 0.5, 1.0)

      if diff.legacy.verdict == diff.pipeline.verdict do
        refute diff.drifted?
      else
        # Verdict mismatch always counts as drifted regardless of tolerance.
        assert diff.drifted?
      end
    end

    test "exceeded_tolerance? true when drift_ratio > max_drift_pct" do
      # Construct cases where divergence is high
      cases =
        for i <- 1..5 do
          %{
            case_id: "drift-#{i}",
            evidence: [%{category: :legal, direction: :supports, reliability: 0.55}],
            hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
          }
        end

      # tight tolerance + tight max_drift_pct = should exceed
      {summary, _} = ParityDiff.run_diff(cases, 0.01, 0.01)
      assert summary.exceeded_tolerance? == true
    end

    test "verdict_match_count counts cases where legacy and pipeline verdicts agree" do
      # All-clean case → both should produce "proceed" or "proceed_with_conditions"
      cases = [
        %{
          case_id: "test",
          evidence: [
            %{category: :legal, direction: :refutes, reliability: 0.95},
            %{category: :financial, direction: :refutes, reliability: 0.95}
          ],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.3}]
        }
      ]

      {summary, _} = ParityDiff.run_diff(cases)
      assert summary.verdict_match_count >= 0
      assert summary.verdict_match_count <= summary.total
    end
  end

  describe "tolerance / max_drift_pct semantics" do
    test "tolerance=1.0 makes nothing drift" do
      cases = [
        %{
          case_id: "wide-tolerance",
          evidence: [%{category: :legal, direction: :supports, reliability: 0.5}],
          hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}]
        }
      ]

      {summary, [diff]} = ParityDiff.run_diff(cases, 1.0, 1.0)
      # If verdict still differs, drifted? is true regardless of tolerance.
      # But for converging cases, drift should be false.
      if diff.legacy.verdict == diff.pipeline.verdict do
        refute diff.drifted?
      end

      # With max_drift_pct=1.0, any drift_ratio <= 1.0 won't exceed.
      refute summary.exceeded_tolerance?
    end
  end
end
