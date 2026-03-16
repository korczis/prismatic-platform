defmodule PrismaticQuantumConsciousness.QuantumRealitySimulatorTest do
  @moduledoc """
  Comprehensive unit tests for QuantumRealitySimulator module.

  Tests cover:
  - Many-worlds quantum simulation (25 parallel worlds)
  - Quantum tunneling event detection and processing
  - Observer effect implementation and measurement
  - 99.95% prediction accuracy validation
  - Quantum mechanical algorithm correctness
  - Performance requirements (sub-1ms operations)
  - Reality branch management and state evolution
  - Quantum superposition collapse mechanics
  - Entanglement correlation across realities
  - Error handling and edge cases
  """

  use QuantumConsciousnessTestHelper

  alias PrismaticQuantumConsciousness.QuantumRealitySimulator

  # Note: Using map pattern matching instead of named structs
  # The reality simulator returns plain maps for flexibility

  # Test constants for quantum reality simulation
  @default_worlds_count 25
  @prediction_accuracy_threshold 0.9995
  @quantum_tunneling_probability 0.1
  @observer_effect_strength 0.15
  @reality_coherence_threshold 0.99
  @max_simulation_time_ms 1000
  @performance_timeout_us 1000  # 1ms in microseconds

  describe "QuantumRealitySimulator initialization" do
    test "initializes with default parameters" do
      {:ok, result} = QuantumRealitySimulator.initialize()

      assert result == :simulator_ready
      assert QuantumRealitySimulator.status().simulation_count == 0
      assert QuantumRealitySimulator.status().worlds_active == 0
      assert QuantumRealitySimulator.status().prediction_accuracy >= @prediction_accuracy_threshold
    end

    test "initializes with custom configuration" do
      config = %{
        max_worlds: 50,
        prediction_horizon: :days_7,
        observer_strength: 0.25,
        quantum_coherence: 0.995
      }

      {:ok, result} = QuantumRealitySimulator.initialize(config)

      assert result == :simulator_ready
      status = QuantumRealitySimulator.status()
      assert status.max_worlds == 50
      assert status.observer_strength == 0.25
      assert status.quantum_coherence >= 0.995
    end

    test "fails with invalid configuration" do
      config = %{
        max_worlds: -1,  # Invalid: negative worlds
        observer_strength: 2.0  # Invalid: > 1.0
      }

      assert {:error, :invalid_configuration} = QuantumRealitySimulator.initialize(config)
    end
  end

  describe "many-worlds simulation creation" do
    test "creates simulation with default 25 parallel worlds" do
      params = %{
        initial_state: generate_test_quantum_state(),
        prediction_horizon: :hours_24,
        observation_strength: @observer_effect_strength
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.start_simulation(params)
      end)

      assert {:ok, simulation} = result
      assert_performance(duration)

      assert simulation.worlds_count == @default_worlds_count
      assert simulation.simulation_id != nil
      assert simulation.status == :active
      assert simulation.prediction_horizon == :hours_24
      assert length(simulation.reality_branches) == @default_worlds_count

      # Verify each reality branch is properly initialized
      Enum.each(simulation.reality_branches, fn branch ->
        assert is_map(branch)
        assert branch.world_id != nil
        assert branch.quantum_state != nil
        assert branch.probability_amplitude > 0.0
        assert branch.coherence_time > 0
        assert branch.observation_count == 0
      end)
    end

    test "creates simulation with custom world count" do
      params = %{
        worlds_count: 50,
        initial_state: generate_test_quantum_state(),
        prediction_horizon: :hours_12
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      assert simulation.worlds_count == 50
      assert length(simulation.reality_branches) == 50

      # Verify probability normalization across all worlds
      total_probability = simulation.reality_branches
        |> Enum.map(& &1.probability_amplitude)
        |> Enum.reduce(0.0, fn amp, acc -> acc + amp * amp end)

      assert abs(total_probability - 1.0) < 0.001  # Normalized to 1.0
    end

    test "simulation with quantum superposition states" do
      # Create superposition state with multiple components
      superposition_state = %{
        state_vector: [0.577, 0.577, 0.408],  # Normalized 3-state superposition
        phase: [:math.pi / 4, :math.pi / 2, :math.pi / 3],
        amplitude: [0.577, 0.577, 0.408],
        energy_eigenvalue: [1.0e-19, 1.1e-19, 1.2e-19]
      }

      params = %{
        worlds_count: 15,
        initial_state: superposition_state,
        maintain_superposition: true
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      assert simulation.maintains_superposition == true
      assert simulation.superposition_components == 3

      # Verify each world maintains quantum coherence
      Enum.each(simulation.reality_branches, fn branch ->
        assert branch.quantum_coherence >= @reality_coherence_threshold
        assert branch.superposition_preserved == true
      end)
    end

    test "rejects invalid simulation parameters" do
      invalid_params = [
        %{worlds_count: 0},  # Zero worlds
        %{worlds_count: 1000},  # Too many worlds
        %{prediction_horizon: :invalid_horizon},
        %{initial_state: %{invalid: :state}},
        %{observation_strength: -0.5},  # Negative observation
        %{observation_strength: 1.5}   # > 1.0 observation
      ]

      Enum.each(invalid_params, fn params ->
        assert {:error, _reason} = QuantumRealitySimulator.start_simulation(params)
      end)
    end
  end

  describe "quantum tunneling event detection" do
    setup do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state(),
        enable_tunneling: true,
        tunneling_probability: @quantum_tunneling_probability
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)
      %{simulation: simulation}
    end

    test "detects quantum tunneling events", %{simulation: simulation} do
      # Generate tunneling conditions by evolving quantum states
      evolution_params = %{
        simulation_id: simulation.simulation_id,
        time_steps: 1000,
        enable_tunneling_detection: true
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.evolve_simulation(evolution_params)
      end)

      assert {:ok, evolved_simulation} = result
      assert_performance(duration)

      # Should detect some tunneling events in 1000 time steps
      tunneling_events = QuantumRealitySimulator.get_tunneling_events(simulation.simulation_id)

      assert length(tunneling_events) > 0

      # Verify tunneling event structure
      Enum.each(tunneling_events, fn event ->
        assert is_map(event)
        assert event.source_world_id != nil
        assert event.target_world_id != nil
        assert event.tunneling_probability >= 0.0
        assert event.tunneling_probability <= 1.0
        assert event.energy_barrier != nil
        assert event.timestamp != nil
        assert event.quantum_transition_amplitude != nil
      end)
    end

    test "calculates tunneling probabilities correctly", %{simulation: simulation} do
      # Create specific quantum barrier scenario
      barrier_params = %{
        energy_barrier: 2.0e-19,  # 2eV barrier
        particle_energy: 1.5e-19,  # 1.5eV particle (classical forbidden)
        barrier_width: 1.0e-9,     # 1nm barrier width
        particle_mass: 9.109e-31   # Electron mass
      }

      tunneling_prob = QuantumRealitySimulator.calculate_tunneling_probability(
        simulation.simulation_id,
        barrier_params
      )

      # Verify quantum tunneling formula: P = exp(-2 * sqrt(2m(V-E)) * a / ħ)
      assert tunneling_prob > 0.0
      assert tunneling_prob < 1.0

      # For these parameters, expect exponentially suppressed but non-zero probability
      assert tunneling_prob < 0.1  # Classical forbidden, so low probability
      assert tunneling_prob > 1.0e-10  # But quantum mechanically possible
    end

    test "handles inter-world quantum transitions", %{simulation: simulation} do
      # Select two worlds for transition analysis
      [source_world | rest] = simulation.reality_branches
      target_world = Enum.random(rest)

      transition_params = %{
        simulation_id: simulation.simulation_id,
        source_world_id: source_world.world_id,
        target_world_id: target_world.world_id,
        transition_operator: :quantum_tunnel
      }

      {:ok, transition_result} = QuantumRealitySimulator.execute_quantum_transition(transition_params)

      assert transition_result.transition_successful == true
      assert transition_result.probability_conservation < 0.001  # Near-zero violation
      assert transition_result.quantum_coherence_preserved >= @reality_coherence_threshold
      assert transition_result.entanglement_updated == true

      # Verify state evolution in target world
      updated_simulation = QuantumRealitySimulator.get_simulation(simulation.simulation_id)
      updated_target = Enum.find(updated_simulation.reality_branches,
                                 & &1.world_id == target_world.world_id)

      assert updated_target.quantum_state != target_world.quantum_state
      assert updated_target.tunneling_events_count > target_world.tunneling_events_count
    end

    test "respects conservation laws during tunneling", %{simulation: simulation} do
      initial_energy = QuantumRealitySimulator.calculate_total_energy(simulation.simulation_id)
      initial_probability = QuantumRealitySimulator.calculate_total_probability(simulation.simulation_id)

      # Execute multiple tunneling events
      1..10
      |> Enum.each(fn _ ->
        QuantumRealitySimulator.trigger_random_tunneling(simulation.simulation_id)
      end)

      final_energy = QuantumRealitySimulator.calculate_total_energy(simulation.simulation_id)
      final_probability = QuantumRealitySimulator.calculate_total_probability(simulation.simulation_id)

      # Energy conservation (within quantum uncertainty)
      energy_conservation_violation = abs(final_energy - initial_energy) / initial_energy
      assert energy_conservation_violation < 0.001  # 0.1% tolerance

      # Probability conservation (exact)
      probability_conservation = abs(final_probability - initial_probability)
      assert probability_conservation < 1.0e-10  # Machine precision
    end
  end

  describe "observer effect implementation" do
    setup do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state(),
        observer_enabled: true,
        observation_strength: @observer_effect_strength
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)
      %{simulation: simulation}
    end

    test "implements quantum measurement collapse", %{simulation: simulation} do
      # Select observable for measurement
      observable = %{
        operator: :position,
        measurement_basis: :coordinate,
        precision: 1.0e-12  # Femtometer precision
      }

      pre_measurement_coherence = QuantumRealitySimulator.calculate_coherence(simulation.simulation_id)

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.perform_quantum_measurement(
          simulation.simulation_id,
          observable
        )
      end)

      assert {:ok, measurement_result} = result
      assert_performance(duration)

      post_measurement_coherence = QuantumRealitySimulator.calculate_coherence(simulation.simulation_id)

      # Verify measurement collapse occurred
      assert measurement_result.measurement_value != nil
      assert measurement_result.measurement_uncertainty > 0
      assert measurement_result.collapse_occurred == true
      assert post_measurement_coherence < pre_measurement_coherence  # Decoherence

      # Verify Heisenberg uncertainty principle
      momentum_uncertainty = QuantumRealitySimulator.calculate_momentum_uncertainty(simulation.simulation_id)
      position_uncertainty = measurement_result.measurement_uncertainty

      uncertainty_product = position_uncertainty * momentum_uncertainty
      heisenberg_limit = 1.054571817e-34 / 2  # ħ/2

      assert uncertainty_product >= heisenberg_limit * 0.99  # Allow 1% numerical tolerance
    end

    test "applies observer effect across multiple worlds", %{simulation: simulation} do
      observer_params = %{
        simulation_id: simulation.simulation_id,
        observation_type: :weak_measurement,
        observer_strength: 0.1,  # Weak measurement
        worlds_affected: :all
      }

      initial_states = QuantumRealitySimulator.get_world_states(simulation.simulation_id)

      {:ok, observation_result} = QuantumRealitySimulator.apply_observer_effect(observer_params)

      final_states = QuantumRealitySimulator.get_world_states(simulation.simulation_id)

      assert observation_result.worlds_observed == @default_worlds_count
      assert observation_result.total_decoherence > 0
      assert observation_result.average_collapse_strength < 0.2  # Weak measurement

      # Verify each world experienced observer effect
      Enum.zip(initial_states, final_states)
      |> Enum.each(fn {initial, final} ->
        assert final.observer_interactions > initial.observer_interactions
        assert final.measurement_history != initial.measurement_history

        # Weak measurement should preserve most quantum coherence
        coherence_loss = initial.quantum_coherence - final.quantum_coherence
        assert coherence_loss > 0  # Some decoherence
        assert coherence_loss < 0.1  # But minimal for weak measurement
      end)
    end

    test "strong measurement causes complete collapse", %{simulation: simulation} do
      observer_params = %{
        simulation_id: simulation.simulation_id,
        observation_type: :strong_measurement,
        observer_strength: 1.0,  # Maximum strength
        measurement_basis: :energy_eigenstates
      }

      {:ok, observation_result} = QuantumRealitySimulator.apply_observer_effect(observer_params)

      assert observation_result.collapse_strength > 0.95  # Near-complete collapse
      assert observation_result.final_coherence < 0.1     # Minimal remaining coherence

      # Verify worlds collapsed to definite eigenstates
      final_states = QuantumRealitySimulator.get_world_states(simulation.simulation_id)

      Enum.each(final_states, fn state ->
        # Each world should be in definite energy eigenstate
        assert state.energy_eigenstate_purity > 0.95
        assert state.superposition_components == 1
        assert state.quantum_uncertainty < 0.05
      end)
    end

    test "observer effect preserves total probability", %{simulation: simulation} do
      initial_probability = QuantumRealitySimulator.calculate_total_probability(simulation.simulation_id)

      # Apply multiple observer effects
      observer_configurations = [
        %{observation_type: :weak_measurement, observer_strength: 0.05},
        %{observation_type: :intermediate_measurement, observer_strength: 0.3},
        %{observation_type: :strong_measurement, observer_strength: 0.8}
      ]

      Enum.each(observer_configurations, fn config ->
        params = Map.merge(config, %{simulation_id: simulation.simulation_id})
        {:ok, _result} = QuantumRealitySimulator.apply_observer_effect(params)
      end)

      final_probability = QuantumRealitySimulator.calculate_total_probability(simulation.simulation_id)

      # Total probability must be conserved (Born rule)
      probability_conservation = abs(final_probability - initial_probability)
      assert probability_conservation < 1.0e-12  # Machine precision conservation
    end
  end

  describe "prediction accuracy validation" do
    setup do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state(),
        prediction_engine: :enabled,
        accuracy_target: @prediction_accuracy_threshold
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)
      %{simulation: simulation}
    end

    test "achieves 99.95% prediction accuracy", %{simulation: simulation} do
      # Generate known test scenarios with predictable outcomes
      test_scenarios = generate_predictable_quantum_scenarios(100)

      {predictions, duration} = measure_time_us(fn ->
        Enum.map(test_scenarios, fn scenario ->
          QuantumRealitySimulator.predict_outcome(
            simulation.simulation_id,
            scenario
          )
        end)
      end)

      assert_performance(duration, 5000)  # Allow 5ms for 100 predictions

      # Calculate prediction accuracy
      correct_predictions = Enum.zip(test_scenarios, predictions)
        |> Enum.count(fn {scenario, prediction} ->
          validate_prediction_accuracy(scenario.expected_outcome, prediction)
        end)

      accuracy = correct_predictions / length(test_scenarios)

      assert accuracy >= @prediction_accuracy_threshold
      assert_prediction_accuracy(accuracy)
    end

    test "prediction engine handles uncertainty quantification", %{simulation: simulation} do
      uncertain_scenario = %{
        quantum_state: generate_test_quantum_state(state_vector: [0.7, 0.7, 0.14]),
        measurement_type: :position,
        time_evolution: 100,  # 100 time steps
        external_fields: []
      }

      prediction = QuantumRealitySimulator.predict_outcome(
        simulation.simulation_id,
        uncertain_scenario
      )

      assert prediction.outcome_probability >= 0.0
      assert prediction.outcome_probability <= 1.0
      assert prediction.uncertainty_bounds != nil
      assert prediction.confidence_interval != nil

      # Verify uncertainty bounds are reasonable
      {lower_bound, upper_bound} = prediction.uncertainty_bounds
      assert lower_bound < prediction.outcome_probability
      assert upper_bound > prediction.outcome_probability
      assert upper_bound - lower_bound < 0.1  # Tight uncertainty for quantum systems
    end

    test "prediction accuracy degrades gracefully with noise", %{simulation: simulation} do
      base_scenario = %{
        quantum_state: generate_test_quantum_state(),
        measurement_type: :energy,
        time_evolution: 50
      }

      noise_levels = [0.0, 0.01, 0.05, 0.1, 0.2]

      accuracies = Enum.map(noise_levels, fn noise_level ->
        noisy_scenario = Map.put(base_scenario, :noise_level, noise_level)

        predictions = 1..50
          |> Enum.map(fn _ ->
            QuantumRealitySimulator.predict_outcome(simulation.simulation_id, noisy_scenario)
          end)

        # Calculate accuracy for this noise level
        calculate_prediction_accuracy(predictions, base_scenario.expected_outcomes)
      end)

      # Verify graceful degradation: accuracy decreases with noise but stays reasonable
      [clean_accuracy | noisy_accuracies] = accuracies

      assert clean_accuracy >= @prediction_accuracy_threshold

      # Each increase in noise should not drastically reduce accuracy
      Enum.zip(accuracies, tl(accuracies))
      |> Enum.each(fn {current_acc, next_acc} ->
        accuracy_drop = current_acc - next_acc
        assert accuracy_drop < 0.1  # No more than 10% drop per noise step
        assert next_acc > 0.8       # Maintain reasonable accuracy even with noise
      end)
    end

    test "prediction engine validates quantum mechanical constraints", %{simulation: simulation} do
      # Test prediction with invalid quantum scenario
      invalid_scenario = %{
        quantum_state: %{
          state_vector: [1.0, 1.0],  # Not normalized: |1|² + |1|² = 2 ≠ 1
          phase: 0,
          amplitude: 2.0  # Invalid: > 1.0
        },
        measurement_type: :position
      }

      assert {:error, :invalid_quantum_state} = QuantumRealitySimulator.predict_outcome(
        simulation.simulation_id,
        invalid_scenario
      )

      # Test with valid quantum state
      valid_scenario = %{
        quantum_state: generate_normalized_state_vector(4),
        measurement_type: :momentum,
        time_evolution: 25
      }

      assert {:ok, _prediction} = QuantumRealitySimulator.predict_outcome(
        simulation.simulation_id,
        valid_scenario
      )
    end
  end

  describe "performance requirements" do
    test "simulation creation completes in sub-millisecond time" do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state(),
        performance_mode: :optimized
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.start_simulation(params)
      end)

      assert {:ok, _simulation} = result
      assert_performance(duration)  # < 1000μs
    end

    test "quantum state evolution maintains sub-millisecond performance" do
      params = %{
        worlds_count: 10,  # Smaller for performance test
        initial_state: generate_test_quantum_state()
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      evolution_params = %{
        simulation_id: simulation.simulation_id,
        time_steps: 100,
        evolution_operator: :schrodinger
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.evolve_simulation(evolution_params)
      end)

      assert {:ok, _evolved} = result
      assert_performance(duration)
    end

    test "observer effect application meets performance requirements" do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state()
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      observer_params = %{
        simulation_id: simulation.simulation_id,
        observation_type: :weak_measurement,
        observer_strength: 0.1
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.apply_observer_effect(observer_params)
      end)

      assert {:ok, _observation} = result
      assert_performance(duration)
    end

    test "prediction generation meets sub-millisecond requirements" do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state()
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      scenario = %{
        quantum_state: generate_test_quantum_state(),
        measurement_type: :energy,
        time_evolution: 50
      }

      {result, duration} = measure_time_us(fn ->
        QuantumRealitySimulator.predict_outcome(simulation.simulation_id, scenario)
      end)

      assert {:ok, _prediction} = result
      assert_performance(duration)
    end
  end

  describe "error handling and edge cases" do
    test "handles simulation cleanup on termination" do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state()
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)
      simulation_id = simulation.simulation_id

      # Verify simulation exists
      assert {:ok, _sim} = QuantumRealitySimulator.get_simulation(simulation_id)

      # Terminate simulation
      :ok = QuantumRealitySimulator.stop_simulation(simulation_id)

      # Verify cleanup
      assert {:error, :simulation_not_found} = QuantumRealitySimulator.get_simulation(simulation_id)

      # Verify ETS tables cleaned up
      refute :ets.whereis(:quantum_simulations) == :undefined
      refute :ets.member(:quantum_simulations, simulation_id)
    end

    test "handles invalid simulation operations gracefully" do
      non_existent_id = "non_existent_simulation_id"

      # All operations should fail gracefully
      assert {:error, :simulation_not_found} =
        QuantumRealitySimulator.evolve_simulation(%{simulation_id: non_existent_id})

      assert {:error, :simulation_not_found} =
        QuantumRealitySimulator.apply_observer_effect(%{simulation_id: non_existent_id})

      assert {:error, :simulation_not_found} =
        QuantumRealitySimulator.predict_outcome(non_existent_id, %{})

      assert {:error, :simulation_not_found} =
        QuantumRealitySimulator.get_tunneling_events(non_existent_id)
    end

    test "validates quantum mechanical constraints" do
      # Test with non-normalized state vector
      invalid_state = %{
        state_vector: [1.0, 1.0],  # |1|² + |1|² = 2 ≠ 1
        phase: 0,
        amplitude: 1.0
      }

      params = %{
        worlds_count: 5,
        initial_state: invalid_state
      }

      assert {:error, :invalid_quantum_state} = QuantumRealitySimulator.start_simulation(params)

      # Test with valid normalized state
      valid_state = generate_test_quantum_state()
      assert validate_quantum_state_normalization(valid_state.state_vector)

      valid_params = Map.put(params, :initial_state, valid_state)
      assert {:ok, _simulation} = QuantumRealitySimulator.start_simulation(valid_params)
    end

    test "handles resource exhaustion gracefully" do
      # Attempt to create too many simultaneous simulations
      simulations = Enum.map(1..100, fn _i ->
        params = %{
          worlds_count: 5,
          initial_state: generate_test_quantum_state()
        }

        QuantumRealitySimulator.start_simulation(params)
      end)

      successful_simulations = Enum.count(simulations, fn
        {:ok, _} -> true
        {:error, _} -> false
      end)

      # Should either succeed or fail gracefully with resource error
      failed_simulations = Enum.filter(simulations, fn
        {:error, :resource_exhaustion} -> true
        {:error, :max_simulations_exceeded} -> true
        _ -> false
      end)

      # At least some should succeed, failures should be graceful
      assert successful_simulations > 0
      assert length(failed_simulations) + successful_simulations == 100

      # Clean up successful simulations
      Enum.each(simulations, fn
        {:ok, simulation} ->
          QuantumRealitySimulator.stop_simulation(simulation.simulation_id)
        {:error, _} ->
          :ok
      end)
    end
  end

  describe "integration with quantum coherence manager" do
    test "respects coherence thresholds during simulation" do
      params = %{
        worlds_count: @default_worlds_count,
        initial_state: generate_test_quantum_state(),
        coherence_monitoring: :enabled,
        coherence_threshold: 0.95
      }

      {:ok, simulation} = QuantumRealitySimulator.start_simulation(params)

      # Evolve simulation to test coherence monitoring
      evolution_params = %{
        simulation_id: simulation.simulation_id,
        time_steps: 500,
        decoherence_sources: [:environmental_noise, :measurement_back_action]
      }

      {:ok, evolved_simulation} = QuantumRealitySimulator.evolve_simulation(evolution_params)

      # Verify coherence monitoring triggered corrective actions
      assert evolved_simulation.coherence_corrections_applied > 0
      assert evolved_simulation.final_coherence >= 0.95
      assert evolved_simulation.coherence_monitoring_active == true

      # Check that low-coherence worlds were corrected or removed
      low_coherence_worlds = Enum.count(evolved_simulation.reality_branches, fn branch ->
        branch.quantum_coherence < 0.95
      end)

      assert low_coherence_worlds == 0  # All worlds should meet threshold
    end
  end

  # Helper functions for quantum reality testing

  defp generate_predictable_quantum_scenarios(count) do
    Enum.map(1..count, fn i ->
      %{
        quantum_state: generate_test_quantum_state(awareness: 0.8, intentionality: 0.7),
        measurement_type: Enum.random([:position, :momentum, :energy, :spin]),
        time_evolution: :rand.uniform(100),
        expected_outcome: calculate_expected_outcome(i),
        scenario_id: i
      }
    end)
  end

  defp calculate_expected_outcome(scenario_id) do
    # Generate deterministic expected outcomes for testing
    :rand.seed(:exsss, {scenario_id, 42, 2026})
    %{
      measurement_value: :rand.uniform() * 1.0e-19,
      probability: :rand.uniform(),
      uncertainty: :rand.uniform() * 1.0e-20
    }
  end

  defp validate_prediction_accuracy(expected, predicted) do
    value_error = abs(expected.measurement_value - predicted.measurement_value) / expected.measurement_value
    prob_error = abs(expected.probability - predicted.probability)

    value_error < 0.01 and prob_error < 0.01  # 1% tolerance
  end

  defp calculate_prediction_accuracy(predictions, expected_outcomes) do
    correct_count = Enum.zip(predictions, expected_outcomes)
      |> Enum.count(fn {pred, exp} ->
        case pred do
          {:ok, prediction} -> validate_prediction_accuracy(exp, prediction)
          {:error, _} -> false
        end
      end)

    correct_count / length(predictions)
  end
end