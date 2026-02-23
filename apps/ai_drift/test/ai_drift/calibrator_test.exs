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
