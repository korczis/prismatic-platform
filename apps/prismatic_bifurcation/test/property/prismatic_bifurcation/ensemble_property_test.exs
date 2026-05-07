defmodule PrismaticBifurcation.EnsemblePropertyTest do
  @moduledoc """
  Property-based tests for the multi-detector consensus framework.

  Tests mathematical properties that must hold across all inputs:
  - Consensus confidence bounds
  - Agreement ratio bounds
  - Reliability update monotonicity
  - Algorithm consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Ensemble

  # ============================================================================
  # Generators
  # ============================================================================

  defp confidence_gen do
    float(min: 0.0, max: 1.0)
  end

  defp bifurcation_type_gen do
    one_of([
      constant(:hopf),
      constant(:saddle_node),
      constant(:pitchfork),
      constant(:period_doubling),
      constant(:transcritical),
      constant(:neimark_sacker),
      constant(:crisis),
      constant(:none)
    ])
  end

  defp valid_detector_result_gen do
    gen all detector_name <- atom(:alphanumeric),
            bifurcation_type <- one_of([
              constant(:hopf),
              constant(:saddle_node),
              constant(:pitchfork),
              constant(:period_doubling)
            ]),
            confidence <- float(min: 0.3, max: 1.0),
            execution_time <- integer(100..10_000) do
      %{
        detector: detector_name,
        bifurcation_type: bifurcation_type,
        confidence: confidence,
        evidence: %{},
        execution_time_us: execution_time,
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp results_list_gen(min_length \\ 1) do
    list_of(valid_detector_result_gen(), min_length: min_length, max_length: 10)
  end

  defp config_gen do
    gen all min_agreement <- float(min: 0.1, max: 0.9),
            confidence_threshold <- float(min: 0.1, max: 0.5),
            algorithm <- one_of([
              constant(:majority),
              constant(:weighted),
              constant(:bayesian),
              constant(:confidence_threshold)
            ]) do
      Ensemble.new(
        consensus_algorithm: algorithm,
        min_agreement: min_agreement,
        confidence_threshold: confidence_threshold
      )
    end
  end

  defp majority_config_gen do
    constant(Ensemble.new(consensus_algorithm: :majority, min_agreement: 0.3))
  end

  defp weighted_config_gen do
    constant(Ensemble.new(consensus_algorithm: :weighted, min_agreement: 0.3))
  end

  defp adaptive_enabled_config_gen do
    constant(Ensemble.new(adaptive_threshold: true))
  end

  defp adaptive_disabled_config_gen do
    constant(Ensemble.new(adaptive_threshold: false))
  end

  # ============================================================================
  # Configuration Properties
  # ============================================================================

  describe "configuration properties" do
    property "new/1 always produces valid configuration" do
      check all min_agreement <- float(min: 0.0, max: 1.0),
                confidence_threshold <- float(min: 0.0, max: 1.0),
                timeout <- integer(100..60_000) do
        config =
          Ensemble.new(
            min_agreement: min_agreement,
            confidence_threshold: confidence_threshold,
            timeout_ms: timeout
          )

        assert config.min_agreement == min_agreement
        assert config.confidence_threshold == confidence_threshold
        assert config.timeout_ms == timeout
        assert is_struct(config, Ensemble)
      end
    end

    property "configuration preserves consensus algorithm" do
      check all algorithm <- one_of([
                  constant(:majority),
                  constant(:weighted),
                  constant(:bayesian),
                  constant(:confidence_threshold)
                ]) do
        config = Ensemble.new(consensus_algorithm: algorithm)
        assert config.consensus_algorithm == algorithm
      end
    end
  end

  # ============================================================================
  # Consensus Result Properties
  # ============================================================================

  describe "consensus result properties" do
    property "consensus confidence is always in [0, 1]" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert consensus.consensus_confidence >= 0.0
            assert consensus.consensus_confidence <= 1.0

          {:error, _} ->
            # Errors are acceptable for certain inputs
            true
        end
      end
    end

    property "agreement ratio is always in [0, 1]" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert consensus.agreement_ratio >= 0.0
            assert consensus.agreement_ratio <= 1.0

          {:error, _} ->
            true
        end
      end
    end

    property "participating detectors matches result count" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert consensus.participating_detectors == length(consensus.detector_results)

          {:error, _} ->
            true
        end
      end
    end

    property "consensus type is from input types or special types" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            input_types = Enum.map(results, & &1.bifurcation_type) |> Enum.uniq()
            valid_types = [:none, :unknown | input_types]
            assert consensus.consensus_type in valid_types

          {:error, _} ->
            true
        end
      end
    end

    property "meta_reliability is always in [0, 1]" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert consensus.meta_reliability >= 0.0
            assert consensus.meta_reliability <= 1.0

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Algorithm Consistency Properties
  # ============================================================================

  describe "algorithm consistency properties" do
    property "majority voting is deterministic" do
      check all results <- results_list_gen(3),
                config <- majority_config_gen() do
        result1 = Ensemble.compute_consensus(results, config)
        result2 = Ensemble.compute_consensus(results, config)

        # Same results should produce same consensus
        case {result1, result2} do
          {{:ok, c1}, {:ok, c2}} ->
            assert c1.consensus_type == c2.consensus_type
            assert_in_delta c1.consensus_confidence, c2.consensus_confidence, 0.001

          {{:error, e1}, {:error, e2}} ->
            assert e1 == e2

          _ ->
            flunk("Inconsistent results")
        end
      end
    end

    property "weighted voting is deterministic" do
      check all results <- results_list_gen(3),
                config <- weighted_config_gen() do
        result1 = Ensemble.compute_consensus(results, config)
        result2 = Ensemble.compute_consensus(results, config)

        case {result1, result2} do
          {{:ok, c1}, {:ok, c2}} ->
            assert c1.consensus_type == c2.consensus_type

          {{:error, e1}, {:error, e2}} ->
            assert e1 == e2

          _ ->
            flunk("Inconsistent results")
        end
      end
    end

    property "algorithm used matches configuration" do
      check all results <- results_list_gen(2),
                algorithm <- one_of([
                  constant(:majority),
                  constant(:weighted),
                  constant(:bayesian),
                  constant(:confidence_threshold)
                ]) do
        config = Ensemble.new(consensus_algorithm: algorithm, min_agreement: 0.3)

        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert consensus.algorithm_used == algorithm

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Reliability Update Properties
  # ============================================================================

  describe "reliability update properties" do
    property "success increases reliability" do
      check all initial_weight <- float(min: 0.2, max: 0.9),
                learning_rate <- float(min: 0.01, max: 0.3) do
        config = Ensemble.new(reliability_weights: %{test_detector: initial_weight})

        {:ok, updated} =
          Ensemble.update_reliability(config, :test_detector, true, learning_rate: learning_rate)

        new_weight = Map.get(updated.reliability_weights, :test_detector)
        assert new_weight >= initial_weight
      end
    end

    property "failure decreases reliability" do
      check all initial_weight <- float(min: 0.2, max: 0.9),
                learning_rate <- float(min: 0.01, max: 0.3) do
        config = Ensemble.new(reliability_weights: %{test_detector: initial_weight})

        {:ok, updated} =
          Ensemble.update_reliability(config, :test_detector, false, learning_rate: learning_rate)

        new_weight = Map.get(updated.reliability_weights, :test_detector)
        assert new_weight <= initial_weight
      end
    end

    property "reliability stays in [0.1, 1.0]" do
      check all initial_weight <- float(min: 0.1, max: 1.0),
                learning_rate <- float(min: 0.01, max: 0.9),
                success <- boolean() do
        config = Ensemble.new(reliability_weights: %{test_detector: initial_weight})

        {:ok, updated} =
          Ensemble.update_reliability(config, :test_detector, success, learning_rate: learning_rate)

        new_weight = Map.get(updated.reliability_weights, :test_detector)
        assert new_weight >= 0.1
        assert new_weight <= 1.0
      end
    end

    property "higher learning rate causes larger changes" do
      check all initial_weight <- float(min: 0.3, max: 0.7),
                success <- boolean() do
        config = Ensemble.new(reliability_weights: %{test_detector: initial_weight})

        {:ok, updated_slow} =
          Ensemble.update_reliability(config, :test_detector, success, learning_rate: 0.01)

        {:ok, updated_fast} =
          Ensemble.update_reliability(config, :test_detector, success, learning_rate: 0.3)

        slow_change = abs(Map.get(updated_slow.reliability_weights, :test_detector) - initial_weight)
        fast_change = abs(Map.get(updated_fast.reliability_weights, :test_detector) - initial_weight)

        assert fast_change >= slow_change
      end
    end
  end

  # ============================================================================
  # Conflict Resolution Properties
  # ============================================================================

  describe "conflict resolution properties" do
    property "conflict count is non-negative" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        {:ok, resolution} = Ensemble.resolve_conflicts(results, config)
        assert resolution.conflicts_identified >= 0
      end
    end

    property "conflicts_resolved <= conflicts_identified" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        {:ok, resolution} = Ensemble.resolve_conflicts(results, config)
        assert resolution.conflicts_resolved <= resolution.conflicts_identified
      end
    end

    property "original results preserved in resolution" do
      check all results <- results_list_gen(2),
                config <- config_gen() do
        {:ok, resolution} = Ensemble.resolve_conflicts(results, config)
        assert length(resolution.original_results) == length(results)
        assert length(resolution.resolved_results) == length(results)
      end
    end
  end

  # ============================================================================
  # Ensemble Validation Properties
  # ============================================================================

  describe "validation properties" do
    property "health status is always valid atom" do
      check all config <- config_gen() do
        # Using an empty detector list for simplicity
        health = Ensemble.validate_ensemble(config, [])
        assert health.status in [:healthy, :degraded, :critical]
      end
    end

    property "recommendations is always a list" do
      check all config <- config_gen() do
        health = Ensemble.validate_ensemble(config, [])
        assert is_list(health.recommendations)
      end
    end

    property "timestamp is present and recent" do
      check all config <- config_gen() do
        health = Ensemble.validate_ensemble(config, [])
        assert %DateTime{} = health.timestamp
        assert DateTime.diff(DateTime.utc_now(), health.timestamp, :second) < 10
      end
    end
  end

  # ============================================================================
  # Adaptive Threshold Properties
  # ============================================================================

  describe "adaptive threshold properties" do
    property "adaptive_threshold returns valid config" do
      check all config <- adaptive_enabled_config_gen(),
                history_length <- integer(0..10) do
        history = Enum.map(1..history_length, fn _ -> %{confidence: :rand.uniform()} end)
        {:ok, tuned} = Ensemble.adaptive_threshold(config, history)

        assert is_struct(tuned, Ensemble)
        assert tuned.confidence_threshold >= 0.0
        assert tuned.confidence_threshold <= 1.0
      end
    end

    property "disabled adaptive_threshold returns unchanged config" do
      check all config <- adaptive_disabled_config_gen() do
        {:ok, result} = Ensemble.adaptive_threshold(config, [%{confidence: 0.9}])
        assert result == config
      end
    end
  end

  # ============================================================================
  # Mathematical Invariants
  # ============================================================================

  describe "mathematical invariants" do
    property "unanimous agreement has agreement_ratio = 1.0" do
      check all bifurcation_type <- one_of([constant(:hopf), constant(:saddle_node)]),
                confidence <- float(min: 0.5, max: 1.0),
                count <- integer(2..5) do
        results =
          Enum.map(1..count, fn i ->
            %{
              detector: :"detector_#{i}",
              bifurcation_type: bifurcation_type,
              confidence: confidence,
              evidence: %{},
              execution_time_us: 1000,
              timestamp: DateTime.utc_now()
            }
          end)

        config = Ensemble.new(consensus_algorithm: :majority, min_agreement: 0.3)

        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert_in_delta consensus.agreement_ratio, 1.0, 0.001

          {:error, _} ->
            true
        end
      end
    end

    property "single detector has agreement_ratio = 1.0" do
      check all bifurcation_type <- one_of([constant(:hopf), constant(:saddle_node)]),
                confidence <- float(min: 0.5, max: 1.0) do
        results = [
          %{
            detector: :single,
            bifurcation_type: bifurcation_type,
            confidence: confidence,
            evidence: %{},
            execution_time_us: 1000,
            timestamp: DateTime.utc_now()
          }
        ]

        config = Ensemble.new(consensus_algorithm: :majority, min_agreement: 0.3)

        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            assert_in_delta consensus.agreement_ratio, 1.0, 0.001

          {:error, _} ->
            true
        end
      end
    end

    property "weighted consensus favors high reliability + high confidence" do
      check all low_conf <- float(min: 0.3, max: 0.5),
                high_conf <- float(min: 0.8, max: 1.0) do
        results = [
          %{
            detector: :high_rel_high_conf,
            bifurcation_type: :hopf,
            confidence: high_conf,
            evidence: %{},
            execution_time_us: 1000,
            timestamp: DateTime.utc_now()
          },
          %{
            detector: :low_rel_low_conf,
            bifurcation_type: :pitchfork,
            confidence: low_conf,
            evidence: %{},
            execution_time_us: 1000,
            timestamp: DateTime.utc_now()
          }
        ]

        config =
          Ensemble.new(
            consensus_algorithm: :weighted,
            min_agreement: 0.3,
            reliability_weights: %{high_rel_high_conf: 0.9, low_rel_low_conf: 0.3}
          )

        case Ensemble.compute_consensus(results, config) do
          {:ok, consensus} ->
            # High reliability + high confidence detector should win
            assert consensus.consensus_type == :hopf

          {:error, _} ->
            true
        end
      end
    end
  end
end
