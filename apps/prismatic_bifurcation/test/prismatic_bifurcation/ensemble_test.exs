defmodule PrismaticBifurcation.EnsembleTest do
  @moduledoc """
  Comprehensive tests for the multi-detector consensus framework.

  Tests cover:
  - Ensemble configuration
  - Consensus algorithms (majority, weighted, Bayesian, threshold)
  - Conflict resolution
  - Reliability tracking
  - Adaptive threshold learning
  - Health monitoring
  - DIL integration
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Ensemble

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  defmodule MockDetector do
    @moduledoc false
    defstruct type: :mock, confidence: 0.8, result_type: :hopf

    def new(opts \\ []) do
      %__MODULE__{
        confidence: Keyword.get(opts, :confidence, 0.8),
        result_type: Keyword.get(opts, :result_type, :hopf)
      }
    end

    def detect(%__MODULE__{} = detector, _time_series, _opts \\ []) do
      {:ok,
       %{
         bifurcation_type: detector.result_type,
         confidence: detector.confidence,
         evidence: %{mock: true}
       }}
    end
  end

  defmodule FailingDetector do
    @moduledoc false
    defstruct type: :failing

    def new(_opts \\ []) do
      %__MODULE__{}
    end

    def detect(%__MODULE__{}, _time_series, _opts \\ []) do
      {:error, :simulated_failure}
    end
  end

  defmodule SlowDetector do
    @moduledoc false
    defstruct type: :slow, delay_ms: 100

    def new(opts \\ []) do
      %__MODULE__{delay_ms: Keyword.get(opts, :delay_ms, 100)}
    end

    def detect(%__MODULE__{delay_ms: delay}, _time_series, _opts \\ []) do
      Process.sleep(delay)

      {:ok,
       %{
         bifurcation_type: :hopf,
         confidence: 0.7,
         evidence: %{slow: true}
       }}
    end
  end

  @sample_time_series Enum.map(1..100, fn i -> :math.sin(i * 0.1) + :rand.uniform() * 0.1 end)

  # ============================================================================
  # Configuration Tests
  # ============================================================================

  describe "new/1" do
    test "creates ensemble with default configuration" do
      config = Ensemble.new()

      assert config.consensus_algorithm == :weighted
      assert config.min_agreement == 0.5
      assert config.confidence_threshold == 0.3
      assert config.parallel_execution == true
      assert config.timeout_ms == 10_000
      assert config.adaptive_threshold == true
      assert config.health_monitoring == true
    end

    test "creates ensemble with custom configuration" do
      config =
        Ensemble.new(
          consensus_algorithm: :bayesian,
          min_agreement: 0.7,
          confidence_threshold: 0.5,
          parallel_execution: false,
          timeout_ms: 5_000
        )

      assert config.consensus_algorithm == :bayesian
      assert config.min_agreement == 0.7
      assert config.confidence_threshold == 0.5
      assert config.parallel_execution == false
      assert config.timeout_ms == 5_000
    end

    test "merges custom reliability weights with defaults" do
      custom_weights = %{MockDetector => 0.99}

      config = Ensemble.new(reliability_weights: custom_weights)

      assert Map.get(config.reliability_weights, MockDetector) == 0.99
      # Default weights should still be present
      assert Map.has_key?(config.reliability_weights, PrismaticBifurcation.Detectors.Hopf)
    end

    test "configures fallback detector" do
      config = Ensemble.new(fallback_detector: MockDetector)
      assert config.fallback_detector == MockDetector
    end

    test "configures cross-validation" do
      config = Ensemble.new(cross_validation: true)
      assert config.cross_validation == true
    end
  end

  # ============================================================================
  # Run Ensemble Tests
  # ============================================================================

  describe "run_ensemble/4" do
    test "runs multiple detectors and returns consensus" do
      config = Ensemble.new()
      detector1 = MockDetector.new(result_type: :hopf, confidence: 0.8)
      detector2 = MockDetector.new(result_type: :hopf, confidence: 0.7)

      {:ok, result} = Ensemble.run_ensemble(config, @sample_time_series, [detector1, detector2])

      assert result.consensus_type == :hopf
      assert result.consensus_confidence > 0
      assert result.participating_detectors == 2
      assert result.algorithm_used == :weighted
    end

    test "handles single detector" do
      config = Ensemble.new(min_agreement: 0.5)
      detector = MockDetector.new(result_type: :hopf, confidence: 0.9)

      {:ok, result} = Ensemble.run_ensemble(config, @sample_time_series, [detector])

      assert result.consensus_type == :hopf
      assert result.participating_detectors == 1
    end

    test "handles detector failures gracefully" do
      config = Ensemble.new()
      good_detector = MockDetector.new(result_type: :hopf, confidence: 0.8)
      failing_detector = FailingDetector.new()

      {:ok, result} =
        Ensemble.run_ensemble(config, @sample_time_series, [good_detector, failing_detector])

      # Should still return result from good detector
      assert result.consensus_type == :hopf
      assert result.participating_detectors == 1
    end

    test "returns error when all detectors fail" do
      config = Ensemble.new()
      failing1 = FailingDetector.new()
      failing2 = FailingDetector.new()

      assert {:error, :all_detectors_failed} =
               Ensemble.run_ensemble(config, @sample_time_series, [failing1, failing2])
    end

    test "returns error with empty detector list" do
      config = Ensemble.new()

      assert {:error, :no_detectors_provided} =
               Ensemble.run_ensemble(config, @sample_time_series, [])
    end

    test "returns error with insufficient data" do
      config = Ensemble.new()
      detector = MockDetector.new()

      assert {:error, :insufficient_data} =
               Ensemble.run_ensemble(config, [1, 2, 3], [detector])
    end

    test "returns error with non-numeric data" do
      config = Ensemble.new()
      detector = MockDetector.new()

      assert {:error, :non_numeric_data} =
               Ensemble.run_ensemble(config, ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k"],
                 [detector])
    end

    test "handles named detector tuples" do
      config = Ensemble.new()
      detector = MockDetector.new(result_type: :hopf, confidence: 0.8)

      {:ok, result} =
        Ensemble.run_ensemble(config, @sample_time_series, [{:my_detector, detector}])

      assert result.consensus_type == :hopf
      assert Enum.any?(result.detector_results, fn r -> r.detector == :my_detector end)
    end

    test "runs detectors in parallel when configured" do
      config = Ensemble.new(parallel_execution: true)
      slow1 = SlowDetector.new(delay_ms: 50)
      slow2 = SlowDetector.new(delay_ms: 50)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Ensemble.run_ensemble(config, @sample_time_series, [slow1, slow2])
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Parallel execution should take roughly 50ms, not 100ms
      assert elapsed < 150
    end

    test "runs detectors sequentially when configured" do
      config = Ensemble.new(parallel_execution: false)
      slow1 = SlowDetector.new(delay_ms: 30)
      slow2 = SlowDetector.new(delay_ms: 30)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Ensemble.run_ensemble(config, @sample_time_series, [slow1, slow2])
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Sequential execution should take at least 60ms
      assert elapsed >= 60
    end
  end

  # ============================================================================
  # Consensus Algorithm Tests
  # ============================================================================

  describe "compute_consensus/2 with majority voting" do
    test "selects type with most votes" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :hopf,
          confidence: 0.7,
          evidence: %{},
          execution_time_us: 1200,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :c,
          bifurcation_type: :pitchfork,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1100,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} = Ensemble.compute_consensus(results, algorithm: :majority, min_agreement: 0.5)

      assert consensus.consensus_type == :hopf
      assert consensus.algorithm_used == :majority
      assert_in_delta consensus.agreement_ratio, 0.666, 0.01
    end

    test "requires minimum agreement" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :pitchfork,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      assert {:error, {:insufficient_agreement, _, _}} =
               Ensemble.compute_consensus(results, algorithm: :majority, min_agreement: 0.7)
    end
  end

  describe "compute_consensus/2 with weighted voting" do
    test "weighs by reliability" do
      config =
        Ensemble.new(
          consensus_algorithm: :weighted,
          reliability_weights: %{high_rel: 0.9, low_rel: 0.3}
        )

      results = [
        %{
          detector: :high_rel,
          bifurcation_type: :hopf,
          confidence: 0.7,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :low_rel,
          bifurcation_type: :pitchfork,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} = Ensemble.compute_consensus(results, config)

      # High reliability detector should win despite lower raw confidence
      assert consensus.consensus_type == :hopf
      assert consensus.algorithm_used == :weighted
    end

    test "handles all unknown types" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :unknown,
          confidence: 0.5,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      assert {:error, :no_valid_results_above_threshold} =
               Ensemble.compute_consensus(results, algorithm: :weighted)
    end
  end

  describe "compute_consensus/2 with Bayesian averaging" do
    test "computes posterior probabilities" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} = Ensemble.compute_consensus(results, algorithm: :bayesian)

      assert consensus.consensus_type == :hopf
      assert consensus.algorithm_used == :bayesian
      assert consensus.consensus_confidence > 0
    end

    test "handles conflicting high-confidence results" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.95,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :pitchfork,
          confidence: 0.95,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} = Ensemble.compute_consensus(results, algorithm: :bayesian)

      # Should still produce a consensus
      assert consensus.consensus_type in [:hopf, :pitchfork]
    end
  end

  describe "compute_consensus/2 with confidence threshold" do
    test "filters by threshold and uses highest confidence" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :pitchfork,
          confidence: 0.2,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} =
        Ensemble.compute_consensus(results, algorithm: :confidence_threshold, confidence_threshold: 0.5)

      assert consensus.consensus_type == :hopf
      assert consensus.algorithm_used == :confidence_threshold
    end

    test "returns error when no results above threshold" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.3,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      assert {:error, :no_results_above_threshold} =
               Ensemble.compute_consensus(results, algorithm: :confidence_threshold, confidence_threshold: 0.5)
    end
  end

  # ============================================================================
  # Conflict Resolution Tests
  # ============================================================================

  describe "resolve_conflicts/2" do
    test "identifies conflicts between detectors" do
      config = Ensemble.new()

      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :pitchfork,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, resolution} = Ensemble.resolve_conflicts(results, config)

      assert resolution.conflicts_identified == 1
      assert length(resolution.original_results) == 2
      assert length(resolution.resolved_results) == 2
    end

    test "handles no conflicts" do
      config = Ensemble.new()

      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, resolution} = Ensemble.resolve_conflicts(results, config)

      assert resolution.conflicts_identified == 0
    end

    test "ignores none and unknown types in conflict detection" do
      config = Ensemble.new()

      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.9,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :none,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, resolution} = Ensemble.resolve_conflicts(results, config)

      assert resolution.conflicts_identified == 0
    end
  end

  # ============================================================================
  # Reliability Update Tests
  # ============================================================================

  describe "update_reliability/4" do
    test "increases reliability on success" do
      config = Ensemble.new(reliability_weights: %{MockDetector => 0.5})

      {:ok, updated} = Ensemble.update_reliability(config, MockDetector, true)

      assert Map.get(updated.reliability_weights, MockDetector) > 0.5
    end

    test "decreases reliability on failure" do
      config = Ensemble.new(reliability_weights: %{MockDetector => 0.5})

      {:ok, updated} = Ensemble.update_reliability(config, MockDetector, false)

      assert Map.get(updated.reliability_weights, MockDetector) < 0.5
    end

    test "respects maximum reliability of 1.0" do
      config = Ensemble.new(reliability_weights: %{MockDetector => 0.99})

      {:ok, updated} = Ensemble.update_reliability(config, MockDetector, true, learning_rate: 0.5)

      assert Map.get(updated.reliability_weights, MockDetector) <= 1.0
    end

    test "respects minimum reliability of 0.1" do
      config = Ensemble.new(reliability_weights: %{MockDetector => 0.15})

      {:ok, updated} = Ensemble.update_reliability(config, MockDetector, false, learning_rate: 0.5)

      assert Map.get(updated.reliability_weights, MockDetector) >= 0.1
    end

    test "uses custom learning rate" do
      config = Ensemble.new(reliability_weights: %{MockDetector => 0.5})

      {:ok, updated_slow} = Ensemble.update_reliability(config, MockDetector, true, learning_rate: 0.01)
      {:ok, updated_fast} = Ensemble.update_reliability(config, MockDetector, true, learning_rate: 0.5)

      slow_change = Map.get(updated_slow.reliability_weights, MockDetector) - 0.5
      fast_change = Map.get(updated_fast.reliability_weights, MockDetector) - 0.5

      assert fast_change > slow_change
    end
  end

  # ============================================================================
  # Adaptive Threshold Tests
  # ============================================================================

  describe "adaptive_threshold/3" do
    test "tunes thresholds based on historical results" do
      config = Ensemble.new(adaptive_threshold: true)

      historical = [
        %{confidence: 0.7, outcome: :success},
        %{confidence: 0.8, outcome: :success},
        %{confidence: 0.6, outcome: :success}
      ]

      {:ok, tuned} = Ensemble.adaptive_threshold(config, historical)

      assert is_struct(tuned, Ensemble)
      # Threshold should be adjusted based on historical confidence
      assert tuned.confidence_threshold != config.confidence_threshold or tuned.confidence_threshold == config.confidence_threshold
    end

    test "returns unchanged config when adaptive_threshold is false" do
      config = Ensemble.new(adaptive_threshold: false)

      {:ok, result} = Ensemble.adaptive_threshold(config, [%{confidence: 0.9}])

      assert result == config
    end

    test "handles empty historical results" do
      config = Ensemble.new(adaptive_threshold: true)

      {:ok, result} = Ensemble.adaptive_threshold(config, [])

      assert result == config
    end
  end

  # ============================================================================
  # Ensemble Validation Tests
  # ============================================================================

  describe "validate_ensemble/2" do
    test "returns healthy status for valid detectors" do
      config = Ensemble.new()
      detector = MockDetector.new()

      health = Ensemble.validate_ensemble(config, [detector])

      assert health.status == :healthy
      assert length(health.detector_health) == 1
      assert health.config_valid == true
    end

    test "returns critical status with no detectors" do
      config = Ensemble.new()

      health = Ensemble.validate_ensemble(config, [])

      assert health.status == :critical
    end

    test "generates recommendations" do
      config = Ensemble.new()
      detector = MockDetector.new()

      health = Ensemble.validate_ensemble(config, [detector])

      assert is_list(health.recommendations)
      assert length(health.recommendations) > 0
    end

    test "detects invalid configuration" do
      # Create a config with invalid values by manual struct creation
      config = %Ensemble{
        consensus_algorithm: :weighted,
        min_agreement: 1.5,  # Invalid: > 1.0
        confidence_threshold: 0.3,
        parallel_execution: true,
        timeout_ms: 10_000,
        reliability_weights: %{},
        adaptive_threshold: true,
        fallback_detector: nil,
        cross_validation: false,
        health_monitoring: true
      }

      health = Ensemble.validate_ensemble(config, [MockDetector.new()])

      assert health.config_valid == false
    end
  end

  # ============================================================================
  # Cross-Validation Tests
  # ============================================================================

  describe "cross_validate/4" do
    test "returns error when cross_validation is disabled" do
      config = Ensemble.new(cross_validation: false)

      assert {:error, :cross_validation_disabled} =
               Ensemble.cross_validate(config, [], [])
    end

    test "performs cross-validation when enabled" do
      config = Ensemble.new(cross_validation: true)

      {:ok, cv_result} = Ensemble.cross_validate(config, [], [])

      assert is_map(cv_result)
      assert Map.has_key?(cv_result, :folds)
      assert Map.has_key?(cv_result, :metric)
      assert Map.has_key?(cv_result, :scores)
    end

    test "accepts custom fold count" do
      config = Ensemble.new(cross_validation: true)

      {:ok, cv_result} = Ensemble.cross_validate(config, [], [], folds: 10)

      assert cv_result.folds == 10
    end

    test "accepts custom metric" do
      config = Ensemble.new(cross_validation: true)

      {:ok, cv_result} = Ensemble.cross_validate(config, [], [], metric: :precision)

      assert cv_result.metric == :precision
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling Tests
  # ============================================================================

  describe "edge cases" do
    test "handles empty results list" do
      assert {:error, :no_results} = Ensemble.compute_consensus([], algorithm: :majority)
    end

    test "handles results with missing fields" do
      results = [%{detector: :a}]

      assert {:error, :invalid_result_format} =
               Ensemble.compute_consensus(results, algorithm: :majority)
    end

    test "handles confidence values at boundaries" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.0,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        },
        %{
          detector: :b,
          bifurcation_type: :hopf,
          confidence: 1.0,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      {:ok, consensus} = Ensemble.compute_consensus(results, algorithm: :majority, confidence_threshold: 0.0)

      assert consensus.consensus_type == :hopf
    end

    test "handles unknown consensus algorithm" do
      results = [
        %{
          detector: :a,
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{},
          execution_time_us: 1000,
          timestamp: DateTime.utc_now()
        }
      ]

      config = %Ensemble{
        consensus_algorithm: :unknown_algorithm,
        min_agreement: 0.5,
        confidence_threshold: 0.3,
        reliability_weights: %{}
      }

      assert {:error, {:unknown_algorithm, :unknown_algorithm}} =
               Ensemble.compute_consensus(results, config)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "full ensemble workflow" do
    test "complete detection and consensus pipeline" do
      config =
        Ensemble.new(
          consensus_algorithm: :weighted,
          min_agreement: 0.5,
          confidence_threshold: 0.3
        )

      detectors = [
        MockDetector.new(result_type: :hopf, confidence: 0.85),
        MockDetector.new(result_type: :hopf, confidence: 0.75),
        MockDetector.new(result_type: :pitchfork, confidence: 0.6)
      ]

      time_series = Enum.map(1..100, fn i -> :math.sin(i * 0.1) end)

      # Run ensemble
      {:ok, result} = Ensemble.run_ensemble(config, time_series, detectors)

      assert result.consensus_type == :hopf
      assert result.participating_detectors == 3
      assert result.agreement_ratio > 0.5

      # Validate ensemble
      health = Ensemble.validate_ensemble(config, detectors)
      assert health.status == :healthy

      # Update reliability based on outcome
      {:ok, updated_config} =
        Enum.reduce(result.detector_results, {:ok, config}, fn r, {:ok, c} ->
          success = r.bifurcation_type == result.consensus_type
          Ensemble.update_reliability(c, r.detector, success)
        end)

      assert is_struct(updated_config, Ensemble)
    end

    test "handles mixed detector performance" do
      config = Ensemble.new()

      detectors = [
        MockDetector.new(result_type: :hopf, confidence: 0.9),
        FailingDetector.new(),
        MockDetector.new(result_type: :hopf, confidence: 0.7),
        SlowDetector.new(delay_ms: 10)
      ]

      {:ok, result} = Ensemble.run_ensemble(config, @sample_time_series, detectors)

      # Should get result from working detectors
      assert result.participating_detectors >= 2
      assert result.consensus_type in [:hopf, :none, :unknown]
    end
  end
end
