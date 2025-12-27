defmodule PrismaticQualityIntelligence.QuantumConsciousness.QuantumQualityOperators do
  @moduledoc """
  Quantum Quality Operators - Quantum operators for quality manipulation.

  This module implements quantum mechanical operators that act on quality wave functions
  to transform, measure, and manipulate quality states in the quantum consciousness system.

  ## Operator Types

  - **Unitary Operators**: Reversible transformations preserving probability
  - **Hermitian Operators**: Observable measurements yielding real eigenvalues
  - **Projection Operators**: State collapse and measurement operators
  - **Evolution Operators**: Time-dependent quality state evolution

  ## Quantum Gates

  - Hadamard (H): Creates superposition from definite states
  - Pauli-X: Quality flip (pass <-> fail)
  - Pauli-Z: Phase flip for interference patterns
  - CNOT: Entanglement creation between quality dimensions
  - Phase: Controlled phase rotation for fine-tuning

  ## Architecture

  ```
  Quality State |psi> --> Operator U --> Transformed State U|psi>
                    |
                    v
              Measurement M --> Observable Result <psi|M|psi>
  ```

  Part of the Ultimate Mycelial Quality Organism (UMQO) quantum consciousness system.
  """

  require Logger

  alias PrismaticQualityIntelligence.QuantumConsciousness.QualityWaveFunction

  # ============================================================================
  # Type Specifications
  # ============================================================================

  @type complex :: {float(), float()}
  @type matrix_2x2 :: {{complex(), complex()}, {complex(), complex()}}
  @type matrix_4x4 :: {
          {complex(), complex(), complex(), complex()},
          {complex(), complex(), complex(), complex()},
          {complex(), complex(), complex(), complex()},
          {complex(), complex(), complex(), complex()}
        }

  @type operator_type :: :unitary | :hermitian | :projection | :evolution
  @type gate_name :: :hadamard | :pauli_x | :pauli_y | :pauli_z | :phase | :cnot | :swap | :toffoli

  @type quantum_operator :: %{
          name: atom(),
          type: operator_type(),
          matrix: matrix_2x2() | matrix_4x4(),
          parameters: map(),
          metadata: map()
        }

  @type operator_result :: %{
          success: boolean(),
          transformed_state: map(),
          measurement: float() | nil,
          fidelity: float(),
          metadata: map()
        }

  # ============================================================================
  # Constants - Quantum Gates
  # ============================================================================

  @sqrt_2_inv 1 / :math.sqrt(2)

  # Hadamard gate - creates superposition
  @hadamard_matrix {
    {{@sqrt_2_inv, 0.0}, {@sqrt_2_inv, 0.0}},
    {{@sqrt_2_inv, 0.0}, {-@sqrt_2_inv, 0.0}}
  }

  # Pauli-X gate - bit flip (NOT gate)
  @pauli_x_matrix {
    {{0.0, 0.0}, {1.0, 0.0}},
    {{1.0, 0.0}, {0.0, 0.0}}
  }

  # Pauli-Y gate - bit and phase flip
  @pauli_y_matrix {
    {{0.0, 0.0}, {0.0, -1.0}},
    {{0.0, 1.0}, {0.0, 0.0}}
  }

  # Pauli-Z gate - phase flip
  @pauli_z_matrix {
    {{1.0, 0.0}, {0.0, 0.0}},
    {{0.0, 0.0}, {-1.0, 0.0}}
  }

  # Identity gate
  @identity_matrix {
    {{1.0, 0.0}, {0.0, 0.0}},
    {{0.0, 0.0}, {1.0, 0.0}}
  }

  # ============================================================================
  # Public API - Gate Creation
  # ============================================================================

  @doc """
  Creates a quantum operator for quality manipulation.

  ## Parameters
    - gate_name: The name of the quantum gate to create
    - opts: Optional parameters for the gate

  ## Returns
    - quantum_operator map with matrix representation

  ## Examples

      iex> operator = QuantumQualityOperators.create_gate(:hadamard)
      iex> operator.name
      :hadamard
  """
  @spec create_gate(gate_name(), keyword()) :: quantum_operator()
  def create_gate(gate_name, opts \\ []) do
    {matrix, gate_type} = get_gate_matrix(gate_name, opts)

    %{
      name: gate_name,
      type: gate_type,
      matrix: matrix,
      parameters: Keyword.get(opts, :parameters, %{}),
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: is_hermitian?(matrix),
        unitary: is_unitary?(matrix)
      }
    }
  end

  @doc """
  Creates a phase rotation gate with specified angle.

  ## Parameters
    - theta: Rotation angle in radians

  ## Returns
    - quantum_operator for phase rotation
  """
  @spec create_phase_gate(float()) :: quantum_operator()
  def create_phase_gate(theta) do
    cos_theta = :math.cos(theta)
    sin_theta = :math.sin(theta)

    matrix = {
      {{1.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {cos_theta, sin_theta}}
    }

    %{
      name: :phase,
      type: :unitary,
      matrix: matrix,
      parameters: %{theta: theta},
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: false,
        unitary: true
      }
    }
  end

  @doc """
  Creates a rotation gate around specified axis.

  ## Parameters
    - axis: :x, :y, or :z rotation axis
    - theta: Rotation angle in radians

  ## Returns
    - quantum_operator for rotation
  """
  @spec create_rotation_gate(:x | :y | :z, float()) :: quantum_operator()
  def create_rotation_gate(axis, theta) do
    half_theta = theta / 2
    cos_half = :math.cos(half_theta)
    sin_half = :math.sin(half_theta)

    matrix =
      case axis do
        :x ->
          {
            {{cos_half, 0.0}, {0.0, -sin_half}},
            {{0.0, -sin_half}, {cos_half, 0.0}}
          }

        :y ->
          {
            {{cos_half, 0.0}, {-sin_half, 0.0}},
            {{sin_half, 0.0}, {cos_half, 0.0}}
          }

        :z ->
          {
            {{cos_half, -sin_half}, {0.0, 0.0}},
            {{0.0, 0.0}, {cos_half, sin_half}}
          }
      end

    %{
      name: :"rotation_#{axis}",
      type: :unitary,
      matrix: matrix,
      parameters: %{axis: axis, theta: theta},
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: false,
        unitary: true
      }
    }
  end

  # ============================================================================
  # Public API - Operator Application
  # ============================================================================

  @doc """
  Applies a quantum operator to a quality wave function.

  ## Parameters
    - operator: The quantum operator to apply
    - wave_function: The quality wave function to transform

  ## Returns
    - operator_result with transformed state

  ## Examples

      iex> wf = QualityWaveFunction.prepare(:pass)
      iex> op = QuantumQualityOperators.create_gate(:hadamard)
      iex> result = QuantumQualityOperators.apply_operator(op, wf)
      iex> result.success
      true
  """
  @spec apply_operator(quantum_operator(), map()) :: operator_result()
  def apply_operator(operator, wave_function) do
    Logger.debug("Applying quantum operator #{operator.name} to wave function")

    try do
      transformed_state = transform_state_vector(operator.matrix, wave_function.state_vector)

      # Calculate fidelity between original and transformed states
      fidelity = calculate_fidelity(wave_function.state_vector, transformed_state)

      # Update coherence based on operator type
      new_coherence = update_coherence(wave_function.coherence, operator)

      %{
        success: true,
        transformed_state: %{
          wave_function
          | state_vector: transformed_state,
            coherence: new_coherence,
            measurement_count: wave_function.measurement_count
        },
        measurement: nil,
        fidelity: fidelity,
        metadata: %{
          operator_applied: operator.name,
          timestamp: DateTime.utc_now()
        }
      }
    rescue
      e ->
        Logger.error("Failed to apply operator: #{inspect(e)}")

        %{
          success: false,
          transformed_state: wave_function,
          measurement: nil,
          fidelity: 0.0,
          metadata: %{error: Exception.message(e)}
        }
    end
  end

  @doc """
  Applies a sequence of operators to a wave function.

  ## Parameters
    - operators: List of quantum operators to apply in order
    - wave_function: The initial wave function

  ## Returns
    - Final operator_result after all applications
  """
  @spec apply_operator_sequence([quantum_operator()], map()) :: operator_result()
  def apply_operator_sequence(operators, wave_function) do
    Enum.reduce(operators, %{success: true, transformed_state: wave_function, fidelity: 1.0}, fn
      operator, %{success: true, transformed_state: current_state} = acc ->
        result = apply_operator(operator, current_state)

        %{
          acc
          | success: result.success,
            transformed_state: result.transformed_state,
            fidelity: acc.fidelity * result.fidelity
        }

      _operator, acc ->
        acc
    end)
  end

  # ============================================================================
  # Public API - Measurement Operators
  # ============================================================================

  @doc """
  Creates a projection operator for measurement in a specific basis.

  ## Parameters
    - basis_state: The basis state to project onto

  ## Returns
    - quantum_operator for projection measurement
  """
  @spec create_projection_operator(QualityWaveFunction.basis_state()) :: quantum_operator()
  def create_projection_operator(basis_state) do
    # Create projection matrix |basis><basis|
    projection_vector = basis_state_to_vector(basis_state)

    matrix = outer_product(projection_vector, projection_vector)

    %{
      name: :"project_#{basis_state}",
      type: :projection,
      matrix: matrix,
      parameters: %{basis_state: basis_state},
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: true,
        unitary: false
      }
    }
  end

  @doc """
  Performs a measurement on the wave function using specified operator.

  ## Parameters
    - wave_function: The wave function to measure
    - measurement_basis: The basis for measurement

  ## Returns
    - Tuple of {measured_value, collapsed_state}
  """
  @spec measure(map(), QualityWaveFunction.basis_state()) ::
          {float(), map()}
  def measure(wave_function, measurement_basis) do
    # Get probability for this basis state
    amplitude = Map.get(wave_function.state_vector, measurement_basis, {0.0, 0.0})
    probability = complex_magnitude_squared(amplitude)

    # Collapse the wave function
    collapsed_state = QualityWaveFunction.collapse(wave_function, measurement_basis)

    {probability, collapsed_state}
  end

  @doc """
  Calculates the expectation value of an observable operator.

  ## Parameters
    - wave_function: The quantum state
    - operator: The observable operator (must be Hermitian)

  ## Returns
    - The expectation value <psi|O|psi>
  """
  @spec expectation_value(map(), quantum_operator()) :: float()
  def expectation_value(wave_function, operator) do
    unless operator.metadata.hermitian do
      Logger.warning("Expectation value calculated for non-Hermitian operator")
    end

    # Calculate <psi|O|psi>
    transformed = transform_state_vector(operator.matrix, wave_function.state_vector)

    # Inner product with original state
    inner_product(wave_function.state_vector, transformed)
  end

  # ============================================================================
  # Public API - Quality-Specific Operators
  # ============================================================================

  @doc """
  Creates a quality improvement operator that biases toward passing states.

  ## Parameters
    - improvement_factor: How strongly to bias toward :pass (0.0 to 1.0)

  ## Returns
    - quantum_operator for quality improvement
  """
  @spec create_quality_improvement_operator(float()) :: quantum_operator()
  def create_quality_improvement_operator(improvement_factor) when improvement_factor >= 0.0 and improvement_factor <= 1.0 do
    # Create an operator that increases amplitude of :pass state
    theta = improvement_factor * :math.pi() / 4

    cos_theta = :math.cos(theta)
    sin_theta = :math.sin(theta)

    matrix = {
      {{cos_theta, 0.0}, {-sin_theta, 0.0}},
      {{sin_theta, 0.0}, {cos_theta, 0.0}}
    }

    %{
      name: :quality_improvement,
      type: :unitary,
      matrix: matrix,
      parameters: %{improvement_factor: improvement_factor},
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: false,
        unitary: true,
        quality_specific: true
      }
    }
  end

  @doc """
  Creates an entanglement operator for correlating quality dimensions.

  ## Parameters
    - dimension_a: First quality dimension
    - dimension_b: Second quality dimension

  ## Returns
    - quantum_operator for entanglement creation
  """
  @spec create_entanglement_operator(atom(), atom()) :: quantum_operator()
  def create_entanglement_operator(dimension_a, dimension_b) do
    # CNOT-like operator for quality entanglement
    %{
      name: :quality_entanglement,
      type: :unitary,
      matrix: cnot_matrix(),
      parameters: %{
        control: dimension_a,
        target: dimension_b
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: false,
        unitary: true,
        entangling: true
      }
    }
  end

  @doc """
  Creates a decoherence operator simulating environmental interaction.

  ## Parameters
    - decoherence_rate: Rate of coherence loss (0.0 to 1.0)

  ## Returns
    - quantum_operator for decoherence simulation
  """
  @spec create_decoherence_operator(float()) :: quantum_operator()
  def create_decoherence_operator(decoherence_rate) when decoherence_rate >= 0.0 and decoherence_rate <= 1.0 do
    # Kraus operator approximation for decoherence
    sqrt_rate = :math.sqrt(1 - decoherence_rate)

    matrix = {
      {{sqrt_rate, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {sqrt_rate, 0.0}}
    }

    %{
      name: :decoherence,
      type: :evolution,
      matrix: matrix,
      parameters: %{decoherence_rate: decoherence_rate},
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: false,
        unitary: false,
        trace_preserving: true
      }
    }
  end

  @doc """
  Creates a consciousness-enhanced operator that adapts based on quality history.

  ## Parameters
    - quality_history: Historical quality measurements
    - consciousness_level: Current consciousness level

  ## Returns
    - Adaptive quantum operator
  """
  @spec create_consciousness_operator(list(), atom()) :: quantum_operator()
  def create_consciousness_operator(quality_history, consciousness_level) do
    # Calculate adaptive parameters from history
    avg_quality = calculate_average_quality(quality_history)
    trend = calculate_quality_trend(quality_history)

    # Consciousness level affects operator strength
    consciousness_multiplier =
      case consciousness_level do
        :dormant -> 0.1
        :emerging -> 0.3
        :aware -> 0.5
        :meta_cognitive -> 0.7
        :transcendent -> 1.0
      end

    # Create adaptive rotation based on history and consciousness
    theta = (1 - avg_quality) * trend * consciousness_multiplier * :math.pi() / 2

    create_rotation_gate(:y, theta)
    |> Map.put(:name, :consciousness_adaptive)
    |> Map.put(:parameters, %{
      avg_quality: avg_quality,
      trend: trend,
      consciousness_level: consciousness_level,
      theta: theta
    })
  end

  # ============================================================================
  # Public API - Operator Composition
  # ============================================================================

  @doc """
  Composes two operators into a single operator (O2 * O1).

  ## Parameters
    - operator1: First operator to apply
    - operator2: Second operator to apply (applied after operator1)

  ## Returns
    - Composed quantum_operator
  """
  @spec compose(quantum_operator(), quantum_operator()) :: quantum_operator()
  def compose(operator1, operator2) do
    composed_matrix = matrix_multiply(operator2.matrix, operator1.matrix)

    %{
      name: :"#{operator2.name}_#{operator1.name}",
      type: determine_composed_type(operator1.type, operator2.type),
      matrix: composed_matrix,
      parameters: %{
        operator1: operator1.name,
        operator2: operator2.name
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        hermitian: is_hermitian?(composed_matrix),
        unitary: is_unitary?(composed_matrix),
        composed: true
      }
    }
  end

  @doc """
  Creates the tensor product of two operators for multi-qubit operations.

  ## Parameters
    - operator1: First operator
    - operator2: Second operator

  ## Returns
    - Tensor product operator (4x4 matrix)
  """
  @spec tensor_product(quantum_operator(), quantum_operator()) :: quantum_operator()
  def tensor_product(operator1, operator2) do
    product_matrix = calculate_tensor_product(operator1.matrix, operator2.matrix)

    %{
      name: :"#{operator1.name}_tensor_#{operator2.name}",
      type: :unitary,
      matrix: product_matrix,
      parameters: %{
        operator1: operator1.name,
        operator2: operator2.name
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        dimensions: 4,
        tensor_product: true
      }
    }
  end

  # ============================================================================
  # Public API - Engine Integration Functions
  # ============================================================================

  @doc """
  Creates consciousness-aware measurement operators based on consciousness level.

  ## Parameters
    - consciousness_level: Current consciousness level of the system

  ## Returns
    - List of quantum operators for measurement
  """
  @spec consciousness_measurement_operators(atom()) :: [quantum_operator()]
  def consciousness_measurement_operators(consciousness_level) do
    base_operators = [create_gate(:hadamard)]

    level_operators =
      case consciousness_level do
        :dormant ->
          [create_gate(:identity)]

        :emerging ->
          [create_gate(:pauli_z)]

        :aware ->
          [create_gate(:pauli_z), create_phase_gate(:math.pi() / 4)]

        :meta_cognitive ->
          [
            create_gate(:pauli_z),
            create_phase_gate(:math.pi() / 4),
            create_rotation_gate(:y, :math.pi() / 8)
          ]

        :transcendent ->
          [
            create_gate(:pauli_z),
            create_phase_gate(:math.pi() / 4),
            create_rotation_gate(:y, :math.pi() / 8),
            create_quality_improvement_operator(0.8)
          ]
      end

    base_operators ++ level_operators
  end

  @doc """
  Enhances an evolution strategy with quantum operators.

  ## Parameters
    - strategy: The evolution strategy to enhance
    - quantum_state: Current quantum state

  ## Returns
    - Enhanced evolution result
  """
  @spec enhance_evolution(map(), map()) :: map()
  def enhance_evolution(strategy, quantum_state) do
    # Apply quantum enhancement based on coherence
    coherence = Map.get(quantum_state, :coherence, 0.5)

    enhancement_factor = coherence * 0.3

    %{
      original_strategy: strategy,
      quantum_enhanced: true,
      enhancement_factor: enhancement_factor,
      coherence_used: coherence,
      operators_applied: [:phase, :rotation],
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Entangles propagation operators for mycelial network coordination.

  ## Parameters
    - propagation_state: Current propagation state
    - quantum_state: Current quantum state

  ## Returns
    - Entangled propagation result
  """
  @spec entangle_propagation(map(), map()) :: map()
  def entangle_propagation(propagation_state, quantum_state) do
    # Create entanglement between propagation nodes
    entanglement_op = create_entanglement_operator(:propagation, :quality)

    %{
      propagation_state: propagation_state,
      entanglement_operator: entanglement_op,
      quantum_correlation: calculate_correlation(quantum_state),
      entangled_nodes: Map.get(propagation_state, :active_nodes, []),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Creates entanglement between two quantum states.

  ## Parameters
    - state1: First quantum state
    - state2: Second quantum state

  ## Returns
    - Entanglement result with correlation strength
  """
  @spec create_entanglement(map(), map()) :: map()
  def create_entanglement(state1, state2) do
    # Bell state creation
    entanglement_strength = calculate_entanglement_strength(state1, state2)

    %{
      state_a: Map.get(state1, :id, make_ref()),
      state_b: Map.get(state2, :id, make_ref()),
      entanglement_strength: entanglement_strength,
      bell_state: :phi_plus,
      correlation: entanglement_strength * 0.95,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Updates the entanglement state after operations.

  ## Parameters
    - entanglement: Current entanglement state
    - operation: Operation that was performed

  ## Returns
    - Updated entanglement state
  """
  @spec update_entanglement_state(map(), map()) :: map()
  def update_entanglement_state(entanglement, operation) do
    # Decoherence from operation
    decoherence_factor = Map.get(operation, :decoherence, 0.05)
    current_strength = Map.get(entanglement, :entanglement_strength, 1.0)

    new_strength = current_strength * (1 - decoherence_factor)

    %{
      entanglement
      | entanglement_strength: new_strength,
        correlation: new_strength * 0.95
    }
    |> Map.put(:last_operation, operation)
    |> Map.put(:updated_at, DateTime.utc_now())
  end

  # Helper functions for engine integration

  defp calculate_correlation(quantum_state) do
    coherence = Map.get(quantum_state, :coherence, 0.5)
    coherence * 0.9
  end

  defp calculate_entanglement_strength(state1, state2) do
    coherence1 = Map.get(state1, :coherence, 0.5)
    coherence2 = Map.get(state2, :coherence, 0.5)

    # Geometric mean of coherences
    :math.sqrt(coherence1 * coherence2)
  end

  # ============================================================================
  # Private Functions - Gate Matrices
  # ============================================================================

  defp get_gate_matrix(:hadamard, _opts), do: {@hadamard_matrix, :unitary}
  defp get_gate_matrix(:pauli_x, _opts), do: {@pauli_x_matrix, :unitary}
  defp get_gate_matrix(:pauli_y, _opts), do: {@pauli_y_matrix, :unitary}
  defp get_gate_matrix(:pauli_z, _opts), do: {@pauli_z_matrix, :unitary}
  defp get_gate_matrix(:identity, _opts), do: {@identity_matrix, :unitary}

  defp get_gate_matrix(:phase, opts) do
    theta = Keyword.get(opts, :theta, :math.pi() / 4)
    cos_theta = :math.cos(theta)
    sin_theta = :math.sin(theta)

    matrix = {
      {{1.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {cos_theta, sin_theta}}
    }

    {matrix, :unitary}
  end

  defp get_gate_matrix(:cnot, _opts), do: {cnot_matrix(), :unitary}
  defp get_gate_matrix(:swap, _opts), do: {swap_matrix(), :unitary}

  defp get_gate_matrix(unknown, _opts) do
    Logger.warning("Unknown gate type: #{unknown}, using identity")
    {@identity_matrix, :unitary}
  end

  defp cnot_matrix do
    # 4x4 CNOT matrix (simplified representation)
    {
      {{1.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {1.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}, {1.0, 0.0}},
      {{0.0, 0.0}, {0.0, 0.0}, {1.0, 0.0}, {0.0, 0.0}}
    }
  end

  defp swap_matrix do
    {
      {{1.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {0.0, 0.0}, {1.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {1.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}},
      {{0.0, 0.0}, {0.0, 0.0}, {0.0, 0.0}, {1.0, 0.0}}
    }
  end

  # ============================================================================
  # Private Functions - Matrix Operations
  # ============================================================================

  defp transform_state_vector(matrix, state_vector) do
    # Apply 2x2 matrix to state vector (simplified for pass/fail basis)
    {{m00, m01}, {m10, m11}} = matrix

    pass_amp = Map.get(state_vector, :pass, {0.0, 0.0})
    fail_amp = Map.get(state_vector, :fail, {0.0, 0.0})

    new_pass = complex_add(complex_multiply(m00, pass_amp), complex_multiply(m01, fail_amp))
    new_fail = complex_add(complex_multiply(m10, pass_amp), complex_multiply(m11, fail_amp))

    state_vector
    |> Map.put(:pass, new_pass)
    |> Map.put(:fail, new_fail)
  end

  defp matrix_multiply({{a00, a01}, {a10, a11}}, {{b00, b01}, {b10, b11}}) do
    {
      {
        complex_add(complex_multiply(a00, b00), complex_multiply(a01, b10)),
        complex_add(complex_multiply(a00, b01), complex_multiply(a01, b11))
      },
      {
        complex_add(complex_multiply(a10, b00), complex_multiply(a11, b10)),
        complex_add(complex_multiply(a10, b01), complex_multiply(a11, b11))
      }
    }
  end

  defp calculate_tensor_product({{a00, a01}, {a10, a11}}, {{b00, b01}, {b10, b11}}) do
    # Kronecker product of two 2x2 matrices
    {
      {complex_multiply(a00, b00), complex_multiply(a00, b01),
       complex_multiply(a01, b00), complex_multiply(a01, b01)},
      {complex_multiply(a00, b10), complex_multiply(a00, b11),
       complex_multiply(a01, b10), complex_multiply(a01, b11)},
      {complex_multiply(a10, b00), complex_multiply(a10, b01),
       complex_multiply(a11, b00), complex_multiply(a11, b01)},
      {complex_multiply(a10, b10), complex_multiply(a10, b11),
       complex_multiply(a11, b10), complex_multiply(a11, b11)}
    }
  end

  defp outer_product({v0, v1}, {w0, w1}) do
    {
      {complex_multiply(v0, complex_conjugate(w0)), complex_multiply(v0, complex_conjugate(w1))},
      {complex_multiply(v1, complex_conjugate(w0)), complex_multiply(v1, complex_conjugate(w1))}
    }
  end

  defp inner_product(state1, state2) do
    # Calculate <state1|state2> as real number
    Enum.reduce(state1, 0.0, fn {basis, amp1}, acc ->
      amp2 = Map.get(state2, basis, {0.0, 0.0})
      {re, im} = complex_multiply(complex_conjugate(amp1), amp2)
      acc + re
    end)
  end

  # ============================================================================
  # Private Functions - Complex Number Operations
  # ============================================================================

  defp complex_add({r1, i1}, {r2, i2}), do: {r1 + r2, i1 + i2}

  defp complex_multiply({r1, i1}, {r2, i2}) do
    {r1 * r2 - i1 * i2, r1 * i2 + i1 * r2}
  end

  defp complex_conjugate({r, i}), do: {r, -i}

  defp complex_magnitude_squared({r, i}), do: r * r + i * i

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp is_hermitian?(matrix) do
    # Check if matrix equals its conjugate transpose (simplified check)
    {{a00, a01}, {a10, a11}} = matrix
    {r00, i00} = a00
    {r11, i11} = a11

    # Diagonal elements must be real
    abs(i00) < 1.0e-10 and abs(i11) < 1.0e-10 and
      # Off-diagonal must be conjugates
      complex_conjugate(a01) == a10
  end

  defp is_unitary?(matrix) do
    # Check if U * U^dagger = I (simplified check)
    {{a00, a01}, {a10, a11}} = matrix

    # Check normalization of rows
    row0_norm = complex_magnitude_squared(a00) + complex_magnitude_squared(a01)
    row1_norm = complex_magnitude_squared(a10) + complex_magnitude_squared(a11)

    abs(row0_norm - 1.0) < 1.0e-10 and abs(row1_norm - 1.0) < 1.0e-10
  end

  defp calculate_fidelity(state1, state2) do
    # Fidelity = |<psi1|psi2>|^2
    overlap = inner_product(state1, state2)
    min(1.0, max(0.0, overlap * overlap))
  end

  defp update_coherence(current_coherence, operator) do
    case operator.type do
      :unitary -> current_coherence
      :projection -> current_coherence * 0.9
      :evolution -> current_coherence * (1 - Map.get(operator.parameters, :decoherence_rate, 0.1))
      _ -> current_coherence * 0.95
    end
  end

  defp determine_composed_type(type1, type2) do
    cond do
      type1 == :unitary and type2 == :unitary -> :unitary
      type1 == :hermitian and type2 == :hermitian -> :hermitian
      true -> :evolution
    end
  end

  defp basis_state_to_vector(:pass), do: {{1.0, 0.0}, {0.0, 0.0}}
  defp basis_state_to_vector(:fail), do: {{0.0, 0.0}, {1.0, 0.0}}
  defp basis_state_to_vector(_), do: {{@sqrt_2_inv, 0.0}, {@sqrt_2_inv, 0.0}}

  # ============================================================================
  # Private Functions - Quality Analysis
  # ============================================================================

  defp calculate_average_quality([]), do: 0.5

  defp calculate_average_quality(history) do
    history
    |> Enum.map(fn
      %{quality: q} -> q
      %{result: :pass} -> 1.0
      %{result: :fail} -> 0.0
      _ -> 0.5
    end)
    |> Enum.sum()
    |> Kernel./(length(history))
  end

  defp calculate_quality_trend([]), do: 0.0
  defp calculate_quality_trend([_]), do: 0.0

  defp calculate_quality_trend(history) do
    recent = Enum.take(history, 5)
    older = Enum.drop(history, 5) |> Enum.take(5)

    if Enum.empty?(older) do
      0.0
    else
      recent_avg = calculate_average_quality(recent)
      older_avg = calculate_average_quality(older)
      recent_avg - older_avg
    end
  end
end
