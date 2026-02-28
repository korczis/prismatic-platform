defmodule AiInterpretabilityTest do
  use ExUnit.Case, async: true

  @valid_subject %{
    features: %{"age" => 35.0, "income" => 50000.0, "score" => 720.0},
    output: 0.85
  }

  describe "explain/2" do
    test "explains with default method (auto -> shap)" do
      assert {:ok, explanation} = AppAiInterpretability.explain(@valid_subject)
      assert explanation.method == :shap
      assert is_map(explanation.contributions)
      assert is_float(explanation.baseline)
      assert %DateTime{} = explanation.timestamp
    end

    test "explains with explicit shap method" do
      assert {:ok, explanation} = AppAiInterpretability.explain(@valid_subject, method: :shap)
      assert explanation.method == :shap
      assert Map.has_key?(explanation.contributions, "age")
      assert Map.has_key?(explanation.contributions, "income")
      assert Map.has_key?(explanation.contributions, "score")
    end

    test "explains with lime method" do
      assert {:ok, explanation} = AppAiInterpretability.explain(@valid_subject, method: :lime)
      assert explanation.method == :lime
      assert is_map(explanation.coefficients)
      assert is_float(explanation.intercept)
      assert is_float(explanation.r_squared)
    end

    test "returns error for unknown method" do
      assert {:error, :unknown_method} =
               AppAiInterpretability.explain(@valid_subject, method: :unknown)
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = AppAiInterpretability.explain("not a map")
    end

    test "handles subject with single feature" do
      subject = %{features: %{"only" => 10.0}, output: 0.5}
      assert {:ok, explanation} = AppAiInterpretability.explain(subject)
      assert map_size(explanation.contributions) == 1
    end
  end

  describe "feature_importance/2" do
    test "returns ranked features" do
      assert {:ok, ranked} = AppAiInterpretability.feature_importance(@valid_subject)
      assert is_list(ranked)
      assert length(ranked) == 3

      # Verify ranked structure
      first = hd(ranked)
      assert Map.has_key?(first, :feature)
      assert Map.has_key?(first, :importance)
      assert Map.has_key?(first, :rank)
      assert first.rank == 1
    end

    test "respects top_k option" do
      assert {:ok, ranked} = AppAiInterpretability.feature_importance(@valid_subject, top_k: 2)
      assert length(ranked) == 2
    end

    test "top_k of 1 returns single feature" do
      assert {:ok, ranked} = AppAiInterpretability.feature_importance(@valid_subject, top_k: 1)
      assert length(ranked) == 1
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = AppAiInterpretability.feature_importance("invalid")
    end
  end

  describe "counterfactuals/2" do
    test "generates counterfactuals for valid subject" do
      assert {:ok, counterfactuals} = AppAiInterpretability.counterfactuals(@valid_subject)
      assert is_list(counterfactuals)
      assert length(counterfactuals) > 0

      first = hd(counterfactuals)
      assert Map.has_key?(first, :changes)
      assert Map.has_key?(first, :original)
      assert Map.has_key?(first, :outcome)
      assert Map.has_key?(first, :distance)
      assert Map.has_key?(first, :plausibility)
    end

    test "respects count option" do
      assert {:ok, counterfactuals} =
               AppAiInterpretability.counterfactuals(@valid_subject, count: 1)

      assert length(counterfactuals) == 1
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = AppAiInterpretability.counterfactuals("invalid")
    end
  end

  describe "decision_path/2" do
    test "traces decision path for valid subject" do
      assert {:ok, result} = AppAiInterpretability.decision_path(@valid_subject)
      assert is_list(result.path)
      assert is_map(result.summary)
      assert %DateTime{} = result.timestamp
    end

    test "decision path summary has required keys" do
      {:ok, result} = AppAiInterpretability.decision_path(@valid_subject)
      summary = result.summary
      assert Map.has_key?(summary, :total_features)
      assert Map.has_key?(summary, :positive_influences)
      assert Map.has_key?(summary, :negative_influences)
      assert Map.has_key?(summary, :top_feature)
    end

    test "path nodes have correct structure" do
      {:ok, result} = AppAiInterpretability.decision_path(@valid_subject)

      Enum.each(result.path, fn node ->
        assert Map.has_key?(node, :feature)
        assert Map.has_key?(node, :value)
        assert Map.has_key?(node, :contribution)
        assert Map.has_key?(node, :direction)
        assert node.direction in [:positive, :negative]
      end)
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = AppAiInterpretability.decision_path("invalid")
    end
  end

  describe "propagate/1" do
    test "propagates a valid explanation" do
      assert :ok = AppAiInterpretability.propagate(%{method: :shap, contributions: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_explanation} = AppAiInterpretability.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} =
               AppAiInterpretability.create_knowledge(:interpretability, %{score: 0.95})

      assert knowledge.domain == :interpretability
      assert knowledge.data == %{score: 0.95}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AppAiInterpretability.create_knowledge("not_atom", %{})
    end
  end
end
