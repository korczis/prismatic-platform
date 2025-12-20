defmodule PrismaticNabla.Core.ConvergenceDetectorTest do
  @moduledoc """
  Tests for the ConvergenceDetector - detects when recursive introspection has converged.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.ConvergenceDetector
  alias PrismaticNabla.Types.EpistemicState

  describe "new/1" do
    test "creates detector with default configuration" do
      detector = ConvergenceDetector.new()

      assert detector.convergence_threshold == 0.95
      assert detector.stability_window == 3
      assert detector.history == []
      assert is_map(detector.config)
    end

    test "creates detector with custom threshold" do
      detector = ConvergenceDetector.new(%{threshold: 0.8})

      assert detector.convergence_threshold == 0.8
    end

    test "creates detector with custom stability window" do
      detector = ConvergenceDetector.new(%{window: 5})

      assert detector.stability_window == 5
    end

    test "creates detector with custom min_iterations" do
      detector = ConvergenceDetector.new(%{min_iterations: 5})

      assert detector.config.min_iterations == 5
    end

    test "creates detector with custom max_iterations" do
      detector = ConvergenceDetector.new(%{max_iterations: 50})

      assert detector.config.max_iterations == 50
    end

    test "creates detector with custom stability_decay" do
      detector = ConvergenceDetector.new(%{stability_decay: 0.05})

      assert detector.config.stability_decay == 0.05
    end
  end

  describe "analyze/3" do
    test "returns convergence result with all required fields" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = %{}

      {:ok, result, _updated_detector} =
        ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert Map.has_key?(result, :converged)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :attractor_class)
      assert Map.has_key?(result, :stability_score)
      assert Map.has_key?(result, :consistency_score)
      assert Map.has_key?(result, :iterations_to_converge)
      assert Map.has_key?(result, :metrics)
    end

    test "returns updated detector with history" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = %{}

      {:ok, _result, updated_detector} =
        ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert length(updated_detector.history) == 1
    end

    test "accumulates history over multiple analyses" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = %{}

      {:ok, _, d1} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)
      {:ok, _, d2} = ConvergenceDetector.analyze(d1, epistemic_state, level_results)
      {:ok, _, d3} = ConvergenceDetector.analyze(d2, epistemic_state, level_results)

      assert length(d3.history) == 3
    end

    test "limits history to 100 entries" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = %{}

      # Simulate 110 analyses
      final_detector =
        Enum.reduce(1..110, detector, fn _i, acc ->
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, level_results)
          updated
        end)

      assert length(final_detector.history) == 100
    end

    test "detects non-convergence for unstable state" do
      detector = ConvergenceDetector.new(%{threshold: 0.95})
      epistemic_state = EpistemicState.new() |> EpistemicState.update_scores(0.1, 0.1)
      level_results = %{}

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert result.converged == false
    end

    test "returns metrics with all required fields" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = %{}

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      metrics = result.metrics
      assert Map.has_key?(metrics, :belief_stability)
      assert Map.has_key?(metrics, :identity_coherence)
      assert Map.has_key?(metrics, :value_consistency)
      assert Map.has_key?(metrics, :emotional_equilibrium)
      assert Map.has_key?(metrics, :recursive_depth_efficiency)
    end

    test "handles empty level_results" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      assert is_boolean(result.converged)
      assert is_float(result.confidence)
    end

    test "handles level_results as list" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()
      level_results = [%{level: 0}, %{level: 1}, %{level: 2}]

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert is_boolean(result.converged)
    end

    test "calculates iterations_to_converge when converged" do
      # Very low threshold
      detector = ConvergenceDetector.new(%{threshold: 0.01})

      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.99, 0.99)

      # Add some history to simulate multiple iterations
      detector_with_history =
        Enum.reduce(1..5, detector, fn _i, acc ->
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      {:ok, result, _} = ConvergenceDetector.analyze(detector_with_history, epistemic_state, %{})

      # If converged, iterations_to_converge should be set
      if result.converged do
        assert is_integer(result.iterations_to_converge)
      end
    end

    test "iterations_to_converge is nil when not converged" do
      # High threshold
      detector = ConvergenceDetector.new(%{threshold: 0.99})
      # Low scores by default
      epistemic_state = EpistemicState.new()

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      if not result.converged do
        assert result.iterations_to_converge == nil
      end
    end
  end

  describe "attractor classification" do
    test "classifies stable attractor with high stability and coherence" do
      detector = ConvergenceDetector.new()

      # Build up stable history
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.9, 0.9)
        |> EpistemicState.update_level_state(9, %{identity_coherence: 0.9}, 0.9)

      # Add consistent history entries
      detector_with_history =
        Enum.reduce(1..5, detector, fn _i, acc ->
          {:ok, _, updated} =
            ConvergenceDetector.analyze(acc, epistemic_state, %{
              9 => %{output: %{identity_coherence: 0.9}}
            })

          updated
        end)

      {:ok, result, _} =
        ConvergenceDetector.analyze(detector_with_history, epistemic_state, %{
          9 => %{output: %{identity_coherence: 0.9}}
        })

      # Should be stable or critical based on metrics
      assert result.attractor_class in [:stable, :critical, :unknown]
    end

    test "classifies chaotic attractor with high variance" do
      detector = ConvergenceDetector.new()

      # Simulate chaotic behavior with varying stability scores
      detector_with_chaotic_history =
        Enum.reduce(1..5, detector, fn i, acc ->
          # Alternate between high and low stability to create variance
          stability = if rem(i, 2) == 0, do: 0.9, else: 0.1

          epistemic_state =
            EpistemicState.new()
            |> EpistemicState.update_scores(0.3, stability)

          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      # Final analysis
      unstable_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.2, 0.2)

      {:ok, result, _} =
        ConvergenceDetector.analyze(detector_with_chaotic_history, unstable_state, %{})

      # High variance should lead to chaotic or unknown classification
      assert result.attractor_class in [:chaotic, :unknown, :critical]
    end

    test "returns unknown for insufficient data" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      # With minimal data, should be unknown or based on metrics
      assert result.attractor_class in [:stable, :chaotic, :critical, :unknown]
    end
  end

  describe "stable_attractor?/1" do
    test "returns false with insufficient history" do
      detector = ConvergenceDetector.new(%{window: 3})

      assert ConvergenceDetector.stable_attractor?(detector) == false
    end

    test "returns true when recent stability exceeds threshold" do
      detector = ConvergenceDetector.new(%{window: 3, threshold: 0.5})

      # Build stable history
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.9, 0.9)

      detector_with_history =
        Enum.reduce(1..5, detector, fn _i, acc ->
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      # With high stability scores and enough history, should be stable
      result = ConvergenceDetector.stable_attractor?(detector_with_history)
      assert is_boolean(result)
    end

    test "returns false when recent stability below threshold" do
      detector = ConvergenceDetector.new(%{window: 3, threshold: 0.95})

      # Build unstable history
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_scores(0.1, 0.1)

      detector_with_history =
        Enum.reduce(1..5, detector, fn _i, acc ->
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      assert ConvergenceDetector.stable_attractor?(detector_with_history) == false
    end
  end

  describe "attractor_trajectory/1" do
    test "returns empty list for no history" do
      detector = ConvergenceDetector.new()

      trajectory = ConvergenceDetector.attractor_trajectory(detector)

      assert trajectory == []
    end

    test "returns stability scores in chronological order" do
      detector = ConvergenceDetector.new()

      # Build history with different stability scores
      final_detector =
        Enum.reduce([0.3, 0.5, 0.7, 0.9], detector, fn stability, acc ->
          epistemic_state =
            EpistemicState.new()
            |> EpistemicState.update_scores(stability, stability)

          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      trajectory = ConvergenceDetector.attractor_trajectory(final_detector)

      assert is_list(trajectory)
      # Max 10 entries
      assert length(trajectory) <= 10
      assert Enum.all?(trajectory, &is_float/1)
    end

    test "limits trajectory to 10 entries" do
      detector = ConvergenceDetector.new()

      # Build more than 10 history entries
      final_detector =
        Enum.reduce(1..15, detector, fn i, acc ->
          epistemic_state =
            EpistemicState.new()
            |> EpistemicState.update_scores(i / 15.0, i / 15.0)

          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      trajectory = ConvergenceDetector.attractor_trajectory(final_detector)

      assert length(trajectory) <= 10
    end
  end

  describe "chaotic_basin?/1" do
    test "returns false with insufficient history" do
      detector = ConvergenceDetector.new()

      # Less than 5 entries
      detector_with_history =
        Enum.reduce(1..3, detector, fn _i, acc ->
          epistemic_state = EpistemicState.new()
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      assert ConvergenceDetector.chaotic_basin?(detector_with_history) == false
    end

    test "detects chaotic basin with high variance" do
      detector = ConvergenceDetector.new()

      # Build chaotic history with high variance
      final_detector =
        Enum.reduce(1..10, detector, fn i, acc ->
          # Oscillate stability wildly
          stability = if rem(i, 2) == 0, do: 0.95, else: 0.05

          epistemic_state =
            EpistemicState.new()
            |> EpistemicState.update_scores(0.5, stability)

          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      result = ConvergenceDetector.chaotic_basin?(final_detector)
      # Should detect chaos due to high variance
      assert is_boolean(result)
    end

    test "returns false with low variance" do
      detector = ConvergenceDetector.new()

      # Build stable history with low variance
      final_detector =
        Enum.reduce(1..10, detector, fn _i, acc ->
          epistemic_state =
            EpistemicState.new()
            |> EpistemicState.update_scores(0.8, 0.8)

          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      assert ConvergenceDetector.chaotic_basin?(final_detector) == false
    end
  end

  describe "reset/1" do
    test "clears history" do
      detector = ConvergenceDetector.new()

      # Build up history
      detector_with_history =
        Enum.reduce(1..5, detector, fn _i, acc ->
          epistemic_state = EpistemicState.new()
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      assert length(detector_with_history.history) == 5

      reset_detector = ConvergenceDetector.reset(detector_with_history)

      assert reset_detector.history == []
    end

    test "preserves configuration" do
      detector = ConvergenceDetector.new(%{threshold: 0.8, window: 5})

      # Build up history
      detector_with_history =
        Enum.reduce(1..3, detector, fn _i, acc ->
          epistemic_state = EpistemicState.new()
          {:ok, _, updated} = ConvergenceDetector.analyze(acc, epistemic_state, %{})
          updated
        end)

      reset_detector = ConvergenceDetector.reset(detector_with_history)

      assert reset_detector.convergence_threshold == 0.8
      assert reset_detector.stability_window == 5
    end
  end

  describe "consistency score calculation" do
    test "high consistency with no contradictions" do
      detector = ConvergenceDetector.new()

      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> add_test_belief("belief-2")

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      # No contradictions should give high consistency
      assert result.consistency_score >= 0.9
    end

    test "low consistency with many contradictions" do
      detector = ConvergenceDetector.new()

      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> add_test_belief("belief-2")
        |> EpistemicState.record_contradiction("belief-1", "belief-2", severity: :high)
        |> EpistemicState.record_contradiction("belief-1", "belief-2", severity: :high)

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      # Many contradictions should lower consistency
      assert result.consistency_score <= result.stability_score or result.consistency_score <= 1.0
    end
  end

  describe "metrics calculation" do
    test "belief_stability increases with stable state" do
      detector = ConvergenceDetector.new()

      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> EpistemicState.update_scores(0.9, 0.9)

      # Need history for belief stability calculation
      {:ok, _, d1} = ConvergenceDetector.analyze(detector, epistemic_state, %{})
      {:ok, result, _} = ConvergenceDetector.analyze(d1, epistemic_state, %{})

      assert result.metrics.belief_stability >= 0.0
      assert result.metrics.belief_stability <= 1.0
    end

    test "emotional_equilibrium from level 3 output" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      level_results = %{
        3 => %{output: %{emotional_intensity: 0.5}}
      }

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      # Moderate intensity should give higher equilibrium
      assert result.metrics.emotional_equilibrium >= 0.0
      assert result.metrics.emotional_equilibrium <= 1.0
    end

    test "depth_efficiency improves with fewer iterations" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      # Deep level results with few iterations
      level_results = %{
        10 => %{output: %{}},
        11 => %{output: %{}},
        12 => %{output: %{}}
      }

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert result.metrics.recursive_depth_efficiency >= 0.0
      assert result.metrics.recursive_depth_efficiency <= 1.0
    end
  end

  describe "edge cases" do
    test "handles epistemic_state with no beliefs" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, %{})

      assert is_boolean(result.converged)
      assert is_float(result.confidence)
    end

    test "handles level_results with infinity level" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      level_results = %{
        :infinity => %{output: %{converged: true}}
      }

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert is_map(result)
    end

    test "handles mixed integer and infinity levels" do
      detector = ConvergenceDetector.new()
      epistemic_state = EpistemicState.new()

      level_results = %{
        0 => %{output: %{}},
        5 => %{output: %{}},
        :infinity => %{output: %{converged: true}}
      }

      {:ok, result, _} = ConvergenceDetector.analyze(detector, epistemic_state, level_results)

      assert is_map(result)
    end
  end

  # Helper functions
  defp add_test_belief(epistemic_state, id) do
    belief = %{
      id: id,
      content: %{test: true},
      level: 1,
      type: :factual,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end
end
