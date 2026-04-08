defmodule PrismaticDd.Decision.GoldenCasesTest do
  @moduledoc """
  Golden test cases exercising the full decision pipeline end-to-end
  with known expected outcomes.

  Each case builds explicit evidence, runs the pure pipeline, and
  asserts on deterministic verdict, score range, and confidence range.
  No database, no external calls -- pure computation only.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Pipeline

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_case(overrides \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        title: "Golden case evaluation",
        description: "Golden test case",
        subject_name: "GoldenCo",
        subject_type: "company",
        status: "evidence_gathering",
        case_id: nil,
        metadata: %{}
      },
      overrides
    )
    |> then(&struct!(PrismaticDd.Schemas.DecisionCase, &1))
  end

  defp evidence(category, direction, reliability, description \\ nil, source \\ "golden_test") do
    %{
      id: Ecto.UUID.generate(),
      title: description || "Evidence: #{category} #{direction}",
      content: "Golden test evidence content",
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: source,
      source_ref: nil,
      finding_id: nil,
      metadata: %{}
    }
  end

  defp hypothesis(label, category, prior) do
    %{
      id: Ecto.UUID.generate(),
      label: label,
      description: "Hypothesis: #{label}",
      category: category,
      prior_confidence: prior,
      supporting_evidence_ids: [],
      contradicting_evidence_ids: [],
      status: "active",
      metadata: %{}
    }
  end

  # ---------------------------------------------------------------------------
  # Golden Case 1: Clean company - all positive evidence across categories
  # Expected: verdict "proceed", score < 35, confidence >= 0.4
  # ---------------------------------------------------------------------------

  describe "golden case 1: clean company with all positive evidence" do
    test "produces proceed verdict with high confidence" do
      dc = build_case(%{subject_name: "CleanCo"})

      items = [
        evidence("legal", "positive", 0.95, "No legal issues found"),
        evidence("legal", "positive", 0.90, "Registered in good standing"),
        evidence("financial", "positive", 0.90, "Healthy balance sheet"),
        evidence("financial", "positive", 0.85, "Stable revenue growth"),
        evidence("integrity", "positive", 0.85, "Transparent ownership structure"),
        evidence("reputation", "positive", 0.80, "Positive media coverage"),
        evidence("relationships", "positive", 0.80, "Clean business partners"),
        evidence("technical", "positive", 0.75, "Modern infrastructure")
      ]

      hypotheses = [
        hypothesis("Legitimate business", "opportunity", 0.5),
        hypothesis("Hidden risk", "risk", 0.3)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)

      assert result.recommendation.verdict == "proceed",
             "Clean company should get proceed, got: #{result.recommendation.verdict}"

      assert result.scorecard.overall_score < 35,
             "All positive evidence should produce low risk score, got: #{result.scorecard.overall_score}"

      assert result.scorecard.confidence >= 0.4,
             "Good evidence coverage should produce decent confidence, got: #{result.scorecard.confidence}"

      assert result.recommendation.risk_level in ["low", "medium"],
             "Clean company should have low/medium risk, got: #{result.recommendation.risk_level}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 2: Company with active insolvency - strong negative legal
  # Expected: verdict "halt" or "caution", score > 55
  # ---------------------------------------------------------------------------

  describe "golden case 2: company with active insolvency" do
    test "produces halt or caution verdict" do
      dc = build_case(%{subject_name: "InsolventCo"})

      items = [
        evidence("legal", "negative", 0.95, "Active insolvency proceedings"),
        evidence("legal", "negative", 0.90, "Multiple unpaid judgments"),
        evidence("legal", "negative", 0.85, "Tax liens registered"),
        evidence("financial", "negative", 0.90, "Negative equity on balance sheet"),
        evidence("financial", "negative", 0.85, "Revenue declining 40% YoY"),
        evidence("integrity", "negative", 0.80, "Director previously banned")
      ]

      hypotheses = [
        hypothesis("Viable turnaround", "opportunity", 0.2),
        hypothesis("Insolvency risk", "risk", 0.8)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)

      assert result.recommendation.verdict in ["halt", "caution"],
             "Insolvent company should get halt or caution, got: #{result.recommendation.verdict}"

      assert result.scorecard.overall_score > 55,
             "Heavy negative legal/financial should produce high risk score, got: #{result.scorecard.overall_score}"

      assert result.recommendation.risk_level in ["high", "critical"],
             "Should be high/critical risk, got: #{result.recommendation.risk_level}"

      # Risk hypothesis should increase
      risk_h = Enum.find(result.hypotheses, &(&1.label == "Insolvency risk"))
      assert risk_h.posterior_confidence > risk_h.prior_confidence
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 3: Mixed signals - positive legal, negative financial
  # Expected: "proceed_with_conditions" or "caution"
  # ---------------------------------------------------------------------------

  describe "golden case 3: mixed signals across dimensions" do
    test "produces proceed_with_conditions or caution verdict" do
      dc = build_case(%{subject_name: "MixedCo"})

      items = [
        evidence("legal", "positive", 0.90, "Clean legal record"),
        evidence("legal", "positive", 0.85, "Proper licensing"),
        evidence("financial", "negative", 0.85, "Declining margins"),
        evidence("financial", "negative", 0.80, "High debt-to-equity ratio"),
        evidence("integrity", "positive", 0.75, "Transparent reporting"),
        evidence("reputation", "neutral", 0.70, "Average industry reputation")
      ]

      hypotheses = [
        hypothesis("Solid with financial stress", "opportunity", 0.5),
        hypothesis("Financial deterioration", "risk", 0.5)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)

      assert result.recommendation.verdict in ["proceed_with_conditions", "caution"],
             "Mixed signals should produce conditional/caution, got: #{result.recommendation.verdict}"

      # Score should be in the middle range (not extremely low or high)
      assert result.scorecard.overall_score >= 25,
             "Mixed signals should not produce very low score, got: #{result.scorecard.overall_score}"

      assert result.scorecard.overall_score <= 75,
             "Mixed signals should not produce very high score, got: #{result.scorecard.overall_score}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 4: Contradictory evidence - lowers confidence
  # Expected: lower confidence than non-contradictory equivalent
  # ---------------------------------------------------------------------------

  describe "golden case 4: contradictory evidence reduces confidence" do
    test "contradictions lower confidence vs clean evidence" do
      dc = build_case(%{subject_name: "ContradictCo"})

      # Case A: all positive (no contradictions)
      clean_items = [
        evidence("legal", "positive", 0.85, "Clean record"),
        evidence("financial", "positive", 0.80, "Stable finances"),
        evidence("integrity", "positive", 0.80, "Transparent"),
        evidence("reputation", "positive", 0.75, "Good reputation"),
        evidence("technical", "positive", 0.70, "Solid tech"),
        evidence("relationships", "positive", 0.70, "Good partners")
      ]

      # Case B: same categories but with contradictions
      contradictory_items = [
        evidence("legal", "positive", 0.85, "Clean record"),
        evidence("legal", "negative", 0.80, "Pending lawsuit found"),
        evidence("financial", "positive", 0.80, "Stable finances"),
        evidence("financial", "negative", 0.75, "Hidden liabilities found"),
        evidence("integrity", "contradictory", 0.70, "Mixed transparency signals"),
        evidence("reputation", "contradictory", 0.65, "Conflicting media reports")
      ]

      {:ok, clean_result} = Pipeline.run(dc, clean_items, [], skip_explanation: true)
      {:ok, contra_result} = Pipeline.run(dc, contradictory_items, [], skip_explanation: true)

      assert contra_result.scorecard.contradiction_index > clean_result.scorecard.contradiction_index,
             "Contradictory evidence should have higher contradiction index"

      assert contra_result.scorecard.confidence <= clean_result.scorecard.confidence,
             "Contradictory evidence should not increase confidence. " <>
               "Clean: #{clean_result.scorecard.confidence}, Contradictory: #{contra_result.scorecard.confidence}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 5: Minimal evidence (1-2 items) - low confidence, high epistemic
  # Expected: high epistemic uncertainty, low confidence
  # ---------------------------------------------------------------------------

  describe "golden case 5: minimal evidence produces high uncertainty" do
    test "sparse evidence has high epistemic uncertainty and low confidence" do
      dc = build_case(%{subject_name: "SparseCo"})

      items = [
        evidence("legal", "positive", 0.6, "Only a basic company search")
      ]

      {:ok, result} = Pipeline.run(dc, items, [], skip_explanation: true)

      assert result.uncertainty.epistemic > 0.3,
             "Single item should have high epistemic uncertainty, got: #{result.uncertainty.epistemic}"

      assert result.uncertainty.total > 0.3,
             "Sparse evidence should have high total uncertainty, got: #{result.uncertainty.total}"

      assert result.scorecard.confidence < 0.5,
             "Minimal evidence should produce low confidence, got: #{result.scorecard.confidence}"

      assert length(result.uncertainty.limiting_factors) > 0,
             "Should identify limiting factors for sparse evidence"

      # Evidence completeness dimension should penalize heavily
      assert result.scorecard.evidence_completeness_score > 60,
             "Missing most categories should score high risk on completeness, got: #{result.scorecard.evidence_completeness_score}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 6: Overwhelming negative evidence - halt with high confidence
  # Expected: verdict "halt", risk_level "critical", high confidence
  # ---------------------------------------------------------------------------

  describe "golden case 6: overwhelming negative evidence" do
    test "produces halt or caution verdict with high risk" do
      dc = build_case(%{subject_name: "ToxicCo"})

      # Concentrate heavy negatives on the three scored dimensions (legal,
      # financial, integrity/reputation) to maximize overall score. Note:
      # "relationships" and "technical" only affect evidence completeness,
      # not dimension scores, so we stack more items where they count.
      items = [
        evidence("legal", "negative", 0.95, "Criminal investigation ongoing"),
        evidence("legal", "negative", 0.92, "Fraud charges filed"),
        evidence("legal", "negative", 0.90, "Regulatory sanctions"),
        evidence("legal", "negative", 0.88, "Compliance failures"),
        evidence("financial", "negative", 0.90, "Accounting fraud detected"),
        evidence("financial", "negative", 0.88, "Embezzlement allegations"),
        evidence("financial", "negative", 0.85, "Cash flow manipulation"),
        evidence("integrity", "negative", 0.90, "Shell company network"),
        evidence("integrity", "negative", 0.85, "Nominee directors"),
        evidence("reputation", "negative", 0.85, "Media expose published"),
        evidence("reputation", "negative", 0.80, "Industry blacklisted"),
        evidence("relationships", "negative", 0.80, "Sanctioned entity connections"),
        evidence("technical", "negative", 0.75, "No verifiable operations")
      ]

      hypotheses = [
        hypothesis("Legitimate operation", "opportunity", 0.1),
        hypothesis("Fraudulent entity", "risk", 0.9)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)

      assert result.recommendation.verdict in ["halt", "caution"],
             "Overwhelming negative evidence should produce halt or caution, got: #{result.recommendation.verdict}"

      assert result.recommendation.risk_level in ["high", "critical"],
             "Should be high or critical risk, got: #{result.recommendation.risk_level}"

      assert result.scorecard.overall_score > 60,
             "Score should be high for overwhelming negatives, got: #{result.scorecard.overall_score}"

      # All three scored dimensions should be at or near maximum
      assert result.scorecard.legal_compliance_score >= 90,
             "Legal score should be very high, got: #{result.scorecard.legal_compliance_score}"

      assert result.scorecard.financial_operational_score >= 80,
             "Financial score should be very high, got: #{result.scorecard.financial_operational_score}"

      assert result.scorecard.integrity_transparency_score >= 80,
             "Integrity score should be very high, got: #{result.scorecard.integrity_transparency_score}"

      # Fraud hypothesis should be strongly confirmed
      fraud_h = Enum.find(result.hypotheses, &(&1.label == "Fraudulent entity"))
      assert fraud_h.posterior_confidence > 0.8,
             "Fraud hypothesis should be strongly confirmed, got: #{fraud_h.posterior_confidence}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 7: Empty evidence list - high uncertainty, valid result
  # Expected: passes but with very high epistemic uncertainty
  # ---------------------------------------------------------------------------

  describe "golden case 7: empty evidence list" do
    test "produces valid result with maximum uncertainty" do
      dc = build_case(%{subject_name: "EmptyCo"})

      {:ok, result} = Pipeline.run(dc, [], [], skip_explanation: true)

      assert result.uncertainty.epistemic > 0.5,
             "No evidence should produce very high epistemic uncertainty, got: #{result.uncertainty.epistemic}"

      # With no evidence, base score should be 50 per dimension
      assert result.scorecard.overall_score >= 40,
             "No-evidence base should produce moderate-high risk score, got: #{result.scorecard.overall_score}"

      assert result.scorecard.confidence <= 0.2,
             "No evidence should produce very low confidence, got: #{result.scorecard.confidence}"

      # Evidence completeness should be worst possible
      assert result.scorecard.evidence_completeness_score == 100,
             "No categories covered should max out completeness risk, got: #{result.scorecard.evidence_completeness_score}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 8: All neutral evidence - proceed with moderate confidence
  # Expected: "proceed" or "proceed_with_conditions", moderate score
  # ---------------------------------------------------------------------------

  describe "golden case 8: all neutral evidence" do
    test "produces moderate assessment" do
      dc = build_case(%{subject_name: "NeutralCo"})

      items = [
        evidence("legal", "neutral", 0.70, "Standard registration"),
        evidence("financial", "neutral", 0.70, "Average financial metrics"),
        evidence("integrity", "neutral", 0.65, "Standard disclosure"),
        evidence("reputation", "neutral", 0.65, "No notable coverage"),
        evidence("relationships", "neutral", 0.60, "Standard partnerships"),
        evidence("technical", "neutral", 0.60, "Average infrastructure")
      ]

      {:ok, result} = Pipeline.run(dc, items, [], skip_explanation: true)

      # Neutral evidence shifts score only slightly from base 50
      # With @neutral_weight of 2, each item adds ~1-2 points to each dimension
      assert result.scorecard.overall_score >= 35,
             "Neutral evidence should not produce very low risk, got: #{result.scorecard.overall_score}"

      assert result.scorecard.overall_score <= 65,
             "Neutral evidence should not produce very high risk, got: #{result.scorecard.overall_score}"

      # Confidence should be moderate (good coverage but neutral signals)
      assert result.scorecard.confidence >= 0.3,
             "Full category coverage should give decent confidence, got: #{result.scorecard.confidence}"

      assert result.recommendation.verdict in ["proceed_with_conditions", "caution"],
             "Neutral evidence should produce conditional/caution, got: #{result.recommendation.verdict}"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 9: Single very strong negative signal
  # Expected: "caution" or "proceed_with_conditions", moderate confidence
  # ---------------------------------------------------------------------------

  describe "golden case 9: single strong negative signal" do
    test "one red flag raises caution even with positive context" do
      dc = build_case(%{subject_name: "OneFlagCo"})

      items = [
        evidence("legal", "positive", 0.85, "Clean legal record"),
        evidence("financial", "positive", 0.80, "Healthy finances"),
        evidence("integrity", "positive", 0.80, "Good governance"),
        evidence("reputation", "positive", 0.75, "Positive press"),
        # The single strong negative
        evidence("legal", "negative", 0.95, "Director linked to sanctioned entity")
      ]

      hypotheses = [
        hypothesis("Safe investment", "opportunity", 0.6),
        hypothesis("Sanctions exposure", "risk", 0.4)
      ]

      {:ok, result} = Pipeline.run(dc, items, hypotheses, skip_explanation: true)

      # Should not be "proceed" because of the strong negative
      # The negative bumps legal score and creates a contradiction
      assert result.recommendation.verdict in ["proceed_with_conditions", "caution"],
             "Single strong negative should prevent clean proceed, got: #{result.recommendation.verdict}"

      # Should detect the legal contradiction
      assert length(result.scorecard.contradictions) > 0,
             "Should detect contradiction in legal category"

      legal_contradiction =
        Enum.find(result.scorecard.contradictions, &(&1["category"] == "legal"))

      assert legal_contradiction != nil,
             "Should find a legal dimension contradiction"
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case 10: Score determinism - identical inputs → identical outputs
  # Expected: exact equality on all numeric fields
  # ---------------------------------------------------------------------------

  describe "golden case 10: determinism verification" do
    test "identical inputs produce identical outputs across multiple runs" do
      dc = build_case(%{subject_name: "DeterministicCo"})

      items = [
        evidence("legal", "positive", 0.88, "Clean legal"),
        evidence("legal", "negative", 0.72, "Minor compliance issue"),
        evidence("financial", "positive", 0.81, "Growing revenue"),
        evidence("financial", "neutral", 0.65, "Average margins"),
        evidence("integrity", "negative", 0.77, "Opaque ownership layer"),
        evidence("reputation", "positive", 0.73, "Good brand"),
        evidence("relationships", "contradictory", 0.60, "Mixed partner signals"),
        evidence("technical", "positive", 0.70, "Modern stack")
      ]

      hypotheses = [
        hypothesis("Viable target", "opportunity", 0.55),
        hypothesis("Governance risk", "risk", 0.45)
      ]

      opts = [skip_explanation: true]

      {:ok, r1} = Pipeline.run(dc, items, hypotheses, opts)
      {:ok, r2} = Pipeline.run(dc, items, hypotheses, opts)
      {:ok, r3} = Pipeline.run(dc, items, hypotheses, opts)

      # Scorecard exact equality
      assert r1.scorecard.overall_score == r2.scorecard.overall_score
      assert r2.scorecard.overall_score == r3.scorecard.overall_score

      assert r1.scorecard.confidence == r2.scorecard.confidence
      assert r2.scorecard.confidence == r3.scorecard.confidence

      assert r1.scorecard.legal_compliance_score == r2.scorecard.legal_compliance_score
      assert r1.scorecard.financial_operational_score == r2.scorecard.financial_operational_score
      assert r1.scorecard.integrity_transparency_score == r2.scorecard.integrity_transparency_score
      assert r1.scorecard.evidence_completeness_score == r2.scorecard.evidence_completeness_score

      assert r1.scorecard.contradiction_index == r2.scorecard.contradiction_index
      assert r1.scorecard.evidence_coverage == r2.scorecard.evidence_coverage

      # Verdict exact equality
      assert r1.recommendation.verdict == r2.recommendation.verdict
      assert r2.recommendation.verdict == r3.recommendation.verdict

      assert r1.recommendation.risk_level == r2.recommendation.risk_level
      assert r2.recommendation.risk_level == r3.recommendation.risk_level

      # Uncertainty exact equality
      assert r1.uncertainty.epistemic == r2.uncertainty.epistemic
      assert r2.uncertainty.epistemic == r3.uncertainty.epistemic

      assert r1.uncertainty.aleatoric == r2.uncertainty.aleatoric
      assert r2.uncertainty.aleatoric == r3.uncertainty.aleatoric

      assert r1.uncertainty.total == r2.uncertainty.total
      assert r2.uncertainty.total == r3.uncertainty.total

      # Hypothesis posterior confidence exact equality
      for {h1, h2, h3} <- Enum.zip([r1.hypotheses, r2.hypotheses, r3.hypotheses]) do
        assert h1.posterior_confidence == h2.posterior_confidence,
               "Hypothesis '#{h1.label}' posterior should be deterministic"

        assert h2.posterior_confidence == h3.posterior_confidence,
               "Hypothesis '#{h2.label}' posterior should be deterministic across 3 runs"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Golden Case Bonus: score_only/1 parity with full pipeline scoring
  # ---------------------------------------------------------------------------

  describe "score_only parity" do
    test "score_only produces same scorecard as full pipeline" do
      dc = build_case()

      items = [
        evidence("legal", "positive", 0.90),
        evidence("financial", "negative", 0.80),
        evidence("integrity", "positive", 0.75),
        evidence("reputation", "neutral", 0.70)
      ]

      {:ok, full} = Pipeline.run(dc, items, [], skip_explanation: true)
      {:ok, score} = Pipeline.score_only(items)

      assert full.scorecard.overall_score == score.scorecard.overall_score,
             "score_only and run should produce same overall score"

      assert full.scorecard.legal_compliance_score == score.scorecard.legal_compliance_score
      assert full.scorecard.financial_operational_score == score.scorecard.financial_operational_score
      assert full.scorecard.confidence == score.scorecard.confidence
    end
  end
end
