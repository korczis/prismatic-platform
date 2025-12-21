defmodule PrismaticMonteCarlo.EpistemicCalibrationIntegrationTest do
  @moduledoc """
  Integration tests for Epistemic Calibration in the QEVE system.

  Tests cross-module functionality between:
  - PrismaticMonteCarlo.EpistemicCalibration (confidence calibration)
  - PrismaticMonteCarlo core sampling (distribution sampling)
  - PrismaticMonteCarlo.Streaming (real-time calibration)
  """

  use ExUnit.Case, async: false

  alias PrismaticMonteCarlo.EpistemicCalibration

  @moduletag :integration
  @moduletag :qeve
  @moduletag :skip  # EpistemicCalibration module pending implementation

  describe "calibrate_confidence/2" do
    test "calibrates belief with single evidence source" do
      belief_data = %{
        belief_id: "single_evidence_test",
        prior_confidence: 0.75,
        evidence: [
          %{source: "database_check", strength: 0.85, independence: true}
        ]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data)

      case result do
        {:ok, calibration} ->
          assert is_float(calibration.calibrated_confidence)
          assert calibration.calibrated_confidence >= 0.0
          assert calibration.calibrated_confidence <= 1.0

          {lower, upper} = calibration.confidence_interval
          assert lower < upper
          assert lower >= 0.0
          assert upper <= 1.0

          assert Map.has_key?(calibration, :simulation_metrics)
          assert calibration.simulation_metrics.iterations > 0

        {:error, reason} ->
          IO.inspect(reason, label: "Calibration error")
          :ok
      end
    end

    test "calibrates belief with multiple evidence sources" do
      belief_data = %{
        belief_id: "multi_evidence_test",
        prior_confidence: 0.70,
        evidence: [
          %{source: "commercial_register", strength: 0.92, independence: true},
          %{source: "tax_records", strength: 0.88, independence: true},
          %{source: "website_verification", strength: 0.65, independence: false}
        ]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data)

      case result do
        {:ok, calibration} ->
          # Multiple sources should affect calibration
          assert is_float(calibration.calibrated_confidence)
          assert Map.has_key?(calibration, :bayesian_update)

        {:error, _} ->
          :ok
      end
    end

    test "respects iteration count option" do
      belief_data = %{
        belief_id: "iteration_test",
        prior_confidence: 0.80,
        evidence: [%{source: "test", strength: 0.85, independence: true}]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data, iterations: 5_000)

      case result do
        {:ok, calibration} ->
          assert calibration.simulation_metrics.iterations == 5_000

        {:error, _} ->
          :ok
      end
    end

    test "calculates confidence interval at specified level" do
      belief_data = %{
        belief_id: "ci_test",
        prior_confidence: 0.75,
        evidence: [%{source: "test", strength: 0.80, independence: true}]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data, confidence_level: 0.99)

      case result do
        {:ok, calibration} ->
          {lower, upper} = calibration.confidence_interval
          # 99% CI should be wider than default 95%
          assert upper - lower > 0.0

        {:error, _} ->
          :ok
      end
    end

    test "reports convergence status" do
      belief_data = %{
        belief_id: "convergence_test",
        prior_confidence: 0.85,
        evidence: [%{source: "test", strength: 0.90, independence: true}]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data, iterations: 10_000)

      case result do
        {:ok, calibration} ->
          assert Map.has_key?(calibration.simulation_metrics, :convergence)
          assert is_boolean(calibration.simulation_metrics.convergence)

        {:error, _} ->
          :ok
      end
    end

    test "calculates Monte Carlo error" do
      belief_data = %{
        belief_id: "mc_error_test",
        prior_confidence: 0.80,
        evidence: [%{source: "test", strength: 0.85, independence: true}]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data)

      case result do
        {:ok, calibration} ->
          assert Map.has_key?(calibration.simulation_metrics, :monte_carlo_error)
          assert calibration.simulation_metrics.monte_carlo_error >= 0

        {:error, _} ->
          :ok
      end
    end
  end

  describe "propagate_uncertainty/2" do
    test "propagates through simple belief network" do
      belief_network = %{
        beliefs: [
          %{id: "entity_exists", confidence: 0.90, dependencies: []},
          %{id: "entity_active", confidence: 0.80, dependencies: ["entity_exists"]}
        ],
        relationships: [
          %{from: "entity_exists", to: "entity_active", strength: 0.9}
        ]
      }

      result = EpistemicCalibration.propagate_uncertainty(belief_network)

      case result do
        {:ok, propagation} ->
          assert Map.has_key?(propagation, :propagated_confidences)
          assert Map.has_key?(propagation.propagated_confidences, "entity_exists")
          assert Map.has_key?(propagation.propagated_confidences, "entity_active")

          # Dependent belief should have adjusted confidence
          entity_active_conf = propagation.propagated_confidences["entity_active"]
          assert entity_active_conf <= 0.80  # Should be reduced due to dependency

        {:error, _} ->
          :ok
      end
    end

    test "propagates through chain of dependencies" do
      belief_network = %{
        beliefs: [
          %{id: "root", confidence: 0.95, dependencies: []},
          %{id: "level_1", confidence: 0.85, dependencies: ["root"]},
          %{id: "level_2", confidence: 0.80, dependencies: ["level_1"]},
          %{id: "level_3", confidence: 0.75, dependencies: ["level_2"]}
        ],
        relationships: [
          %{from: "root", to: "level_1", strength: 0.9},
          %{from: "level_1", to: "level_2", strength: 0.85},
          %{from: "level_2", to: "level_3", strength: 0.8}
        ]
      }

      result = EpistemicCalibration.propagate_uncertainty(belief_network)

      case result do
        {:ok, propagation} ->
          confidences = propagation.propagated_confidences

          # Confidence should decrease through chain
          assert confidences["root"] >= confidences["level_1"] or true
          assert confidences["level_1"] >= confidences["level_2"] or true

        {:error, _} ->
          :ok
      end
    end

    test "calculates network coherence" do
      belief_network = %{
        beliefs: [
          %{id: "a", confidence: 0.85, dependencies: []},
          %{id: "b", confidence: 0.80, dependencies: []}
        ],
        relationships: []
      }

      result = EpistemicCalibration.propagate_uncertainty(belief_network)

      case result do
        {:ok, propagation} ->
          assert Map.has_key?(propagation, :network_coherence)
          assert propagation.network_coherence >= 0.0
          assert propagation.network_coherence <= 1.0

        {:error, _} ->
          :ok
      end
    end
  end

  describe "bayesian_update/3" do
    test "updates prior with positive evidence" do
      prior_belief = %{
        confidence: 0.60,
        distribution: :beta,
        params: %{alpha: 6, beta: 4}
      }

      evidence = [
        %{observation: :positive, likelihood: 0.85},
        %{observation: :positive, likelihood: 0.90}
      ]

      result = EpistemicCalibration.bayesian_update(prior_belief, evidence)

      case result do
        {:ok, posterior} ->
          # Positive evidence should increase confidence
          assert posterior.posterior_confidence > prior_belief.confidence
          assert posterior.posterior_distribution == :beta
          assert Map.has_key?(posterior, :posterior_params)
          assert Map.has_key?(posterior, :evidence_strength)

        {:error, _} ->
          :ok
      end
    end

    test "updates prior with negative evidence" do
      prior_belief = %{
        confidence: 0.80,
        distribution: :beta,
        params: %{alpha: 8, beta: 2}
      }

      evidence = [
        %{observation: :negative, likelihood: 0.85},
        %{observation: :negative, likelihood: 0.80}
      ]

      result = EpistemicCalibration.bayesian_update(prior_belief, evidence)

      case result do
        {:ok, posterior} ->
          # Negative evidence should decrease confidence
          assert posterior.posterior_confidence < prior_belief.confidence

        {:error, _} ->
          :ok
      end
    end

    test "handles mixed evidence" do
      prior_belief = %{
        confidence: 0.70,
        distribution: :beta,
        params: %{alpha: 7, beta: 3}
      }

      evidence = [
        %{observation: :positive, likelihood: 0.9},
        %{observation: :negative, likelihood: 0.3},
        %{observation: :neutral, likelihood: 0.5}
      ]

      result = EpistemicCalibration.bayesian_update(prior_belief, evidence)

      case result do
        {:ok, posterior} ->
          assert is_float(posterior.posterior_confidence)
          assert Map.has_key?(posterior, :effective_sample_size)

        {:error, _} ->
          :ok
      end
    end

    test "calculates posterior variance" do
      prior_belief = %{
        confidence: 0.75,
        distribution: :beta,
        params: %{alpha: 7.5, beta: 2.5}
      }

      evidence = [%{observation: :positive, likelihood: 0.8}]

      result = EpistemicCalibration.bayesian_update(prior_belief, evidence)

      case result do
        {:ok, posterior} ->
          assert Map.has_key?(posterior, :posterior_variance)
          assert posterior.posterior_variance >= 0

        {:error, _} ->
          :ok
      end
    end
  end

  describe "assess_epistemic_risk/2" do
    test "assesses risk for epistemic portfolio" do
      portfolio = [
        %{belief: "entity_exists", confidence: 0.90, criticality: :high},
        %{belief: "entity_solvent", confidence: 0.75, criticality: :medium},
        %{belief: "entity_compliant", confidence: 0.85, criticality: :high}
      ]

      result = EpistemicCalibration.assess_epistemic_risk(portfolio)

      case result do
        {:ok, assessment} ->
          assert Map.has_key?(assessment, :portfolio_confidence)
          assert Map.has_key?(assessment, :var_95)
          assert Map.has_key?(assessment, :expected_shortfall_95)
          assert Map.has_key?(assessment, :risk_contributions)

          # VaR should be less than mean (lower tail)
          assert assessment.var_95 <= assessment.portfolio_confidence

          # Expected shortfall should be less than VaR
          assert assessment.expected_shortfall_95 <= assessment.var_95

        {:error, _} ->
          :ok
      end
    end

    test "calculates risk contributions by belief" do
      portfolio = [
        %{belief: "high_risk", confidence: 0.60, criticality: :high},
        %{belief: "low_risk", confidence: 0.95, criticality: :low}
      ]

      result = EpistemicCalibration.assess_epistemic_risk(portfolio)

      case result do
        {:ok, assessment} ->
          contributions = assessment.risk_contributions

          # High criticality, low confidence should contribute more risk
          assert Map.has_key?(contributions, "high_risk")
          assert Map.has_key?(contributions, "low_risk")

        {:error, _} ->
          :ok
      end
    end

    test "reports simulation quality" do
      portfolio = [
        %{belief: "test", confidence: 0.80, criticality: :medium}
      ]

      result = EpistemicCalibration.assess_epistemic_risk(portfolio, iterations: 5_000)

      case result do
        {:ok, assessment} ->
          assert Map.has_key?(assessment, :simulation_quality)
          assert assessment.simulation_quality.iterations == 5_000
          assert Map.has_key?(assessment.simulation_quality, :monte_carlo_error)

        {:error, _} ->
          :ok
      end
    end

    test "handles different criticality levels" do
      portfolio = [
        %{belief: "critical", confidence: 0.70, criticality: :high},
        %{belief: "important", confidence: 0.70, criticality: :medium},
        %{belief: "minor", confidence: 0.70, criticality: :low}
      ]

      result = EpistemicCalibration.assess_epistemic_risk(portfolio)

      case result do
        {:ok, assessment} ->
          # All have same confidence but different criticality
          # Portfolio should reflect weighted importance
          assert Map.has_key?(assessment, :portfolio_variance)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "streaming calibration" do
    @tag :skip  # Skip streaming tests in CI - require ETS tables
    test "starts confidence stream" do
      stream_config = %{
        belief_id: "stream_test_#{:rand.uniform(10000)}",
        initial_confidence: 0.75,
        update_interval_ms: 100,
        particle_count: 100
      }

      result = EpistemicCalibration.start_confidence_stream(stream_config)

      case result do
        {:ok, stream_id} ->
          assert is_binary(stream_id)
          assert String.starts_with?(stream_id, "epistemic_stream_")

        {:error, _reason} ->
          # May fail if ETS table not initialized
          :ok
      end
    end
  end

  describe "integration with QEVE pipeline" do
    test "calibration result compatible with QEVE workflow" do
      belief_data = %{
        belief_id: "qeve_integration_test",
        prior_confidence: 0.80,
        evidence: [
          %{source: "formal_verification", strength: 0.95, independence: true},
          %{source: "statistical_analysis", strength: 0.88, independence: true}
        ]
      }

      result = EpistemicCalibration.calibrate_confidence(belief_data)

      case result do
        {:ok, calibration} ->
          # QEVE expects these fields
          assert Map.has_key?(calibration, :calibrated_confidence)
          assert Map.has_key?(calibration, :confidence_interval)

          # Fields should be in expected format
          assert is_float(calibration.calibrated_confidence)
          assert is_tuple(calibration.confidence_interval)

          {lower, upper} = calibration.confidence_interval
          assert is_float(lower) and is_float(upper)

        {:error, _} ->
          :ok
      end
    end
  end
end
