defmodule AiDrift.HrDecisionMonitor.FairnessAnalyzerTest do
  @moduledoc """
  Regression tests for FairnessAnalyzer.calculate_metrics/3.

  P0 bug: fairness verdicts (`fairness_score`, `fairness_level`, per-metric
  `score`s) were computed with `:rand.uniform/0/1` standing in for missing
  historical HR decision data — a random number presented as an authoritative
  fairness assessment on hiring/promotion/performance-review decisions that
  also gets permanently signed into `AiDrift.HrDecisionMonitor.AuditTrail`.

  Fix: metrics that need a real historical baseline (equal opportunity,
  calibration fairness, predictive parity, counterfactual fairness) now fail
  closed as `applicable: false` instead of fabricating a score. When every
  metric fails closed, `calculate_metrics/3` returns the same
  `fairness_level: :insufficient_data` / `analysis_quality: :limited` shape
  already used elsewhere in this module for "no data" cases, rather than a
  numeric verdict with no evidentiary basis.

  These tests assert the function is now deterministic (same input -> same
  output, across many repeated calls) and that it fails closed rather than
  fabricating a plausible-looking replacement score.
  """

  use ExUnit.Case, async: true

  alias AiDrift.HrDecisionMonitor.FairnessAnalyzer

  @hiring_decision %{
    candidate_id: "cand_regress_1",
    position: "Software Engineer",
    decision: :hired,
    score: 8.5,
    decision_factors: ["technical_skills", "communication"],
    protected_attributes: %{gender: "F", age_group: "30-50", ethnicity: "Asian"}
  }

  @bias_analysis %{bias_score: 0.1, violations: []}

  describe "determinism (no more :rand-driven fairness verdicts)" do
    test "calculate_metrics/3 returns an identical result for the same input across repeated calls" do
      results =
        for _ <- 1..25 do
          FairnessAnalyzer.calculate_metrics(:hiring, @hiring_decision, @bias_analysis)
        end

      assert Enum.uniq(results) == [hd(results)],
             "fairness analysis must be a pure function of its input; got #{Enum.uniq(results) |> length()} distinct results across 25 identical calls"
    end

    test "equal_opportunity, calibration_fairness, predictive_parity, and counterfactual_fairness fail closed rather than fabricate a score" do
      %{metric_scores: metric_scores} =
        FairnessAnalyzer.calculate_metrics(:hiring, @hiring_decision, @bias_analysis)

      for metric <- [
            :equal_opportunity,
            :calibration_fairness,
            :predictive_parity,
            :counterfactual_fairness
          ] do
        result = Map.fetch!(metric_scores, metric)

        # A qualified :hiring candidate (score 8.5 >= threshold 0.6) with a
        # :positive decision exercises the "would have computed a score"
        # branch for every one of these metrics, which is exactly the branch
        # that used to call :rand.uniform/0/1.
        assert result.applicable == false,
               "#{metric} should fail closed (applicable: false) without a real historical data source"

        assert result.score in [nil, 1.0],
               "#{metric} must not report a fabricated numeric score; got #{inspect(result.score)}"
      end
    end

    test "overall fairness_score is the honest insufficient-data sentinel, not a fabricated verdict" do
      analysis = FairnessAnalyzer.calculate_metrics(:hiring, @hiring_decision, @bias_analysis)

      assert analysis.fairness_score == 0.5
      assert analysis.fairness_level == :insufficient_data
      assert analysis.analysis_quality == :limited
      assert analysis.violations == []
    end
  end

  describe "existing insufficient-data path (no protected attributes) is unchanged" do
    test "decisions without protected attributes still short-circuit to insufficient_data" do
      decision_data = Map.delete(@hiring_decision, :protected_attributes)

      analysis = FairnessAnalyzer.calculate_metrics(:hiring, decision_data, @bias_analysis)

      assert analysis.fairness_score == 0.5
      assert analysis.fairness_level == :insufficient_data
      assert analysis.analysis_quality == :limited
    end
  end

  describe "public contract" do
    test "calculate_metrics/3 always returns the documented result shape" do
      analysis = FairnessAnalyzer.calculate_metrics(:hiring, @hiring_decision, @bias_analysis)

      assert is_float(analysis.fairness_score) or is_integer(analysis.fairness_score)
      assert analysis.fairness_score >= 0.0 and analysis.fairness_score <= 1.0
      assert is_map(analysis.metric_scores)
      assert is_atom(analysis.fairness_level)
      assert is_list(analysis.violations)
      assert is_list(analysis.improvement_suggestions)
      assert is_atom(analysis.analysis_quality)
    end
  end
end
