defmodule PrismaticDd.Core.ScorerTest do
  @moduledoc false

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Core.Scorer

  describe "evaluate/3" do
    test "returns all required fields" do
      hypothesis = %{
        claim: "Test claim",
        supporting_signals: ["signal1"],
        contradictory_signals: [],
        assumptions: ["assumption1"]
      }

      input = %{structured_data: %{"key" => "val"}, constraints: %{}}

      result = Scorer.evaluate(hypothesis, input)

      assert is_float(result.confidence_score)
      assert is_float(result.uncertainty_score)
      assert is_float(result.risk_score)
      assert is_list(result.missing_data)
      assert is_list(result.risk_factors)
      assert is_binary(result.evaluator_version)
      assert is_map(result.evaluation_trace)
    end

    test "scores are bounded between 0.0 and 1.0" do
      hypothesis = %{
        claim: "Test",
        supporting_signals: List.duplicate("s", 20),
        contradictory_signals: List.duplicate("c", 20),
        assumptions: List.duplicate("a", 20)
      }

      input = %{structured_data: %{}, constraints: %{}}

      result = Scorer.evaluate(hypothesis, input)

      assert result.confidence_score >= 0.0 and result.confidence_score <= 1.0
      assert result.uncertainty_score >= 0.0 and result.uncertainty_score <= 1.0
      assert result.risk_score >= 0.0 and result.risk_score <= 1.0
    end

    test "more supporting signals increases confidence" do
      input = %{structured_data: %{"a" => 1, "b" => 2, "c" => 3}, constraints: %{}}

      low =
        Scorer.evaluate(
          %{supporting_signals: [], contradictory_signals: [], assumptions: []},
          input
        )

      high =
        Scorer.evaluate(
          %{supporting_signals: ["a", "b", "c", "d"], contradictory_signals: [], assumptions: []},
          input
        )

      assert high.confidence_score > low.confidence_score
    end

    test "contradictory signals reduce confidence" do
      input = %{structured_data: %{"a" => 1}, constraints: %{}}

      no_contra =
        Scorer.evaluate(
          %{supporting_signals: ["a"], contradictory_signals: [], assumptions: []},
          input
        )

      with_contra =
        Scorer.evaluate(
          %{supporting_signals: ["a"], contradictory_signals: ["b", "c"], assumptions: []},
          input
        )

      assert with_contra.confidence_score < no_contra.confidence_score
    end

    test "missing data increases uncertainty" do
      hypothesis = %{supporting_signals: ["a"], contradictory_signals: [], assumptions: ["x"]}

      with_data = Scorer.evaluate(hypothesis, %{structured_data: %{"a" => 1, "b" => 2, "c" => 3}, constraints: %{}})
      without_data = Scorer.evaluate(hypothesis, %{structured_data: %{}, constraints: %{}})

      assert without_data.uncertainty_score > with_data.uncertainty_score
    end

    test "is deterministic" do
      hypothesis = %{
        supporting_signals: ["a", "b"],
        contradictory_signals: ["c"],
        assumptions: ["x", "y"]
      }

      input = %{structured_data: %{"key" => "value"}, constraints: %{"budget" => "limited"}}

      result1 = Scorer.evaluate(hypothesis, input)
      result2 = Scorer.evaluate(hypothesis, input)

      assert result1 == result2
    end

    test "calibration adjustment affects confidence" do
      hypothesis = %{supporting_signals: ["a"], contradictory_signals: [], assumptions: []}
      input = %{structured_data: %{"x" => 1}, constraints: %{}}

      base = Scorer.evaluate(hypothesis, input)
      adjusted = Scorer.evaluate(hypothesis, input, calibration_adjustment: 0.1)

      assert adjusted.confidence_score > base.confidence_score
    end

    test "evaluation trace contains scoring breakdown" do
      hypothesis = %{
        supporting_signals: ["a"],
        contradictory_signals: ["b"],
        assumptions: ["x"]
      }

      input = %{structured_data: %{"k" => "v"}, constraints: %{}}

      result = Scorer.evaluate(hypothesis, input)
      trace = result.evaluation_trace

      assert Map.has_key?(trace, "support_count")
      assert Map.has_key?(trace, "contradiction_count")
      assert Map.has_key?(trace, "base_support")
      assert Map.has_key?(trace, "contradiction_penalty")
      assert Map.has_key?(trace, "calibration_adjustment")
      assert trace["profile"] == "default"
    end

    test "uses specified weight profile" do
      hypothesis = %{
        supporting_signals: ["a", "b", "c"],
        contradictory_signals: [],
        assumptions: []
      }

      input = %{structured_data: %{"k" => 1, "j" => 2, "l" => 3}, constraints: %{}}

      default_result = Scorer.evaluate(hypothesis, input, profile: "default")
      finance_result = Scorer.evaluate(hypothesis, input, profile: "finance")

      assert default_result.evaluation_trace["profile"] == "default"
      assert finance_result.evaluation_trace["profile"] == "finance"
      # Finance profile has different base_support (0.35 vs 0.4)
      assert default_result.confidence_score != finance_result.confidence_score
    end

    test "falls back to default profile for unknown profile name" do
      hypothesis = %{supporting_signals: ["a"], contradictory_signals: [], assumptions: []}
      input = %{structured_data: %{"k" => 1}, constraints: %{}}

      default_result = Scorer.evaluate(hypothesis, input)
      unknown_result = Scorer.evaluate(hypothesis, input, profile: "nonexistent")

      assert default_result.confidence_score == unknown_result.confidence_score
    end
  end

  describe "decision_score/3" do
    test "computes correct formula" do
      # decision_score = confidence - risk*0.4 - uncertainty*0.3
      score = Scorer.decision_score(0.8, 0.3, 0.2)
      expected = 0.8 - 0.3 * 0.4 - 0.2 * 0.3

      assert_in_delta score, expected, 0.001
    end

    test "high risk hypothesis scores lower than low risk" do
      high_risk = Scorer.decision_score(0.8, 0.9, 0.2)
      low_risk = Scorer.decision_score(0.8, 0.1, 0.2)

      assert low_risk > high_risk
    end

    test "result is bounded 0.0-1.0" do
      assert Scorer.decision_score(0.0, 1.0, 1.0) >= 0.0
      assert Scorer.decision_score(1.0, 0.0, 0.0) <= 1.0
    end
  end

  describe "decision_score/4" do
    test "finance profile penalizes risk more heavily" do
      default_score = Scorer.decision_score(0.8, 0.5, 0.2, profile: "default")
      finance_score = Scorer.decision_score(0.8, 0.5, 0.2, profile: "finance")

      assert finance_score < default_score
    end

    test "unknown profile falls back to default" do
      default_score = Scorer.decision_score(0.8, 0.3, 0.2)
      unknown_score = Scorer.decision_score(0.8, 0.3, 0.2, profile: "nonexistent")

      assert default_score == unknown_score
    end
  end

  describe "list_profiles/0" do
    test "returns all profile names" do
      profiles = Scorer.list_profiles()

      assert "default" in profiles
      assert "finance" in profiles
      assert "hiring" in profiles
      assert "technical" in profiles
      assert "investment" in profiles
    end
  end

  describe "get_profile/1" do
    test "returns profile for known name" do
      assert {:ok, profile} = Scorer.get_profile("default")
      assert profile.risk_penalty == 0.4
      assert profile.uncertainty_penalty == 0.3
      assert profile.base_support == 0.4
      assert profile.support_increment == 0.1
    end

    test "returns error for unknown name" do
      assert {:error, :unknown_profile} = Scorer.get_profile("nonexistent")
    end
  end

  describe "analyze_decision_stability/2" do
    test "high score is very stable" do
      result = Scorer.analyze_decision_stability(0.9)

      assert result.stability_level == :very_stable
      assert result.margin > 0.3
      assert result.flip_probability < 0.01
    end

    test "score near threshold is unstable" do
      result = Scorer.analyze_decision_stability(0.52)

      assert result.stability_level == :unstable
      assert_in_delta result.margin, 0.02, 0.001
    end

    test "score below threshold has negative margin" do
      result = Scorer.analyze_decision_stability(0.3)

      assert result.margin < 0.0
      assert result.flip_probability > 0.9
    end

    test "custom threshold changes stability" do
      # 0.8 is very stable with threshold 0.5, but marginal with threshold 0.7
      high_threshold = Scorer.analyze_decision_stability(0.72, threshold: 0.7)
      assert high_threshold.stability_level == :unstable
    end

    test "zero noise_std returns binary flip probability" do
      above = Scorer.analyze_decision_stability(0.6, noise_std: 0.0)
      assert above.flip_probability == 0.0

      below = Scorer.analyze_decision_stability(0.4, noise_std: 0.0)
      assert below.flip_probability == 1.0
    end

    test "returns all expected keys" do
      result = Scorer.analyze_decision_stability(0.7)

      assert Map.has_key?(result, :margin)
      assert Map.has_key?(result, :flip_probability)
      assert Map.has_key?(result, :stability_level)
      assert Map.has_key?(result, :threshold)
      assert Map.has_key?(result, :noise_std)
    end
  end

  describe "fingerprint/2" do
    test "same input produces same fingerprint" do
      input = %{
        title: "Test",
        problem_statement: "Test problem",
        structured_data: %{},
        constraints: %{},
        source_type: "manual"
      }

      assert Scorer.fingerprint(input) == Scorer.fingerprint(input)
    end

    test "different inputs produce different fingerprints" do
      input1 = %{title: "A", problem_statement: "X", structured_data: %{}, constraints: %{}, source_type: "manual"}
      input2 = %{title: "B", problem_statement: "Y", structured_data: %{}, constraints: %{}, source_type: "manual"}

      assert Scorer.fingerprint(input1) != Scorer.fingerprint(input2)
    end

    test "fingerprint is a hex string" do
      input = %{title: "Test", problem_statement: "P", structured_data: %{}, constraints: %{}, source_type: "api"}
      fp = Scorer.fingerprint(input)

      assert is_binary(fp)
      assert String.match?(fp, ~r/^[0-9a-f]{64}$/)
    end

    test "different profiles produce different fingerprints" do
      input = %{title: "Test", problem_statement: "P", structured_data: %{}, constraints: %{}, source_type: "api"}

      fp_default = Scorer.fingerprint(input, profile: "default")
      fp_finance = Scorer.fingerprint(input, profile: "finance")

      assert fp_default != fp_finance
    end
  end

  describe "evaluate/3 edge cases" do
    test "with nil values in hypothesis fields" do
      hypothesis = %{
        supporting_signals: nil,
        contradicting_signals: nil,
        assumptions: nil
      }

      input = %{structured_data: %{"k" => 1}, constraints: %{}}
      result = Scorer.evaluate(hypothesis, input)

      # nil fields fall back to [] via `|| []` guard
      assert result.confidence_score >= 0.0 and result.confidence_score <= 1.0
      assert result.uncertainty_score >= 0.0 and result.uncertainty_score <= 1.0
      assert result.risk_score >= 0.0 and result.risk_score <= 1.0
      assert result.evaluation_trace["support_count"] == 0
      assert result.evaluation_trace["contradiction_count"] == 0
      assert result.evaluation_trace["assumption_count"] == 0
    end

    test "with empty hypothesis map" do
      hypothesis = %{}
      input = %{structured_data: %{"k" => 1}, constraints: %{}}
      result = Scorer.evaluate(hypothesis, input)

      # All signal lists default to [] when keys are missing
      assert result.confidence_score >= 0.0 and result.confidence_score <= 1.0
      assert result.uncertainty_score >= 0.0 and result.uncertainty_score <= 1.0
      assert result.risk_score >= 0.0 and result.risk_score <= 1.0
      assert result.evaluation_trace["support_count"] == 0
      assert result.evaluation_trace["contradiction_count"] == 0
      assert result.evaluation_trace["assumption_count"] == 0
    end

    test "with negative calibration_adjustment clamps confidence to >= 0" do
      hypothesis = %{supporting_signals: [], contradictory_signals: [], assumptions: []}
      input = %{structured_data: %{}, constraints: %{}}

      result = Scorer.evaluate(hypothesis, input, calibration_adjustment: -0.5)

      # base_support 0.4, missing_data_penalty 0.15, calibration -0.5
      # raw_confidence = 0.4 - 0.15 - 0.5 = -0.25, clamped to 0.0
      assert result.confidence_score >= 0.0
      assert result.confidence_score == 0.0
    end

    test "with very large calibration_adjustment clamps confidence to <= 1.0" do
      hypothesis = %{
        supporting_signals: List.duplicate("s", 10),
        contradictory_signals: [],
        assumptions: []
      }

      input = %{structured_data: %{"a" => 1, "b" => 2, "c" => 3}, constraints: %{}}

      result = Scorer.evaluate(hypothesis, input, calibration_adjustment: 100.0)

      assert result.confidence_score <= 1.0
      assert result.confidence_score == 1.0
    end

    test "with contradictions > supports, risk is elevated" do
      input = %{structured_data: %{"k" => 1}, constraints: %{}}

      few_contra =
        Scorer.evaluate(
          %{supporting_signals: ["a", "b", "c"], contradictory_signals: ["x"], assumptions: []},
          input
        )

      many_contra =
        Scorer.evaluate(
          %{supporting_signals: ["a"], contradictory_signals: ["x", "y", "z", "w"], assumptions: []},
          input
        )

      # When contradictions > supports, base_risk jumps from 0.3 to 0.6
      assert many_contra.risk_score > few_contra.risk_score
      assert many_contra.evaluation_trace["base_risk"] == 0.6
      assert few_contra.evaluation_trace["base_risk"] == 0.3
    end

    test "with atom profile name falls back to default" do
      hypothesis = %{supporting_signals: ["a"], contradictory_signals: [], assumptions: []}
      input = %{structured_data: %{"k" => 1}, constraints: %{}}

      # Atom :finance won't match string key "finance" in @weight_profiles
      default_result = Scorer.evaluate(hypothesis, input)
      atom_result = Scorer.evaluate(hypothesis, input, profile: :finance)

      assert atom_result.confidence_score == default_result.confidence_score
      assert atom_result.uncertainty_score == default_result.uncertainty_score
      assert atom_result.risk_score == default_result.risk_score
    end
  end

  describe "decision_score/3 boundary values" do
    test "worst case: confidence=0, uncertainty=1, risk=1 clamps to 0.0" do
      score = Scorer.decision_score(0.0, 1.0, 1.0)

      # raw = 0.0 - 1.0*0.4 - 1.0*0.3 = -0.7, clamped to 0.0
      assert score == 0.0
    end

    test "best case: confidence=1, uncertainty=0, risk=0 clamps to 1.0" do
      score = Scorer.decision_score(1.0, 0.0, 0.0)

      # raw = 1.0 - 0 - 0 = 1.0
      assert score == 1.0
    end
  end

  # Property tests
  describe "scoring invariants" do
    property "all scores bounded 0.0..1.0" do
      check all(
              support_count <- integer(0..10),
              contra_count <- integer(0..10),
              assumption_count <- integer(0..10),
              data_count <- integer(0..10)
            ) do
        hypothesis = %{
          supporting_signals: List.duplicate("s", support_count),
          contradictory_signals: List.duplicate("c", contra_count),
          assumptions: List.duplicate("a", assumption_count)
        }

        data = Map.new(1..max(data_count, 0), fn i -> {"k#{i}", i} end)
        input = %{structured_data: data, constraints: %{}}

        result = Scorer.evaluate(hypothesis, input)

        assert result.confidence_score >= 0.0 and result.confidence_score <= 1.0
        assert result.uncertainty_score >= 0.0 and result.uncertainty_score <= 1.0
        assert result.risk_score >= 0.0 and result.risk_score <= 1.0
      end
    end

    property "decision_score bounded 0.0..1.0" do
      check all(
              confidence <- float(min: 0.0, max: 1.0),
              risk <- float(min: 0.0, max: 1.0),
              uncertainty <- float(min: 0.0, max: 1.0)
            ) do
        score = Scorer.decision_score(confidence, risk, uncertainty)
        assert score >= 0.0 and score <= 1.0
      end
    end
  end
end
