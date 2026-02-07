defmodule AppAiDrift.Analytics.EpistemicEngineTest do
  use ExUnit.Case, async: false

  alias AppAiDrift.Analytics.EpistemicEngine

  setup do
    # Start a fresh engine for each test
    {:ok, pid} = EpistemicEngine.start_link(name: :test_engine, initial_state: :stable)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, engine: pid}
  end

  describe "state transitions" do
    test "transitions from stable to watch with persistent high drift" do
      system_id = "test_system_001"

      # First update - high drift
      {:ok, result1} =
        EpistemicEngine.update_metrics(system_id, %{
          # Above watch threshold (0.3)
          drift_magnitude: 0.35,
          # Above watch threshold (0.4)
          cumulative_risk: 0.45,
          baseline_stability: 0.8
        })

      # Should remain stable (needs persistence)
      assert result1.state == :stable
      assert result1.persistence == 1

      # Second update - still high drift
      {:ok, result2} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.38,
          cumulative_risk: 0.48,
          baseline_stability: 0.8
        })

      # Should transition to watch (persistence requirement met)
      assert result2.state == :watch
      assert result2.previous_state == :stable
      assert length(result2.evidence) > 0
      assert result2.evidence |> hd() |> String.contains?("Drift magnitude")
    end

    test "transitions from watch to unstable with high risk" do
      system_id = "test_system_002"

      # Set up in watch state
      force_to_watch_state(system_id)

      # First high-risk update
      {:ok, result1} =
        EpistemicEngine.update_metrics(system_id, %{
          # Above unstable threshold (0.6)
          drift_magnitude: 0.65,
          # Above unstable threshold (0.7)
          cumulative_risk: 0.75,
          baseline_stability: 0.7
        })

      # Should remain in watch (needs persistence)
      assert result1.state == :watch

      # Second high-risk update
      {:ok, result2} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.70,
          cumulative_risk: 0.80,
          baseline_stability: 0.7
        })

      # Should transition to unstable
      assert result2.state == :unstable
      assert result2.previous_state == :watch
    end

    test "transitions to unknown with low baseline stability" do
      system_id = "test_system_003"

      # Multiple updates with very low baseline stability
      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.2,
          cumulative_risk: 0.3,
          # Below unknown threshold (0.2)
          baseline_stability: 0.1
        })

      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.2,
          cumulative_risk: 0.3,
          baseline_stability: 0.1
        })

      {:ok, result} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.2,
          cumulative_risk: 0.3,
          baseline_stability: 0.15
        })

      # Should transition to unknown after persistence
      assert result.state == :unknown
      assert result.evidence |> hd() |> String.contains?("Baseline stability")
    end

    test "hysteresis prevents flapping between states" do
      system_id = "test_system_004"

      # Force to watch state
      force_to_watch_state(system_id)

      # Oscillating metrics
      metrics_high = %{
        drift_magnitude: 0.65,
        cumulative_risk: 0.75,
        baseline_stability: 0.8
      }

      metrics_low = %{
        drift_magnitude: 0.25,
        cumulative_risk: 0.35,
        baseline_stability: 0.8
      }

      # Alternating updates
      {:ok, r1} = EpistemicEngine.update_metrics(system_id, metrics_high)
      {:ok, r2} = EpistemicEngine.update_metrics(system_id, metrics_low)
      {:ok, r3} = EpistemicEngine.update_metrics(system_id, metrics_high)
      {:ok, r4} = EpistemicEngine.update_metrics(system_id, metrics_low)

      # Should not flip-flop due to persistence requirements
      assert r1.state == :watch
      assert r2.state == :watch
      assert r3.state == :watch
      assert r4.state == :watch
    end

    test "recovery from unstable to stable requires extended stability" do
      system_id = "test_system_005"

      # Force to unstable state
      EpistemicEngine.force_transition(system_id, :unstable, "test setup")

      # Need 5 consecutive stable readings to transition to stable
      stable_metrics = %{
        # Well below thresholds
        drift_magnitude: 0.15,
        cumulative_risk: 0.20,
        baseline_stability: 0.85
      }

      # Apply stable metrics multiple times
      results =
        for _ <- 1..5 do
          {:ok, result} = EpistemicEngine.update_metrics(system_id, stable_metrics)
          result
        end

      # Should eventually transition to stable
      final_result = List.last(results)
      assert final_result.state == :stable
      assert final_result.previous_state == :unstable
    end
  end

  describe "epistemic confidence calculation" do
    test "confidence increases with state persistence" do
      system_id = "test_system_006"

      stable_metrics = %{
        drift_magnitude: 0.1,
        cumulative_risk: 0.15,
        baseline_stability: 0.9
      }

      # Multiple updates with same metrics
      {:ok, r1} = EpistemicEngine.update_metrics(system_id, stable_metrics)
      {:ok, r2} = EpistemicEngine.update_metrics(system_id, stable_metrics)
      {:ok, r3} = EpistemicEngine.update_metrics(system_id, stable_metrics)
      {:ok, r4} = EpistemicEngine.update_metrics(system_id, stable_metrics)

      # Confidence should increase with persistence
      assert r1.confidence < r4.confidence
      assert r4.persistence > r1.persistence
    end

    test "confidence reflects metrics stability" do
      system_id = "test_system_007"

      # Stable, consistent metrics
      stable_updates =
        for i <- 1..5 do
          {:ok, result} =
            EpistemicEngine.update_metrics(system_id, %{
              # Small variation
              drift_magnitude: 0.2 + i * 0.01,
              cumulative_risk: 0.25,
              baseline_stability: 0.85
            })

          result
        end

      # Unstable, varying metrics
      system_id2 = "test_system_008"

      unstable_updates =
        for i <- 1..5 do
          {:ok, result} =
            EpistemicEngine.update_metrics(system_id2, %{
              # Large variation
              drift_magnitude: 0.2 + i * 0.15,
              cumulative_risk: 0.25 + i * 0.1,
              baseline_stability: 0.85 - i * 0.1
            })

          result
        end

      # Stable system should have higher confidence
      assert List.last(stable_updates).confidence > List.last(unstable_updates).confidence
    end
  end

  describe "evidence generation" do
    test "generates relevant evidence for state transitions" do
      system_id = "test_system_009"

      # Trigger watch state
      force_to_watch_state(system_id)

      # Trigger transition to unstable
      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.72,
          cumulative_risk: 0.78,
          baseline_stability: 0.6
        })

      {:ok, result} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.75,
          cumulative_risk: 0.82,
          baseline_stability: 0.6
        })

      # Check evidence
      assert result.state == :unstable
      # Top 3 evidence
      assert length(result.evidence) <= 3
      assert Enum.any?(result.evidence, &String.contains?(&1, "Drift magnitude"))
      assert Enum.any?(result.evidence, &String.contains?(&1, "Cumulative risk"))

      # Evidence should include actual values
      assert Enum.any?(result.evidence, &String.contains?(&1, "0.75"))
      assert Enum.any?(result.evidence, &String.contains?(&1, "0.82"))
    end

    test "evidence buffer maintains history" do
      system_id = "test_system_010"

      # Multiple transitions
      force_to_watch_state(system_id)

      {:ok, history} = EpistemicEngine.get_history(system_id)
      initial_evidence_count = length(history.evidence)

      # Trigger more events
      for i <- 1..5 do
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.3 + i * 0.05,
          cumulative_risk: 0.4 + i * 0.05,
          baseline_stability: 0.8
        })
      end

      {:ok, history2} = EpistemicEngine.get_history(system_id)
      assert length(history2.evidence) > initial_evidence_count
    end
  end

  describe "state persistence and history" do
    test "maintains transition history" do
      system_id = "test_system_011"

      # Create multiple transitions
      EpistemicEngine.force_transition(system_id, :watch, "test transition 1")
      Process.sleep(10)
      EpistemicEngine.force_transition(system_id, :unstable, "test transition 2")
      Process.sleep(10)
      EpistemicEngine.force_transition(system_id, :stable, "test transition 3")

      {:ok, history} = EpistemicEngine.get_history(system_id)

      assert length(history.transitions) == 3
      assert hd(history.transitions).from == :unstable
      assert hd(history.transitions).to == :stable
    end

    test "get_state returns current state information" do
      system_id = "test_system_012"

      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.25,
          cumulative_risk: 0.35,
          baseline_stability: 0.8
        })

      {:ok, state} = EpistemicEngine.get_state(system_id)

      assert Map.has_key?(state, :state)
      assert Map.has_key?(state, :confidence)
      assert Map.has_key?(state, :persistence)
      assert Map.has_key?(state, :evidence)
    end

    test "reset_state clears system data" do
      system_id = "test_system_013"

      # Add some state
      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.5,
          cumulative_risk: 0.6,
          baseline_stability: 0.7
        })

      {:ok, _state} = EpistemicEngine.get_state(system_id)

      # Reset
      :ok = EpistemicEngine.reset_state(system_id)

      # Should not find state
      {:error, :not_found} = EpistemicEngine.get_state(system_id)
    end
  end

  describe "deterministic behavior" do
    test "same inputs produce same state transitions" do
      system_id1 = "test_system_014"
      system_id2 = "test_system_015"

      metrics_sequence = [
        %{drift_magnitude: 0.35, cumulative_risk: 0.45, baseline_stability: 0.8},
        %{drift_magnitude: 0.38, cumulative_risk: 0.48, baseline_stability: 0.8},
        %{drift_magnitude: 0.65, cumulative_risk: 0.75, baseline_stability: 0.7},
        %{drift_magnitude: 0.70, cumulative_risk: 0.80, baseline_stability: 0.7}
      ]

      # Apply same sequence to both systems
      results1 =
        Enum.map(metrics_sequence, fn metrics ->
          {:ok, result} = EpistemicEngine.update_metrics(system_id1, metrics)
          result.state
        end)

      results2 =
        Enum.map(metrics_sequence, fn metrics ->
          {:ok, result} = EpistemicEngine.update_metrics(system_id2, metrics)
          result.state
        end)

      # Should produce identical state sequences
      assert results1 == results2
    end

    test "thresholds are consistently applied" do
      system_id = "test_system_016"

      # Just below watch threshold
      {:ok, r1} =
        EpistemicEngine.update_metrics(system_id, %{
          # Below 0.3
          drift_magnitude: 0.29,
          # Below 0.4
          cumulative_risk: 0.39,
          baseline_stability: 0.8
        })

      assert r1.state == :stable

      # Just above watch threshold
      {:ok, _} =
        EpistemicEngine.update_metrics(system_id, %{
          # Above 0.3
          drift_magnitude: 0.31,
          # Above 0.4
          cumulative_risk: 0.41,
          baseline_stability: 0.8
        })

      {:ok, r2} =
        EpistemicEngine.update_metrics(system_id, %{
          drift_magnitude: 0.32,
          cumulative_risk: 0.42,
          baseline_stability: 0.8
        })

      # Should transition after persistence
      assert r2.state == :watch
    end
  end

  # Helper Functions

  defp force_to_watch_state(system_id) do
    # Apply metrics that will transition to watch
    for _ <- 1..2 do
      EpistemicEngine.update_metrics(system_id, %{
        drift_magnitude: 0.35,
        cumulative_risk: 0.45,
        baseline_stability: 0.8
      })
    end
  end
end
