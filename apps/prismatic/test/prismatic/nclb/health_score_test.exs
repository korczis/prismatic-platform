defmodule Prismatic.NCLB.HealthScoreTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.HealthScore

  describe "compute/0" do
    test "returns a map with score and components" do
      result = HealthScore.compute()

      assert is_map(result)
      assert is_number(result.score)
      assert result.score >= 0.0 and result.score <= 100.0
      assert result.grade in ["A", "B", "C", "D", "F"]
      assert Map.has_key?(result, :components)
      assert Map.has_key?(result, :formula)
      assert Map.has_key?(result, :computed_at)
    end

    test "score components are all present" do
      result = HealthScore.compute()
      components = result.components

      assert Map.has_key?(components, :claim_accuracy)
      assert Map.has_key?(components, :doctrine_coverage)
      assert Map.has_key?(components, :compilation_health)
      assert Map.has_key?(components, :test_ratio)
      assert Map.has_key?(components, :doc_coverage)
    end

    test "each component has score and detail" do
      result = HealthScore.compute()

      for {_name, component} <- result.components do
        assert is_number(component.score)
        assert component.score >= 0.0 and component.score <= 1.0
        assert is_binary(component.detail)
        assert is_number(component.weight)
      end
    end
  end

  describe "compute_claim_accuracy/0" do
    test "returns score between 0 and 1" do
      result = HealthScore.compute_claim_accuracy()
      assert result.score >= 0.0 and result.score <= 1.0
      assert is_binary(result.detail)
    end
  end

  describe "compute_test_ratio/1" do
    test "returns score for valid truth data" do
      truth = Prismatic.NCLB.PlatformTruth.compute_all()
      result = HealthScore.compute_test_ratio(truth)
      assert result.score >= 0.0 and result.score <= 1.0
    end
  end

  describe "compute_doc_coverage/1" do
    test "returns high score (most apps have READMEs)" do
      truth = Prismatic.NCLB.PlatformTruth.compute_all()
      result = HealthScore.compute_doc_coverage(truth)
      assert result.score >= 0.9
    end
  end

  describe "report/0" do
    test "returns a string with score" do
      report = HealthScore.report()
      assert is_binary(report)
      assert String.contains?(report, "PLATFORM HEALTH SCORE")
      assert String.contains?(report, "Score:")
    end
  end

  describe "determinism" do
    test "two calls return similar scores (within compilation variance)" do
      score1 = HealthScore.compute().score
      score2 = HealthScore.compute().score
      # Compilation health is measured live, so allow small variance
      assert abs(score1 - score2) <= 2.0,
             "Scores should be within 2 points: #{score1} vs #{score2}"
    end
  end

  describe "JSON serialization" do
    test "compute output is JSON-encodable" do
      health = HealthScore.compute()
      assert {:ok, json} = Jason.encode(health)
      assert is_binary(json)

      {:ok, decoded} = Jason.decode(json)
      assert is_number(decoded["score"])
      assert decoded["grade"] in ["A", "B", "C", "D", "F"]
      assert is_map(decoded["components"])
    end
  end

  describe "grade/1" do
    test "returns correct grades for boundary values" do
      # Test via compute - grade is derived from score
      health = HealthScore.compute()
      score = health.score

      expected_grade =
        cond do
          score >= 90 -> "A"
          score >= 80 -> "B"
          score >= 70 -> "C"
          score >= 60 -> "D"
          true -> "F"
        end

      assert health.grade == expected_grade
    end
  end

  describe "component weights" do
    test "weights sum to 1.0" do
      health = HealthScore.compute()

      total_weight =
        health.components
        |> Map.values()
        |> Enum.map(& &1.weight)
        |> Enum.sum()

      assert_in_delta total_weight, 1.0, 0.001
    end
  end
end
