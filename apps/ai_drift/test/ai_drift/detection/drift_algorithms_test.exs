defmodule AiDrift.Detection.DriftAlgorithmsTest do
  use ExUnit.Case
  alias AiDrift.Detection.DriftAlgorithms

  describe "KL Divergence" do
    test "calculates correctly for identical distributions" do
      dist = [0.25, 0.25, 0.25, 0.25]
      assert DriftAlgorithms.kl_divergence(dist, dist) == 0.0
    end

    test "calculates correctly for different distributions" do
      p = [0.5, 0.3, 0.2]
      q = [0.3, 0.4, 0.3]
      result = DriftAlgorithms.kl_divergence(p, q)
      assert result > 0
    end
  end

  describe "Wasserstein Distance" do
    test "calculates correctly for identical distributions" do
      dist = [1.0, 2.0, 3.0, 4.0]
      assert DriftAlgorithms.wasserstein_distance(dist, dist) == 0.0
    end
  end

  describe "Population Stability Index" do
    test "detects no change in stable populations" do
      actual = [0.25, 0.25, 0.25, 0.25]
      expected = [0.25, 0.25, 0.25, 0.25]
      assert DriftAlgorithms.population_stability_index(actual, expected) == 0.0
    end
  end
end
