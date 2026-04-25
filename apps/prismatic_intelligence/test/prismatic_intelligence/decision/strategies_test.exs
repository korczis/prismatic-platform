defmodule PrismaticIntelligence.Decision.StrategiesTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligence.Decision.Strategies.{
    Bayesian,
    CompetingHypotheses,
    MonteCarlo
  }

  alias PrismaticIntelligence.Types.Hypothesis

  @evidence_1 %{
    id: "e1",
    type: :registry,
    content: "registered 2020",
    weight: 0.8,
    source: "ares",
    timestamp: DateTime.utc_now()
  }
  @evidence_2 %{
    id: "e2",
    type: :financial,
    content: "no revenue",
    weight: 0.6,
    source: "justice",
    timestamp: DateTime.utc_now()
  }

  describe "Bayesian strategy" do
    test "name/0 returns :bayesian" do
      assert Bayesian.name() == :bayesian
    end

    test "supports any context" do
      assert Bayesian.supports_context?(%{})
    end

    test "returns error for empty hypotheses" do
      assert {:error, :no_hypotheses} = Bayesian.evaluate([], [], [])
    end

    test "selects hypothesis with higher confidence" do
      h1 = Hypothesis.new("High confidence", confidence: 0.8)
      h2 = Hypothesis.new("Low confidence", confidence: 0.2)

      {:ok, selected, confidence, trace} = Bayesian.evaluate([h1, h2], [], [])

      assert selected.label == "High confidence"
      assert confidence > 0.0 and confidence <= 1.0
      assert is_list(trace)
      assert trace != []
    end

    test "considers evidence in evaluation" do
      h1 = Hypothesis.new("Supported", confidence: 0.5)
      h1 = Hypothesis.add_support(h1, @evidence_1)

      h2 = Hypothesis.new("Contradicted", confidence: 0.5)
      h2 = Hypothesis.add_contradiction(h2, @evidence_2)

      {:ok, selected, _confidence, _trace} = Bayesian.evaluate([h1, h2], [], [])

      assert selected.label == "Supported"
    end

    test "produces trace with required steps" do
      h1 = Hypothesis.new("A", confidence: 0.6)
      h2 = Hypothesis.new("B", confidence: 0.4)

      {:ok, _selected, _confidence, trace} = Bayesian.evaluate([h1, h2], [], [])

      operations = Enum.map(trace, &Map.get(&1, :operation))
      assert :init in operations
      assert :compute_priors in operations
      assert :compute_likelihoods in operations
      assert :compute_posteriors in operations
      assert :select in operations
    end
  end

  describe "CompetingHypotheses (ACH) strategy" do
    test "name/0 returns :competing_hypotheses" do
      assert CompetingHypotheses.name() == :competing_hypotheses
    end

    test "returns error for empty hypotheses" do
      assert {:error, :no_hypotheses} = CompetingHypotheses.evaluate([], [], [])
    end

    test "returns single hypothesis directly" do
      h = Hypothesis.new("Only option", confidence: 0.7)
      {:ok, selected, confidence, _trace} = CompetingHypotheses.evaluate([h], [], [])

      assert selected.label == "Only option"
      assert confidence == 0.7
    end

    test "penalizes hypotheses with contradicting evidence" do
      h1 = Hypothesis.new("Clean", confidence: 0.5)
      h1 = Hypothesis.add_support(h1, @evidence_1)

      h2 = Hypothesis.new("Dirty", confidence: 0.5)
      h2 = Hypothesis.add_contradiction(h2, @evidence_2)

      {:ok, selected, _confidence, _trace} = CompetingHypotheses.evaluate([h1, h2], [], [])

      # ACH should favor the hypothesis with fewer inconsistencies
      assert selected.label == "Clean"
    end

    test "produces ACH-specific trace" do
      h1 = Hypothesis.new("A", confidence: 0.5)
      h2 = Hypothesis.new("B", confidence: 0.5)

      {:ok, _selected, _confidence, trace} = CompetingHypotheses.evaluate([h1, h2], [], [])

      operations = Enum.map(trace, &Map.get(&1, :operation))
      assert :init_ach in operations
    end
  end

  describe "MonteCarlo strategy" do
    test "name/0 returns :monte_carlo" do
      assert MonteCarlo.name() == :monte_carlo
    end

    test "supports contexts with >= 2 hypotheses" do
      assert MonteCarlo.supports_context?(%{hypothesis_count: 3})
      refute MonteCarlo.supports_context?(%{hypothesis_count: 1})
    end

    test "returns error for empty hypotheses" do
      assert {:error, :no_hypotheses} = MonteCarlo.evaluate([], [], [])
    end

    test "returns single hypothesis directly" do
      h = Hypothesis.new("Only", confidence: 0.6)
      {:ok, selected, _conf, _trace} = MonteCarlo.evaluate([h], [], [])
      assert selected.label == "Only"
    end

    test "produces reproducible results with seed" do
      h1 = Hypothesis.new("A", confidence: 0.7)
      h2 = Hypothesis.new("B", confidence: 0.3)

      {:ok, sel1, conf1, _} = MonteCarlo.evaluate([h1, h2], [], seed: 42, iterations: 100)
      {:ok, sel2, conf2, _} = MonteCarlo.evaluate([h1, h2], [], seed: 42, iterations: 100)

      assert sel1.label == sel2.label
      assert_in_delta conf1, conf2, 0.001
    end

    test "selects stronger hypothesis more often" do
      h1 = Hypothesis.new("Strong", confidence: 0.9)
      h1 = Hypothesis.add_support(h1, @evidence_1)

      h2 = Hypothesis.new("Weak", confidence: 0.1)
      h2 = Hypothesis.add_contradiction(h2, @evidence_2)

      {:ok, selected, confidence, _trace} =
        MonteCarlo.evaluate([h1, h2], [], seed: 42, iterations: 500)

      assert selected.label == "Strong"
      assert confidence > 0.5
    end

    test "produces Monte Carlo trace with distribution stats" do
      h1 = Hypothesis.new("A", confidence: 0.6)
      h2 = Hypothesis.new("B", confidence: 0.4)

      {:ok, _sel, _conf, trace} =
        MonteCarlo.evaluate([h1, h2], [], seed: 42, iterations: 100)

      operations = Enum.map(trace, &Map.get(&1, :operation))
      assert :init_monte_carlo in operations
      assert :simulation_complete in operations
      assert :score_distributions in operations
    end
  end
end
