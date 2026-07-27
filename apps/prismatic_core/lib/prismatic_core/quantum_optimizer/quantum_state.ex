defmodule PrismaticCore.QuantumOptimizer.QuantumState do
  @moduledoc """
  Quantum state representation and manipulation for quantum-inspired optimization.

  Represents the quantum superposition of possible solutions, including:
  - Complex probability amplitudes for each basis state
  - Quantum phases for interference effects
  - Entanglement relationships between variables
  - Decoherence tracking over time
  """

  defstruct [
    :amplitudes,          # %{state => complex_amplitude}
    :phases,              # %{state => phase_angle}
    :entanglements,       # %{variable_pair => entanglement_strength}
    :coherence_time,      # milliseconds until decoherence
    :measurement_count,   # number of measurements performed
    :creation_time,       # when this state was created
    :dimension,           # dimensionality of the state space
    :normalization        # normalization constant
  ]

  @type t :: %__MODULE__{
    amplitudes: map(),
    phases: map(),
    entanglements: map(),
    coherence_time: non_neg_integer(),
    measurement_count: non_neg_integer(),
    creation_time: non_neg_integer(),
    dimension: non_neg_integer(),
    normalization: float()
  }

  @type basis_state :: map()
  @type complex_amplitude :: {float(), float()} # {real, imaginary}
  @type hamiltonian :: map()

  require Logger

  @doc """
  Creates quantum state from classical optimization problem.

  Initializes uniform superposition over all valid states in the search space,
  with equal probability amplitudes and zero initial phases.
  """
  @spec from_problem(map()) :: {:ok, t()} | {:error, term()}
  def from_problem(%{variables: variables, search_space: search_space} = _problem) do
    # Generate all possible basis states within search space constraints
    basis_states = generate_basis_states(variables, search_space)

    # Initialize uniform superposition
    amplitude = 1.0 / :math.sqrt(length(basis_states))
    initial_amplitudes = basis_states
      |> Enum.into(%{}, fn state -> {state, {amplitude, 0.0}} end)

    # Zero initial phases
    initial_phases = basis_states
      |> Enum.into(%{}, fn state -> {state, 0.0} end)

    state = %__MODULE__{
      amplitudes: initial_amplitudes,
      phases: initial_phases,
      entanglements: %{},
      # This is a simulated coherence budget (not physical decoherence),
      # gating how long wall-clock evolution is allowed to run before
      # evolve/3 refuses further steps. 10s was tight enough that a run
      # doing its full configured max_iterations (e.g. hundreds, over a
      # multi-thousand-dimension space) could legitimately exceed it under
      # ordinary scheduling/GC variance, unrelated to solution quality.
      coherence_time: 60_000, # 60 second default coherence
      measurement_count: 0,
      creation_time: System.system_time(:millisecond),
      dimension: length(basis_states),
      normalization: 1.0
    }

    Logger.debug("Created quantum state with #{state.dimension} dimensions")
    {:ok, state}

  rescue
    error ->
      Logger.error("Failed to create quantum state: #{inspect(error)}")
      {:error, {:state_creation_failed, error}}
  end

  def from_problem(invalid_problem) do
    {:error, {:invalid_problem, "problem must have :variables and :search_space keys", invalid_problem}}
  end

  @doc """
  Evolves quantum state using time evolution operator exp(-iHt).

  Applies Hamiltonian-based evolution to the quantum state, updating
  amplitudes and phases according to the Schrödinger equation.
  """
  @spec evolve(t(), hamiltonian(), float()) :: {:ok, t()} | {:error, term()}
  def evolve(%__MODULE__{} = state, hamiltonian, time_step) do
    # Check if state is still coherent
    if coherent?(state) do
      evolved_state = apply_time_evolution(state, hamiltonian, time_step)
      {:ok, evolved_state}
    else
      Logger.warning("Quantum state has decoherent, evolution may be unreliable")
      {:error, :decoherent_state}
    end

  rescue
    error ->
      Logger.error("Quantum evolution failed: #{inspect(error)}")
      {:error, {:evolution_failed, error}}
  end

  @doc """
  Measures quantum state with respect to given observable.

  Performs quantum measurement, collapsing superposition and returning
  the measured value with its probability.
  """
  @spec measure(t(), atom()) :: {:ok, {basis_state(), float()}} | {:error, term()}
  def measure(%__MODULE__{} = state, observable) do
    # Calculate measurement probabilities
    probabilities = calculate_measurement_probabilities(state, observable)

    # Select outcome based on quantum probabilities
    {measured_state, probability} = quantum_sample(probabilities)

    # Collapse state to measured outcome
    collapsed_state = collapse_to_state(state, measured_state)

    # Update measurement count
    _updated_state = %{collapsed_state | measurement_count: state.measurement_count + 1}

    Logger.debug("Quantum measurement: #{inspect(measured_state)} with probability #{probability}")

    {:ok, {measured_state, probability}}

  rescue
    error ->
      Logger.error("Quantum measurement failed: #{inspect(error)}")
      {:error, {:measurement_failed, error}}
  end

  @doc """
  Collapses quantum state to classical optimization solution.

  Performs final measurement to extract the most probable classical solution
  from the quantum superposition.
  """
  @spec collapse_to_solution(t()) :: {:ok, map()} | {:error, term()}
  def collapse_to_solution(%__MODULE__{amplitudes: amplitudes} = state) do
    # Find state with highest probability amplitude
    {best_state, best_amplitude} = amplitudes
      |> Enum.max_by(fn {_state, {real, imag}} ->
        real * real + imag * imag  # |amplitude|²
      end)

    probability = calculate_probability(best_amplitude)
    confidence = calculate_confidence(state, best_state)

    solution = %{
      solution: best_state,
      probability: probability,
      confidence: confidence,
      measurement_count: state.measurement_count,
      coherence_remaining: calculate_coherence_remaining(state),
      quantum_advantage: calculate_quantum_advantage(state),
      dimension: state.dimension
    }

    Logger.info("Collapsed to solution with #{Float.round(probability * 100, 2)}% probability")
    {:ok, solution}

  rescue
    error ->
      Logger.error("State collapse failed: #{inspect(error)}")
      {:error, {:collapse_failed, error}}
  end

  @doc """
  Creates quantum entanglement between variables.

  Establishes quantum correlation between variables, enabling
  coordinated evolution and measurement outcomes.
  """
  @spec entangle(t(), atom(), atom(), float()) :: t()
  def entangle(%__MODULE__{entanglements: entanglements} = state, var1, var2, strength) do
    entanglement_key = if var1 < var2, do: {var1, var2}, else: {var2, var1}
    updated_entanglements = Map.put(entanglements, entanglement_key, strength)

    %{state | entanglements: updated_entanglements}
  end

  @doc """
  Applies quantum gate operation to the state.

  Implements common quantum gates (Hadamard, Pauli-X, CNOT, etc.)
  for manipulating quantum superpositions.
  """
  @spec apply_gate(t(), atom(), list()) :: t()
  def apply_gate(%__MODULE__{} = state, gate_type, targets) do
    case gate_type do
      :hadamard ->
        apply_hadamard_gate(state, targets)

      :pauli_x ->
        apply_pauli_x_gate(state, targets)

      :pauli_y ->
        apply_pauli_y_gate(state, targets)

      :pauli_z ->
        apply_pauli_z_gate(state, targets)

      :cnot ->
        [control, target] = targets
        apply_cnot_gate(state, control, target)

      :phase ->
        [target, phase] = targets
        apply_phase_gate(state, target, phase)

      _ ->
        Logger.warning("Unknown quantum gate: #{gate_type}")
        state
    end
  end

  ## Private Functions

  # Above this many combinations, generating the full cartesian product
  # (even just to truncate it afterward) is infeasible: cartesian_product/1
  # builds every combination eagerly, so its cost is the full product size,
  # not the truncated size.
  @max_basis_states 10_000

  defp generate_basis_states(variables, search_space) do
    variable_domains = variables
      |> Enum.map(fn var ->
        domain = Map.get(search_space, var, 0..10) # Default small domain
        {var, Enum.to_list(domain)}
      end)

    total_combinations = Enum.reduce(variable_domains, 1, fn {_var, domain}, acc -> acc * length(domain) end)

    if total_combinations <= @max_basis_states do
      cartesian_product(variable_domains)
    else
      # Too many combinations to enumerate exhaustively — sample
      # representative points directly instead of materializing (and then
      # truncating) a combinatorially explosive full product.
      1..@max_basis_states
      |> Enum.map(fn _ ->
        Map.new(variable_domains, fn {var, domain} -> {var, Enum.random(domain)} end)
      end)
      |> Enum.uniq()
    end
  end

  defp cartesian_product([]), do: [%{}]
  defp cartesian_product([{var, domain} | rest]) do
    rest_products = cartesian_product(rest)
    for value <- domain,
        rest_product <- rest_products do
      Map.put(rest_product, var, value)
    end
  end

  defp coherent?(%__MODULE__{creation_time: creation_time, coherence_time: coherence_time}) do
    elapsed = System.system_time(:millisecond) - creation_time
    elapsed < coherence_time
  end

  defp apply_time_evolution(%__MODULE__{amplitudes: amplitudes, phases: phases} = state, hamiltonian, dt) do
    # Apply exp(-iHt) to each amplitude
    evolved_amplitudes = amplitudes
      |> Enum.into(%{}, fn {basis_state, amplitude} ->
        energy = calculate_energy(basis_state, hamiltonian)
        phase_shift = -energy * dt
        evolved_amplitude = apply_phase_shift(amplitude, phase_shift)
        {basis_state, evolved_amplitude}
      end)

    # Update phases
    evolved_phases = phases
      |> Enum.into(%{}, fn {basis_state, phase} ->
        energy = calculate_energy(basis_state, hamiltonian)
        new_phase = phase - energy * dt
        {basis_state, new_phase}
      end)

    # Renormalize if necessary
    normalized_amplitudes = normalize_amplitudes(evolved_amplitudes)

    %{state | amplitudes: normalized_amplitudes, phases: evolved_phases}
  end

  defp calculate_energy(_basis_state, hamiltonian) do
    # Calculate H|ψ⟩ for this basis state
    # Implementation depends on specific Hamiltonian structure
    Map.get(hamiltonian, :default_energy, 1.0)
  end

  defp apply_phase_shift({real, imag}, phase_shift) do
    # Multiply by e^(i * phase_shift)
    cos_phi = :math.cos(phase_shift)
    sin_phi = :math.sin(phase_shift)

    new_real = real * cos_phi - imag * sin_phi
    new_imag = real * sin_phi + imag * cos_phi

    {new_real, new_imag}
  end

  defp normalize_amplitudes(amplitudes) do
    # Calculate norm
    norm_squared = amplitudes
      |> Enum.reduce(0.0, fn {_state, {real, imag}}, acc ->
        acc + real * real + imag * imag
      end)

    if norm_squared > 0.0 do
      norm = :math.sqrt(norm_squared)
      amplitudes
      |> Enum.into(%{}, fn {state, {real, imag}} ->
        {state, {real / norm, imag / norm}}
      end)
    else
      amplitudes
    end
  end

  defp calculate_measurement_probabilities(%__MODULE__{amplitudes: amplitudes}, _observable) do
    # For now, just use |amplitude|² as probability
    amplitudes
    |> Enum.into(%{}, fn {state, {real, imag}} ->
      probability = real * real + imag * imag
      {state, probability}
    end)
  end

  defp quantum_sample(probabilities) do
    # Weighted random selection based on quantum probabilities
    total_prob = probabilities |> Map.values() |> Enum.sum()

    if total_prob > 0.0 do
      normalized_probs = probabilities
        |> Enum.map(fn {state, prob} -> {state, prob / total_prob} end)

      random_value = :rand.uniform()
      select_outcome(normalized_probs, random_value, 0.0)
    else
      # Fallback to uniform selection
      states = Map.keys(probabilities)
      random_state = Enum.random(states)
      {random_state, 1.0 / length(states)}
    end
  end

  defp select_outcome([{state, prob} | _rest], random_value, cumulative)
       when random_value <= cumulative + prob do
    {state, prob}
  end

  defp select_outcome([{_state, prob} | rest], random_value, cumulative) do
    select_outcome(rest, random_value, cumulative + prob)
  end

  defp select_outcome([], _random_value, _cumulative) do
    # Shouldn't happen, but fallback
    {%{}, 0.0}
  end

  defp collapse_to_state(%__MODULE__{} = state, measured_state) do
    # Set all amplitudes to 0 except the measured state
    collapsed_amplitudes = %{measured_state => {1.0, 0.0}}
    collapsed_phases = %{measured_state => 0.0}

    %{
      state |
      amplitudes: collapsed_amplitudes,
      phases: collapsed_phases,
      dimension: 1,
      normalization: 1.0
    }
  end

  defp calculate_probability({real, imag}) do
    real * real + imag * imag
  end

  defp calculate_confidence(%__MODULE__{amplitudes: amplitudes}, best_state) do
    best_prob = amplitudes
      |> Map.get(best_state, {0.0, 0.0})
      |> calculate_probability()

    total_prob = amplitudes
      |> Map.values()
      |> Enum.reduce(0.0, fn amplitude, acc ->
        acc + calculate_probability(amplitude)
      end)

    if total_prob > 0.0, do: best_prob / total_prob, else: 0.0
  end

  def calculate_coherence_remaining(%__MODULE__{creation_time: creation_time, coherence_time: coherence_time}) do
    elapsed = System.system_time(:millisecond) - creation_time
    max(0, coherence_time - elapsed) / coherence_time
  end

  defp calculate_quantum_advantage(%__MODULE__{dimension: dimension, measurement_count: measurements}) do
    # Rough estimate: log₂(dimension) / measurements
    # Higher advantage means we explored more states efficiently
    if measurements > 0 do
      :math.log2(dimension) / measurements
    else
      :math.log2(dimension)
    end
  end

  # Quantum gate implementations
  defp apply_hadamard_gate(state, _targets) do
    # Simplified Hadamard implementation
    # In practice, would create superposition of computational basis states
    state
  end

  defp apply_pauli_x_gate(state, _targets) do
    # Bit flip operation
    state
  end

  defp apply_pauli_y_gate(state, _targets) do
    # Bit flip + phase flip
    state
  end

  defp apply_pauli_z_gate(state, _targets) do
    # Phase flip operation
    state
  end

  defp apply_cnot_gate(state, _control, _target) do
    # Controlled-NOT gate
    state
  end

  defp apply_phase_gate(%__MODULE__{phases: phases} = state, _target, phase_shift) do
    # Apply phase shift to target qubit
    updated_phases = phases
      |> Enum.into(%{}, fn {basis_state, current_phase} ->
        # In a real implementation, would check if target qubit is |1⟩
        new_phase = current_phase + phase_shift
        {basis_state, new_phase}
      end)

    %{state | phases: updated_phases}
  end
end
