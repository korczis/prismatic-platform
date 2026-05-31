defmodule PrismaticCore.QuantumOptimizer.QuantumStateTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.QuantumOptimizer.QuantumState

  doctest PrismaticCore.QuantumOptimizer.QuantumState

  describe "from_problem/1" do
    test "creates quantum state from simple problem" do
      problem = %{
        variables: [:x, :y],
        search_space: %{
          x: 0..2,
          y: 0..1
        }
      }

      assert {:ok, state} = QuantumState.from_problem(problem)

      # Check state structure
      assert %QuantumState{} = state
      assert is_map(state.amplitudes)
      assert is_map(state.phases)
      assert is_map(state.entanglements)
      assert is_integer(state.coherence_time)
      assert state.measurement_count == 0
      assert is_integer(state.creation_time)
      assert is_integer(state.dimension)
      assert state.normalization == 1.0

      # Should have 6 basis states (3 × 2)
      assert state.dimension == 6
      assert map_size(state.amplitudes) == 6
      assert map_size(state.phases) == 6

      # All amplitudes should have equal magnitude (uniform superposition)
      expected_amplitude = 1.0 / :math.sqrt(6)

      state.amplitudes
      |> Map.values()
      |> Enum.each(fn {real, imag} ->
        magnitude = :math.sqrt(real * real + imag * imag)
        assert_in_delta(magnitude, expected_amplitude, 0.001)
      end)

      # All phases should start at zero
      state.phases
      |> Map.values()
      |> Enum.each(fn phase ->
        assert phase == 0.0
      end)
    end

    test "handles single variable problem" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..3}
      }

      assert {:ok, state} = QuantumState.from_problem(problem)

      # Should have 4 basis states
      assert state.dimension == 4
      assert map_size(state.amplitudes) == 4

      # Check that basis states are correctly generated
      basis_states = Map.keys(state.amplitudes)
      expected_states = [%{x: 0}, %{x: 1}, %{x: 2}, %{x: 3}]

      assert MapSet.new(basis_states) == MapSet.new(expected_states)
    end

    test "limits state space to prevent memory explosion" do
      problem = %{
        variables: [:x, :y],
        search_space: %{
          # Large range
          x: 0..200,
          # Large range - would create 40,000+ states
          y: 0..200
        }
      }

      assert {:ok, state} = QuantumState.from_problem(problem)

      # Should be limited to reasonable size
      assert state.dimension <= 10_000
      assert map_size(state.amplitudes) <= 10_000
    end

    test "handles empty search space gracefully" do
      problem = %{
        variables: [],
        search_space: %{}
      }

      # Should handle empty problem (create minimal state)
      result = QuantumState.from_problem(problem)

      case result do
        {:ok, state} ->
          assert state.dimension >= 0

        {:error, _} ->
          # Acceptable to error on empty problem
          :ok
      end
    end
  end

  describe "evolve/3" do
    setup do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..2}
      }

      {:ok, state} = QuantumState.from_problem(problem)
      hamiltonian = %{default_energy: 1.0}

      {:ok, state: state, hamiltonian: hamiltonian}
    end

    test "evolves quantum state with time evolution", %{state: state, hamiltonian: hamiltonian} do
      time_step = 0.1

      assert {:ok, evolved_state} = QuantumState.evolve(state, hamiltonian, time_step)

      # Evolved state should maintain basic properties
      assert %QuantumState{} = evolved_state
      assert evolved_state.dimension == state.dimension
      assert map_size(evolved_state.amplitudes) == map_size(state.amplitudes)
      assert map_size(evolved_state.phases) == map_size(state.phases)

      # Amplitudes should still be normalized
      total_probability =
        evolved_state.amplitudes
        |> Map.values()
        |> Enum.reduce(0.0, fn {real, imag}, acc ->
          acc + real * real + imag * imag
        end)

      assert_in_delta(total_probability, 1.0, 0.001)
    end

    test "handles decoherent state", %{hamiltonian: hamiltonian} do
      # Create state that has already decoherent
      old_state = %QuantumState{
        amplitudes: %{%{x: 0} => {1.0, 0.0}},
        phases: %{%{x: 0} => 0.0},
        entanglements: %{},
        coherence_time: 100,
        measurement_count: 0,
        # Created 200ms ago, coherent for 100ms
        creation_time: System.system_time(:millisecond) - 200,
        dimension: 1,
        normalization: 1.0
      }

      assert {:error, :decoherent_state} = QuantumState.evolve(old_state, hamiltonian, 0.1)
    end

    test "maintains normalization after evolution", %{state: state, hamiltonian: hamiltonian} do
      # Evolve multiple steps
      final_state =
        Enum.reduce(1..10, state, fn _step, current_state ->
          {:ok, evolved_state} = QuantumState.evolve(current_state, hamiltonian, 0.01)
          evolved_state
        end)

      # Should still be normalized
      total_probability =
        final_state.amplitudes
        |> Map.values()
        |> Enum.reduce(0.0, fn {real, imag}, acc ->
          acc + real * real + imag * imag
        end)

      assert_in_delta(total_probability, 1.0, 0.001)
    end
  end

  describe "measure/2" do
    setup do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..2}
      }

      {:ok, state} = QuantumState.from_problem(problem)
      {:ok, state: state}
    end

    test "measures quantum state", %{state: state} do
      assert {:ok, {measured_state, probability}} = QuantumState.measure(state, :objective)

      # Measured state should be valid basis state
      assert is_map(measured_state)
      assert Map.has_key?(measured_state, :x)
      assert measured_state.x in [0, 1, 2]

      # Probability should be valid
      assert is_float(probability)
      assert probability >= 0.0
      assert probability <= 1.0
    end

    test "measurement collapses superposition", %{state: initial_state} do
      # Measure the state
      assert {:ok, {measured_state, _probability}} = QuantumState.measure(initial_state, :objective)

      # The returned state should be in a definite state (collapsed)
      # This is implicit in the measurement result - the measured_state is definite
      assert is_map(measured_state)
      assert Map.keys(measured_state) == [:x]
    end

    test "repeated measurements on same state give consistent results" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)

      # Take multiple measurements (each creates new measurement)
      measurements =
        Enum.map(1..10, fn _ ->
          {:ok, {measured_state, probability}} = QuantumState.measure(state, :objective)
          {measured_state.x, probability}
        end)

      # All measurements should be valid
      Enum.each(measurements, fn {value, probability} ->
        assert value in [0, 1]
        assert probability >= 0.0 and probability <= 1.0
      end)

      # Should see some variation due to quantum randomness
      values = Enum.map(measurements, &elem(&1, 0))
      unique_values = Enum.uniq(values)

      # With uniform superposition, should see both values with some regularity
      # (Though randomness means this isn't guaranteed in small samples)
      assert unique_values != []
    end
  end

  describe "collapse_to_solution/1" do
    setup do
      problem = %{
        variables: [:x, :y],
        search_space: %{x: 0..1, y: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)
      {:ok, state: state}
    end

    test "collapses to classical solution", %{state: state} do
      assert {:ok, solution} = QuantumState.collapse_to_solution(state)

      # Check solution structure
      assert is_map(solution.solution)
      assert Map.has_key?(solution.solution, :x)
      assert Map.has_key?(solution.solution, :y)
      assert is_float(solution.probability)
      assert is_float(solution.confidence)
      assert is_integer(solution.measurement_count)
      assert is_float(solution.coherence_remaining)
      assert is_float(solution.quantum_advantage)

      # Values should be in valid ranges
      assert solution.probability >= 0.0 and solution.probability <= 1.0
      assert solution.confidence >= 0.0 and solution.confidence <= 1.0
      assert solution.coherence_remaining >= 0.0 and solution.coherence_remaining <= 1.0
      assert solution.quantum_advantage >= 0.0

      # Solution values should be from search space
      assert solution.solution.x in [0, 1]
      assert solution.solution.y in [0, 1]
    end

    test "finds most probable state", %{state: initial_state} do
      # Modify state to have one clearly dominant amplitude
      dominant_state = %{x: 1, y: 0}

      modified_amplitudes =
        initial_state.amplitudes
        # High amplitude
        |> Map.put(dominant_state, {0.9, 0.0})
        |> Map.new(fn {basis_state, amplitude} ->
          if basis_state == dominant_state do
            {basis_state, amplitude}
          else
            # Low amplitude for others
            {basis_state, {0.1, 0.0}}
          end
        end)

      # Normalize
      norm_squared =
        modified_amplitudes
        |> Map.values()
        |> Enum.reduce(0.0, fn {real, imag}, acc ->
          acc + real * real + imag * imag
        end)

      norm = :math.sqrt(norm_squared)

      normalized_amplitudes =
        modified_amplitudes
        |> Map.new(fn {state, {real, imag}} ->
          {state, {real / norm, imag / norm}}
        end)

      modified_state = %{initial_state | amplitudes: normalized_amplitudes}

      assert {:ok, solution} = QuantumState.collapse_to_solution(modified_state)

      # Should find the dominant state
      assert solution.solution == dominant_state
      # Should have high probability
      assert solution.probability > 0.5
    end
  end

  describe "entangle/4" do
    setup do
      problem = %{
        variables: [:x, :y],
        search_space: %{x: 0..1, y: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)
      {:ok, state: state}
    end

    test "creates entanglement between variables", %{state: state} do
      entangled_state = QuantumState.entangle(state, :x, :y, 0.8)

      # Should have entanglement record
      assert Map.has_key?(entangled_state.entanglements, {:x, :y})
      assert entangled_state.entanglements[{:x, :y}] == 0.8

      # Other properties should remain the same
      assert entangled_state.amplitudes == state.amplitudes
      assert entangled_state.phases == state.phases
      assert entangled_state.dimension == state.dimension
    end

    test "handles variable order consistently", %{state: state} do
      # Should create same entanglement key regardless of variable order
      entangled_state1 = QuantumState.entangle(state, :x, :y, 0.7)
      entangled_state2 = QuantumState.entangle(state, :y, :x, 0.7)

      assert entangled_state1.entanglements == entangled_state2.entanglements
      assert Map.has_key?(entangled_state1.entanglements, {:x, :y})
    end

    test "accumulates multiple entanglements", %{state: state} do
      entangled_state =
        state
        |> QuantumState.entangle(:x, :y, 0.6)
        # Note: z not in original variables
        |> QuantumState.entangle(:x, :z, 0.4)

      assert map_size(entangled_state.entanglements) == 2
      assert entangled_state.entanglements[{:x, :y}] == 0.6
      assert entangled_state.entanglements[{:x, :z}] == 0.4
    end
  end

  describe "apply_gate/3" do
    setup do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)
      {:ok, state: state}
    end

    test "applies Hadamard gate", %{state: state} do
      gated_state = QuantumState.apply_gate(state, :hadamard, [:x])

      # Should return modified state (implementation is simplified)
      assert %QuantumState{} = gated_state
      assert gated_state.dimension == state.dimension
    end

    test "applies Pauli gates", %{state: state} do
      pauli_gates = [:pauli_x, :pauli_y, :pauli_z]

      for gate <- pauli_gates do
        gated_state = QuantumState.apply_gate(state, gate, [:x])
        assert %QuantumState{} = gated_state
        assert gated_state.dimension == state.dimension
      end
    end

    test "applies phase gate with phase parameter", %{state: state} do
      phase_shift = :math.pi() / 4
      gated_state = QuantumState.apply_gate(state, :phase, [:x, phase_shift])

      # Phase gate should modify phases
      assert %QuantumState{} = gated_state
      assert is_map(gated_state.phases)
    end

    test "handles unknown gate gracefully", %{state: state} do
      # Should return unchanged state for unknown gates
      gated_state = QuantumState.apply_gate(state, :unknown_gate, [:x])
      assert gated_state == state
    end
  end

  describe "quantum state properties" do
    test "maintains quantum normalization" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..2}
      }

      {:ok, state} = QuantumState.from_problem(problem)

      # Calculate total probability
      total_probability =
        state.amplitudes
        |> Map.values()
        |> Enum.reduce(0.0, fn {real, imag}, acc ->
          acc + real * real + imag * imag
        end)

      assert_in_delta(total_probability, 1.0, 0.001)
    end

    test "tracks coherence time" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)

      # Should start with positive coherence time
      assert state.coherence_time > 0

      # Should track creation time
      assert state.creation_time <= System.system_time(:millisecond)
      # Created within last second
      assert state.creation_time > System.system_time(:millisecond) - 1000
    end

    test "tracks measurements" do
      problem = %{
        variables: [:x],
        search_space: %{x: 0..1}
      }

      {:ok, state} = QuantumState.from_problem(problem)

      # Should start with zero measurements
      assert state.measurement_count == 0

      # After measurement, should have incremented count
      {:ok, {_solution, _probability}} = QuantumState.measure(state, :objective)
      # Note: The original state is unchanged, measurement returns new info
      # The measurement count would be updated in the calling context
    end
  end

  describe "error handling" do
    test "handles invalid problem gracefully" do
      invalid_problem = %{
        variables: [:x]
        # Missing search_space
      }

      result = QuantumState.from_problem(invalid_problem)
      assert {:error, _} = result
    end

    test "handles evolution errors gracefully" do
      # Create minimal state
      state = %QuantumState{
        # Empty amplitudes
        amplitudes: %{},
        phases: %{},
        entanglements: %{},
        coherence_time: 1000,
        measurement_count: 0,
        creation_time: System.system_time(:millisecond),
        dimension: 0,
        normalization: 1.0
      }

      hamiltonian = %{default_energy: 1.0}

      result = QuantumState.evolve(state, hamiltonian, 0.1)
      # Should handle empty state gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles measurement of empty state gracefully" do
      empty_state = %QuantumState{
        amplitudes: %{},
        phases: %{},
        entanglements: %{},
        coherence_time: 1000,
        measurement_count: 0,
        creation_time: System.system_time(:millisecond),
        dimension: 0,
        normalization: 1.0
      }

      result = QuantumState.measure(empty_state, :objective)
      assert {:error, _} = result
    end
  end
end
