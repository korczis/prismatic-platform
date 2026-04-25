defmodule PrismaticDd.Decision.ScoringEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.ScoringEngine

  describe "compute/2" do
    test "returns base scores with no evidence" do
      result = ScoringEngine.compute([])

      assert result.legal_compliance_score == 50
      assert result.financial_operational_score == 50
      assert result.integrity_transparency_score == 50
      assert result.evidence_completeness_score == 100
      assert result.confidence == 0.1
      assert result.evidence_coverage == 0.0
      assert result.engine_version == "1.0.0"
      assert is_binary(result.scoring_hash)
    end

    test "negative evidence increases dimension scores" do
      evidence = [
        %{category: "legal", direction: "negative", reliability: 0.8, title: "Lawsuit found"},
        %{category: "legal", direction: "negative", reliability: 0.7, title: "Regulatory penalty"}
      ]

      result = ScoringEngine.compute(evidence)

      assert result.legal_compliance_score > 50
      assert result.overall_score > 0
    end

    test "positive evidence decreases dimension scores" do
      evidence = [
        %{category: "financial", direction: "positive", reliability: 0.9, title: "Clean audit"},
        %{category: "financial", direction: "positive", reliability: 0.8, title: "Strong revenue growth"}
      ]

      result = ScoringEngine.compute(evidence)

      assert result.financial_operational_score < 50
    end

    test "evidence coverage improves with more categories" do
      single_cat = [
        %{category: "legal", direction: "neutral", reliability: 0.5, title: "Legal info"}
      ]

      multi_cat = [
        %{category: "legal", direction: "neutral", reliability: 0.5, title: "Legal info"},
        %{category: "financial", direction: "neutral", reliability: 0.5, title: "Financial info"},
        %{category: "integrity", direction: "neutral", reliability: 0.5, title: "Integrity info"},
        %{category: "reputation", direction: "neutral", reliability: 0.5, title: "Reputation info"}
      ]

      single_result = ScoringEngine.compute(single_cat)
      multi_result = ScoringEngine.compute(multi_cat)

      assert multi_result.evidence_coverage > single_result.evidence_coverage
      assert multi_result.evidence_completeness_score < single_result.evidence_completeness_score
    end

    test "contradictions increase contradiction index" do
      evidence = [
        %{category: "legal", direction: "positive", reliability: 0.8, title: "Clean record"},
        %{category: "legal", direction: "negative", reliability: 0.7, title: "Pending lawsuit"},
        %{category: "legal", direction: "contradictory", reliability: 0.6, title: "Conflicting info"}
      ]

      result = ScoringEngine.compute(evidence)

      assert result.contradiction_index > 0.0
      assert result.contradictions != []
    end

    test "missing evidence is tracked" do
      evidence = [
        %{category: "legal", direction: "neutral", reliability: 0.5, title: "Legal info"}
      ]

      result = ScoringEngine.compute(evidence)

      assert "financial" in result.missing_evidence
      assert "integrity" in result.missing_evidence
      assert "reputation" in result.missing_evidence
    end

    test "top drivers are extracted from negative evidence" do
      evidence = [
        %{category: "legal", direction: "negative", reliability: 0.9, title: "Major lawsuit"},
        %{category: "financial", direction: "negative", reliability: 0.8, title: "Revenue decline"},
        %{category: "integrity", direction: "positive", reliability: 0.7, title: "Good governance"}
      ]

      result = ScoringEngine.compute(evidence)

      assert length(result.top_drivers) == 2
      assert hd(result.top_drivers)["reliability"] == 0.9
    end

    test "custom weights affect overall score" do
      evidence = [
        %{category: "legal", direction: "negative", reliability: 0.9, title: "Legal risk"}
      ]

      heavy_legal =
        ScoringEngine.compute(evidence,
          legal_weight: 0.7,
          financial_weight: 0.1,
          integrity_weight: 0.1,
          evidence_weight: 0.1
        )

      light_legal =
        ScoringEngine.compute(evidence,
          legal_weight: 0.1,
          financial_weight: 0.3,
          integrity_weight: 0.3,
          evidence_weight: 0.3
        )

      assert heavy_legal.overall_score > light_legal.overall_score
    end

    test "dimension details include per-dimension breakdown" do
      evidence = [
        %{category: "legal", direction: "negative", reliability: 0.8, title: "Lawsuit"},
        %{category: "legal", direction: "positive", reliability: 0.6, title: "Good compliance"}
      ]

      result = ScoringEngine.compute(evidence)

      legal_detail = result.dimension_details["legal"]
      assert legal_detail["name"] == "Legal/Compliance"
      assert legal_detail["evidence_count"] == 2
      assert legal_detail["negative_count"] == 1
      assert legal_detail["positive_count"] == 1
    end
  end

  describe "compute_dimension_score/1" do
    test "returns base score for empty list" do
      assert ScoringEngine.compute_dimension_score([]) == 50
    end

    test "high reliability negative evidence has more impact" do
      low_rel = [%{direction: "negative", reliability: 0.3}]
      high_rel = [%{direction: "negative", reliability: 0.9}]

      low_score = ScoringEngine.compute_dimension_score(low_rel)
      high_score = ScoringEngine.compute_dimension_score(high_rel)

      assert high_score > low_score
    end

    test "scores are clamped between 0 and 100" do
      many_positive = Enum.map(1..20, fn _ -> %{direction: "positive", reliability: 1.0} end)
      many_negative = Enum.map(1..20, fn _ -> %{direction: "negative", reliability: 1.0} end)

      assert ScoringEngine.compute_dimension_score(many_positive) >= 0
      assert ScoringEngine.compute_dimension_score(many_negative) <= 100
    end
  end

  describe "compute_epistemic_metrics/1" do
    test "returns low confidence with no evidence" do
      {confidence, contradiction, coverage} = ScoringEngine.compute_epistemic_metrics([])
      assert confidence == 0.1
      assert contradiction == 0.0
      assert coverage == 0.0
    end

    test "more evidence increases confidence" do
      few = [%{category: "legal", direction: "neutral", reliability: 0.5}]

      many =
        Enum.map(1..10, fn i ->
          %{
            category:
              Enum.at(["legal", "financial", "integrity", "reputation", "technical", "relationships"], rem(i, 6)),
            direction: "neutral",
            reliability: 0.7
          }
        end)

      {few_conf, _, _} = ScoringEngine.compute_epistemic_metrics(few)
      {many_conf, _, _} = ScoringEngine.compute_epistemic_metrics(many)

      assert many_conf > few_conf
    end
  end
end
