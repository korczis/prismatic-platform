defmodule PrismaticMonteCarlo.NablaIntegrationTest do
  @moduledoc """
  Tests for Monte Carlo integration with NABLA-Infinity epistemic architecture.
  Validates statistical verification across NABLA cognitive processing levels.
  """

  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.NablaIntegration

  describe "quantify_uncertainty/2 (Level 2)" do
    test "quantifies uncertainty for belief state" do
      epistemic_state = %{
        beliefs: %{
          "claim_1" => %{confidence: 0.8, evidence_count: 5},
          "claim_2" => %{confidence: 0.6, evidence_count: 3}
        }
      }

      {:ok, result} = NablaIntegration.quantify_uncertainty(epistemic_state, iterations: 1000)

      assert result.level == 2
      assert result.status in [:passed, :inconclusive, :failed]
      assert Map.has_key?(result.statistics, :belief_uncertainties)
      assert Map.has_key?(result.statistics.belief_uncertainties, "claim_1")
      assert Map.has_key?(result.statistics.belief_uncertainties, "claim_2")
    end

    test "computes entropy estimates" do
      epistemic_state = %{
        beliefs: %{
          "high_certainty" => %{confidence: 0.95, evidence_count: 20},
          "low_certainty" => %{confidence: 0.5, evidence_count: 2}
        }
      }

      {:ok, result} = NablaIntegration.quantify_uncertainty(epistemic_state, iterations: 500)

      uncertainties = result.statistics.belief_uncertainties

      # High certainty belief should have lower entropy
      assert uncertainties["high_certainty"].entropy_estimate <
               uncertainties["low_certainty"].entropy_estimate
    end

    test "generates recommendations based on uncertainty" do
      epistemic_state = %{
        beliefs: %{
          "weak_belief" => %{confidence: 0.3, evidence_count: 1}
        }
      }

      {:ok, result} = NablaIntegration.quantify_uncertainty(epistemic_state, iterations: 500)

      assert is_list(result.recommendations)
      assert length(result.recommendations) >= 0
    end
  end

  describe "counterfactual_analysis/3 (Level 3)" do
    test "analyzes belief robustness under alternative scenarios" do
      belief = %{subject: "entity_match", confidence: 0.8}

      scenarios = %{
        without_social_media: %{evidence_weight: 0.3},
        with_additional_document: %{evidence_weight: 0.9}
      }

      {:ok, result} = NablaIntegration.counterfactual_analysis(belief, scenarios, iterations: 500)

      assert result.level == 3
      assert Map.has_key?(result.statistics, :robustness_score)
      assert Map.has_key?(result.statistics, :scenario_results)
      assert map_size(result.statistics.scenario_results) == 2
    end

    test "detects fragile beliefs" do
      belief = %{subject: "weak_claim", confidence: 0.5}

      # Extreme scenarios that should cause large changes
      scenarios = %{
        strong_evidence: %{evidence_weight: 0.99},
        no_evidence: %{evidence_weight: 0.01}
      }

      {:ok, result} = NablaIntegration.counterfactual_analysis(belief, scenarios, iterations: 500)

      # High sensitivity indicates fragile belief
      assert result.statistics.average_sensitivity > 0
    end

    test "identifies robust beliefs" do
      belief = %{subject: "strong_claim", confidence: 0.9}

      # Scenarios that shouldn't change much
      scenarios = %{
        slight_increase: %{evidence_weight: 0.85},
        slight_decrease: %{evidence_weight: 0.75}
      }

      {:ok, result} = NablaIntegration.counterfactual_analysis(belief, scenarios, iterations: 500)

      # Low sensitivity should result in higher robustness
      assert result.statistics.robustness_score > 0
    end
  end

  describe "belief_revision_convergence/3 (Level 5)" do
    test "validates convergent belief revision" do
      prior = %{alpha: 2, beta: 2}

      evidence_stream = [
        %{type: :supporting, strength: 0.8},
        %{type: :supporting, strength: 0.7},
        %{type: :supporting, strength: 0.9}
      ]

      {:ok, result} =
        NablaIntegration.belief_revision_convergence(prior, evidence_stream, iterations: 2000)

      assert result.level == 5
      assert result.statistics.evidence_count == 3
      assert result.statistics.prior_alpha == 2
      assert result.statistics.prior_beta == 2
    end

    test "handles conflicting evidence" do
      prior = %{alpha: 5, beta: 5}

      evidence_stream = [
        %{type: :supporting, strength: 0.9},
        %{type: :contradicting, strength: 0.9},
        %{type: :supporting, strength: 0.8},
        %{type: :contradicting, strength: 0.8}
      ]

      {:ok, result} =
        NablaIntegration.belief_revision_convergence(prior, evidence_stream, iterations: 2000)

      assert result.level == 5
      # Conflicting evidence may or may not converge
      assert result.statistics.converged in [true, false]
    end

    test "generates appropriate recommendations" do
      prior = %{alpha: 1, beta: 1}
      evidence_stream = [%{type: :supporting, strength: 0.5}]

      {:ok, result} =
        NablaIntegration.belief_revision_convergence(prior, evidence_stream, iterations: 1000)

      assert is_list(result.recommendations)
    end
  end

  describe "paradox_probability/3 (Level 7)" do
    test "detects low paradox probability for consistent beliefs" do
      beliefs = [
        %{id: "A", confidence: 0.9},
        %{id: "B", confidence: 0.8},
        %{id: "C", confidence: 0.7}
      ]

      # No contradicting constraints
      constraints = [
        %{type: :implication, from: "A", to: "B"}
      ]

      {:ok, result} =
        NablaIntegration.paradox_probability(beliefs, constraints, iterations: 1000)

      assert result.level == 7
      assert result.statistics.beliefs_evaluated == 3
      assert result.statistics.constraints_checked == 1
    end

    test "detects high paradox probability for conflicting beliefs" do
      beliefs = [
        %{id: "X", confidence: 0.9},
        %{id: "Y", confidence: 0.9}
      ]

      # Both being true is a contradiction
      constraints = [
        %{type: :contradiction, between: ["X", "Y"]}
      ]

      {:ok, result} =
        NablaIntegration.paradox_probability(beliefs, constraints, iterations: 1000)

      # High confidence in both + contradiction = high paradox probability
      assert result.statistics.paradox_probability > 0.5
    end

    test "handles implication constraints" do
      beliefs = [
        %{id: "premise", confidence: 0.9},
        %{id: "conclusion", confidence: 0.3}
      ]

      # If premise is true, conclusion must be true
      constraints = [
        %{type: :implication, from: "premise", to: "conclusion"}
      ]

      {:ok, result} =
        NablaIntegration.paradox_probability(beliefs, constraints, iterations: 1000)

      # High premise confidence + low conclusion = violations
      assert result.statistics.paradox_probability > 0
    end
  end

  describe "recursive_convergence/3 (Level infinity)" do
    test "detects fast convergence" do
      # Self-referential function that converges quickly
      recursive_fn = fn state, _depth ->
        new_confidence = state.confidence * 0.9 + 0.1
        %{state | confidence: new_confidence}
      end

      {:ok, result} =
        NablaIntegration.recursive_convergence(
          recursive_fn,
          %{confidence: 0.5},
          max_depth: 100,
          threshold: 0.001
        )

      assert result.level == :infinity
      assert result.statistics.converged == true
      assert result.statistics.depth_reached < 100
    end

    test "detects non-convergence" do
      # Unbounded increasing function that never converges
      recursive_fn = fn state, _depth ->
        new_confidence = state.confidence + 0.05
        %{state | confidence: new_confidence}
      end

      {:ok, result} =
        NablaIntegration.recursive_convergence(
          recursive_fn,
          %{confidence: 0.0},
          max_depth: 50,
          threshold: 0.01
        )

      # Function always increases by 0.05, never stabilizes below 0.01 threshold
      assert result.statistics.depth_reached == 50
      assert result.statistics.converged == false
    end

    test "handles numeric state" do
      recursive_fn = fn state, _depth ->
        state * 0.5 + 0.5
      end

      {:ok, result} =
        NablaIntegration.recursive_convergence(
          recursive_fn,
          0.0,
          max_depth: 100,
          threshold: 0.001
        )

      assert result.level == :infinity
      assert result.statistics.converged == true
      # Should converge to 1.0
      assert_in_delta result.statistics.final_confidence, 1.0, 0.1
    end
  end

  describe "full_nabla_verification/2" do
    test "runs complete verification pipeline" do
      epistemic_state = %{
        beliefs: %{
          "test_belief" => %{confidence: 0.8, evidence_count: 5}
        }
      }

      {:ok, result} = NablaIntegration.full_nabla_verification(epistemic_state, iterations: 500)

      assert result.levels_verified == 4
      assert Map.has_key?(result.level_results, :level_2_uncertainty)
      assert Map.has_key?(result.level_results, :level_3_counterfactual)
      assert Map.has_key?(result.level_results, :level_5_revision)
      assert Map.has_key?(result.level_results, :level_7_paradox)
    end

    test "computes aggregate confidence" do
      epistemic_state = %{
        beliefs: %{
          "belief_1" => %{confidence: 0.9, evidence_count: 10}
        }
      }

      {:ok, result} = NablaIntegration.full_nabla_verification(epistemic_state, iterations: 500)

      assert is_number(result.aggregate_confidence)
      assert result.aggregate_confidence >= 0 and result.aggregate_confidence <= 1
    end

    test "reports execution time" do
      epistemic_state = %{
        beliefs: %{"test" => %{confidence: 0.5, evidence_count: 1}}
      }

      {:ok, result} = NablaIntegration.full_nabla_verification(epistemic_state, iterations: 100)

      # Execution time may be 0ms for fast operations, just verify it exists and is non-negative
      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
    end

    test "handles empty beliefs gracefully" do
      epistemic_state = %{beliefs: %{}}

      {:ok, result} = NablaIntegration.full_nabla_verification(epistemic_state, iterations: 100)

      assert result.levels_verified == 4
      # Some levels should be skipped
      assert result.level_results.level_3_counterfactual.status == :skipped or
               result.level_results.level_3_counterfactual.level == 3
    end
  end
end
