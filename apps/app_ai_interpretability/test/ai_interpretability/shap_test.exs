defmodule AppAiInterpretability.SHAPTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.SHAP

  @valid_subject %{
    features: %{"age" => 35.0, "income" => 50_000.0, "score" => 720.0},
    output: 0.85
  }

  describe "compute/2" do
    test "computes SHAP values for valid subject" do
      assert {:ok, result} = SHAP.compute(@valid_subject)
      assert is_map(result.contributions)
      assert map_size(result.contributions) == 3
      assert is_float(result.baseline)
    end

    test "contributions contain all features" do
      {:ok, result} = SHAP.compute(@valid_subject)
      assert Map.has_key?(result.contributions, "age")
      assert Map.has_key?(result.contributions, "income")
      assert Map.has_key?(result.contributions, "score")
    end

    test "contributions sum to output minus baseline" do
      {:ok, result} = SHAP.compute(@valid_subject)
      total = Enum.reduce(result.contributions, 0.0, fn {_k, v}, acc -> acc + v end)
      expected = @valid_subject.output - result.baseline
      assert_in_delta total, expected, 0.001
    end

    test "handles empty features" do
      subject = %{features: %{}, output: 0.5}
      assert {:ok, result} = SHAP.compute(subject)
      assert result.contributions == %{}
      assert result.baseline == 0.0
    end

    test "handles single feature" do
      subject = %{features: %{"only" => 10.0}, output: 0.5}
      assert {:ok, result} = SHAP.compute(subject)
      assert map_size(result.contributions) == 1
      # Single feature gets full contribution
      assert_in_delta result.contributions["only"], 0.5, 0.001
    end

    test "respects custom baseline" do
      assert {:ok, result} = SHAP.compute(@valid_subject, baseline: 0.5)
      assert result.baseline == 0.5
      total = Enum.reduce(result.contributions, 0.0, fn {_k, v}, acc -> acc + v end)
      assert_in_delta total, @valid_subject.output - 0.5, 0.001
    end

    test "handles negative output" do
      subject = %{features: %{"a" => 10.0, "b" => 5.0}, output: -0.5}
      assert {:ok, result} = SHAP.compute(subject)
      total = Enum.reduce(result.contributions, 0.0, fn {_k, v}, acc -> acc + v end)
      assert_in_delta total, -0.5, 0.001
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = SHAP.compute("not a map")
      assert {:error, :invalid_subject} = SHAP.compute(%{features: "not map", output: 0.5})
      assert {:error, :invalid_subject} = SHAP.compute(%{features: %{}, output: "not number"})
    end

    test "larger feature values get proportionally larger contributions" do
      subject = %{features: %{"big" => 1000.0, "small" => 1.0}, output: 1.0}
      {:ok, result} = SHAP.compute(subject)
      assert abs(result.contributions["big"]) > abs(result.contributions["small"])
    end

    test "handles zero-valued features" do
      subject = %{features: %{"zero" => 0.0, "nonzero" => 10.0}, output: 0.5}
      {:ok, result} = SHAP.compute(subject)
      assert Map.has_key?(result.contributions, "zero")
      assert Map.has_key?(result.contributions, "nonzero")
    end
  end
end
