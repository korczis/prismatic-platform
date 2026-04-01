defmodule PrismaticDd.Decision.ScoringInvariantsTest do
  @moduledoc """
  Property-like invariant tests for the scoring and uncertainty engines.

  These tests verify structural invariants that must hold for ALL possible
  evidence inputs, not just specific test cases. Uses randomized evidence
  generation to explore the input space.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.ScoringEngine
  alias PrismaticDd.Decision.UncertaintyEstimator

  @categories ["legal", "financial", "integrity", "reputation", "technical", "relationships", "general"]
  @directions ["positive", "negative", "neutral", "contradictory"]
  @source_types ["manual", "osint_finding", "investigation", "document", "public_record"]

  # ---------------------------------------------------------------------------
  # Randomized Evidence Generator
  # ---------------------------------------------------------------------------

  defp random_evidence(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "item_#{i}",
        title: "Random evidence #{i}",
        category: Enum.random(@categories),
        direction: Enum.random(@directions),
        reliability: :rand.uniform() * 0.8 + 0.1,
        source_type: Enum.random(@source_types)
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # Scoring Invariants
  # ---------------------------------------------------------------------------

  describe "scoring invariants (randomized)" do
    test "overall score always in [0, 100]" do
      for _trial <- 1..50 do
        count = :rand.uniform(20)
        evidence = random_evidence(count)
        scorecard = ScoringEngine.compute(evidence)

        assert scorecard.overall_score >= 0,
               "Score #{scorecard.overall_score} below 0 with #{count} items"

        assert scorecard.overall_score <= 100,
               "Score #{scorecard.overall_score} above 100 with #{count} items"
      end
    end

    test "confidence always in [0.0, 1.0]" do
      for _trial <- 1..50 do
        evidence = random_evidence(:rand.uniform(15))
        scorecard = ScoringEngine.compute(evidence)

        assert scorecard.confidence >= 0.0 and scorecard.confidence <= 1.0,
               "Confidence #{scorecard.confidence} out of bounds"
      end
    end

    test "contradiction index always in [0.0, 1.0]" do
      for _trial <- 1..50 do
        evidence = random_evidence(:rand.uniform(15))
        scorecard = ScoringEngine.compute(evidence)

        assert scorecard.contradiction_index >= 0.0 and scorecard.contradiction_index <= 1.0,
               "Contradiction #{scorecard.contradiction_index} out of bounds"
      end
    end

    test "evidence coverage always in [0.0, 1.0]" do
      for _trial <- 1..50 do
        evidence = random_evidence(:rand.uniform(15))
        scorecard = ScoringEngine.compute(evidence)

        assert scorecard.evidence_coverage >= 0.0 and scorecard.evidence_coverage <= 1.0,
               "Coverage #{scorecard.evidence_coverage} out of bounds"
      end
    end

    test "dimension scores always in [0, 100]" do
      for _trial <- 1..50 do
        evidence = random_evidence(:rand.uniform(15))
        scorecard = ScoringEngine.compute(evidence)

        for {field, _} <- [
              {:legal_compliance_score, "legal"},
              {:financial_operational_score, "financial"},
              {:integrity_transparency_score, "integrity"},
              {:evidence_completeness_score, "evidence"}
            ] do
          val = Map.get(scorecard, field, 0)
          assert val >= 0 and val <= 100, "#{field} = #{val} out of [0, 100]"
        end
      end
    end

    test "determinism: same evidence always produces same score" do
      for _trial <- 1..20 do
        evidence = random_evidence(:rand.uniform(10) + 1)
        s1 = ScoringEngine.compute(evidence)
        s2 = ScoringEngine.compute(evidence)

        assert s1.overall_score == s2.overall_score
        assert s1.confidence == s2.confidence
        assert s1.contradiction_index == s2.contradiction_index
      end
    end

    test "empty evidence returns base score of 50 per dimension" do
      scorecard = ScoringEngine.compute([])

      assert scorecard.legal_compliance_score == 50
      assert scorecard.financial_operational_score == 50
      assert scorecard.integrity_transparency_score == 50
      assert scorecard.confidence == 0.1
    end

    test "all-positive evidence produces lower score than all-negative" do
      for _trial <- 1..20 do
        count = :rand.uniform(5) + 2
        categories = Enum.take(@categories, count)

        positive = Enum.map(categories, fn cat ->
          %{category: cat, direction: "positive", reliability: 0.7}
        end)

        negative = Enum.map(categories, fn cat ->
          %{category: cat, direction: "negative", reliability: 0.7}
        end)

        pos_score = ScoringEngine.compute(positive).overall_score
        neg_score = ScoringEngine.compute(negative).overall_score

        assert pos_score <= neg_score,
               "Positive evidence (#{pos_score}) should score <= negative (#{neg_score})"
      end
    end

    test "more categories covered = higher evidence coverage" do
      one_cat = [%{category: "legal", direction: "positive", reliability: 0.7}]

      three_cats = [
        %{category: "legal", direction: "positive", reliability: 0.7},
        %{category: "financial", direction: "positive", reliability: 0.7},
        %{category: "integrity", direction: "positive", reliability: 0.7}
      ]

      assert ScoringEngine.compute(one_cat).evidence_coverage <
               ScoringEngine.compute(three_cats).evidence_coverage
    end
  end

  # ---------------------------------------------------------------------------
  # Uncertainty Invariants
  # ---------------------------------------------------------------------------

  describe "uncertainty invariants (randomized)" do
    test "all uncertainty values in [0.0, 1.0]" do
      for _trial <- 1..50 do
        evidence = random_evidence(:rand.uniform(15))
        scorecard = ScoringEngine.compute(evidence)
        result = UncertaintyEstimator.estimate(evidence, scorecard)

        assert result.epistemic >= 0.0 and result.epistemic <= 1.0,
               "Epistemic #{result.epistemic} out of bounds"

        assert result.aleatoric >= 0.0 and result.aleatoric <= 1.0,
               "Aleatoric #{result.aleatoric} out of bounds"

        assert result.total >= 0.0 and result.total <= 1.0,
               "Total #{result.total} out of bounds"

        assert result.reducibility >= 0.0 and result.reducibility <= 1.0,
               "Reducibility #{result.reducibility} out of bounds"

        {ci_lo, ci_hi} = result.confidence_interval
        assert ci_lo >= 0.0 and ci_lo <= 1.0
        assert ci_hi >= 0.0 and ci_hi <= 1.0
        assert ci_lo <= ci_hi, "CI lower #{ci_lo} > upper #{ci_hi}"
      end
    end

    test "total uncertainty = epistemic + aleatoric (clamped to 1.0)" do
      for _trial <- 1..30 do
        evidence = random_evidence(:rand.uniform(10))
        scorecard = ScoringEngine.compute(evidence)
        result = UncertaintyEstimator.estimate(evidence, scorecard)

        expected = min(result.epistemic + result.aleatoric, 1.0)
        assert_in_delta result.total, expected, 0.001,
               "Total #{result.total} != epistemic #{result.epistemic} + aleatoric #{result.aleatoric}"
      end
    end

    test "uncertainty deterministic" do
      for _trial <- 1..20 do
        evidence = random_evidence(:rand.uniform(10) + 1)
        scorecard = ScoringEngine.compute(evidence)
        r1 = UncertaintyEstimator.estimate(evidence, scorecard)
        r2 = UncertaintyEstimator.estimate(evidence, scorecard)

        assert r1.epistemic == r2.epistemic
        assert r1.aleatoric == r2.aleatoric
        assert r1.total == r2.total
      end
    end

    test "zero evidence = maximum epistemic uncertainty" do
      scorecard = ScoringEngine.compute([])
      result = UncertaintyEstimator.estimate([], scorecard)

      assert result.epistemic > 0.5,
             "No evidence should produce high epistemic uncertainty, got #{result.epistemic}"
    end

    test "leave-one-out always returns correct count" do
      for _trial <- 1..20 do
        count = :rand.uniform(8) + 1
        evidence = random_evidence(count)
        impacts = UncertaintyEstimator.leave_one_out(evidence)

        assert length(impacts) == count,
               "Expected #{count} impacts, got #{length(impacts)}"
      end
    end

    test "bootstrap score mean always in [0, 100]" do
      for _trial <- 1..10 do
        evidence = random_evidence(:rand.uniform(8) + 1)
        result = UncertaintyEstimator.bootstrap_score(evidence, iterations: 30)

        assert result.mean >= 0 and result.mean <= 100,
               "Bootstrap mean #{result.mean} out of [0, 100]"
      end
    end
  end
end
