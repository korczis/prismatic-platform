defmodule AiDrift.CostModelTest do
  use ExUnit.Case, async: true

  alias AiDrift.CostModel

  describe "optimal_threshold/2" do
    test "balanced costs" do
      assert {:ok, 0.5} = CostModel.optimal_threshold(1.0, 1.0)
    end

    test "high FP cost" do
      {:ok, t} = CostModel.optimal_threshold(90.0, 10.0)
      assert_in_delta t, 0.9, 0.001
    end

    test "high FN cost" do
      {:ok, t} = CostModel.optimal_threshold(10.0, 90.0)
      assert_in_delta t, 0.1, 0.001
    end

    test "threshold always in (0, 1)" do
      for fp <- [0.01, 1, 10, 100, 10_000], fn_ <- [0.01, 1, 10, 100, 10_000] do
        {:ok, t} = CostModel.optimal_threshold(fp, fn_)
        assert t > 0.0 and t < 1.0, "threshold #{t} out of bounds for fp=#{fp}, fn=#{fn_}"
      end
    end

    test "rejects zero costs" do
      assert {:error, _} = CostModel.optimal_threshold(0.0, 10.0)
      assert {:error, _} = CostModel.optimal_threshold(10.0, 0.0)
    end

    test "rejects negative costs" do
      assert {:error, _} = CostModel.optimal_threshold(-1.0, 10.0)
    end

    test "rejects non-numeric" do
      assert {:error, _} = CostModel.optimal_threshold("10", 10.0)
    end
  end

  describe "decision_cost/4" do
    test "true positive has zero cost" do
      {:ok, cost} = CostModel.decision_cost(true, true, 10.0, 100.0)
      assert_in_delta cost, 0.0, 1.0e-10
    end

    test "true negative has zero cost" do
      {:ok, cost} = CostModel.decision_cost(false, false, 10.0, 100.0)
      assert_in_delta cost, 0.0, 1.0e-10
    end

    test "false positive incurs FP cost" do
      assert {:ok, 10.0} = CostModel.decision_cost(true, false, 10.0, 100.0)
    end

    test "false negative incurs FN cost" do
      assert {:ok, 100.0} = CostModel.decision_cost(false, true, 10.0, 100.0)
    end
  end

  describe "batch_cost/3" do
    test "computes total and average cost" do
      decisions = [{true, true}, {false, false}, {true, false}, {false, true}]
      {:ok, result} = CostModel.batch_cost(decisions, 10.0, 100.0)

      assert result.total_cost == 110.0
      assert_in_delta result.avg_cost, 27.5, 0.001
      assert result.fp_count == 1
      assert result.fn_count == 1
    end

    test "perfect predictions have zero cost" do
      decisions = [{true, true}, {false, false}]
      {:ok, result} = CostModel.batch_cost(decisions, 10.0, 100.0)

      assert_in_delta result.total_cost, 0.0, 1.0e-10
    end

    test "rejects empty list" do
      assert {:error, _} = CostModel.batch_cost([], 10.0, 100.0)
    end
  end
end
