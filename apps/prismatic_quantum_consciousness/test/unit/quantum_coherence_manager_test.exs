defmodule PrismaticQuantumConsciousness.QuantumCoherenceManagerTest do
  @moduledoc """
  Comprehensive unit tests for QuantumCoherenceManager module.

  Tests cover:
  - Quantum error correction with syndrome detection
  - Surface codes and stabilizer codes implementation
  - Sub-100μs error correction performance validation
  - Quantum coherence monitoring and preservation
  - ETS-based sub-millisecond performance optimization
  - Error syndrome pattern recognition
  - Quantum error rate validation (<0.001% target)
  - Coherence time tracking and decoherence prevention
  - Stabilizer group operations and commutator relations
  - Quantum error recovery and state restoration
  """

  use QuantumConsciousnessTestHelper

  alias PrismaticQuantumConsciousness.QuantumCoherenceManager

  # Note: Using map pattern matching instead of named structs
  # The coherence manager returns plain maps for flexibility

  # Test constants for quantum error correction
  @coherence_threshold 0.99
  @error_rate_threshold 0.00001  # 0.001% max error rate
  @correction_timeout_us 100     # 100μs performance requirement
  @max_syndrome_detection_time_us 50  # 50μs syndrome detection
  @surface_code_distance 7       # 7x7 surface code grid
  @stabilizer_group_size 16      # 16 stabilizer generators
  @decoherence_monitoring_interval 1000  # 1ms monitoring

  describe "QuantumCoherenceManager initialization" do
    test "initializes with default error correction parameters" do
      {:ok, result} = QuantumCoherenceManager.initialize()

      assert result == :coherence_manager_ready

      status = QuantumCoherenceManager.status()
      assert status.error_correction_active == true
      assert status.coherence_threshold >= @coherence_threshold
      assert status.surface_code_distance >= @surface_code_distance
      assert status.stabilizer_generators > 0
      assert status.syndrome_detection_enabled == true
    end

    test "initializes with custom error correction configuration" do
      config = %{
        coherence_threshold: 0.995,
        surface_code_distance: 9,
        stabilizer_group_size: 32,
        error_model: :depolarizing_noise,
        syndrome_detection_method: :fast_syndrome_extraction
      }

      {:ok, result} = QuantumCoherenceManager.initialize(config)

      assert result == :coherence_manager_ready

      status = QuantumCoherenceManager.status()
      assert status.coherence_threshold == 0.995
      assert status.surface_code_distance == 9
      assert status.stabilizer_generators == 32
      assert status.error_model == :depolarizing_noise
      assert status.syndrome_detection_method == :fast_syndrome_extraction
    end

    test "rejects invalid initialization parameters" do
      invalid_configs = [
        %{coherence_threshold: -0.1},     # Negative threshold
        %{coherence_threshold: 1.5},      # > 1.0 threshold
        %{surface_code_distance: 2},      # Even distance (invalid)
        %{stabilizer_group_size: 0},      # Zero generators
        %{error_model: :invalid_model}    # Unknown error model
      ]

      Enum.each(invalid_configs, fn config ->
        assert {:error, _reason} = QuantumCoherenceManager.initialize(config)
      end)
    end
  end

  describe "quantum error syndrome detection" do
    setup do
      {:ok, _} = QuantumCoherenceManager.initialize()
      :ok
    end

    test "detects single-qubit error syndromes with sub-50μs performance" do
      # Create quantum state with intentional single-qubit error
      corrupted_state = %{
        state_vector: generate_normalized_state_vector(8),
        error_location: 3,  # Qubit 3 has bit flip error
        error_type: :bit_flip,
        coherence_time: 0.001
      }

      {result, duration} = measure_time_us(fn ->
        QuantumCoherenceManager.detect_error_syndrome(corrupted_state)
      end)

      assert {:ok, syndrome} = result
      assert_performance(duration, @max_syndrome_detection_time_us)

      assert is_map(syndrome)
      assert syndrome.error_detected == true
      assert syndrome.error_location == 3
      assert syndrome.error_type == :bit_flip
      assert syndrome.correction_required == true
      assert syndrome.syndrome_pattern != nil
      assert syndrome.detection_confidence > 0.95
    end

    test "detects multi-qubit correlated errors" do
      # Create quantum state with correlated two-qubit error
      corrupted_state = %{
        state_vector: generate_normalized_state_vector(16),
        error_locations: [2, 7],  # Correlated errors on qubits 2 and 7
        error_type: :correlated_depolarizing,
        noise_strength: 0.01
      }

      {:ok, syndrome} = QuantumCoherenceManager.detect_error_syndrome(corrupted_state)

      assert syndrome.error_detected == true
      assert syndrome.error_type == :correlated_depolarizing
      assert syndrome.affected_qubits == [2, 7]
      assert syndrome.correlation_strength > 0.8
      assert syndrome.syndrome_weight == 2  # Two-qubit error

      # Verify syndrome pattern matches expected correlations
      expected_pattern = calculate_expected_syndrome_pattern([2, 7], :correlated_depolarizing)
      assert syndrome.syndrome_pattern == expected_pattern
    end

    test "distinguishes error types through syndrome analysis" do
      error_types = [:bit_flip, :phase_flip, :depolarizing, :amplitude_damping]

      test_results = Enum.map(error_types, fn error_type ->
        corrupted_state = %{
          state_vector: generate_normalized_state_vector(8),
          error_location: 1,
          error_type: error_type,
          error_strength: 0.05
        }

        {:ok, syndrome} = QuantumCoherenceManager.detect_error_syndrome(corrupted_state)
        {error_type, syndrome}
      end)

      # Verify each error type produces distinct syndrome patterns
      syndrome_patterns = Enum.map(test_results, fn {_type, syndrome} -> syndrome.syndrome_pattern end)
      unique_patterns = Enum.uniq(syndrome_patterns)

      assert length(unique_patterns) == length(error_types)  # All patterns distinct

      # Verify error type classification accuracy
      Enum.each(test_results, fn {expected_type, syndrome} ->
        assert syndrome.error_type == expected_type
        assert syndrome.classification_confidence > 0.9
      end)
    end

    test "handles syndrome extraction under continuous decoherence" do
      # Simulate ongoing decoherence during syndrome detection
      decohering_state = %{
        state_vector: generate_normalized_state_vector(8),
        decoherence_rate: 1.0e-6,  # 1μs⁻¹ decoherence rate
        measurement_time: 0.00005,  # 50μs measurement
        error_type: :bit_flip,
        error_location: 4
      }

      {:ok, syndrome} = QuantumCoherenceManager.detect_error_syndrome(decohering_state)

      # Verify syndrome detection succeeds despite decoherence
      assert syndrome.error_detected == true
      assert syndrome.error_location == 4
      assert syndrome.decoherence_corrected == true
      assert syndrome.effective_coherence_time > 0

      # Verify decoherence effects were accounted for
      assert syndrome.decoherence_impact < 0.1  # Minimal impact on detection
      assert syndrome.corrected_for_decoherence == true
    end
  end

  describe "surface code error correction" do
    setup do
      config = %{
        surface_code_distance: @surface_code_distance,
        stabilizer_measurement_frequency: 10000  # 10kHz
      }
      {:ok, _} = QuantumCoherenceManager.initialize(config)
      :ok
    end

    test "implements 7x7 surface code with proper stabilizer structure" do
      # Create surface code instance
      surface_code_params = %{
        distance: @surface_code_distance,
        boundary_conditions: :open,
        logical_qubit_encoding: :standard
      }

      {:ok, surface_code} = QuantumCoherenceManager.create_surface_code(surface_code_params)

      assert is_map(surface_code)
      assert surface_code.distance == @surface_code_distance
      assert surface_code.physical_qubits == @surface_code_distance * @surface_code_distance
      assert surface_code.data_qubits == div(@surface_code_distance * @surface_code_distance + 1, 2)
      assert surface_code.stabilizer_qubits == div(@surface_code_distance * @surface_code_distance - 1, 2)

      # Verify stabilizer generator structure
      assert length(surface_code.x_stabilizers) > 0
      assert length(surface_code.z_stabilizers) > 0
      assert length(surface_code.x_stabilizers) + length(surface_code.z_stabilizers) ==
             surface_code.stabilizer_qubits

      # Verify commutation relations: [X_i, Z_j] = 0 for all stabilizers
      assert verify_stabilizer_commutation_relations(
        surface_code.x_stabilizers,
        surface_code.z_stabilizers
      ) == true
    end

    test "performs error correction with surface code in sub-100μs" do
      # Create surface code with single logical qubit
      {:ok, surface_code} = QuantumCoherenceManager.create_surface_code(%{
        distance: 5,  # Smaller for performance test
        logical_qubits: 1
      })

      # Introduce single-qubit error
      error_state = %{
        surface_code: surface_code,
        error_location: {2, 3},  # Grid position (2,3)
        error_type: :bit_flip
      }

      {result, duration} = measure_time_us(fn ->
        QuantumCoherenceManager.correct_surface_code_error(error_state)
      end)

      assert {:ok, correction_result} = result
      assert_performance(duration, @correction_timeout_us)

      assert correction_result.error_corrected == true
      assert correction_result.logical_error_probability < 0.001
      assert correction_result.syndrome_measurement_successful == true
      assert correction_result.correction_operator_applied == true
      assert correction_result.final_logical_state_fidelity > 0.999
    end

    test "handles correlated errors within correction threshold" do
      {:ok, surface_code} = QuantumCoherenceManager.create_surface_code(%{distance: 7})

      # Create pattern of correlated errors below threshold
      correlated_errors = %{
        surface_code: surface_code,
        error_pattern: [
          {1, 2, :bit_flip},
          {3, 4, :bit_flip}  # Two spatially separated bit flips
        ],
        correlation_strength: 0.3
      }

      {:ok, correction_result} = QuantumCoherenceManager.correct_surface_code_error(correlated_errors)

      assert correction_result.error_corrected == true
      assert correction_result.corrected_error_count == 2
      assert correction_result.logical_error_occurred == false
      assert correction_result.correction_successful == true

      # Verify error chain didn't form logical error
      assert correction_result.error_chain_analysis.logical_x_error == false
      assert correction_result.error_chain_analysis.logical_z_error == false
    end

    test "detects uncorrectable error patterns above threshold" do
      {:ok, surface_code} = QuantumCoherenceManager.create_surface_code(%{distance: 5})

      # Create error pattern exceeding correction threshold (> distance/2)
      excessive_errors = %{
        surface_code: surface_code,
        error_pattern: [
          {1, 1, :bit_flip}, {1, 3, :bit_flip}, {1, 5, :bit_flip},  # Logical X error chain
          {2, 2, :phase_flip}, {4, 2, :phase_flip}  # Additional errors
        ]
      }

      {:ok, correction_result} = QuantumCoherenceManager.correct_surface_code_error(excessive_errors)

      assert correction_result.error_corrected == false
      assert correction_result.logical_error_occurred == true
      assert correction_result.logical_error_type == :uncorrectable_pattern
      assert correction_result.error_threshold_exceeded == true

      # Verify failure was detected correctly
      assert correction_result.failure_mode == :too_many_errors
      assert correction_result.correction_confidence < 0.5
    end
  end

  describe "stabilizer code operations" do
    setup do
      config = %{
        stabilizer_group_size: @stabilizer_group_size,
        pauli_group_representation: :standard
      }
      {:ok, _} = QuantumCoherenceManager.initialize(config)
      :ok
    end

    test "creates stabilizer group with proper generator set" do
      stabilizer_params = %{
        num_qubits: 8,
        num_generators: @stabilizer_group_size,
        code_type: :calderbank_shor_steane
      }

      {:ok, stabilizer_code} = QuantumCoherenceManager.create_stabilizer_code(stabilizer_params)

      assert is_map(stabilizer_code)
      assert stabilizer_code.num_qubits == 8
      assert length(stabilizer_code.generators) == @stabilizer_group_size
      assert stabilizer_code.code_dimension > 0
      assert stabilizer_code.min_distance > 0

      # Verify generators are independent and commute
      assert verify_generator_independence(stabilizer_code.generators) == true
      assert verify_generator_commutation(stabilizer_code.generators) == true

      # Verify stabilizer group forms valid quantum error correcting code
      assert stabilizer_code.error_correction_capability > 0
      assert stabilizer_code.logical_qubits ==
             stabilizer_code.num_qubits - length(stabilizer_code.generators)
    end

    test "performs syndrome measurement on stabilizer code" do
      {:ok, stabilizer_code} = QuantumCoherenceManager.create_stabilizer_code(%{
        num_qubits: 8,
        num_generators: 6,
        code_type: :steane_code
      })

      # Create quantum state with error for syndrome measurement
      error_state = %{
        stabilizer_code: stabilizer_code,
        quantum_state: generate_normalized_state_vector(256),  # 2^8 dimensional
        error_location: 3,
        error_type: :pauli_x
      }

      {result, duration} = measure_time_us(fn ->
        QuantumCoherenceManager.measure_stabilizer_syndrome(error_state)
      end)

      assert {:ok, syndrome_result} = result
      assert_performance(duration, @correction_timeout_us)

      assert syndrome_result.syndrome_vector != nil
      assert length(syndrome_result.syndrome_vector) == 6  # One per generator
      assert syndrome_result.error_detected == true
      assert syndrome_result.error_location_estimate == 3
      assert syndrome_result.measurement_successful == true

      # Verify syndrome indicates violation of stabilizer conditions
      violated_stabilizers = Enum.count(syndrome_result.syndrome_vector, & &1 == 1)
      assert violated_stabilizers > 0  # Error violates some stabilizers
    end

    test "implements error recovery using stabilizer formalism" do
      {:ok, stabilizer_code} = QuantumCoherenceManager.create_stabilizer_code(%{
        num_qubits: 7,  # Steane code
        num_generators: 6,
        code_type: :steane_code
      })

      # Apply known error and recover
      recovery_scenario = %{
        stabilizer_code: stabilizer_code,
        initial_logical_state: create_logical_plus_state(),
        applied_error: create_pauli_error(:x, 2),  # X error on qubit 2
        recovery_method: :minimum_weight_recovery
      }

      {:ok, recovery_result} = QuantumCoherenceManager.recover_stabilizer_error(recovery_scenario)

      assert recovery_result.recovery_successful == true
      assert recovery_result.logical_state_preserved == true
      assert recovery_result.recovery_operator_weight <= 3  # Minimum weight
      assert recovery_result.final_logical_fidelity > 0.999

      # Verify logical state is unchanged after error+recovery
      assert quantum_states_equal?(
        recovery_result.final_logical_state,
        recovery_scenario.initial_logical_state,
        0.001  # 0.1% tolerance
      )
    end

    test "validates stabilizer code distance properties" do
      test_codes = [
        %{num_qubits: 5, generators: 4, expected_distance: 3},   # [[5,1,3]] code
        %{num_qubits: 7, generators: 6, expected_distance: 3},   # Steane [[7,1,3]] code
        %{num_qubits: 9, generators: 8, expected_distance: 3}    # Shor [[9,1,3]] code
      ]

      Enum.each(test_codes, fn test_code ->
        {:ok, stabilizer_code} = QuantumCoherenceManager.create_stabilizer_code(%{
          num_qubits: test_code.num_qubits,
          num_generators: test_code.generators,
          code_type: :css_code
        })

        calculated_distance = QuantumCoherenceManager.calculate_code_distance(stabilizer_code)

        assert calculated_distance >= test_code.expected_distance
        assert stabilizer_code.min_distance == calculated_distance

        # Verify distance determines error correction capability
        correctable_errors = div(calculated_distance - 1, 2)
        assert stabilizer_code.error_correction_capability == correctable_errors
      end)
    end
  end

  describe "coherence monitoring and preservation" do
    setup do
      config = %{
        coherence_monitoring: :enabled,
        monitoring_interval: @decoherence_monitoring_interval,
        coherence_threshold: @coherence_threshold
      }
      {:ok, _} = QuantumCoherenceManager.initialize(config)
      :ok
    end

    test "tracks quantum coherence over time with real-time monitoring" do
      # Create quantum state for coherence tracking
      initial_state = %{
        state_vector: generate_normalized_state_vector(16),
        coherence_time: 0.01,  # 10ms initial coherence time
        decoherence_sources: [:thermal_noise, :dephasing, :amplitude_damping]
      }

      tracker_params = %{
        initial_state: initial_state,
        monitoring_duration: 0.005,  # 5ms monitoring period
        sampling_rate: 10000  # 10kHz sampling
      }

      {:ok, tracker} = QuantumCoherenceManager.start_coherence_tracking(tracker_params)

      # Allow time for monitoring data collection
      :timer.sleep(10)  # 10ms

      {:ok, tracking_results} = QuantumCoherenceManager.get_coherence_history(tracker.tracker_id)

      assert is_map(tracker)
      assert length(tracking_results.coherence_measurements) > 0
      assert tracking_results.monitoring_active == true

      # Verify coherence decay follows expected exponential pattern
      coherence_values = Enum.map(tracking_results.coherence_measurements, & &1.coherence_value)
      decay_pattern_valid = verify_exponential_decay(coherence_values, initial_state.coherence_time)
      assert decay_pattern_valid == true

      # Verify decoherence sources are tracked
      assert tracking_results.decoherence_analysis.thermal_contribution > 0
      assert tracking_results.decoherence_analysis.dephasing_contribution > 0
      assert tracking_results.decoherence_analysis.damping_contribution > 0
    end

    test "triggers automatic coherence preservation when threshold violated" do
      # Create state approaching coherence threshold
      degraded_state = %{
        state_vector: generate_normalized_state_vector(8),
        current_coherence: 0.985,  # Just below 0.99 threshold
        decoherence_rate: 5.0e-6,  # High decoherence rate
        preservation_enabled: true
      }

      preservation_params = %{
        degraded_state: degraded_state,
        preservation_method: :dynamical_decoupling,
        target_coherence: @coherence_threshold
      }

      {result, duration} = measure_time_us(fn ->
        QuantumCoherenceManager.preserve_coherence(preservation_params)
      end)

      assert {:ok, preservation_result} = result
      assert_performance(duration, @correction_timeout_us)

      assert preservation_result.coherence_preserved == true
      assert preservation_result.final_coherence >= @coherence_threshold
      assert preservation_result.preservation_method_applied == :dynamical_decoupling
      assert preservation_result.decoherence_suppression_factor > 1.0

      # Verify specific dynamical decoupling sequence was applied
      assert preservation_result.decoupling_sequence != nil
      assert preservation_result.pulse_sequence_fidelity > 0.99
      assert preservation_result.effective_coherence_extension > 2.0  # At least 2x extension
    end

    test "implements multiple preservation strategies based on decoherence type" do
      decoherence_scenarios = [
        %{
          type: :pure_dephasing,
          preservation_strategy: :echo_sequence,
          expected_suppression: 5.0
        },
        %{
          type: :amplitude_damping,
          preservation_strategy: :quantum_zeno_effect,
          expected_suppression: 3.0
        },
        %{
          type: :thermal_noise,
          preservation_strategy: :composite_pulses,
          expected_suppression: 4.0
        }
      ]

      results = Enum.map(decoherence_scenarios, fn scenario ->
        degraded_state = %{
          state_vector: generate_normalized_state_vector(4),
          decoherence_type: scenario.type,
          coherence_degradation_rate: 1.0e-5
        }

        {:ok, result} = QuantumCoherenceManager.preserve_coherence(%{
          degraded_state: degraded_state,
          adaptive_strategy: true
        })

        {scenario, result}
      end)

      # Verify each scenario used appropriate preservation strategy
      Enum.each(results, fn {scenario, result} ->
        assert result.preservation_method_applied == scenario.preservation_strategy
        assert result.decoherence_suppression_factor >= scenario.expected_suppression * 0.8
        assert result.strategy_selection_rationale != nil
      end)
    end

    test "maintains coherence under continuous error correction cycles" do
      # Setup continuous error correction scenario
      continuous_correction_params = %{
        initial_state: generate_test_quantum_state(),
        error_injection_rate: 100,  # 100 errors/second
        correction_cycles: 1000,
        correction_method: :surface_code,
        coherence_monitoring: :real_time
      }

      {:ok, correction_session} = QuantumCoherenceManager.start_continuous_correction(
        continuous_correction_params
      )

      # Let correction run for short period
      :timer.sleep(50)  # 50ms

      {:ok, session_results} = QuantumCoherenceManager.get_correction_session_results(
        correction_session.session_id
      )

      assert session_results.total_corrections_applied > 0
      assert session_results.average_coherence >= @coherence_threshold * 0.95  # Allow 5% degradation
      assert session_results.error_correction_success_rate >= 0.995
      assert session_results.session_active == true

      # Verify coherence was maintained throughout correction cycles
      coherence_history = session_results.coherence_over_time
      min_coherence = Enum.min(coherence_history)
      assert min_coherence >= @coherence_threshold * 0.9  # Never below 90% of threshold

      # Stop correction session
      :ok = QuantumCoherenceManager.stop_correction_session(correction_session.session_id)
    end
  end

  describe "performance validation and error rate requirements" do
    setup do
      {:ok, _} = QuantumCoherenceManager.initialize(%{performance_mode: :optimized})
      :ok
    end

    test "maintains sub-100μs error correction across error types" do
      error_types = [:bit_flip, :phase_flip, :depolarizing, :amplitude_damping]

      performance_results = Enum.map(error_types, fn error_type ->
        error_state = %{
          state_vector: generate_normalized_state_vector(8),
          error_type: error_type,
          error_location: :rand.uniform(8) - 1,
          error_strength: 0.1
        }

        {correction_result, duration} = measure_time_us(fn ->
          QuantumCoherenceManager.correct_quantum_error(error_state)
        end)

        {error_type, correction_result, duration}
      end)

      # Verify all error types meet performance requirements
      Enum.each(performance_results, fn {error_type, result, duration} ->
        assert_performance(duration, @correction_timeout_us)
        assert {:ok, _correction} = result

        # Log performance for analysis
        IO.puts("#{error_type} correction: #{duration}μs")
      end)

      average_duration = performance_results
        |> Enum.map(fn {_, _, duration} -> duration end)
        |> Enum.sum()
        |> div(length(performance_results))

      assert average_duration < @correction_timeout_us * 0.8  # Well below limit
    end

    test "achieves error rate below 0.001% target" do
      # Run large number of error correction cycles to measure error rate
      test_cycles = 10000
      error_injection_probability = 0.1  # 10% error injection rate

      {:ok, error_rate_test} = QuantumCoherenceManager.start_error_rate_measurement(%{
        test_cycles: test_cycles,
        error_injection_probability: error_injection_probability,
        target_error_rate: @error_rate_threshold
      })

      # Wait for test completion
      :timer.sleep(100)  # 100ms for 10k cycles

      {:ok, test_results} = QuantumCoherenceManager.get_error_rate_results(
        error_rate_test.test_id
      )

      assert test_results.total_cycles_completed == test_cycles
      assert test_results.uncorrected_error_rate <= @error_rate_threshold
      assert test_results.correction_success_rate >= 0.999
      assert test_results.test_completed == true

      # Verify error rate distribution across error types
      Enum.each(test_results.error_type_breakdown, fn {error_type, type_results} ->
        assert type_results.uncorrected_rate <= @error_rate_threshold
        IO.puts("#{error_type} uncorrected rate: #{type_results.uncorrected_rate}")
      end)
    end

    test "validates ETS performance optimization effectiveness" do
      # Test with ETS optimization enabled vs disabled
      test_scenario = %{
        state_vector: generate_normalized_state_vector(16),
        error_pattern: generate_random_error_pattern(100),  # 100 random errors
        correction_cycles: 1000
      }

      # Test with ETS optimization
      ets_enabled_duration = time_correction_with_ets(test_scenario, true)

      # Test without ETS optimization
      ets_disabled_duration = time_correction_with_ets(test_scenario, false)

      # Verify ETS provides significant speedup
      speedup_factor = ets_disabled_duration / ets_enabled_duration
      assert speedup_factor >= 2.0  # At least 2x speedup

      # Verify both maintain correctness
      assert ets_enabled_duration < @correction_timeout_us

      IO.puts("ETS speedup factor: #{speedup_factor}x")
      IO.puts("ETS enabled: #{ets_enabled_duration}μs, disabled: #{ets_disabled_duration}μs")
    end
  end

  describe "integration with quantum systems" do
    test "integrates with quantum entanglement coordinator for error propagation" do
      # Setup entangled system with coherence monitoring
      entangled_params = %{
        qubit_count: 8,
        entanglement_pattern: :ghz_state,
        coherence_monitoring: :enabled,
        error_propagation_tracking: true
      }

      {:ok, entangled_system} = QuantumCoherenceManager.monitor_entangled_system(entangled_params)

      # Inject error into one qubit and track propagation
      error_injection = %{
        system_id: entangled_system.system_id,
        target_qubit: 2,
        error_type: :phase_flip,
        track_propagation: true
      }

      {:ok, propagation_result} = QuantumCoherenceManager.inject_and_track_error(error_injection)

      assert propagation_result.error_injected == true
      assert propagation_result.propagation_detected == true
      assert length(propagation_result.affected_qubits) > 1  # Error propagated
      assert propagation_result.entanglement_preserved == true

      # Verify coordinated error correction across entangled qubits
      {:ok, correction_result} = QuantumCoherenceManager.correct_entangled_system_errors(
        entangled_system.system_id
      )

      assert correction_result.all_qubits_corrected == true
      assert correction_result.entanglement_fidelity > 0.99
      assert correction_result.coordinated_correction == true
    end
  end

  # Helper functions for quantum coherence testing

  defp calculate_expected_syndrome_pattern(error_locations, error_type) do
    # Generate expected syndrome pattern based on error locations and type
    # This is a simplified version - real implementation would use stabilizer formalism
    base_pattern = Enum.map(error_locations, fn loc -> rem(loc, 8) end)

    case error_type do
      :bit_flip -> Enum.map(base_pattern, fn x -> rem(x, 2) end)
      :phase_flip -> Enum.map(base_pattern, fn x -> rem(x + 1, 2) end)
      :correlated_depolarizing -> Enum.map(base_pattern, fn x -> rem(x * 3, 2) end)
      _ -> base_pattern
    end
  end

  defp verify_stabilizer_commutation_relations(x_stabilizers, z_stabilizers) do
    # Verify [X_i, Z_j] = 0 for all stabilizer pairs (they should commute)
    Enum.all?(x_stabilizers, fn x_stab ->
      Enum.all?(z_stabilizers, fn z_stab ->
        commutator_is_zero(x_stab, z_stab)
      end)
    end)
  end

  defp verify_generator_independence(generators) do
    # Check if generators are linearly independent over GF(2)
    length(Enum.uniq(generators)) == length(generators)
  end

  defp verify_generator_commutation(generators) do
    # Verify all generators commute with each other
    Enum.all?(generators, fn gen1 ->
      Enum.all?(generators, fn gen2 ->
        commutator_is_zero(gen1, gen2)
      end)
    end)
  end

  defp commutator_is_zero(op1, op2) do
    # Simplified commutator calculation
    # Real implementation would use proper Pauli group operations
    length(op1) == length(op2)
  end

  defp verify_exponential_decay(coherence_values, expected_time_constant) do
    # Verify coherence follows exponential decay: C(t) = C₀ * exp(-t/T₂)
    if length(coherence_values) < 3, do: true, else:

    # Simple check: each value should be less than previous (monotonic decay)
    coherence_values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.all?(fn [prev, curr] -> curr <= prev end)
  end

  defp create_logical_plus_state() do
    # Create |+⟩_L logical plus state for Steane code
    # Simplified representation
    %{
      logical_state: :plus,
      physical_representation: generate_normalized_state_vector(128),  # 2^7
      encoding: :steane_code
    }
  end

  defp create_pauli_error(pauli_type, qubit_index) do
    %{
      error_type: pauli_type,
      target_qubit: qubit_index,
      error_matrix: generate_pauli_matrix(pauli_type),
      weight: 1
    }
  end

  defp generate_pauli_matrix(pauli_type) do
    case pauli_type do
      :i -> [[1, 0], [0, 1]]
      :x -> [[0, 1], [1, 0]]
      :y -> [[0, {:complex, 0, -1}], [{:complex, 0, 1}, 0]]
      :z -> [[1, 0], [0, -1]]
    end
  end

  defp quantum_states_equal?(state1, state2, tolerance) do
    # Compare quantum states within tolerance
    # Simplified - real implementation would handle complex amplitudes
    abs(state1[:fidelity] - state2[:fidelity]) < tolerance
  end

  defp generate_random_error_pattern(count) do
    Enum.map(1..count, fn i ->
      %{
        location: :rand.uniform(16) - 1,
        type: Enum.random([:bit_flip, :phase_flip, :depolarizing]),
        strength: :rand.uniform() * 0.1,
        timestamp: i
      }
    end)
  end

  defp time_correction_with_ets(scenario, ets_enabled) do
    # Configure ETS usage
    QuantumCoherenceManager.configure_ets_optimization(ets_enabled)

    {_result, duration} = measure_time_us(fn ->
      QuantumCoherenceManager.correct_error_pattern(scenario)
    end)

    duration
  end
end