defmodule AiDrift.UncertaintyTest do
  use ExUnit.Case, async: true

  alias AiDrift.Uncertainty

  describe "quantify/4" do
    test "returns uncertainty metrics" do
      raw_scores = [0.3, 0.5, 0.7, 0.4, 0.6]

      assert {:ok, result} = Uncertainty.quantify(0.6, 0.5, raw_scores)
      assert is_float(result.variance)
      assert result.variance >= 0.0
      assert is_float(result.ci_lower)
      assert is_float(result.ci_upper)
      assert result.ci_lower <= result.ci_upper
      assert is_float(result.stability)
      assert result.stability >= 0.0
      assert result.stability <= 1.0
      assert is_float(result.margin)
    end

    test "margin is positive when above threshold" do
      {:ok, result} = Uncertainty.quantify(0.7, 0.5, [0.6, 0.7, 0.8])
      assert result.margin > 0.0
    end

    test "margin is negative when below threshold" do
      {:ok, result} = Uncertainty.quantify(0.3, 0.5, [0.2, 0.3, 0.4])
      assert result.margin < 0.0
    end

    test "high stability when far from threshold" do
      {:ok, result} = Uncertainty.quantify(0.95, 0.5, [0.9, 0.95, 1.0])
      assert result.stability > 0.5
    end

    test "handles single score" do
      assert {:ok, result} = Uncertainty.quantify(0.5, 0.5, [0.5])
      assert is_float(result.variance)
    end
  end
end
