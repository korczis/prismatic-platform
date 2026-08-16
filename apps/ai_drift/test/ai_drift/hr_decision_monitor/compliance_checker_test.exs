defmodule AiDrift.HrDecisionMonitor.ComplianceCheckerTest do
  @moduledoc """
  Regression test for a P0 found via AI review while landing the
  FairnessAnalyzer fail-closed fix (see fairness_analyzer_test.exs):

  FairnessAnalyzer's fail-closed rework made `fairness_score` deterministically
  0.5 with `fairness_level: :insufficient_data` / `analysis_quality: :limited`
  for essentially every real decision (no historical baseline is wired up
  yet). `check_eeoc_disparate_impact/3` compared `fairness_score < 0.8` with
  no awareness of `analysis_quality`, so it started unconditionally firing a
  "Potential disparate impact detected" EEOC violation for every decision
  with protected attributes — turning "we have no data yet" into a permanent,
  universal, signed compliance violation. That is worse than the bug being
  fixed (a nondeterministic fabricated score that sometimes cleared 0.8).

  Fix: EEOC checks that compare against `fairness_score` now also require
  `analysis_quality == :comprehensive` before treating the score as evidence.
  """

  use ExUnit.Case, async: true

  alias AiDrift.HrDecisionMonitor.ComplianceChecker

  @decision_data %{
    candidate_id: "cand_1",
    position: "Software Engineer",
    decision: :hired,
    score: 8.5,
    decision_rationale: "Strong technical interview performance",
    evaluation_criteria: "Standard technical rubric",
    interviewer_notes: "Consistent with panel consensus",
    decision_factors: ["technical_skills", "communication"],
    protected_attributes: %{gender: "F", age_group: "30-50", ethnicity: "Asian"}
  }

  @insufficient_data_fairness_analysis %{
    fairness_score: 0.5,
    fairness_level: :insufficient_data,
    metric_scores: %{},
    violations: [],
    improvement_suggestions: [],
    analysis_quality: :limited
  }

  @comprehensive_low_fairness_analysis %{
    fairness_score: 0.4,
    fairness_level: :poor,
    metric_scores: %{},
    violations: [],
    improvement_suggestions: [],
    analysis_quality: :comprehensive
  }

  describe "EEOC disparate-impact check does not fabricate a violation from insufficient data" do
    test "an insufficient-data fairness analysis (score pinned at 0.5) produces no disparate_impact violation" do
      analysis =
        ComplianceChecker.check_compliance(
          :hiring,
          @decision_data,
          @insufficient_data_fairness_analysis
        )

      disparate_impact_violations =
        Enum.filter(analysis.violations, &(&1.type == :disparate_impact))

      assert disparate_impact_violations == [],
             "expected no disparate_impact violation from an insufficient-data fairness " <>
               "analysis, got: #{inspect(disparate_impact_violations)}"
    end

    test "a real (comprehensive) low fairness score still produces a disparate_impact violation" do
      analysis =
        ComplianceChecker.check_compliance(
          :hiring,
          @decision_data,
          @comprehensive_low_fairness_analysis
        )

      disparate_impact_violations =
        Enum.filter(analysis.violations, &(&1.type == :disparate_impact))

      assert length(disparate_impact_violations) == 1,
             "expected a real low fairness score to still be flagged as disparate impact"
    end
  end
end
