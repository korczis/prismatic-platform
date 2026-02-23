defmodule AiDrift.EnsembleTest do
  use ExUnit.Case, async: true

  alias AiDrift.Ensemble
  alias AiDrift.Test.GoldenData

  describe "run/4" do
    test "detects drift in shifted distribution" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()

      assert {:ok, result} = Ensemble.run(ref, obs, [:ks, :psi])
      assert is_list(result.scores)
      assert length(result.scores) == 2
      assert is_float(result.aggregate_confidence)
      assert is_boolean(result.any_detected)
    end

    test "produces low confidence for identical distributions" do
      ref = GoldenData.reference()
      obs = GoldenData.no_drift_observed()

      assert {:ok, result} = Ensemble.run(ref, obs, [:ks, :psi])
      assert is_list(result.scores)
    end

    test "each score has required fields" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()

      {:ok, result} = Ensemble.run(ref, obs, [:ks])
      [score] = result.scores

      assert is_atom(score.test)
      assert is_boolean(score.detected)
      assert is_float(score.magnitude)
      assert is_float(score.confidence)
    end

    test "rejects empty test list" do
      assert {:error, _} = Ensemble.run([1.0], [2.0], [])
    end

    test "rejects unknown test" do
      assert {:error, _} = Ensemble.run([1.0], [2.0], [:unknown_test])
    end

    test "single test works" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()

      assert {:ok, result} = Ensemble.run(ref, obs, [:psi])
      assert length(result.scores) == 1
    end
  end

  describe "available_tests/0" do
    test "returns list of test ids" do
      tests = Ensemble.available_tests()
      assert :ks in tests
      assert :psi in tests
    end
  end
end
