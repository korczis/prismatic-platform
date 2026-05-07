defmodule AppAiInterpretability.LIMETest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.LIME

  @valid_subject %{
    features: %{"age" => 35.0, "income" => 50_000.0},
    output: 0.8
  }

  describe "explain/2" do
    test "explains valid subject without model_fn" do
      assert {:ok, result} = LIME.explain(@valid_subject)
      assert is_map(result.coefficients)
      assert is_float(result.intercept)
      assert is_float(result.r_squared)
    end

    test "coefficients contain all features" do
      {:ok, result} = LIME.explain(@valid_subject)
      assert Map.has_key?(result.coefficients, "age")
      assert Map.has_key?(result.coefficients, "income")
    end

    test "r_squared is between 0 and 1" do
      {:ok, result} = LIME.explain(@valid_subject)
      assert result.r_squared >= 0.0
      assert result.r_squared <= 1.0
    end

    test "handles empty features" do
      subject = %{features: %{}, output: 0.5}
      assert {:ok, result} = LIME.explain(subject)
      assert result.coefficients == %{}
      assert_in_delta result.intercept, 0.5, 0.001
      assert result.r_squared == 1.0
    end

    test "handles single feature" do
      subject = %{features: %{"only" => 10.0}, output: 0.5}
      assert {:ok, result} = LIME.explain(subject)
      assert map_size(result.coefficients) == 1
    end

    test "explains with model_fn" do
      model_fn = fn features ->
        Map.get(features, "age", 0) * 0.01 + Map.get(features, "income", 0) * 0.00001
      end

      subject = Map.put(@valid_subject, :model_fn, model_fn)
      assert {:ok, result} = LIME.explain(subject)
      assert is_map(result.coefficients)
      assert is_float(result.intercept)
    end

    test "handles zero-valued features" do
      subject = %{features: %{"zero" => 0.0, "nonzero" => 10.0}, output: 0.5}
      assert {:ok, result} = LIME.explain(subject)
      assert Map.has_key?(result.coefficients, "zero")
      assert Map.has_key?(result.coefficients, "nonzero")
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = LIME.explain("not a map")
      assert {:error, :invalid_subject} = LIME.explain(%{features: "bad", output: 0.5})
    end

    test "handles negative output" do
      subject = %{features: %{"a" => 10.0}, output: -0.5}
      assert {:ok, result} = LIME.explain(subject)
      assert is_float(result.intercept)
    end

    test "linear approximation reconstructs output" do
      subject = %{features: %{"x" => 5.0}, output: 1.0}
      {:ok, result} = LIME.explain(subject)
      # intercept + coeff * value should approximate output
      reconstructed = result.intercept + result.coefficients["x"] * 5.0
      assert_in_delta reconstructed, 1.0, 0.01
    end
  end
end
