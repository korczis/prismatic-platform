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

      low = Scorer.evaluate(
        %{supporting_signals: [], contradictory_signals: [], assumptions: []},
        input
      )

      high = Scorer.evaluate(
        %{supporting_signals: ["a", "b", "c", "d"], contradictory_signals: [], assumptions: []},
        input
      )

      assert high.confidence_score > low.confidence_score
    end

    test "contradictory signals reduce confidence" do
      input = %{structured_data: %{"a" => 1}, constraints: %{}}

      no_contra = Scorer.evaluate(
        %{supporting_signals: ["a"], contradictory_signals: [], assumptions: []},
        input
      )

      with_contra = Scorer.evaluate(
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

  describe "fingerprint/1" do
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
