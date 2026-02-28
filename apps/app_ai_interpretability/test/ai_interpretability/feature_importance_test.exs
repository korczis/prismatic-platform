defmodule AppAiInterpretability.FeatureImportanceTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.FeatureImportance

  @contributions %{"age" => 0.3, "income" => -0.5, "score" => 0.2}

  describe "rank/2" do
    test "ranks features by absolute value (default)" do
      assert {:ok, ranked} = FeatureImportance.rank(@contributions)
      assert length(ranked) == 3
      assert hd(ranked).feature == "income"
      assert hd(ranked).rank == 1
    end

    test "all entries have required keys" do
      {:ok, ranked} = FeatureImportance.rank(@contributions)

      Enum.each(ranked, fn entry ->
        assert Map.has_key?(entry, :feature)
        assert Map.has_key?(entry, :importance)
        assert Map.has_key?(entry, :rank)
        assert is_float(entry.importance)
        assert is_integer(entry.rank)
      end)
    end

    test "ranks are sequential starting from 1" do
      {:ok, ranked} = FeatureImportance.rank(@contributions)
      ranks = Enum.map(ranked, & &1.rank)
      assert ranks == [1, 2, 3]
    end

    test "importance values are non-negative for absolute method" do
      {:ok, ranked} = FeatureImportance.rank(@contributions, method: :absolute)
      assert Enum.all?(ranked, fn entry -> entry.importance >= 0.0 end)
    end

    test "relative method normalizes to sum of 1.0" do
      {:ok, ranked} = FeatureImportance.rank(@contributions, method: :relative)
      total = Enum.reduce(ranked, 0.0, fn entry, acc -> acc + entry.importance end)
      assert_in_delta total, 1.0, 0.01
    end

    test "permutation method ranks by squared contribution" do
      {:ok, ranked} = FeatureImportance.rank(@contributions, method: :permutation)
      assert length(ranked) == 3
      # income has highest absolute value, so highest squared value
      assert hd(ranked).feature == "income"
    end

    test "handles empty contributions" do
      assert {:ok, ranked} = FeatureImportance.rank(%{})
      assert ranked == []
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_contributions} = FeatureImportance.rank("invalid")
    end
  end

  describe "top_k/3" do
    test "returns top K features" do
      {:ok, ranked} = FeatureImportance.rank(@contributions)
      top = FeatureImportance.top_k(ranked, 2)
      assert length(top) == 2
      assert hd(top).rank == 1
    end

    test "returns all when K exceeds list length" do
      {:ok, ranked} = FeatureImportance.rank(@contributions)
      top = FeatureImportance.top_k(ranked, 10)
      assert length(top) == 3
    end

    test "returns empty for K of 0" do
      {:ok, ranked} = FeatureImportance.rank(@contributions)
      top = FeatureImportance.top_k(ranked, 0)
      assert top == []
    end
  end

  describe "aggregate/2" do
    test "aggregates across multiple explanations" do
      explanations = [
        %{"age" => 0.3, "income" => 0.5},
        %{"age" => 0.5, "income" => 0.3}
      ]

      assert {:ok, aggregated} = FeatureImportance.aggregate(explanations)
      assert is_map(aggregated)
      assert Map.has_key?(aggregated, "age")
      assert Map.has_key?(aggregated, "income")
    end

    test "aggregated values are mean of absolute values" do
      explanations = [
        %{"a" => 0.4, "b" => -0.6},
        %{"a" => 0.6, "b" => -0.4}
      ]

      {:ok, aggregated} = FeatureImportance.aggregate(explanations)
      assert_in_delta aggregated["a"], 0.5, 0.001
      assert_in_delta aggregated["b"], 0.5, 0.001
    end

    test "handles features appearing in only some explanations" do
      explanations = [
        %{"a" => 0.5},
        %{"a" => 0.5, "b" => 0.3}
      ]

      {:ok, aggregated} = FeatureImportance.aggregate(explanations)
      assert Map.has_key?(aggregated, "a")
      assert Map.has_key?(aggregated, "b")
      # b appears in 1 of 2 explanations, so mean = 0.3/2 = 0.15
      assert_in_delta aggregated["b"], 0.15, 0.001
    end

    test "returns error for empty list" do
      assert {:error, :empty_explanations} = FeatureImportance.aggregate([])
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_explanations} = FeatureImportance.aggregate("invalid")
    end
  end
end
