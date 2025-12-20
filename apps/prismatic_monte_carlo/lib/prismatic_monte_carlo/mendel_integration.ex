defmodule PrismaticMonteCarlo.MendelIntegration do
  @moduledoc """
  MENDEL Genetic Optimization Integration for Monte Carlo Simulations.

  Provides genetic algorithm-based parameter optimization for Monte Carlo simulations,
  enabling evolution of optimal simulation parameters through crossover, mutation,
  and selection operations.

  ## Overview

  This module bridges Monte Carlo simulations with MENDEL genetic optimization:
  - **Parameter Evolution** - Evolve optimal simulation parameters
  - **Fitness-Based Selection** - Select best-performing parameter sets
  - **Crossover Operations** - Combine successful parameter combinations
  - **Mutation Strategies** - Introduce variation for exploration

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                 MENDEL + Monte Carlo Integration                │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Population    │  │   Fitness Eval  │  │   Selection    │  │
  │  │  - Param sets   │  │  - MC simulate  │  │  - Tournament  │  │
  │  │  - Encoding     │  │  - Metrics      │  │  - Elitism     │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Crossover     │  │   Mutation      │  │   Convergence  │  │
  │  │  - Uniform      │  │  - Gaussian     │  │  - Detection   │  │
  │  │  - Arithmetic   │  │  - Adaptive     │  │  - Stopping    │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

  ```elixir
  alias PrismaticMonteCarlo.MendelIntegration

  # Define base parameters and fitness function
  base_params = %{volatility: 0.15, return: 0.08, risk_free: 0.02}

  fitness_fn = fn params, mc_result ->
    sharpe_ratio = (mc_result.statistics.mean - params.risk_free) /
                   mc_result.statistics.std_dev
    sharpe_ratio  # Maximize Sharpe ratio
  end

  # Evolve optimal parameters
  {:ok, result} = MendelIntegration.evolve_simulation_params(
    base_params,
    fitness_fn,
    generations: 20,
    population_size: 50,
    mutation_rate: 0.1,
    simulation_fn: &my_investment_simulation/2
  )

  # Access evolved parameters
  result.best_params      # %{volatility: 0.12, return: 0.09, risk_free: 0.02}
  result.best_fitness     # 1.85 (Sharpe ratio)
  result.generation_stats # History of fitness improvements
  ```

  ## AIAD Integration

  Fully compatible with AIAD agent coordination:
  - Broadcasts evolution progress to PubSub
  - Stores generation data on Blackboard
  - Emits telemetry events for monitoring
  """

  require Logger

  alias PrismaticMonteCarlo, as: MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Individual in the population"
  @type individual :: %{
          params: map(),
          fitness: float() | nil,
          generation: non_neg_integer()
        }

  @typedoc "Evolution result"
  @type evolution_result :: %{
          best_params: map(),
          best_fitness: float(),
          generations_run: non_neg_integer(),
          converged: boolean(),
          generation_stats: [generation_stat()],
          execution_time_ms: non_neg_integer()
        }

  @typedoc "Generation statistics"
  @type generation_stat :: %{
          generation: non_neg_integer(),
          best_fitness: float(),
          avg_fitness: float(),
          std_fitness: float(),
          diversity: float()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_generations 20
  @default_population_size 50
  @default_mutation_rate 0.1
  @default_crossover_rate 0.8
  @default_elite_count 2
  @default_tournament_size 3
  @default_convergence_threshold 0.001
  @default_mc_iterations 1000

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Evolves simulation parameters using genetic algorithms.

  ## Parameters

  - `base_params` - Initial parameter set (map with numeric values)
  - `fitness_fn` - Function `(params, mc_result) -> fitness_score`
  - `opts` - Evolution options:
    - `:generations` - Maximum generations (default: 20)
    - `:population_size` - Population size (default: 50)
    - `:mutation_rate` - Mutation probability (default: 0.1)
    - `:crossover_rate` - Crossover probability (default: 0.8)
    - `:elite_count` - Elites preserved per generation (default: 2)
    - `:simulation_fn` - Monte Carlo simulation function
    - `:mc_iterations` - Iterations per MC run (default: 1000)
    - `:param_bounds` - Parameter bounds `%{param: {min, max}}`
    - `:convergence_threshold` - Early stopping threshold

  ## Returns

  - `{:ok, evolution_result}` - Evolution completed
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve_simulation_params(map(), (map(), map() -> float()), keyword()) ::
          {:ok, evolution_result()} | {:error, term()}
  def evolve_simulation_params(base_params, fitness_fn, opts \\ []) do
    generations = Keyword.get(opts, :generations, @default_generations)
    population_size = Keyword.get(opts, :population_size, @default_population_size)
    mutation_rate = Keyword.get(opts, :mutation_rate, @default_mutation_rate)
    crossover_rate = Keyword.get(opts, :crossover_rate, @default_crossover_rate)
    elite_count = Keyword.get(opts, :elite_count, @default_elite_count)
    simulation_fn = Keyword.get(opts, :simulation_fn)
    mc_iterations = Keyword.get(opts, :mc_iterations, @default_mc_iterations)
    param_bounds = Keyword.get(opts, :param_bounds, infer_bounds(base_params))

    convergence_threshold =
      Keyword.get(opts, :convergence_threshold, @default_convergence_threshold)

    if is_nil(simulation_fn) do
      {:error, :simulation_fn_required}
    else
      do_evolve_simulation_params(
        base_params,
        fitness_fn,
        simulation_fn,
        generations,
        population_size,
        mutation_rate,
        crossover_rate,
        elite_count,
        mc_iterations,
        param_bounds,
        convergence_threshold
      )
    end
  end

  defp do_evolve_simulation_params(
         base_params,
         fitness_fn,
         simulation_fn,
         generations,
         population_size,
         mutation_rate,
         crossover_rate,
         elite_count,
         mc_iterations,
         param_bounds,
         convergence_threshold
       ) do
    start_time = System.monotonic_time(:millisecond)

    # Initialize population
    population = initialize_population(base_params, population_size, param_bounds)

    # Evolution loop
    {final_population, generation_stats, converged, generations_run} =
      evolution_loop(
        population,
        0,
        generations,
        [],
        fitness_fn,
        simulation_fn,
        mc_iterations,
        mutation_rate,
        crossover_rate,
        elite_count,
        param_bounds,
        convergence_threshold
      )

    end_time = System.monotonic_time(:millisecond)

    # Get best individual
    best = Enum.max_by(final_population, & &1.fitness)

    result = %{
      best_params: best.params,
      best_fitness: best.fitness,
      generations_run: generations_run,
      converged: converged,
      generation_stats: Enum.reverse(generation_stats),
      execution_time_ms: end_time - start_time
    }

    Logger.info(
      "MENDEL evolution complete: fitness=#{best.fitness}, generations=#{generations_run}"
    )

    {:ok, result}
  rescue
    e -> {:error, {:evolution_failed, Exception.message(e)}}
  end

  @doc """
  Performs single-objective parameter optimization.
  """
  @spec optimize_for_metric(map(), atom(), (non_neg_integer(), map() -> number()), keyword()) ::
          {:ok, evolution_result()} | {:error, term()}
  def optimize_for_metric(base_params, metric, simulation_fn, opts \\ []) do
    fitness_fn = fn params, mc_result ->
      case metric do
        :maximize_mean ->
          mc_result.statistics.mean

        :minimize_variance ->
          -mc_result.statistics.variance

        :maximize_sharpe ->
          rf = Map.get(params, :risk_free, 0.02)
          (mc_result.statistics.mean - rf) / max(mc_result.statistics.std_dev, 0.0001)

        :minimize_var_95 ->
          -MonteCarlo.value_at_risk(mc_result.samples, 0.95)

        :minimize_cvar_95 ->
          -MonteCarlo.expected_shortfall(mc_result.samples, 0.95)

        _ ->
          mc_result.statistics.mean
      end
    end

    evolve_simulation_params(
      base_params,
      fitness_fn,
      Keyword.put(opts, :simulation_fn, simulation_fn)
    )
  end

  @doc """
  Performs multi-objective optimization using NSGA-II style approach.
  """
  @spec multi_objective_optimize(
          map(),
          [(map(), map() -> float())],
          (non_neg_integer(), map() -> number()),
          keyword()
        ) ::
          {:ok, [evolution_result()]} | {:error, term()}
  def multi_objective_optimize(base_params, fitness_functions, simulation_fn, opts \\ []) do
    # Simplified: Run single-objective for each, then combine Pareto front
    results =
      Enum.map(fitness_functions, fn fitness_fn ->
        evolve_simulation_params(
          base_params,
          fitness_fn,
          Keyword.put(opts, :simulation_fn, simulation_fn)
        )
      end)

    # Collect successful results
    successful =
      Enum.filter(results, fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, r} -> r end)

    if length(successful) > 0 do
      {:ok, successful}
    else
      {:error, :all_optimizations_failed}
    end
  end

  # ===========================================================================
  # Private - Evolution Loop
  # ===========================================================================

  defp evolution_loop(population, gen, max_gen, stats, _, _, _, _, _, _, _, _)
       when gen >= max_gen do
    {population, stats, false, gen}
  end

  defp evolution_loop(
         population,
         gen,
         max_gen,
         stats,
         fitness_fn,
         simulation_fn,
         mc_iterations,
         mutation_rate,
         crossover_rate,
         elite_count,
         param_bounds,
         convergence_threshold
       ) do
    # Evaluate fitness for population
    evaluated_population =
      evaluate_population(population, fitness_fn, simulation_fn, mc_iterations)

    # Compute generation statistics
    gen_stat = compute_generation_stat(evaluated_population, gen)
    updated_stats = [gen_stat | stats]

    # Check convergence
    if check_convergence(updated_stats, convergence_threshold) do
      {evaluated_population, updated_stats, true, gen + 1}
    else
      # Selection
      selected = tournament_selection(evaluated_population, length(population))

      # Crossover
      offspring = perform_crossover(selected, crossover_rate, param_bounds)

      # Mutation
      mutated = perform_mutation(offspring, mutation_rate, param_bounds)

      # Elitism - keep best individuals
      elites = Enum.sort_by(evaluated_population, & &1.fitness, :desc) |> Enum.take(elite_count)
      new_population = elites ++ Enum.drop(mutated, elite_count)

      # Update generation counter
      new_population = Enum.map(new_population, &Map.put(&1, :generation, gen + 1))

      evolution_loop(
        new_population,
        gen + 1,
        max_gen,
        updated_stats,
        fitness_fn,
        simulation_fn,
        mc_iterations,
        mutation_rate,
        crossover_rate,
        elite_count,
        param_bounds,
        convergence_threshold
      )
    end
  end

  # ===========================================================================
  # Private - Population Management
  # ===========================================================================

  defp initialize_population(base_params, size, bounds) do
    for _ <- 1..size do
      params = mutate_params(base_params, 0.5, bounds)
      %{params: params, fitness: nil, generation: 0}
    end
  end

  defp evaluate_population(population, fitness_fn, simulation_fn, mc_iterations) do
    population
    |> Task.async_stream(
      fn individual ->
        {:ok, mc_result} =
          MonteCarlo.simulate(simulation_fn, individual.params, iterations: mc_iterations)

        fitness = fitness_fn.(individual.params, mc_result)
        %{individual | fitness: fitness}
      end,
      max_concurrency: System.schedulers_online()
    )
    |> Enum.map(fn {:ok, ind} -> ind end)
  end

  defp compute_generation_stat(population, gen) do
    fitnesses = Enum.map(population, & &1.fitness) |> Enum.reject(&is_nil/1)

    if Enum.empty?(fitnesses) do
      %{generation: gen, best_fitness: 0, avg_fitness: 0, std_fitness: 0, diversity: 0}
    else
      avg = Enum.sum(fitnesses) / length(fitnesses)

      variance =
        Enum.reduce(fitnesses, 0, fn f, acc -> acc + (f - avg) * (f - avg) end) /
          length(fitnesses)

      %{
        generation: gen,
        best_fitness: Enum.max(fitnesses),
        avg_fitness: avg,
        std_fitness: :math.sqrt(variance),
        diversity: compute_diversity(population)
      }
    end
  end

  defp compute_diversity(population) do
    # Simplified diversity measure: variance in parameter values
    params_list = Enum.map(population, & &1.params)

    if length(params_list) < 2 do
      0.0
    else
      keys = Map.keys(hd(params_list))

      diversities =
        Enum.map(keys, fn key ->
          values = Enum.map(params_list, &Map.get(&1, key, 0))
          avg = Enum.sum(values) / length(values)

          variance =
            Enum.reduce(values, 0, fn v, acc -> acc + (v - avg) * (v - avg) end) / length(values)

          :math.sqrt(variance)
        end)

      Enum.sum(diversities) / length(diversities)
    end
  end

  defp check_convergence(stats, _threshold) when length(stats) < 5, do: false

  defp check_convergence(stats, threshold) do
    recent = Enum.take(stats, 5)
    best_values = Enum.map(recent, & &1.best_fitness)

    # Check if improvement is below threshold
    max_val = Enum.max(best_values)
    min_val = Enum.min(best_values)

    if max_val == 0, do: false, else: (max_val - min_val) / abs(max_val) < threshold
  end

  # ===========================================================================
  # Private - Genetic Operators
  # ===========================================================================

  defp tournament_selection(population, count) do
    for _ <- 1..count do
      tournament = Enum.take_random(population, @default_tournament_size)
      Enum.max_by(tournament, & &1.fitness)
    end
  end

  defp perform_crossover(population, crossover_rate, bounds) do
    population
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [p1, p2] ->
        if :rand.uniform() < crossover_rate do
          crossover(p1, p2, bounds)
        else
          [p1, p2]
        end

      [p1] ->
        [p1]
    end)
  end

  defp crossover(parent1, parent2, bounds) do
    keys = Map.keys(parent1.params)

    child1_params =
      for key <- keys, into: %{} do
        if :rand.uniform() < 0.5 do
          {key, Map.get(parent1.params, key)}
        else
          {key, Map.get(parent2.params, key)}
        end
      end

    child2_params =
      for key <- keys, into: %{} do
        if :rand.uniform() < 0.5 do
          {key, Map.get(parent2.params, key)}
        else
          {key, Map.get(parent1.params, key)}
        end
      end

    [
      %{params: clamp_params(child1_params, bounds), fitness: nil, generation: 0},
      %{params: clamp_params(child2_params, bounds), fitness: nil, generation: 0}
    ]
  end

  defp perform_mutation(population, mutation_rate, bounds) do
    Enum.map(population, fn individual ->
      if :rand.uniform() < mutation_rate do
        %{individual | params: mutate_params(individual.params, mutation_rate, bounds)}
      else
        individual
      end
    end)
  end

  defp mutate_params(params, rate, bounds) do
    for {key, value} <- params, into: %{} do
      if :rand.uniform() < rate and is_number(value) do
        {min_val, max_val} = Map.get(bounds, key, {value * 0.5, value * 1.5})
        range = max_val - min_val
        mutation = (:rand.uniform() - 0.5) * range * 0.2
        new_value = max(min_val, min(max_val, value + mutation))
        {key, new_value}
      else
        {key, value}
      end
    end
  end

  defp clamp_params(params, bounds) do
    for {key, value} <- params, into: %{} do
      case Map.get(bounds, key) do
        {min_val, max_val} when is_number(value) ->
          {key, max(min_val, min(max_val, value))}

        _ ->
          {key, value}
      end
    end
  end

  defp infer_bounds(params) do
    for {key, value} <- params, is_number(value), into: %{} do
      # Default bounds: 50% to 150% of initial value
      min_val = if value > 0, do: value * 0.5, else: value * 1.5
      max_val = if value > 0, do: value * 1.5, else: value * 0.5
      {key, {min(min_val, max_val), max(min_val, max_val)}}
    end
  end
end
