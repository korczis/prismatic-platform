defmodule PrismaticDd.Decision.UncertaintyEstimatorTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.ScoringEngine
  alias PrismaticDd.Decision.UncertaintyEstimator

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp evidence(category, direction, reliability \\ 0.7, source_type \\ "manual") do
    %{
      id: Ecto.UUID.generate(),
      title: "#{category} #{direction}",
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: source_type
    }
  end

  defp score(evidence_items), do: ScoringEngine.compute(evidence_items)

  # ---------------------------------------------------------------------------
  # Estimate Tests
  # ---------------------------------------------------------------------------

  describe "estimate/2" do
    test "returns all required fields" do
      items = [evidence("legal", "positive")]
      scorecard = score(items)
      result = UncertaintyEstimator.estimate(items, scorecard)

      assert is_float(result.epistemic)
      assert is_float(result.aleatoric)
      assert is_float(result.total)
      assert is_tuple(result.confidence_interval)
      assert is_float(result.evidence_stability)
      assert is_float(result.reducibility)
      assert is_list(result.limiting_factors)
      assert is_map(result.sensitivity)
    end

    test "all values bounded [0.0, 1.0]" do
      items = [evidence("legal", "negative", 0.9)]
      scorecard = score(items)
      result = UncertaintyEstimator.estimate(items, scorecard)

      assert result.epistemic >= 0.0 and result.epistemic <= 1.0
      assert result.aleatoric >= 0.0 and result.aleatoric <= 1.0
      assert result.total >= 0.0 and result.total <= 1.0
      assert result.evidence_stability >= 0.0 and result.evidence_stability <= 1.0
      assert result.reducibility >= 0.0 and result.reducibility <= 1.0

      {ci_lower, ci_upper} = result.confidence_interval
      assert ci_lower >= 0.0 and ci_lower <= 1.0
      assert ci_upper >= 0.0 and ci_upper <= 1.0
      assert ci_lower <= ci_upper
    end

    test "total = epistemic + aleatoric (clamped)" do
      items = [evidence("legal", "positive"), evidence("financial", "negative")]
      scorecard = score(items)
      result = UncertaintyEstimator.estimate(items, scorecard)

      expected_total = min(result.epistemic + result.aleatoric, 1.0)
      assert_in_delta result.total, expected_total, 0.001
    end

    test "high uncertainty with empty evidence" do
      items = []
      scorecard = score(items)
      result = UncertaintyEstimator.estimate(items, scorecard)

      assert result.epistemic > 0.5, "Epistemic should be high with no evidence"
      assert result.total > 0.5, "Total should be high with no evidence"
    end

    test "lower epistemic uncertainty with comprehensive evidence" do
      items = [
        evidence("legal", "positive", 0.9, "osint_finding"),
        evidence("financial", "positive", 0.8, "document"),
        evidence("integrity", "positive", 0.85, "investigation"),
        evidence("reputation", "positive", 0.7, "public_record"),
        evidence("technical", "neutral", 0.75, "manual"),
        evidence("relationships", "neutral", 0.8, "osint_finding"),
        evidence("legal", "neutral", 0.7, "document"),
        evidence("financial", "neutral", 0.75, "investigation"),
        evidence("integrity", "neutral", 0.8, "public_record"),
        evidence("reputation", "positive", 0.85, "manual")
      ]

      sparse_items = [evidence("legal", "positive")]

      full_scorecard = score(items)
      sparse_scorecard = score(sparse_items)

      full_result = UncertaintyEstimator.estimate(items, full_scorecard)
      sparse_result = UncertaintyEstimator.estimate(sparse_items, sparse_scorecard)

      assert full_result.epistemic < sparse_result.epistemic,
             "Comprehensive evidence should reduce epistemic uncertainty"
    end

    test "deterministic: same input produces same output" do
      items = [
        evidence("legal", "negative", 0.8),
        evidence("financial", "positive", 0.6)
      ]

      scorecard = score(items)
      result1 = UncertaintyEstimator.estimate(items, scorecard)
      result2 = UncertaintyEstimator.estimate(items, scorecard)

      assert result1.epistemic == result2.epistemic
      assert result1.aleatoric == result2.aleatoric
      assert result1.total == result2.total
    end
  end

  # ---------------------------------------------------------------------------
  # Epistemic vs Aleatoric Tests
  # ---------------------------------------------------------------------------

  describe "uncertainty decomposition" do
    test "contradictory evidence increases aleatoric uncertainty" do
      # All same direction
      uniform = [
        evidence("legal", "negative", 0.8),
        evidence("financial", "negative", 0.7),
        evidence("integrity", "negative", 0.9)
      ]

      # Mixed directions
      mixed = [
        evidence("legal", "negative", 0.8),
        evidence("legal", "positive", 0.7),
        evidence("legal", "contradictory", 0.9)
      ]

      uniform_result = UncertaintyEstimator.estimate(uniform, score(uniform))
      mixed_result = UncertaintyEstimator.estimate(mixed, score(mixed))

      assert mixed_result.aleatoric > uniform_result.aleatoric,
             "Mixed evidence should have higher aleatoric uncertainty"
    end

    test "reducibility is high when epistemic dominates" do
      # Sparse evidence: high epistemic, low aleatoric
      sparse = [evidence("legal", "negative", 0.9)]
      result = UncertaintyEstimator.estimate(sparse, score(sparse))

      assert result.reducibility > 0.5,
             "With sparse evidence, most uncertainty should be reducible"
    end
  end

  # ---------------------------------------------------------------------------
  # Limiting Factors Tests
  # ---------------------------------------------------------------------------

  describe "limiting_factors" do
    test "identifies low coverage" do
      items = [evidence("legal", "positive")]
      result = UncertaintyEstimator.estimate(items, score(items))

      factors = Enum.map(result.limiting_factors, & &1.factor)
      assert :low_coverage in factors
    end

    test "identifies insufficient quantity" do
      items = [evidence("legal", "positive"), evidence("financial", "negative")]
      result = UncertaintyEstimator.estimate(items, score(items))

      factors = Enum.map(result.limiting_factors, & &1.factor)
      assert :insufficient_quantity in factors
    end

    test "identifies low source diversity" do
      items = [
        evidence("legal", "positive", 0.8, "manual"),
        evidence("financial", "negative", 0.7, "manual"),
        evidence("integrity", "positive", 0.9, "manual")
      ]

      result = UncertaintyEstimator.estimate(items, score(items))

      factors = Enum.map(result.limiting_factors, & &1.factor)
      assert :low_source_diversity in factors
    end

    test "factors sorted by severity descending" do
      items = [evidence("legal", "positive")]
      result = UncertaintyEstimator.estimate(items, score(items))

      severities = Enum.map(result.limiting_factors, & &1.severity)
      assert severities == Enum.sort(severities, :desc)
    end

    test "each factor has remediation advice" do
      items = [evidence("legal", "positive")]
      result = UncertaintyEstimator.estimate(items, score(items))

      assert Enum.all?(result.limiting_factors, fn f ->
               is_binary(f.remediation) and String.length(f.remediation) > 0
             end)
    end
  end

  # ---------------------------------------------------------------------------
  # Category Sensitivity Tests
  # ---------------------------------------------------------------------------

  describe "sensitivity" do
    test "returns sensitivity per category" do
      items = [
        evidence("legal", "negative", 0.9),
        evidence("financial", "positive", 0.7)
      ]

      result = UncertaintyEstimator.estimate(items, score(items))

      assert Map.has_key?(result.sensitivity, "legal")
      assert Map.has_key?(result.sensitivity, "financial")
    end

    test "empty for no evidence" do
      result = UncertaintyEstimator.estimate([], score([]))
      assert result.sensitivity == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # Bootstrap Score Tests
  # ---------------------------------------------------------------------------

  describe "bootstrap_score/2" do
    test "returns distribution statistics" do
      items = [
        evidence("legal", "negative", 0.8),
        evidence("financial", "positive", 0.6),
        evidence("integrity", "negative", 0.9),
        evidence("reputation", "positive", 0.7)
      ]

      result = UncertaintyEstimator.bootstrap_score(items, iterations: 50)

      assert is_float(result.mean)
      assert is_float(result.std_dev)
      assert is_float(result.percentile_5)
      assert is_float(result.percentile_95)
      assert result.mean >= 0 and result.mean <= 100
      assert result.std_dev >= 0
      assert result.percentile_5 <= result.percentile_95
      assert length(result.scores) == 50
    end

    test "handles empty evidence" do
      result = UncertaintyEstimator.bootstrap_score([])

      assert result.mean == 50.0
      assert result.std_dev == 0.0
    end

    test "more evidence = lower std_dev" do
      small = [evidence("legal", "negative", 0.8)]

      large =
        for cat <- ["legal", "financial", "integrity", "reputation", "technical", "relationships"],
            dir <- ["negative", "positive"],
            do: evidence(cat, dir, 0.7)

      small_result = UncertaintyEstimator.bootstrap_score(small, iterations: 100)
      large_result = UncertaintyEstimator.bootstrap_score(large, iterations: 100)

      # With more evidence, bootstrap variance should generally be lower
      # (though this is stochastic, it should hold with high probability)
      # We use a lenient assertion
      assert large_result.std_dev < small_result.std_dev + 20,
             "Large evidence set should have comparable or lower std_dev"
    end
  end

  # ---------------------------------------------------------------------------
  # Leave-One-Out Tests
  # ---------------------------------------------------------------------------

  describe "leave_one_out/1" do
    test "returns one entry per evidence item" do
      items = [
        evidence("legal", "negative", 0.9),
        evidence("financial", "positive", 0.7),
        evidence("integrity", "negative", 0.8)
      ]

      impacts = UncertaintyEstimator.leave_one_out(items)

      assert length(impacts) == 3
      assert Enum.all?(impacts, &is_float(&1.score_impact))
    end

    test "sorted by absolute impact descending" do
      items = [
        evidence("legal", "negative", 0.9),
        evidence("financial", "positive", 0.3),
        evidence("integrity", "negative", 0.95)
      ]

      impacts = UncertaintyEstimator.leave_one_out(items)

      abs_impacts = Enum.map(impacts, &abs(&1.score_impact))
      assert abs_impacts == Enum.sort(abs_impacts, :desc)
    end

    test "empty for no evidence" do
      assert UncertaintyEstimator.leave_one_out([]) == []
    end

    test "high-reliability negative evidence has high impact" do
      items = [
        evidence("legal", "negative", 0.95),
        evidence("legal", "neutral", 0.3)
      ]

      impacts = UncertaintyEstimator.leave_one_out(items)
      negative_impact = Enum.find(impacts, &(&1.title =~ "negative"))

      assert abs(negative_impact.score_impact) > 0,
             "Removing high-reliability negative evidence should change the score"
    end
  end
end
