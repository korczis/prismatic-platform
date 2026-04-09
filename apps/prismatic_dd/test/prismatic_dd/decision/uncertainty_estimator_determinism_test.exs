defmodule PrismaticDd.Decision.UncertaintyEstimatorDeterminismTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.UncertaintyEstimator

  describe "bootstrap_score determinism (convergence 2026-04-09)" do
    test "identical evidence yields identical bootstrap distribution" do
      evidence = [
        %{id: "a", category: "legal", direction: "negative", reliability: 0.8},
        %{id: "b", category: "financial", direction: "positive", reliability: 0.7},
        %{id: "c", category: "integrity", direction: "negative", reliability: 0.9}
      ]

      r1 = UncertaintyEstimator.bootstrap_score(evidence, iterations: 50)
      r2 = UncertaintyEstimator.bootstrap_score(evidence, iterations: 50)

      assert r1.mean == r2.mean
      assert r1.std_dev == r2.std_dev
      assert r1.scores == r2.scores
    end

    test "different evidence yields different bootstrap distribution" do
      a = [%{id: "a", category: "legal", direction: "negative", reliability: 0.9}]
      b = [%{id: "b", category: "legal", direction: "positive", reliability: 0.9}]

      ra = UncertaintyEstimator.bootstrap_score(a, iterations: 50)
      rb = UncertaintyEstimator.bootstrap_score(b, iterations: 50)

      refute ra.mean == rb.mean
    end

    test "rng_seed: :random opt-out runs without crashing" do
      evidence = [
        %{id: "a", category: "legal", direction: "negative", reliability: 0.5},
        %{id: "b", category: "financial", direction: "positive", reliability: 0.5}
      ]

      r1 = UncertaintyEstimator.bootstrap_score(evidence, iterations: 20, rng_seed: :random)
      assert is_list(r1.scores)
      assert length(r1.scores) == 20
    end
  end
end
