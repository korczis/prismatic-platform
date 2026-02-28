defmodule AiDriftTest do
  use ExUnit.Case, async: true

  alias AiDrift.Test.GoldenData

  describe "optimal_threshold/2" do
    test "equal costs produce 0.5 threshold" do
      assert {:ok, 0.5} = AiDrift.optimal_threshold(50.0, 50.0)
    end

    test "high FP cost produces high threshold" do
      {:ok, t} = AiDrift.optimal_threshold(100.0, 10.0)
      assert t > 0.8
    end

    test "high FN cost produces low threshold" do
      {:ok, t} = AiDrift.optimal_threshold(10.0, 100.0)
      assert t < 0.2
    end
  end

  describe "golden_dataset/0" do
    test "loads golden cases" do
      {:ok, cases} = AiDrift.golden_dataset()
      assert length(cases) == 100
      assert Enum.any?(cases, &(&1.expected_drift == false))
      assert Enum.any?(cases, &(&1.expected_drift == true))
    end

    test "golden cases have required fields" do
      {:ok, [first | _]} = AiDrift.golden_dataset()
      assert is_binary(first.id)
      assert is_list(first.reference)
      assert is_list(first.observed)
      assert is_boolean(first.expected_drift)
      assert is_binary(first.description)
    end
  end

  describe "train_calibration/3" do
    test "trains platt calibration" do
      {scores, labels} = GoldenData.training_data()
      assert {:ok, params} = AiDrift.train_calibration(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)
    end
  end

  describe "validate_batch/2" do
    test "passes for mixed batch" do
      decisions =
        for i <- 1..10 do
          prob = i / 10.0

          %AiDrift.Decision{
            detected: prob >= 0.5,
            probability: prob,
            threshold: 0.5,
            policy_version: "1.0.0"
          }
        end

      assert {:ok, :all_passed} = AiDrift.validate_batch(decisions)
    end
  end
end
