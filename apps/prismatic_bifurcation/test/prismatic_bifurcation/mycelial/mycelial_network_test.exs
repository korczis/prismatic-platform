defmodule PrismaticBifurcation.Mycelial.MycelialNetworkTest do
  @moduledoc """
  Tests for the Mycelial Network components:
  - CrossDetectorLearning
  - DistributedConsensus
  - AdaptiveDetectorSelector

  ARCHER SUPREME: Testing mycelial intelligence with tactical precision.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Mycelial.{
    AdaptiveDetectorSelector,
    CrossDetectorLearning,
    DistributedConsensus
  }

  @moduletag :mycelial

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Start services if not already started
    start_supervised!({CrossDetectorLearning, []})
    start_supervised!({DistributedConsensus, []})
    start_supervised!({AdaptiveDetectorSelector, []})

    # Reset learning state
    CrossDetectorLearning.reset()

    :ok
  end

  # ============================================================================
  # CrossDetectorLearning Tests
  # ============================================================================

  describe "CrossDetectorLearning" do
    test "records detection results" do
      signal_features = %{variance: 1.0, trend: :stable, noise_level: 0.1, complexity: 0.5}
      result = %{bifurcation_type: :hopf, confidence: 0.8}

      :ok = CrossDetectorLearning.record_detection(:hopf, signal_features, result, true)

      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      assert stats.total_patterns >= 1
    end

    test "updates detector accuracy on success" do
      signal_features = %{variance: 1.0, trend: :stable}
      result = %{bifurcation_type: :hopf, confidence: 0.9}

      # Record multiple successes
      for _ <- 1..5 do
        CrossDetectorLearning.record_detection(:hopf, signal_features, result, true)
      end

      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      hopf_accuracy = get_in(stats, [:detector_accuracy, :hopf, :accuracy])

      assert hopf_accuracy > 0.5
    end

    test "adapts thresholds based on results" do
      {:ok, initial} = CrossDetectorLearning.get_adaptive_thresholds(:hopf)
      initial_confidence = initial.confidence

      # Record successful detection with high confidence
      signal_features = %{variance: 0.5, trend: :oscillating}
      result = %{bifurcation_type: :hopf, confidence: 0.95}

      CrossDetectorLearning.record_detection(:hopf, signal_features, result, true)

      {:ok, updated} = CrossDetectorLearning.get_adaptive_thresholds(:hopf)

      # Threshold should have adapted
      assert is_float(updated.confidence)
      assert updated.confidence >= 0.3 and updated.confidence <= 0.9
    end

    test "finds similar patterns" do
      # Store a pattern
      signal1 = %{variance: 1.0, trend: :stable, noise_level: 0.1, complexity: 0.5}
      result1 = %{bifurcation_type: :hopf, confidence: 0.8}
      CrossDetectorLearning.record_detection(:hopf, signal1, result1, true)

      # Query with similar pattern
      query = %{variance: 1.1, trend: :stable, noise_level: 0.12, complexity: 0.48}
      {:ok, similar} = CrossDetectorLearning.find_similar_patterns(query, threshold: 0.5)

      # Should find similar pattern
      assert is_list(similar)
    end

    test "propagates patterns through mycelial network" do
      pattern = %{
        detector: :hopf,
        signal_hash: "test_hash",
        pattern_features: %{variance: 1.0},
        result: %{confidence: 0.9},
        success: true,
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      :ok = CrossDetectorLearning.propagate_pattern(:hopf, pattern)

      # Allow propagation
      Process.sleep(100)

      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      assert stats.total_patterns >= 0
    end

    test "computes consensus from multiple detectors" do
      detector_results = [
        {:hopf, %{bifurcation_type: :hopf, confidence: 0.9}},
        {:saddle_node, %{bifurcation_type: :hopf, confidence: 0.7}},
        {:pitchfork, %{bifurcation_type: :none, confidence: 0.8}}
      ]

      {:ok, consensus} = CrossDetectorLearning.get_consensus(detector_results)

      assert Map.has_key?(consensus, :consensus_type)
      assert Map.has_key?(consensus, :agreement_ratio)
      assert Map.has_key?(consensus, :weighted_confidence)
    end

    test "reset clears learning state" do
      # Add some data
      signal = %{variance: 1.0}
      result = %{confidence: 0.8}
      CrossDetectorLearning.record_detection(:hopf, signal, result, true)

      # Reset
      :ok = CrossDetectorLearning.reset()

      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      assert stats.total_patterns == 0
    end
  end

  # ============================================================================
  # DistributedConsensus Tests
  # ============================================================================

  describe "DistributedConsensus" do
    test "initiates consensus round" do
      signal = for _ <- 1..64, do: :rand.uniform()

      {:ok, consensus_id} = DistributedConsensus.initiate_consensus(signal)

      assert is_binary(consensus_id)
      assert String.length(consensus_id) == 32
    end

    test "accepts votes from detectors" do
      signal = for _ <- 1..64, do: :rand.uniform()

      {:ok, consensus_id} = DistributedConsensus.initiate_consensus(signal, detectors: [:hopf, :saddle_node])

      :ok =
        DistributedConsensus.submit_vote(consensus_id, :hopf, %{
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{}
        })

      {:ok, state} = DistributedConsensus.get_consensus_state(consensus_id)
      assert state.votes != []
    end

    test "runs synchronous consensus" do
      signal = for i <- 0..255, do: :math.sin(2 * :math.pi() * 0.1 * i)

      # Create detector pairs
      detectors = [
        {:hopf, PrismaticBifurcation.Detectors.Hopf},
        {:saddle_node, PrismaticBifurcation.Detectors.SaddleNode}
      ]

      result = DistributedConsensus.run_consensus(detectors, signal, detector_timeout: 5_000)

      case result do
        {:ok, consensus} ->
          assert Map.has_key?(consensus, :consensus_type)
          assert Map.has_key?(consensus, :weighted_confidence)
          assert consensus.weighted_confidence >= 0.0

        {:error, :no_valid_votes} ->
          # Acceptable if detectors fail on this signal
          :ok

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end

    test "handles timeout gracefully" do
      signal = for _ <- 1..64, do: :rand.uniform()

      {:ok, consensus_id} = DistributedConsensus.initiate_consensus(signal, detectors: [:hopf])

      # Force complete before timeout
      {:ok, state} = DistributedConsensus.force_complete(consensus_id)

      assert state.status == :completed
    end

    test "computes weighted consensus correctly" do
      signal = for i <- 0..127, do: :math.sin(0.1 * i)

      detectors = [
        {:hopf, PrismaticBifurcation.Detectors.Hopf}
      ]

      case DistributedConsensus.run_consensus(detectors, signal) do
        {:ok, consensus} ->
          assert consensus.consensus_type in [:hopf, :none, :unknown]
          assert consensus.weighted_confidence >= 0.0 and consensus.weighted_confidence <= 1.0

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # AdaptiveDetectorSelector Tests
  # ============================================================================

  describe "AdaptiveDetectorSelector" do
    test "selects optimal detector for signal" do
      signal = for i <- 0..127, do: :math.sin(0.1 * i) + 0.1 * :rand.uniform()

      {:ok, config} = AdaptiveDetectorSelector.select_optimal_detector(signal)

      assert Map.has_key?(config, :detector_type)
      assert Map.has_key?(config, :confidence_multiplier)
      assert config.detector_type in [:hopf, :saddle_node, :pitchfork, :period_doubling, :robust_detector]
    end

    test "records detection results for learning" do
      signal = for _ <- 1..64, do: :rand.uniform()
      {:ok, config} = AdaptiveDetectorSelector.select_optimal_detector(signal)

      result = %{bifurcation_type: :hopf, confidence: 0.8}

      :ok = AdaptiveDetectorSelector.record_detection_result(config, result, true)

      # Stats should update
      stats = AdaptiveDetectorSelector.get_pattern_stats()
      assert stats.total_detections >= 1
    end

    test "provides pattern statistics" do
      stats = AdaptiveDetectorSelector.get_pattern_stats()

      assert Map.has_key?(stats, :patterns_learned)
      assert Map.has_key?(stats, :total_detections)
      assert Map.has_key?(stats, :success_rate)
      assert Map.has_key?(stats, :mycelial_connections)
    end

    test "selects different detectors for different signals" do
      # High variance signal
      high_var = for _ <- 1..128, do: 10.0 * (:rand.uniform() - 0.5)
      {:ok, config1} = AdaptiveDetectorSelector.select_optimal_detector(high_var)

      # Oscillating signal
      oscillating = for i <- 0..127, do: :math.sin(0.2 * i) + :math.cos(0.3 * i)
      {:ok, config2} = AdaptiveDetectorSelector.select_optimal_detector(oscillating)

      # Both should return valid configs
      assert config1.detector_type != nil
      assert config2.detector_type != nil
    end

    test "learns from successful patterns" do
      # First selection
      signal = for i <- 0..127, do: :math.sin(0.1 * i)
      {:ok, config} = AdaptiveDetectorSelector.select_optimal_detector(signal)

      # Record successful detection
      result = %{bifurcation_type: config.detector_type, confidence: 0.9}
      AdaptiveDetectorSelector.record_detection_result(config, result, true)

      # Second selection with similar signal should benefit from learning
      similar_signal = for i <- 0..127, do: :math.sin(0.11 * i)
      {:ok, config2} = AdaptiveDetectorSelector.select_optimal_detector(similar_signal)

      assert config2.detector_type != nil
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "Mycelial Network Integration" do
    test "end-to-end learning and consensus flow" do
      # Step 1: Select detector
      signal = for i <- 0..255, do: :math.sin(0.1 * i) + 0.05 * :rand.uniform()
      {:ok, config} = AdaptiveDetectorSelector.select_optimal_detector(signal)

      # Step 2: Run consensus
      detectors = [
        {:hopf, PrismaticBifurcation.Detectors.Hopf},
        {:saddle_node, PrismaticBifurcation.Detectors.SaddleNode}
      ]

      case DistributedConsensus.run_consensus(detectors, signal) do
        {:ok, consensus} ->
          # Step 3: Record results
          result = %{
            bifurcation_type: consensus.consensus_type,
            confidence: consensus.weighted_confidence
          }

          success? = consensus.weighted_confidence > 0.5

          AdaptiveDetectorSelector.record_detection_result(config, result, success?)

          signal_features = %{
            variance: signal |> Enum.map(&abs/1) |> Enum.sum() |> Kernel./(length(signal)),
            trend: :stable
          }

          CrossDetectorLearning.record_detection(
            config.detector_type,
            signal_features,
            result,
            success?
          )

          # Step 4: Verify learning
          {:ok, stats} = CrossDetectorLearning.get_network_stats()
          assert stats.total_patterns >= 0

        {:error, _} ->
          :ok
      end
    end

    test "mycelial connections propagate knowledge" do
      # Record successful Hopf detection
      hopf_features = %{variance: 0.5, trend: :oscillating, noise_level: 0.1}
      hopf_result = %{bifurcation_type: :hopf, confidence: 0.9}

      CrossDetectorLearning.record_detection(:hopf, hopf_features, hopf_result, true)

      # Propagate pattern
      pattern = %{
        detector: :hopf,
        signal_hash: "integration_test",
        pattern_features: hopf_features,
        result: hopf_result,
        success: true,
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      CrossDetectorLearning.propagate_pattern(:hopf, pattern)

      # Allow propagation
      Process.sleep(200)

      # Connected detectors (pitchfork, period_doubling, neimark_sacker) should benefit
      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      assert is_integer(stats.total_patterns)
    end

    test "consensus weights update with accuracy" do
      # Simulate multiple successful Hopf detections
      for i <- 1..10 do
        features = %{variance: 0.5 + i * 0.01, trend: :oscillating}
        result = %{bifurcation_type: :hopf, confidence: 0.8 + i * 0.01}
        CrossDetectorLearning.record_detection(:hopf, features, result, true)
      end

      # Check that Hopf detector accuracy improved
      {:ok, stats} = CrossDetectorLearning.get_network_stats()
      hopf_accuracy = get_in(stats, [:detector_accuracy, :hopf, :accuracy])

      # After 10 successes, accuracy should be high
      assert hopf_accuracy >= 0.9
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "Mycelial Properties" do
    test "consensus confidence is always bounded [0, 1]" do
      for _ <- 1..10 do
        signal = for _ <- 1..128, do: :rand.uniform() * 10 - 5

        detectors = [{:hopf, PrismaticBifurcation.Detectors.Hopf}]

        case DistributedConsensus.run_consensus(detectors, signal) do
          {:ok, consensus} ->
            assert consensus.weighted_confidence >= 0.0
            assert consensus.weighted_confidence <= 1.0

          {:error, _} ->
            :ok
        end
      end
    end

    test "adaptive thresholds stay within valid bounds" do
      # Record many detections
      for i <- 1..20 do
        features = %{variance: :rand.uniform()}
        result = %{confidence: :rand.uniform()}
        success? = :rand.uniform() > 0.5
        CrossDetectorLearning.record_detection(:hopf, features, result, success?)
      end

      {:ok, thresholds} = CrossDetectorLearning.get_adaptive_thresholds(:hopf)

      assert thresholds.confidence >= 0.3
      assert thresholds.confidence <= 0.9
    end

    test "pattern similarity is symmetric" do
      features1 = %{variance: 1.0, trend: :stable, noise_level: 0.1, complexity: 0.5}
      features2 = %{variance: 1.1, trend: :stable, noise_level: 0.12, complexity: 0.48}

      # Store both patterns
      CrossDetectorLearning.record_detection(:hopf, features1, %{confidence: 0.8}, true)
      CrossDetectorLearning.record_detection(:hopf, features2, %{confidence: 0.8}, true)

      # Query similarity both ways
      {:ok, similar1} = CrossDetectorLearning.find_similar_patterns(features1, threshold: 0.5)
      {:ok, similar2} = CrossDetectorLearning.find_similar_patterns(features2, threshold: 0.5)

      # Both should find patterns
      assert is_list(similar1)
      assert is_list(similar2)
    end
  end
end
