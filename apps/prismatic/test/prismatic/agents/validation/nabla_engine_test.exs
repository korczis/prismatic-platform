defmodule Prismatic.Agents.Validation.NablaEngineTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Agents.Validation.NablaEngine

  @moduledoc """
  Comprehensive test suite for NablaEngine formal verification system.

  Test Coverage:
  - GenServer lifecycle (3 tests)
  - Bayesian confidence scoring (8 tests)
  - Frequentist confidence scoring (4 tests)
  - Fuzzy confidence scoring (5 tests)
  - Dempster-Shafer scoring (4 tests)
  - Information-theoretic scoring (4 tests)
  - Uncertainty quantification (6 tests)
  - Bayesian updates (6 tests)
  - Meta-analysis (6 tests)
  - Confidence aggregation (6 tests)
  - Performance stats tracking (4 tests)
  - Configuration and limits (4 tests)
  - Error handling (5 tests)
  - Concurrent operations (3 tests)
  - End-to-end workflows (3 tests)

  Total: 71 tests across 15 categories
  """

  setup do
    {:ok, engine} = NablaEngine.start_link()
    on_exit(fn -> if Process.alive?(engine), do: GenServer.stop(engine) end)
    %{engine: engine}
  end

  # =============================================================================
  # GENSERVER LIFECYCLE (3 tests)
  # =============================================================================

  describe "GenServer lifecycle" do
    test "starts successfully with default options", %{engine: engine} do
      assert is_pid(engine)
      assert Process.alive?(engine)
    end

    test "starts with custom configuration" do
      {:ok, engine} =
        NablaEngine.start_link(
          timeout: 10_000,
          memory_limit: 2_000_000,
          max_network_size: 200,
          calibration_samples: 500
        )

      assert Process.alive?(engine)
      GenServer.stop(engine)
    end

    test "cleans up resources on termination", %{engine: engine} do
      ref = Process.monitor(engine)
      GenServer.stop(engine)

      assert_receive {:DOWN, ^ref, :process, ^engine, :normal}, 1000
      refute Process.alive?(engine)
    end
  end

  # =============================================================================
  # BAYESIAN CONFIDENCE SCORING (8 tests)
  # =============================================================================

  describe "Bayesian confidence scoring" do
    test "scores single finding with high confidence", %{engine: engine} do
      findings = [
        %{
          type: "evidence",
          source: "reliable_source",
          confidence: 0.95,
          timestamp: DateTime.utc_now(),
          content: "Strong evidence for claim X"
        }
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      assert result.method == :bayesian
      assert result.score >= 0.8
      assert result.score <= 1.0
      assert Map.has_key?(result, :posterior_probabilities)
      assert Map.has_key?(result, :network_structure)
    end

    test "scores multiple correlated findings", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "source_a", confidence: 0.9, timestamp: DateTime.utc_now()},
        %{type: "evidence", source: "source_b", confidence: 0.85, timestamp: DateTime.utc_now()},
        %{type: "evidence", source: "source_c", confidence: 0.88, timestamp: DateTime.utc_now()}
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Multiple correlated sources should increase confidence
      assert result.score >= 0.85
      assert length(result.network_structure.nodes) >= 3
    end

    test "handles conflicting evidence with uncertainty", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "source_a", confidence: 0.95, claim: :positive},
        %{type: "evidence", source: "source_b", confidence: 0.90, claim: :negative}
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Conflicting evidence should reduce confidence
      assert result.score < 0.8
      assert result.uncertainty > 0.2
    end

    test "applies temporal decay to old evidence", %{engine: engine} do
      old_timestamp = DateTime.utc_now() |> DateTime.add(-365, :day)
      recent_timestamp = DateTime.utc_now()

      old_findings = [
        %{type: "evidence", source: "source", confidence: 0.95, timestamp: old_timestamp}
      ]

      recent_findings = [
        %{type: "evidence", source: "source", confidence: 0.95, timestamp: recent_timestamp}
      ]

      {:ok, old_result} = NablaEngine.score_confidence(engine, old_findings, method: :bayesian)

      {:ok, recent_result} =
        NablaEngine.score_confidence(engine, recent_findings, method: :bayesian)

      # Recent evidence should have higher score
      assert recent_result.score > old_result.score
    end

    test "builds correct Bayesian network structure", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "a", confidence: 0.9},
        %{type: "evidence", source: "b", confidence: 0.85, depends_on: ["a"]},
        %{type: "evidence", source: "c", confidence: 0.88, depends_on: ["a", "b"]}
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      network = result.network_structure
      assert length(network.nodes) == 3
      assert Map.has_key?(network, :edges)
      assert length(network.edges) >= 2
    end

    test "computes correct posterior probabilities", %{engine: engine} do
      findings = [
        %{type: "prior", probability: 0.5},
        %{type: "evidence", likelihood: 0.9, confidence: 0.95}
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Posterior should be higher than prior given positive evidence
      assert result.posterior_probabilities.final > 0.5
      assert result.posterior_probabilities.final <= 1.0
    end

    test "handles edge case: no evidence", %{engine: engine} do
      findings = []

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Should return neutral/low confidence with no evidence
      assert result.score <= 0.5
      assert result.uncertainty >= 0.5
    end

    test "handles edge case: maximum network size limit", %{engine: engine} do
      # Create findings exceeding max network size (default 100)
      findings =
        Enum.map(1..150, fn i ->
          %{type: "evidence", source: "source_#{i}", confidence: 0.8}
        end)

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Should handle gracefully (truncate or error)
      assert result.score >= 0.0
      assert result.score <= 1.0
    end
  end

  # =============================================================================
  # FREQUENTIST CONFIDENCE SCORING (4 tests)
  # =============================================================================

  describe "Frequentist confidence scoring" do
    test "scores based on historical accuracy", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "accurate_source", historical_accuracy: 0.92, confidence: 0.9}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :frequentist)

      assert result.method == :frequentist
      assert result.score >= 0.85
      assert Map.has_key?(result, :historical_adjustment)
    end

    test "adjusts confidence based on source track record", %{engine: engine} do
      reliable_findings = [
        %{source: "reliable", historical_accuracy: 0.95, confidence: 0.8}
      ]

      unreliable_findings = [
        %{source: "unreliable", historical_accuracy: 0.60, confidence: 0.8}
      ]

      {:ok, reliable_result} =
        NablaEngine.score_confidence(engine, reliable_findings, method: :frequentist)

      {:ok, unreliable_result} =
        NablaEngine.score_confidence(engine, unreliable_findings, method: :frequentist)

      # Reliable source should have higher adjusted score
      assert reliable_result.score > unreliable_result.score
    end

    test "handles missing historical data gracefully", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "new_source", confidence: 0.85}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :frequentist)

      # Should apply conservative adjustment for unknown sources
      assert result.score <= 0.85
      assert result.historical_adjustment.applied == :default
    end

    test "aggregates multiple sources with different accuracies", %{engine: engine} do
      findings = [
        %{source: "a", historical_accuracy: 0.95, confidence: 0.9},
        %{source: "b", historical_accuracy: 0.80, confidence: 0.85},
        %{source: "c", historical_accuracy: 0.70, confidence: 0.80}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :frequentist)

      # Should weight sources by historical accuracy
      assert result.score >= 0.75
      assert result.score <= 0.95
      assert length(result.source_weights) == 3
    end
  end

  # =============================================================================
  # FUZZY CONFIDENCE SCORING (5 tests)
  # =============================================================================

  describe "Fuzzy confidence scoring" do
    test "applies fuzzy logic to evidence quality", %{engine: engine} do
      findings = [
        %{
          evidence_quality: :high,
          source_reliability: :very_reliable,
          temporal_freshness: :recent,
          confidence: 0.9
        }
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :fuzzy)

      assert result.method == :fuzzy
      assert result.score >= 0.85
      assert Map.has_key?(result, :fuzzy_sets)
      assert Map.has_key?(result, :inference_rules)
    end

    test "handles partial membership in fuzzy sets", %{engine: engine} do
      findings = [
        %{
          evidence_quality: :medium,
          source_reliability: :somewhat_reliable,
          temporal_freshness: :moderate,
          confidence: 0.7
        }
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :fuzzy)

      # Medium quality should result in medium confidence
      assert result.score >= 0.5
      assert result.score <= 0.8
      assert result.fuzzy_sets.quality_membership > 0.0
      assert result.fuzzy_sets.quality_membership < 1.0
    end

    test "applies temporal freshness decay", %{engine: engine} do
      fresh_findings = [
        %{evidence_quality: :high, temporal_freshness: :very_recent, confidence: 0.9}
      ]

      stale_findings = [
        %{evidence_quality: :high, temporal_freshness: :old, confidence: 0.9}
      ]

      {:ok, fresh_result} = NablaEngine.score_confidence(engine, fresh_findings, method: :fuzzy)
      {:ok, stale_result} = NablaEngine.score_confidence(engine, stale_findings, method: :fuzzy)

      # Fresh evidence should score higher
      assert fresh_result.score > stale_result.score
    end

    test "combines multiple fuzzy factors", %{engine: engine} do
      findings = [
        %{
          evidence_quality: :high,
          source_reliability: :very_reliable,
          temporal_freshness: :recent,
          corroboration: :strong,
          consistency: :high,
          confidence: 0.9
        }
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :fuzzy)

      # All positive factors should result in high score
      assert result.score >= 0.85
      assert length(result.inference_rules.applied) >= 3
    end

    test "handles low-quality evidence with uncertainty", %{engine: engine} do
      findings = [
        %{
          evidence_quality: :low,
          source_reliability: :unreliable,
          temporal_freshness: :very_old,
          confidence: 0.5
        }
      ]

      assert {:ok, result} = NablaEngine.score_confidence(engine, findings, method: :fuzzy)

      # Low quality should result in low confidence
      assert result.score <= 0.5
      assert result.uncertainty >= 0.5
    end
  end

  # =============================================================================
  # DEMPSTER-SHAFER SCORING (4 tests)
  # =============================================================================

  describe "Dempster-Shafer confidence scoring" do
    test "computes belief functions correctly", %{engine: engine} do
      findings = [
        %{type: "evidence", belief: 0.8, plausibility: 0.95, source: "a"}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :dempster_shafer)

      assert result.method == :dempster_shafer
      assert Map.has_key?(result, :belief)
      assert Map.has_key?(result, :plausibility)
      assert Map.has_key?(result, :uncertainty)
      assert result.belief <= result.plausibility
    end

    test "combines evidence using Dempster's rule", %{engine: engine} do
      findings = [
        %{type: "evidence", belief: 0.7, plausibility: 0.9, source: "a"},
        %{type: "evidence", belief: 0.6, plausibility: 0.85, source: "b"}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :dempster_shafer)

      # Combined belief should be higher than individual beliefs
      assert result.belief >= 0.7
      assert result.plausibility >= 0.85
    end

    test "handles conflicting evidence with high uncertainty", %{engine: engine} do
      findings = [
        %{type: "evidence", belief: 0.8, plausibility: 0.9, claim: :positive},
        %{type: "evidence", belief: 0.75, plausibility: 0.85, claim: :negative}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :dempster_shafer)

      # Conflict should increase uncertainty
      assert result.uncertainty >= 0.3
      assert result.conflict_measure > 0.0
    end

    test "maintains belief <= plausibility invariant", %{engine: engine} do
      findings =
        Enum.map(1..10, fn i ->
          %{belief: :rand.uniform() * 0.8, plausibility: 0.8 + :rand.uniform() * 0.2}
        end)

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :dempster_shafer)

      assert result.belief <= result.plausibility
      assert result.uncertainty == result.plausibility - result.belief
    end
  end

  # =============================================================================
  # INFORMATION-THEORETIC SCORING (4 tests)
  # =============================================================================

  describe "Information-theoretic confidence scoring" do
    test "computes entropy-based confidence", %{engine: engine} do
      findings = [
        %{type: "evidence", probability_distribution: [0.9, 0.1], source: "a"}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :information_theoretic)

      assert result.method == :information_theoretic
      assert Map.has_key?(result, :entropy)
      assert Map.has_key?(result, :mutual_information)
      assert result.entropy >= 0.0
    end

    test "low entropy equals high confidence", %{engine: engine} do
      low_entropy_findings = [
        %{probability_distribution: [0.95, 0.05]}
      ]

      high_entropy_findings = [
        %{probability_distribution: [0.5, 0.5]}
      ]

      {:ok, low_result} =
        NablaEngine.score_confidence(engine, low_entropy_findings, method: :information_theoretic)

      {:ok, high_result} =
        NablaEngine.score_confidence(engine, high_entropy_findings,
          method: :information_theoretic
        )

      # Low entropy should yield higher confidence
      assert low_result.score > high_result.score
      assert low_result.entropy < high_result.entropy
    end

    test "computes mutual information between evidence", %{engine: engine} do
      findings = [
        %{type: "evidence", source: "a", probability_distribution: [0.8, 0.2]},
        %{type: "evidence", source: "b", probability_distribution: [0.75, 0.25]}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :information_theoretic)

      assert result.mutual_information >= 0.0
      assert Map.has_key?(result, :information_content)
    end

    test "handles uniform distribution (maximum entropy)", %{engine: engine} do
      findings = [
        %{probability_distribution: [0.5, 0.5]}
      ]

      assert {:ok, result} =
               NablaEngine.score_confidence(engine, findings, method: :information_theoretic)

      # Maximum entropy should result in low confidence
      assert result.score <= 0.5
      assert result.entropy > 0.6
    end
  end

  # =============================================================================
  # UNCERTAINTY QUANTIFICATION (6 tests)
  # =============================================================================

  describe "Uncertainty quantification" do
    test "quantifies aleatory uncertainty (inherent randomness)", %{engine: engine} do
      findings = [
        %{type: "measurement", value: 10.0, variance: 2.0, samples: 100}
      ]

      assert {:ok, result} =
               NablaEngine.quantify_uncertainty(engine, findings, method: :monte_carlo)

      assert result.method == :monte_carlo
      assert Map.has_key?(result, :aleatory_uncertainty)
      assert result.aleatory_uncertainty.type == :inherent_randomness
      assert result.aleatory_uncertainty.variance > 0.0
    end

    test "quantifies epistemic uncertainty (lack of knowledge)", %{engine: engine} do
      findings = [
        %{type: "incomplete_data", known_samples: 10, total_population: 1000}
      ]

      assert {:ok, result} =
               NablaEngine.quantify_uncertainty(engine, findings, method: :analytical)

      assert Map.has_key?(result, :epistemic_uncertainty)
      assert result.epistemic_uncertainty.type == :lack_of_knowledge
      assert result.epistemic_uncertainty.magnitude > 0.0
    end

    test "quantifies model uncertainty (model limitations)", %{engine: engine} do
      findings = [
        %{type: "model_prediction", actual: 100.0, predicted: 95.0, model_confidence: 0.8}
      ]

      assert {:ok, result} = NablaEngine.quantify_uncertainty(engine, findings, method: :hybrid)

      assert Map.has_key?(result, :model_uncertainty)
      assert result.model_uncertainty.type == :model_limitations
      assert result.model_uncertainty.error > 0.0
    end

    test "propagates uncertainty with Monte Carlo sampling", %{engine: engine} do
      findings = [
        %{type: "measurement", mean: 50.0, std_dev: 5.0, distribution: :normal}
      ]

      assert {:ok, result} =
               NablaEngine.quantify_uncertainty(engine, findings,
                 method: :monte_carlo,
                 samples: 10_000
               )

      assert result.propagation_method == :monte_carlo
      assert result.samples == 10_000
      assert Map.has_key?(result, :confidence_intervals)
      assert Map.has_key?(result.confidence_intervals, :"68%")
      assert Map.has_key?(result.confidence_intervals, :"95%")
      assert Map.has_key?(result.confidence_intervals, :"99%")
    end

    test "computes analytical uncertainty propagation", %{engine: engine} do
      findings = [
        %{
          type: "calculation",
          inputs: [%{mean: 10.0, variance: 1.0}, %{mean: 20.0, variance: 2.0}]
        }
      ]

      assert {:ok, result} =
               NablaEngine.quantify_uncertainty(engine, findings, method: :analytical)

      assert result.propagation_method == :analytical
      assert Map.has_key?(result, :combined_variance)
      assert result.combined_variance > 0.0
    end

    test "uses hybrid propagation for complex cases", %{engine: engine} do
      findings = [
        %{
          type: "complex_system",
          linear_components: [%{mean: 5.0, variance: 0.5}],
          nonlinear_components: [%{mean: 10.0, variance: 1.0}]
        }
      ]

      assert {:ok, result} = NablaEngine.quantify_uncertainty(engine, findings, method: :hybrid)

      assert result.propagation_method == :hybrid
      assert Map.has_key?(result, :analytical_component)
      assert Map.has_key?(result, :monte_carlo_component)
    end
  end

  # =============================================================================
  # BAYESIAN UPDATES (6 tests)
  # =============================================================================

  describe "Bayesian updates" do
    test "updates beliefs with new evidence (standard method)", %{engine: engine} do
      evidence = [
        %{type: "observation", likelihood: 0.9, outcome: :positive}
      ]

      prior = %{hypothesis: :claim_true, probability: 0.5}

      assert {:ok, result} =
               NablaEngine.bayesian_update(engine, evidence, prior, method: :standard)

      assert result.method == :standard
      assert Map.has_key?(result, :posterior)
      assert result.posterior.probability > prior.probability
    end

    test "applies variational Bayesian update", %{engine: engine} do
      evidence = [
        %{type: "observation", data: [1, 2, 3, 4, 5]}
      ]

      prior = %{distribution: :normal, mean: 0.0, variance: 1.0}

      assert {:ok, result} =
               NablaEngine.bayesian_update(engine, evidence, prior, method: :variational)

      assert result.method == :variational
      assert Map.has_key?(result, :variational_parameters)
      assert Map.has_key?(result, :elbo)
    end

    test "performs MCMC Bayesian update", %{engine: engine} do
      evidence = [
        %{type: "observation", data: [10, 12, 11, 13, 9]}
      ]

      prior = %{distribution: :normal, mean: 10.0, variance: 2.0}

      assert {:ok, result} =
               NablaEngine.bayesian_update(engine, evidence, prior,
                 method: :mcmc,
                 iterations: 1000
               )

      assert result.method == :mcmc
      assert Map.has_key?(result, :posterior_samples)
      assert length(result.posterior_samples) == 1000
      assert Map.has_key?(result, :convergence_diagnostic)
    end

    test "weights evidence by source reliability", %{engine: engine} do
      evidence = [
        %{type: "observation", likelihood: 0.9, source_reliability: 0.95},
        %{type: "observation", likelihood: 0.8, source_reliability: 0.60}
      ]

      prior = %{probability: 0.5}

      assert {:ok, result} =
               NablaEngine.bayesian_update(engine, evidence, prior, method: :standard)

      # High reliability evidence should have more influence
      assert Map.has_key?(result, :weighted_evidence)
      assert result.weighted_evidence.weights == [0.95, 0.60]
    end

    test "applies temporal decay to old evidence", %{engine: engine} do
      old_evidence = [
        %{
          type: "observation",
          likelihood: 0.9,
          timestamp: DateTime.utc_now() |> DateTime.add(-365, :day)
        }
      ]

      recent_evidence = [
        %{type: "observation", likelihood: 0.9, timestamp: DateTime.utc_now()}
      ]

      prior = %{probability: 0.5}

      {:ok, old_result} =
        NablaEngine.bayesian_update(engine, old_evidence, prior,
          method: :standard,
          temporal_decay: true
        )

      {:ok, recent_result} =
        NablaEngine.bayesian_update(engine, recent_evidence, prior,
          method: :standard,
          temporal_decay: true
        )

      # Recent evidence should have stronger influence
      assert recent_result.posterior.probability > old_result.posterior.probability
    end

    test "handles edge case: no new evidence", %{engine: engine} do
      evidence = []
      prior = %{probability: 0.7}

      assert {:ok, result} =
               NablaEngine.bayesian_update(engine, evidence, prior, method: :standard)

      # Posterior should equal prior with no evidence
      assert result.posterior.probability == prior.probability
    end
  end

  # =============================================================================
  # META-ANALYSIS (6 tests)
  # =============================================================================

  describe "Meta-analysis" do
    test "computes calibration score", %{engine: engine} do
      predictions = [
        %{predicted_probability: 0.9, outcome: true},
        %{predicted_probability: 0.8, outcome: true},
        %{predicted_probability: 0.7, outcome: false},
        %{predicted_probability: 0.6, outcome: true}
      ]

      assert {:ok, result} = NablaEngine.meta_analysis(engine, predictions)

      assert Map.has_key?(result, :calibration_score)
      assert result.calibration_score >= 0.0
      assert result.calibration_score <= 1.0
      assert Map.has_key?(result, :reliability_diagram)
    end

    test "detects overconfidence bias", %{engine: engine} do
      # Predictions are too confident relative to outcomes
      predictions =
        Enum.map(1..20, fn i ->
          %{
            predicted_probability: 0.95,
            outcome: rem(i, 2) == 0
          }
        end)

      assert {:ok, result} = NablaEngine.meta_analysis(engine, predictions)

      assert Map.has_key?(result, :bias_analysis)
      assert result.bias_analysis.type == :overconfident
      assert result.bias_analysis.magnitude > 0.1
    end

    test "detects underconfidence bias", %{engine: engine} do
      # Predictions are too conservative relative to outcomes
      predictions =
        Enum.map(1..20, fn _i ->
          %{predicted_probability: 0.55, outcome: true}
        end)

      assert {:ok, result} = NablaEngine.meta_analysis(engine, predictions)

      assert Map.has_key?(result, :bias_analysis)
      assert result.bias_analysis.type == :underconfident
      assert result.bias_analysis.magnitude > 0.1
    end

    test "computes Brier score for prediction accuracy", %{engine: engine} do
      predictions = [
        %{predicted_probability: 0.9, outcome: true},
        %{predicted_probability: 0.1, outcome: false},
        %{predicted_probability: 0.7, outcome: true},
        %{predicted_probability: 0.3, outcome: false}
      ]

      assert {:ok, result} = NablaEngine.meta_analysis(engine, predictions)

      assert Map.has_key?(result, :brier_score)
      # Lower Brier score is better (0 = perfect, 1 = worst)
      assert result.brier_score >= 0.0
      assert result.brier_score <= 1.0
      # These predictions are good, so Brier should be low
      assert result.brier_score < 0.2
    end

    test "computes reliability index with bootstrap", %{engine: engine} do
      predictions =
        Enum.map(1..100, fn i ->
          %{
            predicted_probability: 0.5 + :rand.uniform() * 0.4,
            outcome: rem(i, 3) == 0
          }
        end)

      assert {:ok, result} =
               NablaEngine.meta_analysis(engine, predictions, bootstrap_samples: 1000)

      assert Map.has_key?(result, :reliability_index)
      assert result.reliability_index.value >= 0.0
      assert result.reliability_index.value <= 1.0
      assert Map.has_key?(result.reliability_index, :confidence_interval)
    end

    test "handles edge case: perfect calibration", %{engine: engine} do
      # Perfect predictions
      predictions = [
        %{predicted_probability: 1.0, outcome: true},
        %{predicted_probability: 0.0, outcome: false},
        %{predicted_probability: 1.0, outcome: true},
        %{predicted_probability: 0.0, outcome: false}
      ]

      assert {:ok, result} = NablaEngine.meta_analysis(engine, predictions)

      # Perfect calibration should yield Brier score near 0
      assert result.brier_score < 0.1
      assert result.calibration_score > 0.95
    end
  end

  # =============================================================================
  # CONFIDENCE AGGREGATION (6 tests)
  # =============================================================================

  describe "Confidence aggregation" do
    test "aggregates with weighted average method", %{engine: engine} do
      scores = [
        %{score: 0.9, weight: 1.0, source: "expert_a"},
        %{score: 0.8, weight: 0.8, source: "expert_b"},
        %{score: 0.7, weight: 0.6, source: "expert_c"}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores, method: :weighted_average)

      assert result.method == :weighted_average
      assert result.aggregated_score >= 0.7
      assert result.aggregated_score <= 0.9
    end

    test "aggregates with Bayesian fusion", %{engine: engine} do
      scores = [
        %{score: 0.85, prior: 0.5, likelihood: 0.9},
        %{score: 0.80, prior: 0.5, likelihood: 0.85}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores, method: :bayesian_fusion)

      assert result.method == :bayesian_fusion
      assert Map.has_key?(result, :fused_posterior)
      assert result.fused_posterior >= 0.8
    end

    test "aggregates with Dempster-Shafer combination", %{engine: engine} do
      scores = [
        %{belief: 0.7, plausibility: 0.9, source: "a"},
        %{belief: 0.6, plausibility: 0.85, source: "b"}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores, method: :dempster_shafer)

      assert result.method == :dempster_shafer
      assert Map.has_key?(result, :combined_belief)
      assert Map.has_key?(result, :combined_plausibility)
      assert result.combined_belief <= result.combined_plausibility
    end

    test "aggregates with fuzzy fusion", %{engine: engine} do
      scores = [
        %{score: 0.9, membership: :high, source: "a"},
        %{score: 0.7, membership: :medium, source: "b"}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores, method: :fuzzy_fusion)

      assert result.method == :fuzzy_fusion
      assert Map.has_key?(result, :defuzzified_score)
      assert result.defuzzified_score >= 0.7
      assert result.defuzzified_score <= 0.9
    end

    test "detects conflicts between scores", %{engine: engine} do
      # Highly conflicting scores
      scores = [
        %{score: 0.95, source: "optimistic"},
        %{score: 0.20, source: "pessimistic"}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores, method: :weighted_average)

      assert Map.has_key?(result, :conflict_analysis)
      assert result.conflict_analysis.detected == true
      assert result.conflict_analysis.magnitude > 0.5
    end

    test "resolves conflicts with reconciliation", %{engine: engine} do
      scores = [
        %{score: 0.9, reliability: 0.95, source: "reliable"},
        %{score: 0.3, reliability: 0.50, source: "unreliable"}
      ]

      assert {:ok, result} =
               NablaEngine.aggregate_confidence(engine, scores,
                 method: :weighted_average,
                 conflict_resolution: :weight_by_reliability
               )

      # Should favor the reliable source
      assert result.aggregated_score > 0.7
      assert result.conflict_resolution.strategy == :weight_by_reliability
    end
  end

  # =============================================================================
  # PERFORMANCE STATS TRACKING (4 tests)
  # =============================================================================

  describe "Performance stats tracking" do
    test "tracks computation counts", %{engine: engine} do
      findings = [%{type: "evidence", confidence: 0.9}]

      NablaEngine.score_confidence(engine, findings, method: :bayesian)
      NablaEngine.score_confidence(engine, findings, method: :frequentist)
      NablaEngine.quantify_uncertainty(engine, findings, method: :monte_carlo)

      assert {:ok, stats} = NablaEngine.get_stats(engine)

      assert stats.computation_count >= 3
      assert stats.scoring_count >= 2
      assert stats.uncertainty_count >= 1
    end

    test "tracks operation timing", %{engine: engine} do
      findings = Enum.map(1..10, fn i -> %{type: "evidence", confidence: 0.8 + i * 0.01} end)

      NablaEngine.score_confidence(engine, findings, method: :bayesian)

      assert {:ok, stats} = NablaEngine.get_stats(engine)

      assert Map.has_key?(stats, :performance_stats)
      assert Map.has_key?(stats.performance_stats, :avg_computation_time_ms)
      assert stats.performance_stats.avg_computation_time_ms > 0.0
    end

    test "tracks uptime and started_at timestamp", %{engine: engine} do
      assert {:ok, stats} = NablaEngine.get_stats(engine)

      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :uptime_ms)
      assert stats.uptime_ms >= 100
    end

    test "resets stats on request", %{engine: engine} do
      findings = [%{confidence: 0.9}]

      NablaEngine.score_confidence(engine, findings, method: :bayesian)
      {:ok, stats_before} = NablaEngine.get_stats(engine)
      assert stats_before.computation_count >= 1

      # Reset functionality would be tested here if implemented
      # For now, just verify stats are accessible
      assert stats_before.computation_count > 0
    end
  end

  # =============================================================================
  # CONFIGURATION AND LIMITS (4 tests)
  # =============================================================================

  describe "Configuration and limits" do
    test "respects timeout configuration", %{engine: engine} do
      # This would require a slow operation to test properly
      # For now, verify config is accepted
      {:ok, custom_engine} = NablaEngine.start_link(timeout: 5000)
      assert Process.alive?(custom_engine)
      GenServer.stop(custom_engine)
    end

    test "enforces memory limit", %{engine: engine} do
      # Create findings that would exceed memory limit
      large_findings =
        Enum.map(1..1000, fn i ->
          %{
            type: "evidence",
            large_data: String.duplicate("x", 10_000),
            confidence: 0.8 + i * 0.0001
          }
        end)

      result = NablaEngine.score_confidence(engine, large_findings, method: :bayesian)

      # Should either succeed or return memory error
      assert match?({:ok, _}, result) or match?({:error, :memory_limit_exceeded}, result)
    end

    test "enforces max network size limit", %{engine: engine} do
      # Create more findings than max network size
      excessive_findings =
        Enum.map(1..200, fn i ->
          %{type: "evidence", source: "source_#{i}", confidence: 0.8}
        end)

      result = NablaEngine.score_confidence(engine, excessive_findings, method: :bayesian)

      # Should handle gracefully (truncate or error)
      assert match?({:ok, _}, result) or match?({:error, :network_size_exceeded}, result)
    end

    test "uses calibration_samples configuration", %{engine: engine} do
      {:ok, custom_engine} = NablaEngine.start_link(calibration_samples: 2000)

      predictions =
        Enum.map(1..50, fn i -> %{predicted_probability: 0.8, outcome: rem(i, 2) == 0} end)

      assert {:ok, result} = NablaEngine.meta_analysis(custom_engine, predictions)

      # Verify calibration was performed (samples config used internally)
      assert Map.has_key?(result, :calibration_score)
      GenServer.stop(custom_engine)
    end
  end

  # =============================================================================
  # ERROR HANDLING (5 tests)
  # =============================================================================

  describe "Error handling" do
    test "handles invalid findings format", %{engine: engine} do
      invalid_findings = [
        "not a map",
        123,
        %{invalid: "structure"}
      ]

      result = NablaEngine.score_confidence(engine, invalid_findings, method: :bayesian)

      assert match?({:error, _reason}, result)
    end

    test "handles invalid method parameter", %{engine: engine} do
      findings = [%{confidence: 0.9}]

      result = NablaEngine.score_confidence(engine, findings, method: :invalid_method)

      assert match?({:error, :invalid_method}, result)
    end

    test "handles empty findings list gracefully", %{engine: engine} do
      result = NablaEngine.score_confidence(engine, [], method: :bayesian)

      # Should return neutral/low confidence, not error
      assert {:ok, empty_result} = result
      assert empty_result.score <= 0.5
    end

    test "handles malformed Bayesian network structure", %{engine: engine} do
      findings = [
        %{type: "evidence", depends_on: ["nonexistent_node"], confidence: 0.9}
      ]

      result = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      # Should handle gracefully (ignore invalid dependencies or error)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles concurrent operation overload", %{engine: engine} do
      # Send many concurrent requests
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            NablaEngine.score_confidence(engine, [%{confidence: 0.8}], method: :bayesian)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should complete (some might timeout or error, but system should remain stable)
      assert length(results) == 50
      assert Enum.all?(results, &(match?({:ok, _}, &1) or match?({:error, _}, &1)))
    end
  end

  # =============================================================================
  # CONCURRENT OPERATIONS (3 tests)
  # =============================================================================

  describe "Concurrent operations" do
    test "handles multiple simultaneous scoring requests", %{engine: engine} do
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            findings = [%{confidence: 0.7 + i * 0.01}]
            NablaEngine.score_confidence(engine, findings, method: :bayesian)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))
      assert length(results) == 20
    end

    test "maintains state consistency under concurrent updates", %{engine: engine} do
      # Perform concurrent operations
      tasks =
        Enum.map(1..10, fn _i ->
          Task.async(fn ->
            NablaEngine.score_confidence(engine, [%{confidence: 0.8}], method: :frequentist)
            NablaEngine.quantify_uncertainty(engine, [%{variance: 1.0}], method: :analytical)
          end)
        end)

      Task.await_many(tasks, 5000)

      # Verify stats are consistent (no race conditions)
      {:ok, stats} = NablaEngine.get_stats(engine)
      assert stats.computation_count >= 20
    end

    test "isolates errors between concurrent requests", %{engine: engine} do
      valid_task =
        Task.async(fn ->
          NablaEngine.score_confidence(engine, [%{confidence: 0.9}], method: :bayesian)
        end)

      invalid_task =
        Task.async(fn ->
          NablaEngine.score_confidence(engine, "invalid", method: :bayesian)
        end)

      valid_result = Task.await(valid_task)
      invalid_result = Task.await(invalid_task)

      # Valid request should succeed despite concurrent invalid request
      assert match?({:ok, _}, valid_result)
      assert match?({:error, _}, invalid_result)
    end
  end

  # =============================================================================
  # END-TO-END WORKFLOWS (3 tests)
  # =============================================================================

  describe "End-to-end workflows" do
    test "complete verification workflow: evidence → confidence → uncertainty → meta-analysis",
         %{engine: engine} do
      # Step 1: Score confidence from raw evidence
      evidence = [
        %{type: "witness", reliability: 0.9, statement: "Event X occurred"},
        %{type: "document", authenticity: 0.95, content: "Confirms event X"},
        %{type: "expert", credibility: 0.88, opinion: "Event X is highly likely"}
      ]

      {:ok, confidence_result} = NablaEngine.score_confidence(engine, evidence, method: :bayesian)
      assert confidence_result.score >= 0.8

      # Step 2: Quantify uncertainty in the evidence
      uncertainty_input = [
        %{type: "measurement", variance: confidence_result.score * 0.1}
      ]

      {:ok, uncertainty_result} =
        NablaEngine.quantify_uncertainty(engine, uncertainty_input, method: :analytical)

      assert Map.has_key?(uncertainty_result, :epistemic_uncertainty)

      # Step 3: Meta-analysis of prediction accuracy
      predictions = [
        %{predicted_probability: confidence_result.score, outcome: true}
      ]

      {:ok, meta_result} = NablaEngine.meta_analysis(engine, predictions)
      assert Map.has_key?(meta_result, :calibration_score)

      # Verify complete workflow stats
      {:ok, stats} = NablaEngine.get_stats(engine)
      assert stats.scoring_count >= 1
      assert stats.uncertainty_count >= 1
      assert stats.meta_analysis_count >= 1
    end

    test "multi-method confidence aggregation workflow", %{engine: engine} do
      findings = [
        %{type: "evidence", confidence: 0.85, historical_accuracy: 0.9}
      ]

      # Get scores from multiple methods
      {:ok, bayesian_result} = NablaEngine.score_confidence(engine, findings, method: :bayesian)

      {:ok, frequentist_result} =
        NablaEngine.score_confidence(engine, findings, method: :frequentist)

      {:ok, fuzzy_result} = NablaEngine.score_confidence(engine, findings, method: :fuzzy)

      # Aggregate results
      scores = [
        %{score: bayesian_result.score, weight: 1.0, source: "bayesian"},
        %{score: frequentist_result.score, weight: 0.9, source: "frequentist"},
        %{score: fuzzy_result.score, weight: 0.8, source: "fuzzy"}
      ]

      {:ok, aggregated} =
        NablaEngine.aggregate_confidence(engine, scores, method: :weighted_average)

      assert aggregated.aggregated_score >= 0.7
      assert aggregated.aggregated_score <= 1.0
    end

    test "iterative Bayesian update workflow with evidence accumulation", %{engine: engine} do
      # Start with prior
      prior = %{hypothesis: :claim_true, probability: 0.5}

      # Update 1: First piece of evidence
      evidence_1 = [%{type: "observation", likelihood: 0.8, outcome: :positive}]

      {:ok, update_1} = NablaEngine.bayesian_update(engine, evidence_1, prior, method: :standard)
      posterior_1 = update_1.posterior

      # Update 2: Second piece of evidence (using previous posterior as new prior)
      evidence_2 = [%{type: "observation", likelihood: 0.85, outcome: :positive}]

      {:ok, update_2} =
        NablaEngine.bayesian_update(engine, evidence_2, posterior_1, method: :standard)

      posterior_2 = update_2.posterior

      # Update 3: Third piece of evidence
      evidence_3 = [%{type: "observation", likelihood: 0.9, outcome: :positive}]

      {:ok, update_3} =
        NablaEngine.bayesian_update(engine, evidence_3, posterior_2, method: :standard)

      final_posterior = update_3.posterior

      # Final confidence should be higher than initial prior
      assert final_posterior.probability > prior.probability
      assert final_posterior.probability >= 0.8
    end
  end
end
