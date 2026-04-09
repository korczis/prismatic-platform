defmodule PrismaticDd.Decision.ReconciliationTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Reconciliation

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_outcome(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        decision_taken: "accepted",
        actual_outcome: "positive",
        correctness: "correct",
        recommended_verdict: "proceed",
        recommended_confidence: 0.8,
        score_at_decision: 25,
        confidence_delta: 0.0,
        outcome_date: Date.utc_today(),
        hindsight_notes: nil,
        metadata: %{},
        recommendation_id: nil
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.OutcomeRecord, &1))
  end

  defp build_scorecard(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        version: 1,
        engine_version: "1.0.0",
        scoring_hash: "abc123",
        legal_compliance_score: 20,
        financial_operational_score: 30,
        integrity_transparency_score: 25,
        evidence_completeness_score: 40,
        legal_weight: 0.30,
        financial_weight: 0.25,
        integrity_weight: 0.25,
        evidence_weight: 0.20,
        overall_score: 28,
        confidence: 0.75,
        contradiction_index: 0.1,
        evidence_coverage: 0.6,
        dimension_details: %{
          "legal_compliance" => %{"count" => 3},
          "financial_operational" => %{"count" => 2},
          "integrity_transparency" => %{"count" => 2},
          "evidence_completeness" => %{"count" => 0}
        },
        top_drivers: [],
        missing_evidence: ["technical", "relationships"],
        contradictions: []
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.ScoreCard, &1))
  end

  defp build_recommendation(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        decision_case_id: Ecto.UUID.generate(),
        score_card_id: nil,
        verdict: "proceed",
        confidence: 0.8,
        risk_level: "low",
        summary: "Test recommendation",
        top_drivers: [],
        counter_evidence: [],
        what_would_change: [],
        missing_critical: [],
        selected_hypothesis_id: nil,
        hypothesis_ranking: [],
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.Recommendation, &1))
  end

  defp build_evidence(category, direction, reliability \\ 0.7) do
    struct!(PrismaticDd.Schemas.EvidenceItem, %{
      id: Ecto.UUID.generate(),
      decision_case_id: Ecto.UUID.generate(),
      title: "Evidence: #{category} #{direction}",
      content: "Test evidence content",
      category: category,
      source_type: "manual",
      source_ref: nil,
      reliability: reliability,
      direction: direction,
      finding_id: nil,
      metadata: %{}
    })
  end

  # ---------------------------------------------------------------------------
  # Verdict Alignment Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 verdict alignment" do
    test "aligned when correctness is correct" do
      outcome = build_outcome(%{correctness: "correct", actual_outcome: "positive"})
      rec = build_recommendation(%{verdict: "proceed"})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      assert report.verdict_alignment == :aligned
    end

    test "structural :aligned wins over operator label 'partially_correct' (disagreement surfaced)" do
      # Convergence 2026-04-09: structural truth (verdict↔outcome) is now
      # canonical. The operator label 'partially_correct' becomes a
      # secondary signal; the disagreement is surfaced explicitly.
      outcome = build_outcome(%{correctness: "partially_correct", actual_outcome: "mixed"})
      rec = build_recommendation(%{verdict: "proceed_with_conditions"})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      assert report.verdict_alignment == :aligned
      assert report.structural_alignment == :aligned
      assert report.operator_label == "partially_correct"
      assert report.alignment_disagreement? == true
    end

    test "misaligned when correctness is incorrect" do
      outcome = build_outcome(%{correctness: "incorrect", actual_outcome: "negative"})
      rec = build_recommendation(%{verdict: "proceed"})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      assert report.verdict_alignment == :misaligned
      assert report.structural_alignment == :misaligned
      assert report.alignment_disagreement? == false
    end

    test "structural alignment wins when correctness is nil" do
      # Convergence 2026-04-09: with no operator label, the system can
      # still grade itself from verdict↔outcome alone. This is exactly
      # what makes the feedback loop non-tautological.
      outcome = build_outcome(%{correctness: nil, actual_outcome: "positive"})
      rec = build_recommendation(%{verdict: "proceed"})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      assert report.verdict_alignment == :aligned
      assert report.structural_alignment == :aligned
      assert report.operator_label == nil
      assert report.alignment_disagreement? == false
    end

    test "falls back to operator label when recommendation is nil" do
      # No recommendation = no structural comparison possible. The
      # operator label is the only signal available; the canonical
      # alignment falls back to it without flagging disagreement.
      outcome = build_outcome(%{correctness: "correct", actual_outcome: "positive"})
      report = Reconciliation.reconcile(outcome, nil, nil, [])

      assert report.verdict_alignment == :aligned
      assert report.structural_alignment == :indeterminate
      assert report.alignment_disagreement? == false
    end

    test "fully indeterminate when both structural and operator are indeterminate" do
      outcome = build_outcome(%{correctness: nil, actual_outcome: nil})
      report = Reconciliation.reconcile(outcome, nil, nil, [])

      assert report.verdict_alignment == :indeterminate
      assert report.structural_alignment == :indeterminate
    end

    test "carries trace_id through when provided" do
      outcome = build_outcome(%{actual_outcome: "positive"})
      rec = build_recommendation(%{verdict: "proceed"})
      report = Reconciliation.reconcile(outcome, nil, rec, [], trace_id: "dec_abc123")

      assert report.trace_id == "dec_abc123"
    end
  end

  # ---------------------------------------------------------------------------
  # Score Delta Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 score delta" do
    test "positive outcome: delta = score - 20 (ideal low score)" do
      outcome = build_outcome(%{actual_outcome: "positive"})
      scorecard = build_scorecard(%{overall_score: 28})
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      assert report.score_delta == 8.0
    end

    test "negative outcome: delta = score - 80 (ideal high score)" do
      outcome = build_outcome(%{actual_outcome: "negative"})
      scorecard = build_scorecard(%{overall_score: 60})
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      assert report.score_delta == -20.0
    end

    test "mixed outcome: delta = score - 50" do
      outcome = build_outcome(%{actual_outcome: "mixed"})
      scorecard = build_scorecard(%{overall_score: 45})
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      assert report.score_delta == -5.0
    end

    test "nil when outcome is pending" do
      outcome = build_outcome(%{actual_outcome: "pending"})
      scorecard = build_scorecard()
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      assert report.score_delta == nil
    end

    test "nil when scorecard is nil" do
      outcome = build_outcome(%{actual_outcome: "positive"})
      report = Reconciliation.reconcile(outcome, nil, nil, [])

      assert report.score_delta == nil
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence Calibration Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 confidence calibration" do
    test "well calibrated when confidence matches correctness" do
      outcome = build_outcome(%{correctness: "correct"})
      rec = build_recommendation(%{confidence: 0.9})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      # 0.9 - 1.0 = -0.1, abs = 0.1 < 0.15 -> well_calibrated
      assert report.confidence_calibration == :well_calibrated
      assert report.confidence_error == -0.1
    end

    test "overconfident when confident but incorrect" do
      outcome = build_outcome(%{correctness: "incorrect"})
      rec = build_recommendation(%{confidence: 0.85})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      # 0.85 - 0.0 = 0.85 > 0.15 -> overconfident
      assert report.confidence_calibration == :overconfident
      assert report.confidence_error == 0.85
    end

    test "underconfident when low confidence but correct" do
      outcome = build_outcome(%{correctness: "correct"})
      rec = build_recommendation(%{confidence: 0.3})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      # 0.3 - 1.0 = -0.7 < -0.15 -> underconfident
      assert report.confidence_calibration == :underconfident
      assert report.confidence_error == -0.7
    end

    test "insufficient data when correctness is nil" do
      outcome = build_outcome(%{correctness: nil})
      rec = build_recommendation(%{confidence: 0.8})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      assert report.confidence_calibration == :insufficient_data
      assert report.confidence_error == nil
    end
  end

  # ---------------------------------------------------------------------------
  # Evidence Analysis Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 evidence analysis" do
    test "identifies missed signals when outcome is negative" do
      outcome = build_outcome(%{actual_outcome: "negative", correctness: "incorrect"})

      # Only legal negative evidence, missing financial/integrity/etc.
      evidence = [
        build_evidence("legal", "negative"),
        build_evidence("legal", "positive")
      ]

      report = Reconciliation.reconcile(outcome, nil, nil, evidence)

      assert "financial" in report.evidence_analysis.missed_signals
      assert "integrity" in report.evidence_analysis.missed_signals
      refute "legal" in report.evidence_analysis.missed_signals
    end

    test "identifies false alarms when outcome is positive" do
      outcome = build_outcome(%{actual_outcome: "positive", correctness: "correct"})

      evidence = [
        build_evidence("financial", "negative"),
        build_evidence("legal", "positive")
      ]

      report = Reconciliation.reconcile(outcome, nil, nil, evidence)

      assert "financial" in report.evidence_analysis.false_alarms
      refute "legal" in report.evidence_analysis.false_alarms
    end

    test "computes direction accuracy" do
      outcome = build_outcome(%{actual_outcome: "negative", correctness: "correct"})

      evidence = [
        build_evidence("legal", "negative", 0.9),
        build_evidence("financial", "negative", 0.8),
        build_evidence("integrity", "positive", 0.7)
      ]

      report = Reconciliation.reconcile(outcome, nil, nil, evidence)

      # Negative evidence was correct (outcome was negative)
      assert report.evidence_analysis.direction_accuracy["negative"] == 1.0
      # Positive evidence was wrong (outcome was negative, not positive)
      assert report.evidence_analysis.direction_accuracy["positive"] == 0.0
    end

    test "handles empty evidence" do
      outcome = build_outcome(%{actual_outcome: nil})
      report = Reconciliation.reconcile(outcome, nil, nil, [])

      assert report.evidence_analysis.total_items == 0
      assert report.evidence_analysis.missed_signals == []
      assert report.evidence_analysis.false_alarms == []
    end
  end

  # ---------------------------------------------------------------------------
  # Diagnostics Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 diagnostics" do
    test "generates critical diagnostic for misalignment" do
      outcome = build_outcome(%{correctness: "incorrect", actual_outcome: "negative", decision_taken: "accepted"})
      rec = build_recommendation(%{verdict: "proceed", confidence: 0.5})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      codes = Enum.map(report.diagnostics, & &1.code)
      assert :verdict_misaligned in codes
    end

    test "generates critical diagnostic for high-confidence failure" do
      outcome = build_outcome(%{correctness: "incorrect"})
      rec = build_recommendation(%{confidence: 0.85})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      codes = Enum.map(report.diagnostics, & &1.code)
      assert :high_confidence_failure in codes
    end

    test "generates warning for low evidence coverage" do
      outcome = build_outcome(%{correctness: "correct"})
      scorecard = build_scorecard(%{evidence_coverage: 0.2, missing_evidence: ["legal", "financial"]})
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      codes = Enum.map(report.diagnostics, & &1.code)
      assert :low_evidence_coverage in codes
    end

    test "generates warning for high contradiction" do
      outcome = build_outcome(%{correctness: "correct"})
      scorecard = build_scorecard(%{contradiction_index: 0.5, contradictions: [%{category: "legal"}]})
      report = Reconciliation.reconcile(outcome, scorecard, nil, [])

      codes = Enum.map(report.diagnostics, & &1.code)
      assert :high_contradiction in codes
    end

    test "no diagnostics for clean aligned outcome" do
      outcome = build_outcome(%{correctness: "correct"})
      scorecard = build_scorecard(%{evidence_coverage: 0.8, contradiction_index: 0.05})
      rec = build_recommendation(%{confidence: 0.85})
      report = Reconciliation.reconcile(outcome, scorecard, rec, [])

      assert report.diagnostics == []
    end
  end

  # ---------------------------------------------------------------------------
  # Improvement Signals Tests
  # ---------------------------------------------------------------------------

  describe "reconcile/4 improvement signals" do
    test "generates scoring recalibration signal on misalignment" do
      outcome = build_outcome(%{correctness: "incorrect", actual_outcome: "negative"})
      rec = build_recommendation(%{verdict: "proceed", confidence: 0.5})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      scoring_signals = Enum.filter(report.improvement_signals, &(&1.category == :scoring))
      refute Enum.empty?(scoring_signals)
      assert hd(scoring_signals).direction == :recalibrate
    end

    test "generates confidence decrease signal when overconfident" do
      outcome = build_outcome(%{correctness: "incorrect"})
      rec = build_recommendation(%{confidence: 0.9})
      report = Reconciliation.reconcile(outcome, nil, rec, [])

      confidence_signals = Enum.filter(report.improvement_signals, &(&1.category == :confidence))
      refute Enum.empty?(confidence_signals)
      assert hd(confidence_signals).direction == :decrease_weight
    end

    test "generates evidence coverage signal for missed categories" do
      outcome = build_outcome(%{actual_outcome: "negative", correctness: "incorrect"})
      evidence = [build_evidence("legal", "positive")]
      report = Reconciliation.reconcile(outcome, nil, nil, evidence)

      evidence_signals = Enum.filter(report.improvement_signals, &(&1.category == :evidence))
      refute Enum.empty?(evidence_signals)
      assert Enum.all?(evidence_signals, &(&1.direction == :add_coverage))
    end
  end

  # ---------------------------------------------------------------------------
  # Aggregate Statistics Tests
  # ---------------------------------------------------------------------------

  describe "aggregate_stats/1" do
    test "returns empty stats for no reports" do
      stats = Reconciliation.aggregate_stats([])

      assert stats.total == 0
      assert stats.alignment_rate == nil
    end

    test "computes alignment rate correctly" do
      outcome_aligned = build_outcome(%{correctness: "correct"})
      outcome_misaligned = build_outcome(%{correctness: "incorrect", actual_outcome: "negative"})

      rec = build_recommendation(%{verdict: "proceed", confidence: 0.7})

      reports = [
        Reconciliation.reconcile(outcome_aligned, nil, rec, []),
        Reconciliation.reconcile(outcome_aligned, nil, rec, []),
        Reconciliation.reconcile(outcome_misaligned, nil, rec, [])
      ]

      stats = Reconciliation.aggregate_stats(reports)

      assert stats.total == 3
      assert stats.aligned == 2
      assert stats.misaligned == 1
      assert stats.alignment_rate == Float.round(2 / 3, 4)
    end

    test "computes average confidence error" do
      outcome1 = build_outcome(%{correctness: "correct"})
      outcome2 = build_outcome(%{correctness: "incorrect"})

      rec1 = build_recommendation(%{confidence: 0.9})
      rec2 = build_recommendation(%{confidence: 0.8})

      reports = [
        Reconciliation.reconcile(outcome1, nil, rec1, []),
        Reconciliation.reconcile(outcome2, nil, rec2, [])
      ]

      stats = Reconciliation.aggregate_stats(reports)

      # (-0.1 + 0.8) / 2 = 0.35
      assert stats.avg_confidence_error == 0.35
    end

    test "tracks calibration distribution" do
      correct_outcome = build_outcome(%{correctness: "correct"})
      incorrect_outcome = build_outcome(%{correctness: "incorrect"})

      high_conf_rec = build_recommendation(%{confidence: 0.95})
      low_conf_rec = build_recommendation(%{confidence: 0.3})

      reports = [
        Reconciliation.reconcile(correct_outcome, nil, high_conf_rec, []),
        Reconciliation.reconcile(incorrect_outcome, nil, high_conf_rec, []),
        Reconciliation.reconcile(correct_outcome, nil, low_conf_rec, [])
      ]

      stats = Reconciliation.aggregate_stats(reports)

      assert is_map(stats.calibration_distribution)
      assert stats.total == 3
    end
  end
end
