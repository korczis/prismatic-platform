defmodule PrismaticIntelligence.Types.EvaluationTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligence.Types.Evaluation

  describe "new/5" do
    test "creates passing evaluation when deviation within tolerance" do
      e = Evaluation.new("dec-1", %{risk: :high}, %{risk: :high}, 0.05)
      assert e.pass == true
      assert e.deviation == 0.05
      assert e.failure_class == nil
      assert is_binary(e.id)
    end

    test "creates failing evaluation when deviation exceeds tolerance" do
      e = Evaluation.new("dec-1", %{risk: :high}, %{risk: :low}, 0.5)
      assert e.pass == false
      assert e.deviation == 0.5
      assert e.failure_class != nil
    end

    test "uses custom tolerance" do
      # With 0.5 tolerance, 0.3 deviation should pass
      e = Evaluation.new("dec-1", %{}, %{}, 0.3, tolerance: 0.5)
      assert e.pass == true

      # With 0.1 tolerance, 0.3 deviation should fail
      e = Evaluation.new("dec-1", %{}, %{}, 0.3, tolerance: 0.1)
      assert e.pass == false
    end

    test "computes positive confidence delta on pass" do
      e = Evaluation.new("dec-1", %{}, %{}, 0.05, decision_confidence: 0.8)
      assert e.confidence_delta > 0.0
    end

    test "computes negative confidence delta on fail" do
      e = Evaluation.new("dec-1", %{}, %{}, 0.5, decision_confidence: 0.9)
      assert e.confidence_delta < 0.0
    end

    test "rejects deviation out of bounds" do
      assert_raise FunctionClauseError, fn ->
        Evaluation.new("dec-1", %{}, %{}, 1.5)
      end

      assert_raise FunctionClauseError, fn ->
        Evaluation.new("dec-1", %{}, %{}, -0.1)
      end
    end
  end

  describe "classify_failure/3" do
    test "classifies high deviation as false positive/negative" do
      # Expected high risk, actual low risk = false positive
      result = Evaluation.classify_failure(%{risk: :high}, %{risk: :low}, 0.8)
      assert result == :false_positive

      # Expected low risk, actual high risk = false negative
      result = Evaluation.classify_failure(%{risk: :low}, %{risk: :high}, 0.8)
      assert result == :false_negative
    end

    test "classifies medium deviation as miscalibration" do
      result = Evaluation.classify_failure(%{}, %{}, 0.4)
      assert result == :confidence_miscalibration
    end

    test "classifies low deviation as strategy mismatch" do
      result = Evaluation.classify_failure(%{}, %{}, 0.2)
      assert result == :strategy_mismatch
    end
  end
end
