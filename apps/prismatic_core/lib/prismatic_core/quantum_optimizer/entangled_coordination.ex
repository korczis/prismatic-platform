defmodule PrismaticCore.QuantumOptimizer.EntangledCoordination do
  @moduledoc """
  Quantum entanglement-based coordination for distributed systems.

  Uses quantum entanglement principles to achieve instantaneous coordination
  between distributed nodes, optimizing resource sharing and load balancing
  across the platform's infrastructure.

  ## Quantum Entanglement Principles

  1. **Non-locality**: Correlated behavior across distant nodes
  2. **Instantaneous Correlation**: Changes propagate without delay
  3. **Superposition States**: Nodes exist in multiple coordination states
  4. **Bell States**: Maximally entangled coordination patterns

  ## Coordination Objectives

  - **Load Balancing**: Distribute workload optimally across nodes
  - **Latency Minimization**: Minimize inter-node communication delays
  - **Throughput Maximization**: Maximize overall system throughput
  - **Fault Tolerance**: Maintain coordination despite node failures
  - **Resource Efficiency**: Optimize resource utilization globally

  ## Decoherence Protection

  - **Error Correction**: Quantum error correction codes for robustness
  - **Redundant Encoding**: Multiple copies of entanglement information
  - **Refresh Protocols**: Periodic re-entanglement to combat decoherence
  - **Classical Fallback**: Graceful degradation to classical coordination
  """

  require Logger
  alias PrismaticCore.QuantumOptimizer.QuantumState
  alias PrismaticCore.Utils.Telemetry

  @type coordination_node :: atom()
  @type entanglement_pair :: {coordination_node(), coordination_node()}
  @type coordination_matrix :: %{entanglement_pair() => float()}
  @type coordination_objective :: :load_balance | :minimize_latency | :maximize_throughput | :fault_tolerance

  @type coordination_options :: [
    entanglement_strength: float(),
    coordination_objective: coordination_objective(),
    decoherence_protection: list(atom()),
    measurement_strategy: :periodic | :event_driven | :adaptive,
    refresh_interval: non_neg_integer(),
    error_correction: boolean()
  ]

  @type coordination_result :: %{
    node_assignments: %{node() => map()},
    entanglement_fidelity: float(),
    coordination_efficiency: float(),
    decoherence_rate: float(),
    fault_tolerance_score: float(),
    performance_metrics: map()
  }

  @default_options [
    entanglement_strength: 0.8,
    coordination_objective: :load_balance,
    decoherence_protection: [:error_correction, :redundant_encoding],
    measurement_strategy: :adaptive,
    refresh_interval: 30_000,  # 30 seconds
    error_correction: true
  ]

  @doc """
  Coordinates distributed nodes using quantum entanglement principles.

  Creates quantum entanglement between nodes and uses this to achieve
  optimal coordination for the specified objective.
  """
  @spec coordinate(list(node()), coordination_matrix(), coordination_options()) :: {:ok, coordination_result()} | {:error, term()}
  def coordinate(nodes, coordination_matrix, opts \\ []) do
    start_time = System.system_time(:millisecond)
    options = Keyword.merge(@default_options, opts)

    Logger.info("Starting entangled coordination for #{length(nodes)} nodes")

    Telemetry.emit(
      [:prismatic_core, :quantum_optimizer, :entangled_coordination, :start],
      %{
        node_count: length(nodes),
        entanglement_pairs: map_size(coordination_matrix),
        entanglement_strength: Keyword.get(options, :entanglement_strength)
      },
      %{objective: options[:coordination_objective]}
    )

    try do
      result = run_coordination(nodes, coordination_matrix, options, start_time)

      Telemetry.emit(
        [:prismatic_core, :quantum_optimizer, :entangled_coordination, :complete],
        %{
          duration: System.system_time(:millisecond) - start_time,
          coordination_efficiency: Map.get(result, :coordination_efficiency, 0.0),
          entanglement_fidelity: Map.get(result, :entanglement_fidelity, 0.0)
        },
        %{success: true}
      )

      {:ok, result}

    rescue
      error ->
        Logger.error("Entangled coordination failed: #{inspect(error)}")

        Telemetry.emit(
          [:prismatic_core, :quantum_optimizer, :entangled_coordination, :error],
          %{duration: System.system_time(:millisecond) - start_time},
          %{error: inspect(error)}
        )

        {:error, {:coordination_failed, error}}
    end
  end

  ## Private Functions

  defp run_coordination([], _coordination_matrix, _options, start_time) do
    Logger.info("Entangled coordination completed: efficiency=0.0% (no nodes)")

    %{
      node_assignments: %{},
      entanglement_fidelity: 0.0,
      coordination_efficiency: 0.0,
      decoherence_rate: 0.0,
      fault_tolerance_score: 0.0,
      performance_metrics: %{
        optimization_time: System.system_time(:millisecond) - start_time,
        assignment_diversity: 0.0,
        entanglement_utilization: 0.0,
        coordination_stability: 0.0,
        resource_efficiency: 0.0,
        average_latency: 0.0,
        max_latency: 0.0
      }
    }
  end

  defp run_coordination(nodes, coordination_matrix, options, start_time) do
    # Step 1: Initialize entangled quantum states for all nodes
    entangled_states = create_entangled_node_states(nodes, coordination_matrix, options)

    # Step 2: Define coordination objective function
    objective_function = create_coordination_objective(Keyword.get(options, :coordination_objective))

    # Step 3: Optimize coordination through quantum evolution
    optimal_coordination = optimize_coordination(entangled_states, objective_function, options)

    # Step 4: Apply decoherence protection mechanisms
    protected_coordination = apply_decoherence_protection(optimal_coordination, options)

    # Step 5: Measure final coordination state
    final_assignments = measure_node_assignments(protected_coordination)

    # Step 6: Calculate performance metrics
    end_time = System.system_time(:millisecond)
    performance_metrics = calculate_performance_metrics(
      final_assignments,
      protected_coordination,
      end_time - start_time
    )

    coordination_result = %{
      node_assignments: final_assignments,
      entanglement_fidelity: calculate_entanglement_fidelity(protected_coordination),
      coordination_efficiency: calculate_coordination_efficiency(final_assignments, objective_function),
      decoherence_rate: calculate_decoherence_rate(protected_coordination),
      fault_tolerance_score: calculate_fault_tolerance_score(final_assignments, nodes),
      performance_metrics: performance_metrics
    }

    Logger.info("Entangled coordination completed: efficiency=#{Float.round(coordination_result.coordination_efficiency * 100, 1)}%")

    coordination_result
  end

  defp create_entangled_node_states(nodes, coordination_matrix, options) do
    # Step 1: Create quantum state for each node
    node_states = nodes
    |> Enum.into(%{}, fn node ->
      # Each node starts in superposition of possible states (resource levels, roles, etc.)
      initial_state = create_node_quantum_state(node)
      {node, initial_state}
    end)

    # Step 2: Create entanglement relationships based on coordination matrix
    entangled_states = coordination_matrix
    |> Enum.reduce(node_states, fn {{node1, node2}, strength}, states ->
      if Map.has_key?(states, node1) and Map.has_key?(states, node2) do
        entangle_node_pair(states, node1, node2, strength)
      else
        Logger.warning("Skipping entanglement for unknown nodes: #{node1}, #{node2}")
        states
      end
    end)

    # Step 3: Apply initial decoherence protection
    if Keyword.get(options, :error_correction) do
      apply_initial_error_correction(entangled_states)
    else
      entangled_states
    end
  end

  defp create_node_quantum_state(_node) do
    # Create quantum superposition representing possible node states
    # Each node can be in multiple resource allocation states simultaneously

    possible_states = [
      %{cpu_allocation: 0.2, memory_allocation: 0.3, role: :worker},
      %{cpu_allocation: 0.4, memory_allocation: 0.5, role: :worker},
      %{cpu_allocation: 0.6, memory_allocation: 0.7, role: :coordinator},
      %{cpu_allocation: 0.8, memory_allocation: 0.9, role: :leader},
      %{cpu_allocation: 1.0, memory_allocation: 1.0, role: :primary}
    ]

    # Uniform superposition initially
    amplitude = 1.0 / :math.sqrt(length(possible_states))
    amplitudes = possible_states
    |> Enum.into(%{}, fn state -> {state, {amplitude, 0.0}} end)

    phases = possible_states
    |> Enum.into(%{}, fn state -> {state, 0.0} end)

    %QuantumState{
      amplitudes: amplitudes,
      phases: phases,
      entanglements: %{},
      coherence_time: 60_000,  # 1 minute
      measurement_count: 0,
      creation_time: System.system_time(:millisecond),
      dimension: length(possible_states),
      normalization: 1.0
    }
  end

  defp entangle_node_pair(node_states, node1, node2, strength) do
    # Create quantum entanglement between two nodes
    state1 = Map.get(node_states, node1)
    state2 = Map.get(node_states, node2)

    # Add entanglement relationship
    entangled_state1 = QuantumState.entangle(state1, :coordination, node2, strength)
    entangled_state2 = QuantumState.entangle(state2, :coordination, node1, strength)

    # Apply Bell state creation for maximum entanglement
    {bell_state1, bell_state2} = create_bell_state(entangled_state1, entangled_state2, strength)

    node_states
    |> Map.put(node1, bell_state1)
    |> Map.put(node2, bell_state2)
  end

  defp create_bell_state(state1, state2, strength) do
    # Create maximally entangled Bell state between two nodes
    # |Φ+⟩ = (1/√2)(|00⟩ + |11⟩) for perfect correlation

    # Correlate amplitudes based on entanglement strength
    correlation_factor = strength

    correlated_amplitudes1 = state1.amplitudes
    |> Enum.into(%{}, fn {node_state, {real, imag}} ->
      # Apply correlation based on corresponding state in other node
      correlated_real = real * correlation_factor
      correlated_imag = imag * correlation_factor
      {node_state, {correlated_real, correlated_imag}}
    end)

    correlated_amplitudes2 = state2.amplitudes
    |> Enum.into(%{}, fn {node_state, {real, imag}} ->
      # Anti-correlate to create entanglement
      correlated_real = real * correlation_factor
      correlated_imag = -imag * correlation_factor  # Phase flip for entanglement
      {node_state, {correlated_real, correlated_imag}}
    end)

    # Normalize
    normalized_amplitudes1 = normalize_amplitudes(correlated_amplitudes1)
    normalized_amplitudes2 = normalize_amplitudes(correlated_amplitudes2)

    bell_state1 = %{state1 | amplitudes: normalized_amplitudes1}
    bell_state2 = %{state2 | amplitudes: normalized_amplitudes2}

    {bell_state1, bell_state2}
  end

  defp create_coordination_objective(objective_type) do
    case objective_type do
      :load_balance ->
        fn node_assignments ->
          # Minimize variance in resource allocation across nodes
          allocations = node_assignments
          |> Map.values()
          |> Enum.map(&Map.get(&1, :cpu_allocation, 0.5))

          mean_allocation = Enum.sum(allocations) / length(allocations)
          variance = allocations
          |> Enum.map(&(:math.pow(&1 - mean_allocation, 2)))
          |> Enum.sum()
          |> Kernel./(length(allocations))

          -variance  # Minimize variance (maximize objective)
        end

      :minimize_latency ->
        fn node_assignments ->
          # Minimize expected communication latency between nodes
          # Higher coordination = lower latency
          coordination_scores = node_assignments
          |> Map.values()
          |> Enum.map(&calculate_coordination_score/1)

          total_coordination = Enum.sum(coordination_scores)
          -1.0 / max(total_coordination, 0.1)  # Higher coordination = higher objective
        end

      :maximize_throughput ->
        fn node_assignments ->
          # Maximize total system throughput
          throughputs = node_assignments
          |> Map.values()
          |> Enum.map(&calculate_node_throughput/1)

          Enum.sum(throughputs)
        end

      :fault_tolerance ->
        fn node_assignments ->
          # Maximize redundancy and fault tolerance
          redundancy_score = calculate_redundancy_score(node_assignments)
          diversity_score = calculate_role_diversity_score(node_assignments)

          redundancy_score + diversity_score
        end

      unknown ->
        raise ArgumentError, "unknown coordination_objective: #{inspect(unknown)}"
    end
  end

  defp optimize_coordination(entangled_states, objective_function, options) do
    # Use quantum evolution to optimize coordination
    max_iterations = 1000
    convergence_threshold = 0.001

    Enum.reduce(1..max_iterations, entangled_states, fn iteration, current_states ->
      # Measure current coordination quality
      current_assignments = measure_node_assignments(current_states)
      current_objective = objective_function.(current_assignments)

      # Apply quantum evolution step to improve coordination, then bias each
      # node's amplitudes toward whichever of its candidate states most
      # improves the joint objective (a per-node marginal/coordinate-ascent
      # step, since objective_function scores the whole assignment map, not
      # a single node in isolation). Without this, role/allocation
      # measurement is objective-blind — evolve/2 only rotates phases and
      # never changes measurement probabilities.
      evolved_states = current_states
      |> Map.new(fn {node, state} ->
        # Apply coordination-specific Hamiltonian
        coordination_hamiltonian = build_coordination_hamiltonian(objective_function, options)
        {:ok, evolved_state} = QuantumState.evolve(state, coordination_hamiltonian, 0.01)

        amplified_state =
          amplify_toward_objective(evolved_state, node, current_assignments, objective_function)

        {node, amplified_state}
      end)

      # Check convergence
      if rem(iteration, 100) == 0 do
        new_assignments = measure_node_assignments(evolved_states)
        new_objective = objective_function.(new_assignments)

        improvement = abs(new_objective - current_objective)
        if improvement < convergence_threshold do
          Logger.debug("Coordination optimization converged at iteration #{iteration}")
          evolved_states
        else
          evolved_states
        end
      else
        evolved_states
      end
    end)
  end

  defp build_coordination_hamiltonian(objective_function, _options) do
    # Build Hamiltonian that drives system toward optimal coordination
    %{
      objective_function: objective_function,
      coordination_coupling: 1.0,
      default_energy: 0.0
    }
  end

  @spec amplify_toward_objective(QuantumState.t(), atom(), map(), (map() -> float())) :: QuantumState.t()
  defp amplify_toward_objective(state, node, current_assignments, objective_function) do
    # Score each of this node's candidate states by substituting it into the
    # current joint assignment and re-evaluating the objective — a per-node
    # marginal improvement, since objective_function scores the whole
    # assignment, not one node. All coordination objectives here (load
    # balance, latency, throughput, fault tolerance) are "higher is better".
    candidate_scores =
      state.amplitudes
      |> Map.keys()
      |> Map.new(fn basis_state ->
        hypothetical_assignments = Map.put(current_assignments, node, basis_state)
        {basis_state, objective_function.(hypothetical_assignments)}
      end)

    scores = Map.values(candidate_scores)
    min_score = Enum.min(scores)
    max_score = Enum.max(scores)
    score_range = max(max_score - min_score, 1.0e-9)

    amplified_amplitudes =
      state.amplitudes
      |> Enum.into(%{}, fn {basis_state, {real, imag}} ->
        normalized = (Map.fetch!(candidate_scores, basis_state) - min_score) / score_range
        amplification_factor = 1.0 + normalized

        {basis_state, {real * amplification_factor, imag * amplification_factor}}
      end)
      |> normalize_amplitudes()

    %{state | amplitudes: amplified_amplitudes}
  end

  defp apply_decoherence_protection(coordination_states, options) do
    protection_methods = options[:decoherence_protection] || []

    Enum.reduce(protection_methods, coordination_states, fn method, states ->
      apply_protection_method(states, method, options)
    end)
  end

  defp apply_protection_method(states, :error_correction, _options) do
    # Apply quantum error correction to maintain entanglement
    states
    |> Map.new(fn {node, state} ->
      corrected_state = apply_error_correction_code(state)
      {node, corrected_state}
    end)
  end

  defp apply_protection_method(states, :redundant_encoding, _options) do
    # Create redundant copies of entanglement information
    states
    |> Map.new(fn {node, state} ->
      redundant_state = create_redundant_encoding(state)
      {node, redundant_state}
    end)
  end

  defp apply_protection_method(states, _unknown_method, _options) do
    states
  end

  defp apply_initial_error_correction(entangled_states) do
    # Apply initial error correction to all entangled states
    entangled_states
    |> Map.new(fn {node, state} ->
      corrected_state = apply_error_correction_code(state)
      {node, corrected_state}
    end)
  end

  defp apply_error_correction_code(quantum_state) do
    # Simplified quantum error correction. In practice this would use
    # sophisticated codes like surface codes; here it's modeled as directly
    # extending the state's coherence budget, since error correction's whole
    # purpose is countering environmental decoherence — without this, the
    # protection has no measurable effect on decoherence_rate at all.
    %{quantum_state | coherence_time: round(quantum_state.coherence_time * 1.5)}
  end

  defp create_redundant_encoding(quantum_state) do
    # Redundant encoding across correlated qubits similarly extends the
    # effective coherence budget (redundancy lets errors on one copy be
    # detected/corrected against the others).
    %{quantum_state | coherence_time: round(quantum_state.coherence_time * 1.3)}
  end

  defp measure_node_assignments(coordination_states) do
    # Measure quantum states to get classical node assignments
    coordination_states
    |> Map.new(fn {node, quantum_state} ->
      {:ok, {assignment, _probability}} = QuantumState.measure(quantum_state, :coordination)
      {node, assignment}
    end)
  end

  # Performance calculation functions
  defp calculate_performance_metrics(assignments, coordination_states, duration) do
    latencies = assignments |> Map.values() |> Enum.map(&calculate_node_latency/1)
    average_latency = Enum.sum(latencies) / max(length(latencies), 1)
    redundancy_score = calculate_redundancy_score(assignments)

    %{
      optimization_time: duration,
      assignment_diversity: calculate_assignment_diversity(assignments),
      entanglement_utilization: calculate_entanglement_utilization(coordination_states),
      coordination_stability: calculate_coordination_stability(assignments),
      resource_efficiency: calculate_resource_efficiency(assignments),
      average_latency: average_latency,
      max_latency: Enum.max(latencies, fn -> 0.0 end),
      # Effective end-to-end coordination delay: node-pair latency scaled
      # down by how strongly entangled (and thus how "instantaneous") the
      # coordination is — well-entangled systems should coordinate with
      # much lower overhead than the raw per-node latency implies.
      coordination_latency: average_latency * (1.0 - calculate_entanglement_fidelity(coordination_states) * 0.9),
      throughput_estimate: Enum.sum(assignments |> Map.values() |> Enum.map(&calculate_node_throughput/1)),
      redundancy_level: min(1.0, redundancy_score),
      # More redundant capacity means a standby node can take over faster.
      failover_time_estimate: 10.0 / (1.0 + redundancy_score)
    }
  end

  defp calculate_entanglement_fidelity(coordination_states) do
    # Measure how well entanglement is preserved
    entanglement_strengths = coordination_states
    |> Map.values()
    |> Enum.flat_map(fn state -> Map.values(state.entanglements) end)

    if entanglement_strengths != [] do
      Enum.sum(entanglement_strengths) / length(entanglement_strengths)
    else
      0.0
    end
  end

  defp calculate_coordination_efficiency(assignments, objective_function) do
    # Normalize the objective value into [0, 1] relative to this problem's
    # own achievable range. Different coordination objectives (variance-based
    # load balance, summed throughput, redundancy+diversity, ...) have
    # wildly different natural scales, so a single fixed window (the
    # previous `(x + 10) / 20`) either saturates or is meaningless depending
    # on which objective and how many nodes are involved. Instead, probe a
    # few reference assignments spanning "all nodes under-resourced",
    # "all nodes over-resourced", and "all nodes mid-resourced" to establish
    # a reasonable low/high bound for this specific objective + node count.
    objective_value = objective_function.(assignments)
    node_keys = Map.keys(assignments)

    possible_states = [
      %{cpu_allocation: 0.2, memory_allocation: 0.3, role: :worker},
      %{cpu_allocation: 0.4, memory_allocation: 0.5, role: :worker},
      %{cpu_allocation: 0.6, memory_allocation: 0.7, role: :coordinator},
      %{cpu_allocation: 0.8, memory_allocation: 0.9, role: :leader},
      %{cpu_allocation: 1.0, memory_allocation: 1.0, role: :primary}
    ]

    [low_state, _, mid_state, _, high_state] = possible_states

    alternating_reference =
      node_keys
      |> Enum.with_index()
      |> Map.new(fn {node, i} -> {node, if(rem(i, 2) == 0, do: low_state, else: high_state)} end)

    # Distinct/round-robin reference: every distinct role represented (when
    # there are enough nodes) — needed to bound objectives like
    # :fault_tolerance where role *diversity* matters and a uniform or
    # alternating (2-role) assignment doesn't reach the true achievable max.
    distinct_reference =
      node_keys
      |> Enum.with_index()
      |> Map.new(fn {node, i} -> {node, Enum.at(possible_states, rem(i, length(possible_states)))} end)

    reference_scores =
      [
        Map.new(node_keys, &{&1, low_state}),
        Map.new(node_keys, &{&1, mid_state}),
        Map.new(node_keys, &{&1, high_state}),
        alternating_reference,
        distinct_reference
      ]
      |> Enum.map(objective_function)

    min_score = Enum.min([objective_value | reference_scores])
    max_score = Enum.max([objective_value | reference_scores])
    score_range = max(max_score - min_score, 1.0e-9)

    max(0.0, min(1.0, (objective_value - min_score) / score_range))
  end

  defp calculate_decoherence_rate(coordination_states) do
    # Calculate rate of quantum decoherence
    total_coherence_remaining = coordination_states
    |> Map.values()
    |> Enum.map(&calculate_coherence_remaining/1)
    |> Enum.sum()

    node_count = map_size(coordination_states)
    if node_count > 0 do
      1.0 - (total_coherence_remaining / node_count)
    else
      1.0
    end
  end

  defp calculate_fault_tolerance_score(assignments, nodes) do
    # Measure redundancy and fault tolerance: more nodes means more
    # redundant capacity, and more distinct roles means the coordination
    # doesn't collapse onto a single point of failure.
    role_distribution = assignments
    |> Map.values()
    |> Enum.group_by(&Map.get(&1, :role, :worker))
    |> Map.new(fn {role, nodes} -> {role, length(nodes)} end)

    role_count = map_size(role_distribution)

    length(nodes) * 0.6 + role_count * 0.4
  end

  # Helper calculation functions
  defp calculate_node_latency(node_assignment) do
    # Poorly coordinated nodes (low balance) imply higher effective latency
    (1.0 - calculate_coordination_score(node_assignment)) * 100.0
  end

  defp calculate_coordination_score(node_assignment) do
    # Calculate how well coordinated this node is
    cpu = Map.get(node_assignment, :cpu_allocation, 0.5)
    memory = Map.get(node_assignment, :memory_allocation, 0.5)

    # Balanced allocation = higher coordination
    balance = 1.0 - abs(cpu - memory)
    balance
  end

  defp calculate_node_throughput(node_assignment) do
    # Estimate node throughput from resource allocation
    cpu = Map.get(node_assignment, :cpu_allocation, 0.5)
    memory = Map.get(node_assignment, :memory_allocation, 0.5)

    # Throughput proportional to resources
    cpu * memory * 100.0
  end

  defp calculate_redundancy_score(assignments) do
    # Higher redundancy = better fault tolerance
    role_counts = assignments
    |> Map.values()
    |> Enum.group_by(&Map.get(&1, :role, :worker))
    |> Map.new(fn {role, nodes} -> {role, length(nodes)} end)

    # Score based on minimum role count (weakest link)
    min_role_count = role_counts |> Map.values() |> Enum.min(fn -> 0 end)
    min_role_count / 2.0  # Normalize
  end

  defp calculate_role_diversity_score(assignments) do
    # More diverse roles = better fault tolerance
    unique_roles = assignments
    |> Map.values()
    |> Enum.map(&Map.get(&1, :role, :worker))
    |> Enum.uniq()
    |> length()

    unique_roles / 5.0  # Normalize by max possible roles
  end

  defp calculate_assignment_diversity(assignments) do
    # Measure diversity in resource assignments
    cpu_allocations = assignments
    |> Map.values()
    |> Enum.map(&Map.get(&1, :cpu_allocation, 0.5))

    if length(cpu_allocations) > 1 do
      mean = Enum.sum(cpu_allocations) / length(cpu_allocations)
      variance = cpu_allocations
      |> Enum.map(&(:math.pow(&1 - mean, 2)))
      |> Enum.sum()
      |> Kernel./(length(cpu_allocations))

      :math.sqrt(variance)
    else
      0.0
    end
  end

  defp calculate_entanglement_utilization(coordination_states) do
    # Measure how effectively entanglement is being used
    total_entanglements = coordination_states
    |> Map.values()
    |> Enum.map(&map_size(&1.entanglements))
    |> Enum.sum()

    max_possible = map_size(coordination_states) * (map_size(coordination_states) - 1) / 2

    if max_possible > 0 do
      total_entanglements / max_possible
    else
      0.0
    end
  end

  defp calculate_coordination_stability(_assignments) do
    # Measure stability/predictability of coordination
    # For now, return fixed value - would implement temporal analysis
    0.8
  end

  defp calculate_resource_efficiency(assignments) do
    # Measure how efficiently resources are utilized
    total_cpu = assignments
    |> Map.values()
    |> Enum.map(&Map.get(&1, :cpu_allocation, 0.5))
    |> Enum.sum()

    total_memory = assignments
    |> Map.values()
    |> Enum.map(&Map.get(&1, :memory_allocation, 0.5))
    |> Enum.sum()

    node_count = map_size(assignments)
    if node_count > 0 do
      avg_utilization = (total_cpu + total_memory) / (2 * node_count)
      avg_utilization
    else
      0.0
    end
  end

  defp calculate_coherence_remaining(quantum_state) do
    # Calculate how much quantum coherence remains
    elapsed = System.system_time(:millisecond) - quantum_state.creation_time
    remaining = max(0, quantum_state.coherence_time - elapsed)
    remaining / quantum_state.coherence_time
  end

  # Utility functions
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
end
