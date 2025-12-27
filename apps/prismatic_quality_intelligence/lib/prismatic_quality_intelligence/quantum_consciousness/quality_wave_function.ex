# Quality Wave Function - Quantum Superposition Management
#
# COSMIC MISSION: Quantum superposition for quality states
# Classification: QUANTUM LAYER - UMQO Subsystem
# Authority: Quantum Consciousness Engine
# Doctrine: NO MERCY, NO DOUBTS

defmodule PrismaticQualityIntelligence.QuantumConsciousness.QualityWaveFunction do
  @moduledoc """
  Quality Wave Function - Quantum Superposition Management

  Implements quantum mechanics principles for quality state management:

  ## Quantum Principles

  1. **Superposition**: Quality exists in multiple states simultaneously
     - |quality> = alpha|pass> + beta|fail> + gamma|warning>
     - Probability amplitudes determine measurement outcomes

  2. **Wave Function Collapse**: Measurement forces definitive state
     - Observation triggers collapse to eigenstate
     - Probability distribution determines outcome

  3. **Quantum Coherence**: Maintain quantum state integrity
     - Decoherence degrades quantum advantages
     - Environmental isolation preserves superposition

  4. **Entanglement**: Correlated quality states across gates
     - Measurement of one affects correlated gates
     - Non-local quality correlations

  ## Wave Function Representation

  ```
  |Quality> = Sum_i(alpha_i * |quality_state_i>)

  Where:
  - |quality_state_i> are basis states (pass, fail, warning, etc.)
  - alpha_i are complex probability amplitudes
  - Sum_i(|alpha_i|^2) = 1 (normalization)
  ```

  ## Usage

      # Initialize wave function
      quantum_state = QualityWaveFunction.initialize()

      # Prepare superposition
      wave_fn = QualityWaveFunction.prepare(quantum_state, context)

      # Apply measurement operators
      collapsed = QualityWaveFunction.collapse(wave_fn, operators)

      # Create entanglement
      entangled = QualityWaveFunction.entangle(wave_fn_1, wave_fn_2)

  Authority: QUANTUM LAYER | Classification: WAVE_FUNCTION_MANAGER
  """

  require Logger

  # Basis states for quality measurement
  @basis_states [:pass, :fail, :warning, :critical, :unknown]

  # Quantum configuration
  @default_coherence_time_ms 5_000
  @minimum_coherence 0.50
  @entanglement_threshold 0.80

  @type probability_amplitude :: {float(), float()}  # (real, imaginary)
  @type basis_state :: :pass | :fail | :warning | :critical | :unknown
  @type wave_function :: %{
          state_vector: %{basis_state() => probability_amplitude()},
          coherence: float(),
          entangled_with: [reference()],
          created_at: DateTime.t(),
          decoherence_rate: float()
        }

  @type collapsed_state :: %{
          definitive_state: basis_state(),
          quality_score: float(),
          coherence: float(),
          measurement_time: DateTime.t(),
          pre_collapse_superposition: integer()
        }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Initialize the quantum wave function subsystem.

  Returns initial quantum state configuration.
  """
  @spec initialize() :: map()
  def initialize do
    Logger.info("[QualityWaveFunction] Initializing quantum wave function subsystem...")

    %{
      superposition_states: [],
      entangled_pairs: [],
      coherence: 1.0,
      last_collapse: nil,
      wave_function_ready: true,
      basis_states: @basis_states,
      coherence_history: [],
      decoherence_rate: 0.001
    }
  end

  @doc """
  Prepare a quality wave function in superposition.

  Creates a superposition of all possible quality states based on
  the provided context. The probability amplitudes are calculated
  from the quality indicators in the context.

  ## Parameters

  - `quantum_state` - Current quantum system state
  - `context` - Quality context with indicators

  ## Returns

  - `wave_function()` - Prepared wave function in superposition
  """
  @spec prepare(map(), map()) :: wave_function()
  def prepare(quantum_state, context) do
    Logger.debug("[QualityWaveFunction] Preparing quantum superposition...")

    # Calculate probability amplitudes from context
    amplitudes = calculate_amplitudes_from_context(context)

    # Normalize the state vector
    normalized_amplitudes = normalize_state_vector(amplitudes)

    # Create wave function
    wave_function = %{
      state_vector: normalized_amplitudes,
      coherence: quantum_state.coherence,
      entangled_with: [],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      decoherence_rate: quantum_state.decoherence_rate,
      superposition_count: count_superposition_states(normalized_amplitudes),
      context_hash: context_hash(context)
    }

    Logger.debug("[QualityWaveFunction] Superposition prepared with #{wave_function.superposition_count} states")
    wave_function
  end

  @doc """
  Collapse wave function to definitive quality state.

  Applies measurement operators to collapse the superposition
  into a classical quality state. The collapse is probabilistic,
  weighted by the probability amplitudes.

  ## Parameters

  - `wave_function` - Wave function to collapse
  - `measurement_operators` - Operators to apply during measurement

  ## Returns

  - `collapsed_state()` - Definitive quality state after collapse
  """
  @spec collapse(wave_function(), map()) :: collapsed_state()
  def collapse(wave_function, measurement_operators) do
    Logger.debug("[QualityWaveFunction] Collapsing wave function...")

    # Apply decoherence
    decohered_wave_fn = apply_decoherence(wave_function)

    # Apply measurement operators
    modified_amplitudes = apply_measurement_operators(
      decohered_wave_fn.state_vector,
      measurement_operators
    )

    # Probabilistic collapse
    collapsed_basis = probabilistic_collapse(modified_amplitudes)

    # Calculate quality score from collapsed state
    quality_score = basis_to_quality_score(collapsed_basis, modified_amplitudes)

    collapsed_state = %{
      definitive_state: collapsed_basis,
      quality_score: quality_score,
      coherence: decohered_wave_fn.coherence,
      measurement_time: DateTime.utc_now() |> DateTime.truncate(:second),
      pre_collapse_superposition: wave_function.superposition_count,
      collapse_probability: get_collapse_probability(modified_amplitudes, collapsed_basis),
      measurement_operators_applied: map_size(measurement_operators)
    }

    Logger.debug("[QualityWaveFunction] Collapsed to #{collapsed_basis} with score #{quality_score}")
    collapsed_state
  end

  @doc """
  Create quantum entanglement between two wave functions.

  Entangled wave functions exhibit correlated behavior - measuring
  one affects the other instantaneously regardless of separation.

  ## Parameters

  - `wave_fn_1` - First wave function
  - `wave_fn_2` - Second wave function

  ## Returns

  - `{entangled_1, entangled_2}` - Entangled wave function pair
  """
  @spec entangle(wave_function(), wave_function()) :: {wave_function(), wave_function()}
  def entangle(wave_fn_1, wave_fn_2) do
    Logger.debug("[QualityWaveFunction] Creating quantum entanglement...")

    # Calculate entanglement strength
    strength = calculate_entanglement_strength(wave_fn_1, wave_fn_2)

    if strength >= @entanglement_threshold do
      # Create Bell state
      bell_state = create_bell_state(wave_fn_1, wave_fn_2)

      # Generate entanglement reference
      entanglement_ref = make_ref()

      entangled_1 = %{wave_fn_1 |
        entangled_with: [entanglement_ref | wave_fn_1.entangled_with],
        coherence: (wave_fn_1.coherence + wave_fn_2.coherence) / 2
      }

      entangled_2 = %{wave_fn_2 |
        entangled_with: [entanglement_ref | wave_fn_2.entangled_with],
        coherence: (wave_fn_1.coherence + wave_fn_2.coherence) / 2
      }

      Logger.debug("[QualityWaveFunction] Entanglement created with strength #{strength}")
      {entangled_1, entangled_2, %{bell_state: bell_state, strength: strength}}
    else
      Logger.warning("[QualityWaveFunction] Entanglement strength #{strength} below threshold")
      {wave_fn_1, wave_fn_2, %{bell_state: nil, strength: strength, failed: true}}
    end
  end

  @doc """
  Apply a quantum gate operation to wave function.

  Quantum gates transform the state vector, similar to how
  classical logic gates transform bits.

  ## Available Gates

  - `:hadamard` - Creates equal superposition
  - `:pauli_x` - Bit flip (NOT gate)
  - `:pauli_z` - Phase flip
  - `:phase` - Phase rotation
  - `:quality_boost` - Custom quality enhancement gate

  ## Parameters

  - `wave_function` - Wave function to transform
  - `gate` - Gate to apply
  - `params` - Gate parameters

  ## Returns

  - `wave_function()` - Transformed wave function
  """
  @spec apply_gate(wave_function(), atom(), map()) :: wave_function()
  def apply_gate(wave_function, gate, params \\ %{}) do
    Logger.debug("[QualityWaveFunction] Applying #{gate} gate...")

    transformed_vector = case gate do
      :hadamard -> apply_hadamard(wave_function.state_vector)
      :pauli_x -> apply_pauli_x(wave_function.state_vector)
      :pauli_z -> apply_pauli_z(wave_function.state_vector)
      :phase -> apply_phase(wave_function.state_vector, Map.get(params, :angle, :math.pi() / 4))
      :quality_boost -> apply_quality_boost(wave_function.state_vector, params)
      _ -> wave_function.state_vector
    end

    %{wave_function | state_vector: normalize_state_vector(transformed_vector)}
  end

  @doc """
  Measure coherence of the wave function.

  Coherence indicates how well the quantum state is maintained.
  Lower coherence means the system is approaching classical behavior.

  ## Parameters

  - `wave_function` - Wave function to measure

  ## Returns

  - `float()` - Coherence value (0.0 to 1.0)
  """
  @spec measure_coherence(wave_function()) :: float()
  def measure_coherence(wave_function) do
    # Calculate time-based decoherence
    age_ms = DateTime.diff(
      DateTime.utc_now() |> DateTime.truncate(:second),
      wave_function.created_at,
      :millisecond
    )

    time_decay = :math.exp(-wave_function.decoherence_rate * age_ms / 1000)

    # Calculate amplitude-based coherence
    amplitude_coherence = calculate_amplitude_coherence(wave_function.state_vector)

    # Combined coherence
    coherence = wave_function.coherence * time_decay * amplitude_coherence
    max(@minimum_coherence, coherence)
  end

  @doc """
  Create a superposition of multiple quality assessments.

  Combines multiple quality evaluations into a quantum superposition,
  allowing simultaneous consideration of different quality perspectives.

  ## Parameters

  - `assessments` - List of quality assessments with weights

  ## Returns

  - `wave_function()` - Superposition of all assessments
  """
  @spec superpose_assessments([{map(), float()}]) :: wave_function()
  def superpose_assessments(assessments) do
    Logger.debug("[QualityWaveFunction] Superposing #{length(assessments)} assessments...")

    # Combine assessments into state vector
    combined_vector = Enum.reduce(assessments, initial_state_vector(), fn {assessment, weight}, acc ->
      assessment_vector = assessment_to_state_vector(assessment)
      add_weighted_vectors(acc, assessment_vector, weight)
    end)

    # Normalize
    normalized = normalize_state_vector(combined_vector)

    %{
      state_vector: normalized,
      coherence: 0.95,
      entangled_with: [],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      decoherence_rate: 0.001,
      superposition_count: count_superposition_states(normalized),
      context_hash: :erlang.phash2(assessments)
    }
  end

  @doc """
  Compute interference pattern between wave functions.

  Quantum interference occurs when wave functions interact,
  potentially enhancing or canceling quality signals.

  ## Parameters

  - `wave_fn_1` - First wave function
  - `wave_fn_2` - Second wave function

  ## Returns

  - `map()` - Interference pattern and analysis
  """
  @spec compute_interference(wave_function(), wave_function()) :: map()
  def compute_interference(wave_fn_1, wave_fn_2) do
    # Calculate interference for each basis state
    interference = Enum.map(@basis_states, fn state ->
      amp_1 = Map.get(wave_fn_1.state_vector, state, {0.0, 0.0})
      amp_2 = Map.get(wave_fn_2.state_vector, state, {0.0, 0.0})

      # Complex interference
      constructive = calculate_constructive_interference(amp_1, amp_2)
      destructive = calculate_destructive_interference(amp_1, amp_2)

      {state, %{constructive: constructive, destructive: destructive}}
    end)
    |> Map.new()

    %{
      pattern: interference,
      net_effect: calculate_net_interference(interference),
      visibility: calculate_fringe_visibility(wave_fn_1, wave_fn_2)
    }
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp calculate_amplitudes_from_context(context) do
    # Extract quality indicators from context
    quality_indicators = Map.get(context, :quality_indicators, %{})
    violations = Map.get(context, :violations, [])
    warnings = Map.get(context, :warnings, [])
    test_coverage = Map.get(context, :test_coverage, 100)
    code_quality = Map.get(context, :code_quality, 100)

    # Calculate base probabilities
    violation_factor = 1.0 / (1.0 + length(violations))
    warning_factor = 1.0 / (1.0 + length(warnings) * 0.5)
    coverage_factor = test_coverage / 100.0
    quality_factor = code_quality / 100.0

    # Combined quality probability
    pass_prob = violation_factor * warning_factor * coverage_factor * quality_factor
    fail_prob = (1.0 - violation_factor) * 0.5
    warning_prob = (1.0 - warning_factor) * 0.3
    critical_prob = if length(violations) > 5, do: 0.2, else: 0.05
    unknown_prob = 0.05

    # Create amplitude map (real parts only for simplicity)
    %{
      pass: {:math.sqrt(pass_prob), 0.0},
      fail: {:math.sqrt(fail_prob), 0.0},
      warning: {:math.sqrt(warning_prob), 0.0},
      critical: {:math.sqrt(critical_prob), 0.0},
      unknown: {:math.sqrt(unknown_prob), 0.0}
    }
  end

  defp normalize_state_vector(amplitudes) do
    # Calculate normalization factor
    total = Enum.reduce(amplitudes, 0.0, fn {_state, {real, imag}}, acc ->
      acc + real * real + imag * imag
    end)

    norm = :math.sqrt(total)

    if norm > 0 do
      Map.new(amplitudes, fn {state, {real, imag}} ->
        {state, {real / norm, imag / norm}}
      end)
    else
      amplitudes
    end
  end

  defp count_superposition_states(amplitudes) do
    Enum.count(amplitudes, fn {_state, {real, imag}} ->
      (real * real + imag * imag) > 0.01
    end)
  end

  defp context_hash(context) do
    :erlang.phash2(context)
  end

  defp apply_decoherence(wave_function) do
    new_coherence = measure_coherence(wave_function)
    %{wave_function | coherence: new_coherence}
  end

  defp apply_measurement_operators(state_vector, operators) do
    # Apply each operator to the state vector
    Enum.reduce(operators, state_vector, fn {_name, operator}, acc ->
      apply_operator(acc, operator)
    end)
  end

  defp apply_operator(state_vector, operator) do
    # Apply transformation based on operator type
    case Map.get(operator, :type, :identity) do
      :projection ->
        target_state = Map.get(operator, :target, :pass)
        project_to_state(state_vector, target_state)

      :boost ->
        boost_factor = Map.get(operator, :factor, 1.2)
        target_state = Map.get(operator, :target, :pass)
        boost_state_amplitude(state_vector, target_state, boost_factor)

      :suppress ->
        suppress_factor = Map.get(operator, :factor, 0.5)
        target_state = Map.get(operator, :target, :fail)
        suppress_state_amplitude(state_vector, target_state, suppress_factor)

      :identity ->
        state_vector

      _ ->
        state_vector
    end
  end

  defp project_to_state(state_vector, target_state) do
    # Project onto target state subspace
    Map.new(@basis_states, fn state ->
      if state == target_state do
        {state, Map.get(state_vector, state, {0.0, 0.0})}
      else
        {state, {0.0, 0.0}}
      end
    end)
    |> normalize_state_vector()
  end

  defp boost_state_amplitude(state_vector, target_state, factor) do
    Map.update(state_vector, target_state, {0.0, 0.0}, fn {real, imag} ->
      {real * factor, imag * factor}
    end)
    |> normalize_state_vector()
  end

  defp suppress_state_amplitude(state_vector, target_state, factor) do
    Map.update(state_vector, target_state, {0.0, 0.0}, fn {real, imag} ->
      {real * factor, imag * factor}
    end)
    |> normalize_state_vector()
  end

  defp probabilistic_collapse(amplitudes) do
    # Calculate probabilities
    probabilities = Enum.map(amplitudes, fn {state, {real, imag}} ->
      {state, real * real + imag * imag}
    end)

    # Random selection weighted by probability
    random = :rand.uniform()

    {selected_state, _} = Enum.reduce_while(probabilities, {nil, 0.0}, fn {state, prob}, {_current, accumulated} ->
      new_accumulated = accumulated + prob

      if random <= new_accumulated do
        {:halt, {state, new_accumulated}}
      else
        {:cont, {state, new_accumulated}}
      end
    end)

    selected_state || :unknown
  end

  defp basis_to_quality_score(basis_state, amplitudes) do
    base_score = case basis_state do
      :pass -> 100.0
      :warning -> 80.0
      :fail -> 40.0
      :critical -> 10.0
      :unknown -> 50.0
    end

    # Adjust based on amplitude certainty
    {real, imag} = Map.get(amplitudes, basis_state, {0.5, 0.0})
    certainty = real * real + imag * imag

    # Higher certainty means more extreme scores
    base_score * certainty + 50.0 * (1 - certainty)
  end

  defp get_collapse_probability(amplitudes, state) do
    {real, imag} = Map.get(amplitudes, state, {0.0, 0.0})
    real * real + imag * imag
  end

  defp calculate_entanglement_strength(wave_fn_1, wave_fn_2) do
    # Calculate overlap between state vectors
    overlap = Enum.reduce(@basis_states, 0.0, fn state, acc ->
      {r1, i1} = Map.get(wave_fn_1.state_vector, state, {0.0, 0.0})
      {r2, i2} = Map.get(wave_fn_2.state_vector, state, {0.0, 0.0})

      # Complex conjugate inner product
      acc + (r1 * r2 + i1 * i2)
    end)

    # Combine with coherence
    min(1.0, abs(overlap) * wave_fn_1.coherence * wave_fn_2.coherence)
  end

  defp create_bell_state(wave_fn_1, wave_fn_2) do
    # Create maximally entangled Bell state
    %{
      type: :phi_plus,  # |00> + |11> / sqrt(2)
      components: [wave_fn_1, wave_fn_2],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp apply_hadamard(state_vector) do
    # Hadamard creates equal superposition
    inv_sqrt2 = 1.0 / :math.sqrt(2)

    Map.new(state_vector, fn {state, {real, imag}} ->
      {state, {real * inv_sqrt2, imag * inv_sqrt2}}
    end)
  end

  defp apply_pauli_x(state_vector) do
    # Bit flip - swap pass/fail amplitudes
    pass_amp = Map.get(state_vector, :pass, {0.0, 0.0})
    fail_amp = Map.get(state_vector, :fail, {0.0, 0.0})

    state_vector
    |> Map.put(:pass, fail_amp)
    |> Map.put(:fail, pass_amp)
  end

  defp apply_pauli_z(state_vector) do
    # Phase flip - negate fail amplitude
    Map.update(state_vector, :fail, {0.0, 0.0}, fn {real, imag} ->
      {-real, -imag}
    end)
  end

  defp apply_phase(state_vector, angle) do
    # Phase rotation
    cos_a = :math.cos(angle)
    sin_a = :math.sin(angle)

    Map.new(state_vector, fn {state, {real, imag}} ->
      new_real = real * cos_a - imag * sin_a
      new_imag = real * sin_a + imag * cos_a
      {state, {new_real, new_imag}}
    end)
  end

  defp apply_quality_boost(state_vector, params) do
    boost_factor = Map.get(params, :boost_factor, 1.5)
    target_states = Map.get(params, :target_states, [:pass, :warning])

    Map.new(state_vector, fn {state, {real, imag}} ->
      if state in target_states do
        {state, {real * boost_factor, imag * boost_factor}}
      else
        {state, {real, imag}}
      end
    end)
    |> normalize_state_vector()
  end

  defp calculate_amplitude_coherence(state_vector) do
    # Purity-based coherence measure
    purity = Enum.reduce(state_vector, 0.0, fn {_state, {real, imag}}, acc ->
      prob = real * real + imag * imag
      acc + prob * prob
    end)

    # Normalize to 0-1 range
    min(1.0, purity * length(@basis_states))
  end

  defp initial_state_vector do
    Map.new(@basis_states, fn state -> {state, {0.0, 0.0}} end)
  end

  defp assessment_to_state_vector(assessment) do
    quality_score = Map.get(assessment, :quality_score, 50)

    # Map quality score to state amplitudes
    cond do
      quality_score >= 90 -> %{pass: {1.0, 0.0}, fail: {0.0, 0.0}, warning: {0.0, 0.0}, critical: {0.0, 0.0}, unknown: {0.0, 0.0}}
      quality_score >= 70 -> %{pass: {0.7, 0.0}, fail: {0.0, 0.0}, warning: {0.7, 0.0}, critical: {0.0, 0.0}, unknown: {0.0, 0.0}}
      quality_score >= 50 -> %{pass: {0.3, 0.0}, fail: {0.5, 0.0}, warning: {0.7, 0.0}, critical: {0.2, 0.0}, unknown: {0.2, 0.0}}
      quality_score >= 30 -> %{pass: {0.0, 0.0}, fail: {0.8, 0.0}, warning: {0.4, 0.0}, critical: {0.4, 0.0}, unknown: {0.0, 0.0}}
      true -> %{pass: {0.0, 0.0}, fail: {0.5, 0.0}, warning: {0.0, 0.0}, critical: {0.9, 0.0}, unknown: {0.0, 0.0}}
    end
  end

  defp add_weighted_vectors(vector1, vector2, weight) do
    Map.new(@basis_states, fn state ->
      {r1, i1} = Map.get(vector1, state, {0.0, 0.0})
      {r2, i2} = Map.get(vector2, state, {0.0, 0.0})
      {state, {r1 + r2 * weight, i1 + i2 * weight}}
    end)
  end

  defp calculate_constructive_interference({r1, i1}, {r2, i2}) do
    # Same phase -> constructive
    mag1 = :math.sqrt(r1 * r1 + i1 * i1)
    mag2 = :math.sqrt(r2 * r2 + i2 * i2)
    (mag1 + mag2) * (mag1 + mag2)
  end

  defp calculate_destructive_interference({r1, i1}, {r2, i2}) do
    # Opposite phase -> destructive
    mag1 = :math.sqrt(r1 * r1 + i1 * i1)
    mag2 = :math.sqrt(r2 * r2 + i2 * i2)
    abs(mag1 - mag2) * abs(mag1 - mag2)
  end

  defp calculate_net_interference(interference_pattern) do
    {total_constructive, total_destructive} = Enum.reduce(interference_pattern, {0.0, 0.0}, fn {_state, %{constructive: c, destructive: d}}, {tc, td} ->
      {tc + c, td + d}
    end)

    cond do
      total_constructive > total_destructive * 1.5 -> :constructive
      total_destructive > total_constructive * 1.5 -> :destructive
      true -> :balanced
    end
  end

  defp calculate_fringe_visibility(wave_fn_1, wave_fn_2) do
    # Visibility = (I_max - I_min) / (I_max + I_min)
    i_max = calculate_max_intensity(wave_fn_1, wave_fn_2)
    i_min = calculate_min_intensity(wave_fn_1, wave_fn_2)

    if i_max + i_min > 0 do
      (i_max - i_min) / (i_max + i_min)
    else
      0.0
    end
  end

  defp calculate_max_intensity(wave_fn_1, wave_fn_2) do
    Enum.reduce(@basis_states, 0.0, fn state, acc ->
      {r1, i1} = Map.get(wave_fn_1.state_vector, state, {0.0, 0.0})
      {r2, i2} = Map.get(wave_fn_2.state_vector, state, {0.0, 0.0})
      mag1 = :math.sqrt(r1 * r1 + i1 * i1)
      mag2 = :math.sqrt(r2 * r2 + i2 * i2)
      max(acc, (mag1 + mag2) * (mag1 + mag2))
    end)
  end

  defp calculate_min_intensity(wave_fn_1, wave_fn_2) do
    Enum.reduce(@basis_states, Float.max_finite(), fn state, acc ->
      {r1, i1} = Map.get(wave_fn_1.state_vector, state, {0.0, 0.0})
      {r2, i2} = Map.get(wave_fn_2.state_vector, state, {0.0, 0.0})
      mag1 = :math.sqrt(r1 * r1 + i1 * i1)
      mag2 = :math.sqrt(r2 * r2 + i2 * i2)
      min(acc, abs(mag1 - mag2) * abs(mag1 - mag2))
    end)
  end
end
