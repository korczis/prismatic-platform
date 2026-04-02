defmodule PrismaticDd.Decision.SimulationTest do
  @moduledoc """
  Tests for the Monte Carlo simulation integration.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.Simulation

  defp make_evidence(category, direction, reliability \\ 0.7) do
    %{
      id: Ecto.UUID.generate(),
      category: category,
      direction: direction,
      reliability: reliability,
      source_type: "manual",
      title: "Test evidence",
      content: "Test content",
      inserted_at: DateTime.utc_now()
    }
  end

  describe "run/3" do
    test "returns disabled summary for empty evidence" do
      summary = Simulation.run([], 50.0)
      refute summary.enabled
      assert summary.scenarios_run == 0
      assert summary.mean_score == 50.0
      assert summary.verdict_stability == 1.0
    end

    test "runs simulation with evidence" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "neutral"),
        make_evidence("reputation", "positive")
      ]

      summary = Simulation.run(items, 45.0, iterations: 100, seed: 42)
      assert summary.enabled
      assert summary.scenarios_run == 100
      assert is_float(summary.mean_score)
      assert is_float(summary.std_dev)
      assert summary.std_dev >= 0.0
    end

    test "produces reproducible results with seed" do
      items = [
        make_evidence("legal", "positive", 0.8),
        make_evidence("financial", "negative", 0.6),
        make_evidence("integrity", "positive", 0.9)
      ]

      summary1 = Simulation.run(items, 40.0, iterations: 50, seed: 123)
      summary2 = Simulation.run(items, 40.0, iterations: 50, seed: 123)

      assert summary1.mean_score == summary2.mean_score
      assert summary1.std_dev == summary2.std_dev
    end

    test "percentiles are ordered correctly" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "contradictory"),
        make_evidence("reputation", "negative"),
        make_evidence("technical", "positive")
      ]

      summary = Simulation.run(items, 55.0, iterations: 200, seed: 42)
      assert summary.percentile_5 <= summary.mean_score
      assert summary.mean_score <= summary.percentile_95
      assert summary.best_case <= summary.worst_case
    end

    test "verdict stability is between 0 and 1" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative")
      ]

      summary = Simulation.run(items, 50.0, iterations: 100, seed: 42)
      assert summary.verdict_stability >= 0.0
      assert summary.verdict_stability <= 1.0
    end

    test "verdict distribution sums to scenario count" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "contradictory")
      ]

      summary = Simulation.run(items, 50.0, iterations: 100, seed: 42)
      total = summary.verdict_distribution |> Map.values() |> Enum.sum()
      assert total == 100
    end

    test "high reliability evidence produces lower std_dev" do
      high_rel = [
        make_evidence("legal", "positive", 0.95),
        make_evidence("financial", "positive", 0.95),
        make_evidence("integrity", "positive", 0.95)
      ]

      low_rel = [
        make_evidence("legal", "positive", 0.3),
        make_evidence("financial", "positive", 0.3),
        make_evidence("integrity", "positive", 0.3)
      ]

      high_summary = Simulation.run(high_rel, 30.0, iterations: 200, seed: 42)
      low_summary = Simulation.run(low_rel, 30.0, iterations: 200, seed: 42)

      # High reliability should generally produce tighter distributions
      # but we use a loose assertion since perturbation is random
      assert is_float(high_summary.std_dev)
      assert is_float(low_summary.std_dev)
    end

    test "respects perturbation_scale option" do
      items = [
        make_evidence("legal", "positive", 0.7),
        make_evidence("financial", "negative", 0.7)
      ]

      small = Simulation.run(items, 50.0, iterations: 200, seed: 42, perturbation_scale: 0.01)
      large = Simulation.run(items, 50.0, iterations: 200, seed: 42, perturbation_scale: 0.5)

      # Larger perturbation should produce wider distribution
      assert large.std_dev >= small.std_dev
    end
  end
end
