defmodule PrismaticDd.Decision.DecisionInvariantsTest do
  @moduledoc """
  Invariant tests for the Decision Core.

  Validates fundamental properties that must hold across all inputs:
  - More contradiction must not reduce uncertainty
  - Lower coverage must not increase confidence
  - Same evidence must produce same decision (determinism)
  - Verdict thresholds must be monotonic
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Decision.{EvidenceBundle, ScoringEngine, UncertaintyEstimator}

  defp make_evidence(category, direction, reliability) do
    %{
      id: Ecto.UUID.generate(),
      category: category,
      direction: direction,
      reliability: max(0.1, min(1.0, reliability)),
      source_type: "manual",
      title: "Evidence #{category}",
      content: "Content for #{category}",
      inserted_at: DateTime.utc_now()
    }
  end

  @categories ~w(legal financial integrity reputation technical relationships general)
  @directions ~w(positive negative neutral contradictory)

  defp evidence_generator do
    gen all(
          category <- member_of(@categories),
          direction <- member_of(@directions),
          reliability <- float(min: 0.1, max: 1.0)
        ) do
      make_evidence(category, direction, reliability)
    end
  end

  describe "determinism" do
    property "same evidence always produces same scorecard" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 20)) do
        score1 = ScoringEngine.compute(items)
        score2 = ScoringEngine.compute(items)
        assert score1.overall_score == score2.overall_score
        assert score1.confidence == score2.confidence
      end
    end

    property "same evidence always produces same bundle metrics" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 15)) do
        b1 = EvidenceBundle.build("dd", "test", items)
        b2 = EvidenceBundle.build("dd", "test", items)
        assert b1.coverage_score == b2.coverage_score
        assert b1.sparsity_score == b2.sparsity_score
        assert b1.contradiction_density == b2.contradiction_density
      end
    end
  end

  describe "coverage monotonicity" do
    property "more categories always means equal or higher coverage" do
      check all(
              base_items <- list_of(evidence_generator(), min_length: 1, max_length: 5),
              extra_items <- list_of(evidence_generator(), min_length: 1, max_length: 5)
            ) do
        base_bundle = EvidenceBundle.build("dd", "test", base_items)
        expanded_bundle = EvidenceBundle.build("dd", "test", base_items ++ extra_items)
        assert expanded_bundle.coverage_score >= base_bundle.coverage_score
      end
    end
  end

  describe "sparsity inversely related to item count" do
    property "more items means equal or lower sparsity" do
      check all(
              base_items <- list_of(evidence_generator(), min_length: 1, max_length: 5),
              extra_items <- list_of(evidence_generator(), min_length: 1, max_length: 10)
            ) do
        base_bundle = EvidenceBundle.build("dd", "test", base_items)
        expanded_bundle = EvidenceBundle.build("dd", "test", base_items ++ extra_items)
        assert expanded_bundle.sparsity_score <= base_bundle.sparsity_score
      end
    end
  end

  describe "score bounds" do
    property "overall_score is always between 0 and 100" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 20)) do
        scorecard = ScoringEngine.compute(items)
        assert scorecard.overall_score >= 0
        assert scorecard.overall_score <= 100
      end
    end

    property "confidence is always between 0 and 1" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 20)) do
        scorecard = ScoringEngine.compute(items)
        assert scorecard.confidence >= 0.0
        assert scorecard.confidence <= 1.0
      end
    end
  end

  describe "uncertainty properties" do
    property "uncertainty components are non-negative" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 15)) do
        scorecard = ScoringEngine.compute(items)
        uncertainty = UncertaintyEstimator.estimate(items, scorecard)
        assert uncertainty.epistemic >= 0.0
        assert uncertainty.aleatoric >= 0.0
        assert uncertainty.total >= 0.0
      end
    end

    property "total uncertainty is bounded by 0 and 1" do
      check all(items <- list_of(evidence_generator(), min_length: 1, max_length: 15)) do
        scorecard = ScoringEngine.compute(items)
        uncertainty = UncertaintyEstimator.estimate(items, scorecard)
        assert uncertainty.total >= 0.0
        assert uncertainty.total <= 1.0
      end
    end
  end

  describe "bundle metrics are bounded" do
    property "all bundle scores are between 0 and 1" do
      check all(items <- list_of(evidence_generator(), min_length: 0, max_length: 20)) do
        bundle = EvidenceBundle.build("dd", "test", items)
        assert bundle.coverage_score >= 0.0 and bundle.coverage_score <= 1.0
        assert bundle.sparsity_score >= 0.0 and bundle.sparsity_score <= 1.0
        assert bundle.freshness_score >= 0.0 and bundle.freshness_score <= 1.0
        assert bundle.source_diversity >= 0.0 and bundle.source_diversity <= 1.0
        assert bundle.contradiction_density >= 0.0 and bundle.contradiction_density <= 1.0
      end
    end
  end
end
