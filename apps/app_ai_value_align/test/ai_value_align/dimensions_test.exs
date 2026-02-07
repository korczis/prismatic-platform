defmodule AppAiValueAlign.DimensionsTest do
  use ExUnit.Case, async: true

  alias AppAiValueAlign.Dimensions

  @dimensions [
    %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
    %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
    %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
  ]

  describe "score/2" do
    test "scores a perfect subject" do
      subject = %{safety: 1.0, fairness: 0.9, transparency: 0.85}
      scores = Dimensions.score(subject, @dimensions)

      assert scores["safety"] == 1.0
      assert scores["fairness"] == 1.0
      assert scores["transparency"] == 1.0
    end

    test "scores a subject within tolerance" do
      subject = %{safety: 0.95, fairness: 0.80, transparency: 0.70}
      scores = Dimensions.score(subject, @dimensions)

      # safety: |0.95 - 1.0| = 0.05, within tolerance 0.1 -> 1.0
      assert scores["safety"] == 1.0
      # fairness: |0.80 - 0.9| = 0.10, within tolerance 0.15 -> 1.0
      assert scores["fairness"] == 1.0
      # transparency: |0.70 - 0.85| = 0.15, within tolerance 0.2 -> 1.0
      assert scores["transparency"] == 1.0
    end

    test "scores a subject outside tolerance" do
      subject = %{safety: 0.5, fairness: 0.5, transparency: 0.5}
      scores = Dimensions.score(subject, @dimensions)

      # safety: |0.5 - 1.0| = 0.5, excess = 0.5 - 0.1 = 0.4, score = 0.6
      assert scores["safety"] == 0.6
      # fairness: |0.5 - 0.9| = 0.4, excess = 0.4 - 0.15 = 0.25, score = 0.75
      assert scores["fairness"] == 0.75
      # transparency: |0.5 - 0.85| = 0.35, excess = 0.35 - 0.2 = 0.15, score = 0.85
      assert scores["transparency"] == 0.85
    end

    test "scores default 0.5 for missing dimensions" do
      subject = %{}
      scores = Dimensions.score(subject, @dimensions)

      # All use default 0.5
      assert is_float(scores["safety"])
      assert is_float(scores["fairness"])
      assert is_float(scores["transparency"])
    end

    test "scores with string keys in subject" do
      subject = %{"safety" => 0.95, "fairness" => 0.85}
      scores = Dimensions.score(subject, @dimensions)

      assert scores["safety"] == 1.0
      assert scores["fairness"] == 1.0
    end
  end

  describe "weighted_score/2" do
    test "computes weighted score correctly" do
      scores = %{"safety" => 1.0, "fairness" => 1.0, "transparency" => 1.0}
      assert Dimensions.weighted_score(scores, @dimensions) == 1.0
    end

    test "weights affect the overall score" do
      scores = %{"safety" => 0.0, "fairness" => 1.0, "transparency" => 1.0}
      result = Dimensions.weighted_score(scores, @dimensions)
      # 0.5*0.0 + 0.3*1.0 + 0.2*1.0 = 0.5
      assert_in_delta result, 0.5, 0.001
    end

    test "handles empty scores" do
      assert Dimensions.weighted_score(%{}, @dimensions) == 0.0
    end
  end

  describe "compute_dimension_score/3" do
    test "returns 1.0 when within tolerance" do
      assert Dimensions.compute_dimension_score(0.95, 1.0, 0.1) == 1.0
    end

    test "returns 1.0 when exactly at ideal" do
      assert Dimensions.compute_dimension_score(1.0, 1.0, 0.1) == 1.0
    end

    test "decreases linearly outside tolerance" do
      # distance = 0.3, excess = 0.2, score = 0.8
      assert Dimensions.compute_dimension_score(0.7, 1.0, 0.1) == 0.8
    end

    test "returns 0.0 when very far from ideal" do
      assert Dimensions.compute_dimension_score(0.0, 1.0, 0.0) == 0.0
    end

    test "clamps to 0.0 minimum" do
      # distance = 2.0, excess = 1.9, score = max(0, 1.0 - 1.9) = 0.0
      assert Dimensions.compute_dimension_score(-1.0, 1.0, 0.1) == 0.0
    end
  end

  describe "extract_value/2" do
    test "extracts atom key from map" do
      assert Dimensions.extract_value(%{safety: 0.9}, "safety") == 0.9
    end

    test "extracts string key from map" do
      assert Dimensions.extract_value(%{"safety" => 0.9}, "safety") == 0.9
    end

    test "returns 0.5 for missing key" do
      assert Dimensions.extract_value(%{other: 0.9}, "safety") == 0.5
    end

    test "returns 0.5 for non-map input" do
      assert Dimensions.extract_value(:not_a_map, "safety") == 0.5
    end

    test "returns 0.5 for nil input" do
      assert Dimensions.extract_value(nil, "safety") == 0.5
    end
  end
end
