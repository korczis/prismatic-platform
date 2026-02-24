defmodule AiDrift.CalibratorTest do
  use ExUnit.Case, async: true

  alias AiDrift.Calibrator
  alias AiDrift.Calibrator.Params
  alias AiDrift.Test.GoldenData

  describe "train/4 with platt" do
    test "trains platt parameters" do
      {scores, labels} = GoldenData.training_data()
      assert {:ok, params} = Calibrator.train(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)
      assert is_integer(params.n_samples)
    end
  end

  describe "train/4 with isotonic" do
    test "trains isotonic parameters" do
      {scores, labels} = GoldenData.training_data()
      assert {:ok, params} = Calibrator.train(scores, labels, :isotonic)
      assert params.method == :isotonic
      assert is_list(params.isotonic_points)
      assert params.isotonic_points != []
    end
  end

  describe "calibrate/2 with platt" do
    test "produces probability in [0, 1]" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :platt)

      assert {:ok, result} = Calibrator.calibrate(0.7, params)
      assert result.probability >= 0.0
      assert result.probability <= 1.0
      assert result.method == :platt
      assert result.raw_confidence == 0.7
    end

    test "calibrates different scores" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :platt)

      {:ok, low_result} = Calibrator.calibrate(0.1, params)
      {:ok, high_result} = Calibrator.calibrate(0.9, params)

      assert is_number(low_result.probability)
      assert is_number(high_result.probability)
    end
  end

  describe "calibrate/2 with isotonic" do
    test "produces probability in [0, 1]" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :isotonic)

      assert {:ok, result} = Calibrator.calibrate(0.7, params)
      assert result.probability >= 0.0
      assert result.probability <= 1.0
      assert result.method == :isotonic
    end
  end

  describe "platt regression: wide score ranges" do
    @tag :regression
    test "trains and calibrates correctly with drift-magnitude scores (0-14 range)" do
      # Regression test for gradient sign bug in Platt scaling.
      # Before the fix, wide score ranges produced degenerate parameters (a≈1.9e8)
      # because the optimizer performed gradient ascent instead of descent.
      #
      # This dataset mimics real drift detection: NO_DRIFT scores cluster near 0.3,
      # DRIFT scores range 1-14.
      no_drift_scores = for _ <- 1..60, do: 0.31 + :rand.uniform() * 0.04
      drift_scores = for _ <- 1..40, do: 1.0 + :rand.uniform() * 13.0

      scores = no_drift_scores ++ drift_scores
      labels = List.duplicate(0, 60) ++ List.duplicate(1, 40)

      assert {:ok, params} = Calibrator.train(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)

      # Parameters must be finite and reasonable (not degenerate)
      assert abs(params.a) < 1000.0,
             "Platt parameter a=#{params.a} is degenerate (expected |a| < 1000)"

      assert abs(params.b) < 1000.0,
             "Platt parameter b=#{params.b} is degenerate (expected |b| < 1000)"

      # NO_DRIFT scores must calibrate to LOW probabilities (< 0.5)
      {:ok, no_drift_result} = Calibrator.calibrate(0.33, params)

      assert no_drift_result.probability < 0.5,
             "NO_DRIFT score 0.33 calibrated to #{no_drift_result.probability}, expected < 0.5"

      # DRIFT scores must calibrate to HIGH probabilities (> 0.5)
      {:ok, drift_result} = Calibrator.calibrate(5.0, params)

      assert drift_result.probability > 0.5,
             "DRIFT score 5.0 calibrated to #{drift_result.probability}, expected > 0.5"

      # Monotonicity: higher scores → higher probabilities
      {:ok, low_result} = Calibrator.calibrate(0.3, params)
      {:ok, mid_result} = Calibrator.calibrate(2.0, params)
      {:ok, high_result} = Calibrator.calibrate(10.0, params)

      assert low_result.probability < mid_result.probability,
             "Not monotonic: P(0.3)=#{low_result.probability} >= P(2.0)=#{mid_result.probability}"

      assert mid_result.probability < high_result.probability,
             "Not monotonic: P(2.0)=#{mid_result.probability} >= P(10.0)=#{high_result.probability}"
    end

    @tag :regression
    test "platt probabilities are not all identical (sigmoid not flat)" do
      # Before the fix, the optimizer didn't move from initial point,
      # producing a=≈0, b=≈0 → all probabilities ≈ 0.5.
      scores = [0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0]
      labels = [0, 0, 0, 0, 0, 1, 1, 1, 1, 1]

      {:ok, params} = Calibrator.train(scores, labels, :platt)

      probs =
        Enum.map(scores, fn s ->
          {:ok, r} = Calibrator.calibrate(s, params)
          r.probability
        end)

      min_prob = Enum.min(probs)
      max_prob = Enum.max(probs)

      assert max_prob - min_prob > 0.3,
             "Probability range #{max_prob - min_prob} too narrow (flat sigmoid), " <>
               "min=#{min_prob}, max=#{max_prob}"
    end
  end

  describe "Params" do
    test "platt constructor" do
      params = Params.platt(1.5, -0.3)
      assert params.method == :platt
      assert params.a == 1.5
      assert params.b == -0.3
    end

    test "isotonic constructor" do
      points = [{0.1, 0.2}, {0.5, 0.5}, {0.9, 0.8}]
      params = Params.isotonic(points)
      assert params.method == :isotonic
      assert params.isotonic_points == points
    end
  end
end
