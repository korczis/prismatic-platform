defmodule AppAiInterpretability.DecisionPathsTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.DecisionPaths

  @shap_result %{
    contributions: %{"age" => 0.3, "income" => -0.5, "score" => 0.2},
    baseline: 0.0
  }

  describe "trace/2" do
    test "traces decision path from SHAP result" do
      assert {:ok, path} = DecisionPaths.trace(@shap_result)
      assert is_list(path)
      assert length(path) == 3
    end

    test "path nodes are sorted by contribution descending" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      contributions = Enum.map(path, & &1.contribution)
      assert contributions == Enum.sort(contributions, :desc)
    end

    test "path nodes have correct structure" do
      {:ok, path} = DecisionPaths.trace(@shap_result)

      Enum.each(path, fn node ->
        assert Map.has_key?(node, :feature)
        assert Map.has_key?(node, :value)
        assert Map.has_key?(node, :contribution)
        assert Map.has_key?(node, :direction)
        assert is_binary(node.feature)
        assert is_float(node.value)
        assert is_float(node.contribution)
        assert node.direction in [:positive, :negative]
      end)
    end

    test "positive values have positive direction" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      age_node = Enum.find(path, fn n -> n.feature == "age" end)
      assert age_node.direction == :positive
    end

    test "negative values have negative direction" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      income_node = Enum.find(path, fn n -> n.feature == "income" end)
      assert income_node.direction == :negative
    end

    test "respects threshold option" do
      {:ok, path} = DecisionPaths.trace(@shap_result, threshold: 0.25)
      # Only "age" (0.3) and "income" (0.5) meet threshold
      assert length(path) == 2
    end

    test "handles empty contributions" do
      shap = %{contributions: %{}, baseline: 0.0}
      assert {:ok, path} = DecisionPaths.trace(shap)
      assert path == []
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_shap_result} = DecisionPaths.trace("invalid")
      assert {:error, :invalid_shap_result} = DecisionPaths.trace(%{no_contributions: true})
    end
  end

  describe "critical_features/2" do
    test "returns features sorted by contribution" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      critical = DecisionPaths.critical_features(path)
      assert hd(critical).feature == "income"
    end

    test "filters by threshold" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      critical = DecisionPaths.critical_features(path, threshold: 0.4)
      assert length(critical) == 1
      assert hd(critical).feature == "income"
    end

    test "respects top_k option" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      critical = DecisionPaths.critical_features(path, top_k: 1)
      assert length(critical) == 1
    end

    test "returns empty for high threshold" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      critical = DecisionPaths.critical_features(path, threshold: 1.0)
      assert critical == []
    end
  end

  describe "summarize/1" do
    test "summarizes decision path" do
      {:ok, path} = DecisionPaths.trace(@shap_result)
      summary = DecisionPaths.summarize(path)

      assert summary.total_features == 3
      assert summary.positive_influences == 2
      assert summary.negative_influences == 1
      assert summary.top_feature == "income"
    end

    test "handles empty path" do
      summary = DecisionPaths.summarize([])
      assert summary.total_features == 0
      assert summary.positive_influences == 0
      assert summary.negative_influences == 0
      assert summary.top_feature == nil
    end

    test "handles all positive influences" do
      {:ok, path} = DecisionPaths.trace(%{contributions: %{"a" => 0.5, "b" => 0.3}})
      summary = DecisionPaths.summarize(path)
      assert summary.positive_influences == 2
      assert summary.negative_influences == 0
    end

    test "handles all negative influences" do
      {:ok, path} = DecisionPaths.trace(%{contributions: %{"a" => -0.5, "b" => -0.3}})
      summary = DecisionPaths.summarize(path)
      assert summary.positive_influences == 0
      assert summary.negative_influences == 2
    end
  end
end
