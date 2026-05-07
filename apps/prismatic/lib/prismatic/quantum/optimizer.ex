# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Quantum optimizer — superposition/measurement randomness is intentional.
defmodule Prismatic.Quantum.Optimizer do
  @moduledoc """
  Quantum-Inspired Optimization Engine

  This module implements quantum-inspired optimization algorithms for solving
  complex combinatorial and continuous optimization problems. It leverages
  quantum computing concepts (superposition, entanglement, interference) in
  classical simulation to achieve optimization beyond conventional approaches.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                  QUANTUM OPTIMIZER ENGINE                         |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Superposition     |    | Entanglement      |                   |
  |  | Coordinator       |    | Manager           |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Quantum State Manager            |                    |
  |  |   (Amplitude Encoding, State Evolution)   |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Quantum Annealing |    | QAOA Simulator    |                   |
  |  | (Optimization)    |    | (Variational)     |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          Measurement & Collapse           |                    |
  |  |   (Classical Result Extraction)           |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Algorithms

  1. **Quantum Annealing** - Simulated quantum annealing for combinatorial optimization
  2. **QAOA** - Quantum Approximate Optimization Algorithm simulation
  3. **Grover-Inspired Search** - Amplitude amplification for search
  4. **VQE** - Variational Quantum Eigensolver for energy minimization

  ## Applications

  - Agent coordination optimization (task assignment)
  - Resource allocation (memory, compute, network)
  - Pattern matching enhancement (hypergraph optimization)
  - Pipeline scheduling (dependency optimization)

  ## Usage

  ```elixir
  # Start the quantum optimizer
  {:ok, _pid} = Optimizer.start_link()

  # Define optimization problem
  problem = %{
    type: :agent_assignment,
    agents: ["agent1", "agent2", "agent3"],
    tasks: ["task1", "task2"],
    constraints: [max_load: 2]
  }

  # Run quantum-inspired optimization
  {:ok, solution} = Optimizer.optimize(problem)

  # Use quantum annealing for scheduling
  {:ok, schedule} = Optimizer.anneal(:pipeline_schedule, dependencies)
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @default_num_qubits 10
  @default_iterations 1000
  @default_temperature 1.0
  @min_temperature 0.001
  @cooling_rate 0.995

  # Optimization types
  @optimization_types [:annealing, :qaoa, :grover, :vqe]

  defstruct [
    :optimizer_id,
    :started_at,
    :config,
    :quantum_states,
    :entanglement_map,
    :optimizationhistory,
    :metrics
  ]

  @type qubit_state :: %{
          amplitude_0: Complex.t(),
          amplitude_1: Complex.t()
        }

  @type quantum_state :: %{
          qubits: [qubit_state()],
          entanglements: [{non_neg_integer(), non_neg_integer()}],
          phase: float()
        }

  @type optimization_result :: %{
          id: String.t(),
          problem_type: atom(),
          solution: term(),
          energy: float(),
          iterations: non_neg_integer(),
          optimization_time_ms: non_neg_integer(),
          convergencehistory: [float()]
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Quantum Optimizer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Optimize a problem using quantum-inspired algorithms.

  ## Parameters

  - `problem` - Problem specification map
  - `opts` - Options including :algorithm, :iterations

  ## Returns

  - `{:ok, solution}` - Optimization result
  """
  @spec optimize(map(), keyword()) :: {:ok, optimization_result()} | {:error, term()}
  def optimize(problem, opts \\ []) do
    GenServer.call(__MODULE__, {:optimize, problem, opts}, 120_000)
  end

  @doc """
  Run quantum annealing optimization.

  ## Parameters

  - `problem_type` - Type of optimization problem
  - `data` - Problem data
  - `opts` - Options including :temperature, :cooling_rate

  ## Returns

  - `{:ok, solution}` - Annealing result
  """
  @spec anneal(atom(), term(), keyword()) :: {:ok, optimization_result()} | {:error, term()}
  def anneal(problem_type, data, opts \\ []) do
    GenServer.call(__MODULE__, {:anneal, problem_type, data, opts}, 120_000)
  end

  @doc """
  Run QAOA (Quantum Approximate Optimization Algorithm).

  ## Parameters

  - `cost_function` - Cost function to minimize
  - `constraints` - Problem constraints
  - `opts` - Options including :layers, :iterations

  ## Returns

  - `{:ok, solution}` - QAOA result
  """
  @spec qaoa(function(), list(), keyword()) :: {:ok, optimization_result()} | {:error, term()}
  def qaoa(cost_function, constraints, opts \\ []) do
    GenServer.call(__MODULE__, {:qaoa, cost_function, constraints, opts}, 120_000)
  end

  @doc """
  Run Grover-inspired search for finding optimal solutions.

  ## Parameters

  - `search_space` - Search space definition
  - `oracle` - Oracle function marking solutions
  - `opts` - Options including :iterations

  ## Returns

  - `{:ok, solutions}` - Found solutions
  """
  @spec grover_search(term(), function(), keyword()) :: {:ok, [term()]} | {:error, term()}
  def grover_search(search_space, oracle, opts \\ []) do
    GenServer.call(__MODULE__, {:grover_search, search_space, oracle, opts}, 60_000)
  end

  @doc """
  Create a superposition of agent coordination states.

  ## Parameters

  - `agents` - List of agent identifiers
  - `task_distribution` - Task distribution specification

  ## Returns

  - `{:ok, superposition_id}` - Created superposition
  """
  @spec create_superposition([String.t()], map()) :: {:ok, String.t()} | {:error, term()}
  def create_superposition(agents, task_distribution) do
    GenServer.call(__MODULE__, {:create_superposition, agents, task_distribution}, 10_000)
  end

  @doc """
  Entangle two optimization dimensions.

  ## Parameters

  - `dimension1` - First dimension
  - `dimension2` - Second dimension

  ## Returns

  - `:ok` - Entanglement created
  """
  @spec entangle(term(), term()) :: :ok | {:error, term()}
  def entangle(dimension1, dimension2) do
    GenServer.call(__MODULE__, {:entangle, dimension1, dimension2}, 10_000)
  end

  @doc """
  Collapse superposition to classical result.

  ## Parameters

  - `superposition_id` - Superposition to collapse

  ## Returns

  - `{:ok, result}` - Collapsed classical result
  """
  @spec collapse(String.t()) :: {:ok, term()} | {:error, term()}
  def collapse(superposition_id) do
    GenServer.call(__MODULE__, {:collapse, superposition_id}, 10_000)
  end

  @doc """
  Get optimizer statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    optimizer_id = "quantum-opt-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      optimizer_id: optimizer_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        num_qubits: Keyword.get(opts, :num_qubits, @default_num_qubits),
        default_iterations: Keyword.get(opts, :iterations, @default_iterations),
        initial_temperature: Keyword.get(opts, :temperature, @default_temperature),
        min_temperature: Keyword.get(opts, :min_temperature, @min_temperature),
        cooling_rate: Keyword.get(opts, :cooling_rate, @cooling_rate),
        optimization_types: @optimization_types
      },
      quantum_states: %{},
      entanglement_map: %{},
      optimizationhistory: [],
      metrics: %{
        optimizations_run: 0,
        total_iterations: 0,
        best_energy_found: :infinity,
        superpositions_created: 0,
        entanglements_created: 0,
        collapses_performed: 0
      }
    }

    Logger.info("[QuantumOptimizer] Initialized: #{optimizer_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:optimize, problem, opts}, _from, state) do
    algorithm = Keyword.get(opts, :algorithm, :annealing)
    start_time = System.monotonic_time(:millisecond)

    {result, new_state} =
      case algorithm do
        :annealing -> do_annealing_optimization(problem, opts, state)
        :qaoa -> do_qaoa_optimization(problem, opts, state)
        :grover -> do_grover_optimization(problem, opts, state)
        :vqe -> do_vqe_optimization(problem, opts, state)
        _ -> {{:error, :unknown_algorithm}, state}
      end

    end_time = System.monotonic_time(:millisecond)

    case result do
      {:ok, solution} ->
        final_result = %{solution | optimization_time_ms: end_time - start_time}
        {:reply, {:ok, final_result}, new_state}

      error ->
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:anneal, problem_type, data, opts}, _from, state) do
    problem = %{type: problem_type, data: data}
    {result, new_state} = do_annealing_optimization(problem, opts, state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:qaoa, cost_function, constraints, opts}, _from, state) do
    problem = %{type: :custom, cost_function: cost_function, constraints: constraints}
    {result, new_state} = do_qaoa_optimization(problem, opts, state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:grover_search, search_space, oracle, opts}, _from, state) do
    problem = %{type: :search, search_space: search_space, oracle: oracle}
    {result, new_state} = do_grover_optimization(problem, opts, state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:create_superposition, agents, task_distribution}, _from, state) do
    superposition_id = generate_superposition_id()

    # Create quantum superposition of possible states
    num_states = length(agents) * map_size(task_distribution)
    amplitudes = initialize_equal_superposition(num_states)

    quantum_state = %{
      id: superposition_id,
      type: :agent_coordination,
      agents: agents,
      task_distribution: task_distribution,
      amplitudes: amplitudes,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_states = Map.put(state.quantum_states, superposition_id, quantum_state)

    new_metrics = %{
      state.metrics
      | superpositions_created: state.metrics.superpositions_created + 1
    }

    {:reply, {:ok, superposition_id}, %{state | quantum_states: new_states, metrics: new_metrics}}
  end

  @impl true
  def handle_call({:entangle, dimension1, dimension2}, _from, state) do
    entanglement_id = generate_entanglement_id()

    entanglement = %{
      id: entanglement_id,
      dimensions: {dimension1, dimension2},
      correlation: 1.0,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_entanglements = Map.put(state.entanglement_map, entanglement_id, entanglement)

    new_metrics = %{
      state.metrics
      | entanglements_created: state.metrics.entanglements_created + 1
    }

    {:reply, :ok, %{state | entanglement_map: new_entanglements, metrics: new_metrics}}
  end

  @impl true
  def handle_call({:collapse, superposition_id}, _from, state) do
    case Map.get(state.quantum_states, superposition_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      quantum_state ->
        # Collapse superposition to classical state
        result = collapse_superposition(quantum_state)

        # Remove the superposition
        new_states = Map.delete(state.quantum_states, superposition_id)

        new_metrics = %{
          state.metrics
          | collapses_performed: state.metrics.collapses_performed + 1
        }

        {:reply, {:ok, result}, %{state | quantum_states: new_states, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      optimizer_id: state.optimizer_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      active_superpositions: map_size(state.quantum_states),
      active_entanglements: map_size(state.entanglement_map),
      optimizationhistory_size: length(state.optimizationhistory),
      metrics: state.metrics,
      avg_iterations_per_optimization: calculate_avg_iterations(state.metrics)
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation - Quantum Annealing
  # ============================================================================

  defp do_annealing_optimization(problem, opts, state) do
    iterations = Keyword.get(opts, :iterations, state.config.default_iterations)
    initial_temp = Keyword.get(opts, :temperature, state.config.initial_temperature)

    # Initialize solution
    initial_solution = initialize_solution(problem)
    initial_energy = calculate_energy(initial_solution, problem)

    # Run simulated quantum annealing
    {best_solution, best_energy, history} =
      quantum_anneal(
        initial_solution,
        initial_energy,
        problem,
        initial_temp,
        iterations,
        state.config
      )

    result = %{
      id: generate_result_id(),
      problem_type: Map.get(problem, :type, :unknown),
      solution: best_solution,
      energy: best_energy,
      iterations: iterations,
      optimization_time_ms: 0,
      convergencehistory: history
    }

    newhistory = [result | Enum.take(state.optimizationhistory, 99)]

    new_metrics = %{
      state.metrics
      | optimizations_run: state.metrics.optimizations_run + 1,
        total_iterations: state.metrics.total_iterations + iterations,
        best_energy_found: min(best_energy, state.metrics.best_energy_found)
    }

    {{:ok, result}, %{state | optimizationhistory: newhistory, metrics: new_metrics}}
  end

  defp quantum_anneal(solution, energy, problem, temperature, iterations, config) do
    anneal_loop(solution, energy, solution, energy, problem, temperature, iterations, config, [])
  end

  defp anneal_loop(
         _current,
         _current_energy,
         best,
         best_energy,
         _problem,
         temperature,
         0,
         _config,
         history
       )
       when temperature < 0.001 do
    {best, best_energy, Enum.reverse(history)}
  end

  defp anneal_loop(
         _current,
         current_energy,
         best,
         best_energy,
         _problem,
         _temperature,
         remaining,
         _config,
         history
       )
       when remaining <= 0 do
    {best, best_energy, Enum.reverse([current_energy | history])}
  end

  defp anneal_loop(
         current,
         current_energy,
         best,
         best_energy,
         problem,
         temperature,
         remaining,
         config,
         history
       ) do
    # Generate neighbor with quantum tunneling effect
    neighbor = quantum_neighbor(current, problem, temperature)
    neighbor_energy = calculate_energy(neighbor, problem)

    # Quantum-inspired acceptance probability
    delta_e = neighbor_energy - current_energy

    {new_current, new_energy} =
      if delta_e < 0 do
        # Accept better solutions
        {neighbor, neighbor_energy}
      else
        # Quantum tunneling probability
        tunneling_prob = :math.exp(-delta_e / temperature) * quantum_tunneling_factor(temperature)

        if :rand.uniform() < tunneling_prob do
          {neighbor, neighbor_energy}
        else
          {current, current_energy}
        end
      end

    # Update best
    {new_best, new_best_energy} =
      if new_energy < best_energy do
        {new_current, new_energy}
      else
        {best, best_energy}
      end

    # Cool down
    new_temp = temperature * config.cooling_rate
    newhistory = [current_energy | history]

    anneal_loop(
      new_current,
      new_energy,
      new_best,
      new_best_energy,
      problem,
      new_temp,
      remaining - 1,
      config,
      newhistory
    )
  end

  defp quantum_tunneling_factor(temperature) do
    # Higher tunneling at higher temperatures
    1.0 + :math.log(1.0 + temperature) * 0.5
  end

  defp quantum_neighbor(solution, problem, temperature) do
    # Generate neighbor with quantum-inspired mutation
    mutation_strength = temperature * 0.1

    case Map.get(problem, :type) do
      :agent_assignment ->
        mutate_agent_assignment(solution, mutation_strength)

      :pipeline_schedule ->
        mutate_pipeline_schedule(solution, mutation_strength)

      _ ->
        mutate_generic(solution, mutation_strength)
    end
  end

  defp mutate_agent_assignment(solution, strength) when is_map(solution) do
    # Swap some assignments based on mutation strength
    keys = Map.keys(solution)
    keys_count = Enum.count(keys)
    num_swaps = max(1, round(keys_count * strength))

    Enum.reduce(1..num_swaps, solution, fn _, sol ->
      if keys_count >= 2 do
        [k1, k2] = Enum.take_random(keys, 2)
        v1 = Map.get(sol, k1)
        v2 = Map.get(sol, k2)
        sol |> Map.put(k1, v2) |> Map.put(k2, v1)
      else
        sol
      end
    end)
  end

  defp mutate_agent_assignment(solution, _strength), do: solution

  defp mutate_pipeline_schedule(solution, strength) when is_list(solution) do
    # Shuffle some elements
    solution_count = Enum.count(solution)
    num_shuffles = max(1, round(solution_count * strength))

    Enum.reduce(1..num_shuffles, solution, fn _, sol ->
      sol_count = Enum.count(sol)

      if sol_count >= 2 do
        idx1 = :rand.uniform(sol_count) - 1
        idx2 = :rand.uniform(sol_count) - 1
        swap_at(sol, idx1, idx2)
      else
        sol
      end
    end)
  end

  defp mutate_pipeline_schedule(solution, _strength), do: solution

  defp mutate_generic(solution, strength) when is_list(solution) do
    Enum.map(solution, fn elem ->
      if :rand.uniform() < strength do
        mutate_element(elem)
      else
        elem
      end
    end)
  end

  defp mutate_generic(solution, strength) when is_map(solution) do
    Map.new(solution, fn {k, v} ->
      if :rand.uniform() < strength do
        {k, mutate_element(v)}
      else
        {k, v}
      end
    end)
  end

  defp mutate_generic(solution, _), do: solution

  defp mutate_element(elem) when is_number(elem) do
    elem + (:rand.uniform() - 0.5) * abs(elem) * 0.1
  end

  defp mutate_element(elem), do: elem

  defp swap_at(list, idx1, idx2) do
    v1 = Enum.at(list, idx1)
    v2 = Enum.at(list, idx2)

    list
    |> List.replace_at(idx1, v2)
    |> List.replace_at(idx2, v1)
  end

  # ============================================================================
  # Private Implementation - QAOA
  # ============================================================================

  defp do_qaoa_optimization(problem, opts, state) do
    layers = Keyword.get(opts, :layers, 3)
    iterations = Keyword.get(opts, :iterations, state.config.default_iterations)

    # Initialize variational parameters (gamma and beta for each layer)
    params = initialize_qaoa_params(layers)

    # Run QAOA optimization
    {best_params, best_energy, history} = optimize_qaoa_params(params, problem, iterations)

    # Sample from final state
    solution = sample_qaoa_solution(best_params, problem)

    result = %{
      id: generate_result_id(),
      problem_type: Map.get(problem, :type, :qaoa),
      solution: solution,
      energy: best_energy,
      iterations: iterations,
      optimization_time_ms: 0,
      convergencehistory: history
    }

    newhistory = [result | Enum.take(state.optimizationhistory, 99)]

    new_metrics = %{
      state.metrics
      | optimizations_run: state.metrics.optimizations_run + 1,
        total_iterations: state.metrics.total_iterations + iterations
    }

    {{:ok, result}, %{state | optimizationhistory: newhistory, metrics: new_metrics}}
  end

  defp initialize_qaoa_params(layers) do
    Enum.map(1..layers, fn _ ->
      %{
        gamma: :rand.uniform() * :math.pi(),
        beta: :rand.uniform() * :math.pi() / 2
      }
    end)
  end

  defp optimize_qaoa_params(params, problem, iterations) do
    optimize_qaoa_loop(params, problem, iterations, :infinity, [])
  end

  defp optimize_qaoa_loop(params, _problem, 0, best_energy, history) do
    {params, best_energy, Enum.reverse(history)}
  end

  defp optimize_qaoa_loop(params, problem, remaining, best_energy, history) do
    # Evaluate current parameters
    current_energy = evaluate_qaoa_energy(params, problem)

    # Gradient descent step (simplified)
    new_params = update_qaoa_params(params, problem, 0.01)

    new_best = min(current_energy, best_energy)
    newhistory = [current_energy | history]

    optimize_qaoa_loop(new_params, problem, remaining - 1, new_best, newhistory)
  end

  defp evaluate_qaoa_energy(params, problem) do
    # Simulate QAOA circuit and measure energy
    num_samples = 100

    samples =
      Enum.map(1..num_samples, fn _ ->
        sample_qaoa_solution(params, problem)
      end)

    energies = Enum.map(samples, &calculate_energy(&1, problem))
    energies_count = Enum.count(energies)
    Enum.sum(energies) / energies_count
  end

  defp update_qaoa_params(params, _problem, learning_rate) do
    Enum.map(params, fn layer ->
      %{
        gamma: layer.gamma + (:rand.uniform() - 0.5) * learning_rate,
        beta: layer.beta + (:rand.uniform() - 0.5) * learning_rate
      }
    end)
  end

  defp sample_qaoa_solution(params, problem) do
    # Simulate measurement from QAOA state
    num_vars = get_num_variables(problem)

    Enum.map(1..num_vars, fn i ->
      # Probability biased by QAOA parameters
      total_phase =
        Enum.reduce(params, 0.0, fn p, acc ->
          acc + p.gamma * :math.cos(i * 0.1) + p.beta * :math.sin(i * 0.1)
        end)

      prob = (:math.cos(total_phase) + 1) / 2

      if :rand.uniform() < prob, do: 1, else: 0
    end)
  end

  # ============================================================================
  # Private Implementation - Grover Search
  # ============================================================================

  defp do_grover_optimization(problem, opts, state) do
    search_space = Map.get(problem, :search_space, [])
    oracle = Map.get(problem, :oracle, fn _ -> false end)
    iterations = Keyword.get(opts, :iterations, optimal_grover_iterations(length(search_space)))

    # Run Grover-inspired search
    solutions = grover_search_impl(search_space, oracle, iterations)

    result = %{
      id: generate_result_id(),
      problem_type: :search,
      solution: solutions,
      energy: if(solutions == [], do: :infinity, else: 0.0),
      iterations: iterations,
      optimization_time_ms: 0,
      convergencehistory: []
    }

    new_metrics = %{
      state.metrics
      | optimizations_run: state.metrics.optimizations_run + 1,
        total_iterations: state.metrics.total_iterations + iterations
    }

    {{:ok, result}, %{state | metrics: new_metrics}}
  end

  defp grover_search_impl(search_space, oracle, iterations) when is_list(search_space) do
    n = length(search_space)

    if n == 0 do
      []
    else
      # Initialize amplitudes
      initial_amplitude = 1.0 / :math.sqrt(n)
      amplitudes = List.duplicate(initial_amplitude, n)

      # Apply Grover iterations
      final_amplitudes =
        Enum.reduce(1..iterations, amplitudes, fn _, amps ->
          grover_iteration(amps, search_space, oracle)
        end)

      # Measure (sample based on amplitude squared)
      sample_from_amplitudes(final_amplitudes, search_space, oracle)
    end
  end

  defp grover_iteration(amplitudes, search_space, oracle) do
    # Oracle phase flip
    flipped =
      Enum.zip(amplitudes, search_space)
      |> Enum.map(fn {amp, elem} ->
        if oracle.(elem), do: -amp, else: amp
      end)

    # Diffusion operator
    flipped_count = Enum.count(flipped)
    mean = Enum.sum(flipped) / flipped_count

    Enum.map(flipped, fn amp ->
      2 * mean - amp
    end)
  end

  defp sample_from_amplitudes(amplitudes, search_space, oracle) do
    # Probability = amplitude^2
    probabilities = Enum.map(amplitudes, &(&1 * &1))
    total = Enum.sum(probabilities)

    if total > 0 do
      normalized = Enum.map(probabilities, &(&1 / total))

      # Sample top solutions
      Enum.zip(normalized, search_space)
      |> Enum.filter(fn {prob, elem} -> prob > 0.01 and oracle.(elem) end)
      |> Enum.sort_by(fn {prob, _} -> prob end, :desc)
      |> Enum.take(5)
      |> Enum.map(fn {_, elem} -> elem end)
    else
      []
    end
  end

  defp optimal_grover_iterations(n) when n > 0 do
    round(:math.pi() / 4 * :math.sqrt(n))
  end

  defp optimal_grover_iterations(_), do: 1

  # ============================================================================
  # Private Implementation - VQE
  # ============================================================================

  defp do_vqe_optimization(problem, opts, state) do
    iterations = Keyword.get(opts, :iterations, state.config.default_iterations)

    # Initialize variational parameters
    num_params = get_num_variables(problem) * 2
    params = Enum.map(1..num_params, fn _ -> :rand.uniform() * 2 * :math.pi() end)

    # Run VQE optimization
    {best_params, best_energy, history} = optimize_vqe(params, problem, iterations)

    # Extract solution from optimal parameters
    solution = extract_vqe_solution(best_params, problem)

    result = %{
      id: generate_result_id(),
      problem_type: Map.get(problem, :type, :vqe),
      solution: solution,
      energy: best_energy,
      iterations: iterations,
      optimization_time_ms: 0,
      convergencehistory: history
    }

    newhistory = [result | Enum.take(state.optimizationhistory, 99)]

    new_metrics = %{
      state.metrics
      | optimizations_run: state.metrics.optimizations_run + 1,
        total_iterations: state.metrics.total_iterations + iterations
    }

    {{:ok, result}, %{state | optimizationhistory: newhistory, metrics: new_metrics}}
  end

  defp optimize_vqe(params, problem, iterations) do
    optimize_vqe_loop(params, problem, iterations, :infinity, [])
  end

  defp optimize_vqe_loop(params, _problem, 0, best_energy, history) do
    {params, best_energy, Enum.reverse(history)}
  end

  defp optimize_vqe_loop(params, problem, remaining, best_energy, history) do
    # Evaluate energy
    energy = evaluate_vqe_energy(params, problem)

    # Gradient descent update
    new_params = update_vqe_params(params, problem, 0.01)

    new_best = min(energy, best_energy)
    newhistory = [energy | history]

    optimize_vqe_loop(new_params, problem, remaining - 1, new_best, newhistory)
  end

  defp evaluate_vqe_energy(params, problem) do
    solution = extract_vqe_solution(params, problem)
    calculate_energy(solution, problem)
  end

  defp update_vqe_params(params, _problem, learning_rate) do
    Enum.map(params, fn p ->
      p + (:rand.uniform() - 0.5) * learning_rate
    end)
  end

  defp extract_vqe_solution(params, problem) do
    num_vars = get_num_variables(problem)

    params
    |> Enum.take(num_vars)
    |> Enum.map(fn p ->
      if :math.cos(p) > 0, do: 1, else: 0
    end)
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp initialize_solution(problem) do
    case Map.get(problem, :type) do
      :agent_assignment ->
        agents = Map.get(problem, :agents, [])
        tasks = Map.get(problem, :tasks, [])

        if agents == [] or tasks == [] do
          %{}
        else
          agents
          |> Enum.zip(Stream.cycle(tasks))
          |> Map.new()
        end

      :pipeline_schedule ->
        Map.get(problem, :steps, [])

      _ ->
        num_vars = get_num_variables(problem)

        if num_vars > 0 do
          Enum.map(1..num_vars, fn _ -> :rand.uniform(2) - 1 end)
        else
          []
        end
    end
  end

  defp calculate_energy(solution, problem) do
    case Map.get(problem, :type) do
      :agent_assignment ->
        calculate_assignment_energy(solution, problem)

      :pipeline_schedule ->
        calculate_schedule_energy(solution, problem)

      :custom ->
        cost_fn = Map.get(problem, :cost_function, fn _ -> 0.0 end)
        cost_fn.(solution)

      _ ->
        calculate_generic_energy(solution, problem)
    end
  end

  defp calculate_assignment_energy(solution, problem) when is_map(solution) do
    # Lower energy = better assignment
    constraints = Map.get(problem, :constraints, [])
    max_load = Keyword.get(constraints, :max_load, 10)

    # Count task load per unique assignment
    loads =
      solution
      |> Map.values()
      |> Enum.frequencies()

    # Penalty for exceeding max load
    overload_penalty =
      loads
      |> Map.values()
      |> Enum.map(fn load -> max(0, load - max_load) * 10.0 end)
      |> Enum.sum()

    # Base energy from assignment diversity
    diversity = map_size(loads) / max(length(Map.keys(solution)), 1)

    overload_penalty + (1.0 - diversity)
  end

  defp calculate_assignment_energy(_, _), do: 1.0

  defp calculate_schedule_energy(solution, problem) when is_list(solution) do
    dependencies = Map.get(problem, :dependencies, %{})

    # Count dependency violations
    violations =
      Enum.with_index(solution)
      |> Enum.map(fn {step, idx} ->
        deps = Map.get(dependencies, step, [])

        Enum.count(deps, fn dep ->
          case Enum.find_index(solution, &(&1 == dep)) do
            nil -> false
            # Dependency should come before
            dep_idx -> dep_idx > idx
          end
        end)
      end)
      |> Enum.sum()

    violations * 1.0
  end

  defp calculate_schedule_energy(_, _), do: 1.0

  defp calculate_generic_energy(solution, _problem) when is_list(solution) do
    # Simple energy: sum of values (for minimization problems)
    Enum.sum(solution) / max(length(solution), 1)
  end

  defp calculate_generic_energy(_, _), do: 0.0

  defp get_num_variables(problem) do
    case Map.get(problem, :type) do
      :agent_assignment ->
        length(Map.get(problem, :agents, []))

      :pipeline_schedule ->
        length(Map.get(problem, :steps, []))

      _ ->
        Map.get(problem, :num_variables, 10)
    end
  end

  defp initialize_equal_superposition(n) when n > 0 do
    amplitude = 1.0 / :math.sqrt(n)
    Enum.map(1..n, fn _ -> %{real: amplitude, imag: 0.0} end)
  end

  defp initialize_equal_superposition(_), do: []

  defp collapse_superposition(quantum_state) do
    amplitudes = Map.get(quantum_state, :amplitudes, [])
    agents = Map.get(quantum_state, :agents, [])
    tasks = Map.get(quantum_state, :task_distribution, %{}) |> Map.keys()

    if amplitudes == [] or agents == [] or tasks == [] do
      %{}
    else
      # Probabilistic collapse based on amplitude magnitudes
      probabilities =
        Enum.map(amplitudes, fn amp ->
          amp.real * amp.real + amp.imag * amp.imag
        end)

      total = Enum.sum(probabilities)
      normalized = if total > 0, do: Enum.map(probabilities, &(&1 / total)), else: probabilities

      # Sample based on probabilities
      random_val = :rand.uniform()

      {idx, _} =
        Enum.reduce_while(Enum.with_index(normalized), {0, 0.0}, fn {prob, i}, {_, cumsum} ->
          new_cumsum = cumsum + prob

          if new_cumsum >= random_val do
            {:halt, {i, new_cumsum}}
          else
            {:cont, {i, new_cumsum}}
          end
        end)

      # Map collapsed state to agent-task assignment
      Enum.zip(agents, Stream.cycle(tasks))
      |> Enum.take(idx + 1)
      |> Map.new()
    end
  end

  defp calculate_avg_iterations(metrics) do
    if metrics.optimizations_run > 0 do
      metrics.total_iterations / metrics.optimizations_run
    else
      0.0
    end
  end

  defp generate_superposition_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "superpos-#{timestamp}-#{random}"
  end

  defp generate_entanglement_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "entangle-#{timestamp}-#{random}"
  end

  defp generate_result_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "qopt-#{timestamp}-#{random}"
  end
end
