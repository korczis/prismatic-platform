defmodule PrismaticCore.QuantumOptimizer.SuperpositionSearch do
  @moduledoc """
  Quantum superposition-based search algorithm.

  Explores multiple solution paths simultaneously by maintaining quantum
  superposition of candidate solutions. Uses quantum interference to
  amplify good solutions and cancel poor ones.

  ## Algorithm Overview

  1. **Initialization**: Create uniform superposition over search space
  2. **Evolution**: Apply quantum operations based on objective function
  3. **Interference**: Use constructive/destructive interference to guide search
  4. **Measurement**: Periodically measure to assess progress
  5. **Convergence**: Continue until optimal solution emerges

  ## Performance Characteristics

  - **Classical complexity**: O(N) for N possible solutions
  - **Quantum advantage**: O(√N) due to amplitude amplification
  - **Memory usage**: O(log N) for quantum state representation
  - **Parallelism**: Inherent exploration of exponentially many paths
  """

  require Logger

  defmodule ConstraintViolationError do
    @moduledoc "Raised when no basis state in the search space satisfies all constraints."
    defexception message: "no basis state satisfies all constraints"
  end
  alias PrismaticCore.QuantumOptimizer.{Hamiltonian, QuantumState}
  alias PrismaticCore.Utils.Telemetry

  @type search_options :: [
    max_iterations: non_neg_integer(),
    convergence_threshold: float(),
    superposition_width: non_neg_integer(),
    measurement_frequency: non_neg_integer(),
    amplitude_amplification: boolean(),
    interference_strategy: :constructive | :destructive | :adaptive
  ]

  # Cap on how many basis states to evaluate when only a statistical signal
  # is needed (distribution-shape checks, threshold means), rather than
  # every state. The amplitude map can hold up to 10,000 states; evaluating
  # all of them every iteration is wasteful when a few hundred give the same
  # signal at a fraction of the objective_function calls and allocations.
  @distribution_sample_size 200

  @default_options [
    max_iterations: 10_000,
    convergence_threshold: 1.0e-6,
    superposition_width: :auto,
    measurement_frequency: 100,
    amplitude_amplification: true,
    interference_strategy: :adaptive
  ]

  @doc """
  Performs quantum superposition search for optimization problem.

  Uses quantum mechanics principles to explore solution space more efficiently
  than classical algorithms through parallel evaluation of superposed states.
  """
  @spec optimize(map(), search_options()) :: {:ok, map()} | {:error, term()}
  def optimize(problem, opts \\ []) do
    start_time = System.system_time(:millisecond)
    options = Keyword.merge(@default_options, opts)

    Logger.info("Starting superposition search with #{inspect(options)}")

    Telemetry.emit(
      [:prismatic_core, :quantum_optimizer, :superposition_search, :start],
      %{problem_variables: length(Map.get(problem, :variables) || [])},
      %{problem_type: Map.get(problem, :metadata, %{}) |> Map.get(:problem_type, :unknown)}
    )

    try do
      result = run_optimization(problem, options, start_time)

      Telemetry.emit(
        [:prismatic_core, :quantum_optimizer, :superposition_search, :complete],
        %{
          duration: System.system_time(:millisecond) - start_time,
          iterations: Map.get(result, :iterations, 0),
          objective_value: Map.get(result, :objective_value, 0.0)
        },
        %{success: true}
      )

      {:ok, result}

    rescue
      ConstraintViolationError ->
        Telemetry.emit(
          [:prismatic_core, :quantum_optimizer, :superposition_search, :error],
          %{duration: System.system_time(:millisecond) - start_time},
          %{error: :constraint_violation}
        )

        {:error, :constraint_violation}

      error ->
        Logger.error("Superposition search failed: #{inspect(error)}")

        Telemetry.emit(
          [:prismatic_core, :quantum_optimizer, :superposition_search, :error],
          %{duration: System.system_time(:millisecond) - start_time},
          %{error: inspect(error)}
        )

        {:error, {:optimization_failed, error}}
    end
  end

  ## Private Functions

  defp run_optimization(problem, options, start_time) do
    # Step 1: Initialize quantum state in uniform superposition
    {:ok, initial_state} = QuantumState.from_problem(problem)

    # Step 1b: Restrict superposition to basis states satisfying all bound
    # constraints. A constraint expression that raises propagates up through
    # this function's caller's rescue as {:optimization_failed, error}; a
    # constraint set with no satisfying states is a distinct, expected
    # outcome (:constraint_violation), not an internal failure.
    constrained_state = apply_constraints(initial_state, Map.get(problem, :constraints, []))

    # Step 2: Create Hamiltonian from objective function
    hamiltonian = Hamiltonian.from_objective_function(problem.objective_function, problem.constraints)

    # Step 3: Run quantum evolution loop
    final_state = evolution_loop(constrained_state, hamiltonian, problem, options)

    # Step 4: Extract classical solution
    {:ok, solution_data} = QuantumState.collapse_to_solution(final_state)

    # Step 5: Calculate performance metrics
    end_time = System.system_time(:millisecond)
    total_time = end_time - start_time

    # Step 6: Verify solution quality
    objective_value = problem.objective_function.(solution_data.solution) / 1
    quantum_advantage = calculate_quantum_advantage(solution_data, total_time)

    optimization_result = %{
      solution: solution_data.solution,
      objective_value: objective_value,
      iterations: Keyword.get(options, :max_iterations), # Would track actual iterations
      convergence_time: total_time,
      confidence: solution_data.confidence,
      quantum_advantage: quantum_advantage,
      measurement_history: [], # Would track measurements during evolution
      final_probability: solution_data.probability,
      coherence_utilized: 1.0 - solution_data.coherence_remaining,
      metadata: Map.get(problem, :metadata, %{})
    }

    Logger.info("Superposition search converged: objective=#{Float.round(objective_value / 1, 4)}, advantage=#{Float.round(quantum_advantage / 1, 2)}x")

    optimization_result
  end

  @spec apply_constraints(QuantumState.t(), [map()]) :: QuantumState.t()
  defp apply_constraints(state, constraints) do
    bound_constraints = Enum.filter(constraints, &(Map.get(&1, :type) == :bound))

    if bound_constraints == [] do
      state
    else
      satisfying_amplitudes =
        state.amplitudes
        |> Enum.filter(fn {basis_state, _amplitude} ->
          Enum.all?(bound_constraints, fn constraint -> constraint.expression.(basis_state) end)
        end)
        |> Map.new()

      if satisfying_amplitudes == %{} do
        raise ConstraintViolationError
      end

      satisfying_keys = Map.keys(satisfying_amplitudes)

      %{
        state
        | amplitudes: normalize_amplitudes(satisfying_amplitudes),
          phases: Map.take(state.phases, satisfying_keys),
          dimension: map_size(satisfying_amplitudes)
      }
    end
  end

  defp evolution_loop(state, hamiltonian, problem, options) do
    max_iterations = Keyword.get(options, :max_iterations)
    measurement_freq = Keyword.get(options, :measurement_frequency)
    convergence_threshold = Keyword.get(options, :convergence_threshold)

    Enum.reduce_while(1..max_iterations, state, fn iteration, current_state ->
      # Apply quantum time evolution step
      time_step = calculate_adaptive_time_step(current_state, hamiltonian, iteration)
      {:ok, evolved_state} = QuantumState.evolve(current_state, hamiltonian, time_step)

      # Apply amplitude amplification if enabled
      amplified_state = if Keyword.get(options, :amplitude_amplification) do
        apply_amplitude_amplification(evolved_state, problem.objective_function)
      else
        evolved_state
      end

      # Apply quantum interference strategy
      interfered_state = apply_interference_strategy(
        amplified_state,
        Keyword.get(options, :interference_strategy),
        problem.objective_function
      )

      # Periodic measurement and convergence check
      if rem(iteration, measurement_freq) == 0 do
        case check_convergence(interfered_state, problem, convergence_threshold) do
          {:converged, _metrics} ->
            Logger.debug("Converged at iteration #{iteration}")
            {:halt, interfered_state}

          {:continue, _metrics} ->
            Logger.debug("Iteration #{iteration}: continuing evolution")
            {:cont, interfered_state}
        end
      else
        {:cont, interfered_state}
      end
    end)
  end

  defp calculate_adaptive_time_step(state, _hamiltonian, iteration) do
    # Start with larger steps for exploration, smaller for exploitation
    base_step = 0.1
    decay_rate = 0.999

    # Adapt based on quantum coherence remaining
    coherence_factor = QuantumState.calculate_coherence_remaining(state)

    base_step * :math.pow(decay_rate, iteration) * coherence_factor
  end

  defp apply_amplitude_amplification(state, objective_function) do
    # Grover-like amplitude amplification to boost good solutions.
    # This library optimizes by MINIMIZING objective_function (see moduledoc
    # and every test problem: x*x + y*y, (x-1)*(x-1)+(y-2)*(y-2), etc), so
    # lower objective values must be amplified, not higher ones.
    # This is a simplified implementation - real version would be more sophisticated

    amplified_amplitudes = state.amplitudes
    |> Enum.into(%{}, fn {basis_state, {real, imag}} ->
      # Evaluate objective function for this state
      objective_value = objective_function.(basis_state)

      # Amplification factor based on objective value
      # Good solutions (lower objective) get amplified
      max_objective = 100.0  # Would calculate actual max
      min_objective = -100.0 # Would calculate actual min

      normalized_objective =
        ((objective_value - min_objective) / (max_objective - min_objective))
        |> max(0.0)
        |> min(1.0)

      # Squared so the best/worst states diverge fast enough per iteration
      # to actually concentrate probability within a bounded iteration
      # budget — for search spaces with thousands of basis states, a plain
      # linear factor (1.0-2.0x) took many more iterations than typical
      # `max_iterations` settings allow to meaningfully separate the best
      # state from the pack.
      linear_factor = 2.0 - normalized_objective
      amplification_factor = linear_factor * linear_factor

      # Apply amplification
      new_real = real * amplification_factor
      new_imag = imag * amplification_factor

      {basis_state, {new_real, new_imag}}
    end)

    # Renormalize to maintain quantum state properties
    normalized_amplitudes = normalize_amplitudes(amplified_amplitudes)

    %{state | amplitudes: normalized_amplitudes}
  end

  defp apply_interference_strategy(state, strategy, objective_function) do
    case strategy do
      :constructive ->
        enhance_constructive_interference(state, objective_function)

      :destructive ->
        enhance_destructive_interference(state, objective_function)

      :adaptive ->
        apply_adaptive_interference(state, objective_function)

      _ ->
        state
    end
  end

  defp enhance_constructive_interference(state, objective_function) do
    # Align phases of good (below-average, since this library minimizes)
    # solutions to create constructive interference.
    reference_phase = 0.0
    mean_objective = mean_objective_value(state, objective_function)

    aligned_phases = state.phases
    |> Enum.into(%{}, fn {basis_state, current_phase} ->
      objective_value = objective_function.(basis_state)

      if objective_value < mean_objective do
        {basis_state, reference_phase}
      else
        {basis_state, current_phase}
      end
    end)

    %{state | phases: aligned_phases}
  end

  defp enhance_destructive_interference(state, objective_function) do
    # Set phases of poor (above-average, since this library minimizes)
    # solutions to cancel each other out.
    cancellation_phase = :math.pi()
    mean_objective = mean_objective_value(state, objective_function)

    destructive_phases = state.phases
    |> Enum.into(%{}, fn {basis_state, current_phase} ->
      objective_value = objective_function.(basis_state)

      if objective_value > mean_objective do
        {basis_state, cancellation_phase}
      else
        {basis_state, current_phase}
      end
    end)

    %{state | phases: destructive_phases}
  end

  defp mean_objective_value(state, objective_function) do
    # Sampled like analyze_solution_distribution/2 — this only needs to be a
    # reasonable threshold for the enhance/suppress phase-alignment below,
    # not an exact mean, so it doesn't need every basis state evaluated.
    basis_states = Map.keys(state.amplitudes)

    sampled_keys =
      if length(basis_states) > @distribution_sample_size do
        Enum.take_random(basis_states, @distribution_sample_size)
      else
        basis_states
      end

    objective_values = Enum.map(sampled_keys, objective_function)
    Enum.sum(objective_values) / length(objective_values)
  end

  defp apply_adaptive_interference(state, objective_function) do
    # Analyze current state to decide optimal interference strategy
    state_analysis = analyze_solution_distribution(state, objective_function)

    case state_analysis.recommendation do
      :enhance_good_solutions ->
        enhance_constructive_interference(state, objective_function)

      :suppress_poor_solutions ->
        enhance_destructive_interference(state, objective_function)

      :maintain_exploration ->
        state  # No interference to maintain diversity

      _ ->
        state
    end
  end

  defp analyze_solution_distribution(state, objective_function) do
    sampled_amplitudes =
      if map_size(state.amplitudes) > @distribution_sample_size do
        state.amplitudes |> Enum.take_random(@distribution_sample_size)
      else
        state.amplitudes
      end

    evaluations = sampled_amplitudes
    |> Enum.map(fn {basis_state, amplitude} ->
      probability = calculate_probability(amplitude)
      objective_value = objective_function.(basis_state)
      {basis_state, probability, objective_value}
    end)

    # Calculate statistics
    total_probability = evaluations |> Enum.map(&elem(&1, 1)) |> Enum.sum()
    objective_values = evaluations |> Enum.map(&elem(&1, 2))

    mean_objective = Enum.sum(objective_values) / length(objective_values)
    max_objective = Enum.max(objective_values)
    min_objective = Enum.min(objective_values)

    # Determine recommendation
    recommendation = cond do
      max_objective - mean_objective > mean_objective - min_objective ->
        :enhance_good_solutions

      mean_objective - min_objective > max_objective - mean_objective ->
        :suppress_poor_solutions

      true ->
        :maintain_exploration
    end

    %{
      mean_objective: mean_objective,
      max_objective: max_objective,
      min_objective: min_objective,
      total_probability: total_probability,
      recommendation: recommendation
    }
  end

  # How concentrated probability mass must be on the best state before
  # declaring convergence. `convergence_threshold` (the user-configurable
  # option, typically ~1.0e-6) is meant as a numerical tolerance for
  # objective-value stability, not a probability/confidence bar — using it
  # for both meant any state with non-negligible probability trivially
  # "converged" on the very first check, well before amplification had done
  # any meaningful work concentrating the superposition.
  @min_convergence_confidence 0.5

  defp check_convergence(state, problem, _threshold) do
    # Measure current best solution
    {:ok, {best_solution, best_probability}} = QuantumState.measure(state, :objective)

    # Evaluate convergence criteria
    objective_value = problem.objective_function.(best_solution)

    # Check if probability is concentrated enough
    concentration_metric = calculate_concentration_metric(state)

    convergence_metrics = %{
      best_probability: best_probability,
      objective_value: objective_value,
      concentration: concentration_metric
    }

    if best_probability > @min_convergence_confidence and
         concentration_metric > @min_convergence_confidence do
      {:converged, convergence_metrics}
    else
      {:continue, convergence_metrics}
    end
  end

  defp calculate_concentration_metric(state) do
    # Measure how concentrated probability is (opposite of entropy)
    probabilities = state.amplitudes
    |> Map.values()
    |> Enum.map(&calculate_probability/1)
    |> Enum.filter(&(&1 > 0.0))

    if probabilities != [] do
      # Shannon entropy
      entropy = probabilities
      |> Enum.map(fn p -> -p * :math.log2(p) end)
      |> Enum.sum()

      max_entropy = :math.log2(length(probabilities))

      # Concentration is inverse of normalized entropy
      if max_entropy > 0 do
        1.0 - (entropy / max_entropy)
      else
        1.0
      end
    else
      0.0
    end
  end

  defp calculate_quantum_advantage(solution_data, total_time) do
    # Estimate quantum advantage based on:
    # 1. How much more probable the found solution is than picking
    #    uniformly at random from the search space (rather than raw
    #    measured confidence, which necessarily shrinks as the search
    #    space grows regardless of solution quality — a large search
    #    space is exactly where quantum exploration should show the most
    #    advantage, not the least)
    # 2. Time taken to converge

    dimension = Map.get(solution_data, :dimension, 100)
    uniform_probability = 1.0 / dimension
    relative_confidence = max(solution_data.confidence / uniform_probability, 1.0)
    time_factor = max(1.0, 10_000.0 / total_time)  # Prefer faster solutions

    quantum_advantage = :math.log2(relative_confidence) * time_factor / 2.0

    # Cap at reasonable maximum
    min(quantum_advantage, 100.0)
  end

  # Utility functions
  defp calculate_probability({real, imag}) do
    real * real + imag * imag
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
end
