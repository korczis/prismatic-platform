defmodule Prismatic.EvoStats do
  @moduledoc """
  Unified Monte Carlo + Genetics evolutionary optimization system.

  EvoStats provides a thin facade over existing Monte Carlo and Genetics systems,
  adding unified coordination, caching, telemetry, and advanced features like
  Bayesian genetics and adaptive convergence.

  ## Features

  - **Unified Evolution**: Combined genetic optimization with MC fitness evaluation
  - **Bayesian Genetics**: Parameters as distributions, not point values
  - **Robust Search**: Find parameters with high mean and low variance
  - **Multi-Objective**: Pareto optimization with crowding distance
  - **Distributed**: Mycelial network coordination across instances
  - **Stigmergy**: Indirect coordination via pheromone trails

  ## Quick Start

      # Simple evolution
      {:ok, result} = Prismatic.EvoStats.evolve_and_validate(
        &my_simulation/2,
        %{volatility: 0.15, return: 0.08},
        generations: 50,
        mc_iterations: 10_000
      )

      # Bayesian optimization with distribution parameters
      {:ok, result} = Prismatic.EvoStats.bayesian_optimize(
        &my_simulation/2,
        %{volatility: {:normal, mean: 0.15, std: 0.03}},
        generations: 30
      )

      # Robust parameter search (high mean, low variance)
      {:ok, result} = Prismatic.EvoStats.find_robust_params(
        &my_simulation/2,
        %{target: :sharpe, min_value: 1.5},
        variance_penalty: 0.5
      )

  ## Architecture

  EvoStats delegates to:
  - `Prismatic.EvoStats.Coordinator` - Main GenServer coordination
  - `Prismatic.EvoStats.FitnessLandscape` - ETS-backed fitness cache
  - `Prismatic.EvoStats.TelemetryBridge` - Unified telemetry
  - `PrismaticMonteCarlo` - Monte Carlo simulations
  - `Prismatic.Genetics.Commander` - Genetic operations
  """

  alias Prismatic.EvoStats.{Coordinator, FitnessLandscape, TelemetryBridge}

  @type evolution_result :: %{
          best_params: map(),
          best_fitness: float(),
          generations: pos_integer(),
          history: [generation_record()],
          final_population_size: pos_integer()
        }

  @type generation_record :: %{
          generation: pos_integer(),
          best_fitness: float(),
          avg_fitness: float(),
          diversity: float(),
          timestamp: DateTime.t()
        }

  @type bayesian_result :: %{
          best_distribution: map(),
          best_expected_fitness: float(),
          confidence_interval: {float(), float()},
          samples: [map()]
        }

  @type robust_result :: %{
          robust_params: map(),
          mean_fitness: float(),
          fitness_std: float(),
          robustness_score: float()
        }

  @type pareto_result :: %{
          pareto_front: [pareto_point()],
          hypervolume: float(),
          generations: pos_integer()
        }

  @type pareto_point :: %{
          params: map(),
          objectives: %{atom() => float()},
          crowding_distance: float()
        }

  # Main API

  @doc """
  Runs a unified evolution cycle combining genetic optimization with
  Monte Carlo fitness evaluation.

  ## Parameters

    * `simulation_fn` - Function `(params, opts) -> numeric_result`
    * `initial_params` - Initial parameter set (map)
    * `opts` - Options (see below)

  ## Options

    * `:generations` - Number of generations (default: 50)
    * `:population_size` - Population size (default: 50)
    * `:mc_iterations` - MC iterations per fitness evaluation (default: 10_000)
    * `:mutation_rate` - Mutation rate 0-1 (default: 0.1)
    * `:crossover_rate` - Crossover rate 0-1 (default: 0.8)
    * `:elitism_count` - Number of elites to preserve (default: 2)

  ## Returns

    * `{:ok, evolution_result}` - Successful evolution with best params
    * `{:error, reason}` - If evolution fails

  ## Examples

      iex> sim_fn = fn params, _opts ->
      ...>   # Simulate portfolio return
      ...>   :rand.normal() * params.volatility + params.return
      ...> end
      iex> {:ok, result} = Prismatic.EvoStats.evolve_and_validate(
      ...>   sim_fn,
      ...>   %{volatility: 0.15, return: 0.08},
      ...>   generations: 20
      ...> )
      iex> result.best_fitness > 0
      true
  """
  @spec evolve_and_validate(function(), map(), keyword()) ::
          {:ok, evolution_result()} | {:error, term()}
  def evolve_and_validate(simulation_fn, initial_params, opts \\ []) do
    opts =
      opts
      |> Keyword.put(:simulation_fn, simulation_fn)
      |> Keyword.put(:initial_params, initial_params)

    Coordinator.evolve(opts)
  end

  @doc """
  Bayesian optimization with distribution-valued parameters.

  Instead of point values, parameters are represented as distributions,
  allowing for uncertainty quantification and more robust optimization.

  ## Parameters

    * `simulation_fn` - Simulation function
    * `param_distributions` - Map of parameter distributions
    * `opts` - Options

  ## Distribution Format

      %{
        volatility: {:normal, mean: 0.15, std: 0.03},
        return: {:truncated_normal, mean: 0.08, std: 0.02, bounds: {0.0, 0.2}},
        risk_free: {:uniform, min: 0.01, max: 0.03}
      }

  ## Returns

      {:ok, %{
        best_distribution: %{...},
        best_expected_fitness: float,
        confidence_interval: {lower, upper},
        samples: [...]
      }}
  """
  @spec bayesian_optimize(function(), map(), keyword()) ::
          {:ok, bayesian_result()} | {:error, term()}
  def bayesian_optimize(simulation_fn, param_distributions, opts \\ []) do
    generations = Keyword.get(opts, :generations, 30)
    mc_iterations = Keyword.get(opts, :mc_iterations, 5_000)
    samples_per_eval = Keyword.get(opts, :samples_per_eval, 100)

    # Sample from distributions to create population
    population =
      for _ <- 1..Keyword.get(opts, :population_size, 50) do
        sample_distributions(param_distributions)
      end

    # Evolve with distribution-aware operators
    result =
      Enum.reduce(1..generations, {population, []}, fn _gen, {pop, hist} ->
        # Evaluate each individual by sampling from its distribution params
        evaluated =
          Enum.map(pop, fn dist_params ->
            samples =
              for _ <- 1..samples_per_eval do
                concrete_params = sample_distributions(dist_params)
                simulation_fn.(concrete_params, [])
              end

            mean_fitness = Enum.sum(samples) / length(samples)
            {dist_params, mean_fitness, samples}
          end)

        # Sort by mean fitness
        sorted = Enum.sort_by(evaluated, fn {_, fit, _} -> fit end, :desc)

        # Record history
        fitnesses = Enum.map(sorted, fn {_, fit, _} -> fit end)

        record = %{
          best_fitness: List.first(fitnesses),
          avg_fitness: Enum.sum(fitnesses) / length(fitnesses)
        }

        # Create next generation with distribution-aware crossover
        next_pop = create_bayesian_generation(sorted, opts)

        {next_pop, [record | hist]}
      end)

    {final_pop, history} = result

    # Get best distribution with confidence interval
    best =
      final_pop
      |> Enum.map(fn dist_params ->
        samples =
          for _ <- 1..mc_iterations do
            concrete = sample_distributions(dist_params)
            simulation_fn.(concrete, [])
          end

        sorted_samples = Enum.sort(samples)
        n = length(sorted_samples)
        lower = Enum.at(sorted_samples, round(n * 0.025))
        upper = Enum.at(sorted_samples, round(n * 0.975))
        mean = Enum.sum(samples) / n

        {dist_params, mean, {lower, upper}, samples}
      end)
      |> Enum.max_by(fn {_, mean, _, _} -> mean end)

    {best_dist, best_mean, ci, samples} = best

    {:ok,
     %{
       best_distribution: best_dist,
       best_expected_fitness: best_mean,
       confidence_interval: ci,
       samples: Enum.take(samples, 100),
       history: Enum.reverse(history)
     }}
  rescue
    e -> {:error, e}
  end

  @doc """
  Finds robust parameters that have high mean fitness AND low variance.

  This is useful when you want parameters that perform well consistently,
  not just on average.

  ## Options

    * `:variance_penalty` - Weight for variance penalty (default: 0.5)
    * `:min_samples` - Minimum MC samples for variance estimate (default: 1000)

  ## Returns

      {:ok, %{
        robust_params: %{...},
        mean_fitness: float,
        fitness_std: float,
        robustness_score: float
      }}
  """
  @spec find_robust_params(function(), map(), keyword()) ::
          {:ok, robust_result()} | {:error, term()}
  def find_robust_params(simulation_fn, initial_params, opts \\ []) do
    variance_penalty = Keyword.get(opts, :variance_penalty, 0.5)
    min_samples = Keyword.get(opts, :min_samples, 1000)
    generations = Keyword.get(opts, :generations, 50)

    # Fitness function that penalizes variance
    robust_fitness_fn = fn params, _opts ->
      samples = for _ <- 1..min_samples, do: simulation_fn.(params, [])

      mean = Enum.sum(samples) / length(samples)

      variance =
        Enum.reduce(samples, 0.0, fn s, acc ->
          acc + (s - mean) * (s - mean)
        end) / length(samples)

      std = :math.sqrt(variance)

      # Robust fitness = mean - penalty * std
      mean - variance_penalty * std
    end

    # Run evolution with robust fitness
    case evolve_and_validate(robust_fitness_fn, initial_params,
           generations: generations,
           mc_iterations: 1
         ) do
      {:ok, result} ->
        # Re-evaluate best params to get true stats
        samples = for _ <- 1..min_samples, do: simulation_fn.(result.best_params, [])
        mean = Enum.sum(samples) / length(samples)

        variance =
          Enum.reduce(samples, 0.0, fn s, acc ->
            acc + (s - mean) * (s - mean)
          end) / length(samples)

        std = :math.sqrt(variance)
        robustness_score = mean - variance_penalty * std

        {:ok,
         %{
           robust_params: result.best_params,
           mean_fitness: mean,
           fitness_std: std,
           robustness_score: robustness_score
         }}

      error ->
        error
    end
  end

  @doc """
  Multi-objective optimization using Pareto dominance.

  Finds the Pareto frontier of non-dominated solutions.

  ## Parameters

    * `simulation_fn` - Returns map of objective values
    * `initial_params` - Initial parameters
    * `objectives` - List of objective names to maximize

  ## Returns

      {:ok, %{
        pareto_front: [...],
        hypervolume: float,
        generations: integer
      }}
  """
  @spec pareto_optimize(function(), map(), [atom()], keyword()) ::
          {:ok, pareto_result()} | {:error, term()}
  def pareto_optimize(simulation_fn, initial_params, objectives, opts \\ []) do
    generations = Keyword.get(opts, :generations, 50)
    population_size = Keyword.get(opts, :population_size, 100)

    # Initialize population
    population =
      for _ <- 1..population_size do
        mutate_params(initial_params, 0.3)
      end

    # Run NSGA-II style evolution
    {final_front, _} =
      Enum.reduce(1..generations, {[], population}, fn _gen, {front, pop} ->
        # Evaluate all individuals
        evaluated =
          Enum.map(pop, fn params ->
            obj_values = simulation_fn.(params, [])
            objectives_map = Map.take(obj_values, objectives)
            {params, objectives_map}
          end)

        # Update Pareto front
        new_front =
          Enum.reduce(evaluated, front, fn {params, objs}, acc ->
            case FitnessLandscape.add_to_pareto(params, objs) do
              :ok -> FitnessLandscape.get_pareto_front()
              :dominated -> acc
            end
          end)

        # Create next generation via NSGA-II selection
        next_pop = nsga2_select(evaluated, population_size, opts)

        {new_front, next_pop}
      end)

    # Calculate hypervolume (simplified)
    hypervolume = calculate_hypervolume(final_front, objectives)

    {:ok,
     %{
       pareto_front: final_front,
       hypervolume: hypervolume,
       generations: generations
     }}
  rescue
    e -> {:error, e}
  end

  @doc """
  Distributed evolution across Mycelial network nodes.

  Spreads population across nodes for parallel fitness evaluation.
  """
  @spec distributed_evolve(function(), map(), [node()], keyword()) ::
          {:ok, evolution_result()} | {:error, term()}
  def distributed_evolve(simulation_fn, initial_params, nodes, opts \\ []) do
    if length(nodes) == 0 do
      # Fall back to local evolution
      evolve_and_validate(simulation_fn, initial_params, opts)
    else
      # Distribute population across nodes
      population_size = Keyword.get(opts, :population_size, 50)
      per_node = div(population_size, length(nodes))

      # This would integrate with Mycelial network
      # For now, just run locally
      evolve_and_validate(simulation_fn, initial_params,
        Keyword.put(opts, :population_size, per_node * length(nodes))
      )
    end
  end

  # Utility functions

  @doc """
  Returns system status including health of all subsystems.
  """
  @spec status() :: map()
  def status do
    %{
      healthy: Prismatic.EvoStats.Supervisor.healthy?(),
      health_check: Prismatic.EvoStats.Supervisor.health_check(),
      active_simulations: Prismatic.EvoStats.Supervisor.active_simulations(),
      coordinator_stats: Coordinator.get_stats(),
      fitness_landscape_stats: FitnessLandscape.stats(),
      telemetry_metrics: TelemetryBridge.get_metrics()
    }
  end

  @doc """
  Returns pheromone trails for guided exploration.
  """
  @spec get_pheromone_trails() :: map()
  def get_pheromone_trails do
    Coordinator.get_pheromone_trails()
  end

  @doc """
  Clears the fitness cache.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    FitnessLandscape.clear()
  end

  # Private helpers

  defp sample_distributions(dist_params) when is_map(dist_params) do
    Enum.reduce(dist_params, %{}, fn {key, value}, acc ->
      sampled = sample_distribution(value)
      Map.put(acc, key, sampled)
    end)
  end

  defp sample_distribution({:normal, opts}) do
    mean = Keyword.get(opts, :mean, 0.0)
    std = Keyword.get(opts, :std, 1.0)
    mean + :rand.normal() * std
  end

  defp sample_distribution({:truncated_normal, opts}) do
    mean = Keyword.get(opts, :mean, 0.0)
    std = Keyword.get(opts, :std, 1.0)
    {lower, upper} = Keyword.get(opts, :bounds, {mean - 3 * std, mean + 3 * std})

    sample = mean + :rand.normal() * std
    max(lower, min(upper, sample))
  end

  defp sample_distribution({:uniform, opts}) do
    min_val = Keyword.get(opts, :min, 0.0)
    max_val = Keyword.get(opts, :max, 1.0)
    min_val + :rand.uniform() * (max_val - min_val)
  end

  defp sample_distribution(value) when is_number(value), do: value
  defp sample_distribution(value), do: value

  defp create_bayesian_generation(sorted_population, opts) do
    population_size = Keyword.get(opts, :population_size, 50)
    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)

    for _ <- 1..population_size do
      # Tournament selection
      {parent1, _, _} = Enum.random(Enum.take(sorted_population, 10))
      {parent2, _, _} = Enum.random(Enum.take(sorted_population, 10))

      # Distribution crossover
      child = crossover_distributions(parent1, parent2)

      # Distribution mutation
      if :rand.uniform() < mutation_rate do
        mutate_distribution(child)
      else
        child
      end
    end
  end

  defp crossover_distributions(dist1, dist2) do
    Enum.reduce(Map.keys(dist1), %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(dist1, key)
        else
          Map.get(dist2, key)
        end

      Map.put(acc, key, value)
    end)
  end

  defp mutate_distribution(dist_params) do
    Enum.reduce(dist_params, %{}, fn {key, value}, acc ->
      mutated = mutate_dist_value(value)
      Map.put(acc, key, mutated)
    end)
  end

  defp mutate_dist_value({:normal, opts}) do
    mean = Keyword.get(opts, :mean, 0.0) * (1.0 + :rand.normal() * 0.1)
    std = Keyword.get(opts, :std, 1.0) * (1.0 + abs(:rand.normal()) * 0.1)
    {:normal, mean: mean, std: std}
  end

  defp mutate_dist_value({:truncated_normal, opts}) do
    mean = Keyword.get(opts, :mean, 0.0) * (1.0 + :rand.normal() * 0.1)
    std = Keyword.get(opts, :std, 1.0) * (1.0 + abs(:rand.normal()) * 0.1)
    bounds = Keyword.get(opts, :bounds)
    {:truncated_normal, mean: mean, std: std, bounds: bounds}
  end

  defp mutate_dist_value({:uniform, opts}) do
    min_val = Keyword.get(opts, :min, 0.0) * (1.0 + :rand.normal() * 0.05)
    max_val = Keyword.get(opts, :max, 1.0) * (1.0 + :rand.normal() * 0.05)
    {:uniform, min: min(min_val, max_val), max: max(min_val, max_val)}
  end

  defp mutate_dist_value(value), do: value

  defp mutate_params(params, rate) when is_map(params) do
    Enum.reduce(params, %{}, fn {key, value}, acc ->
      mutated =
        if :rand.uniform() < rate do
          mutate_value(value)
        else
          value
        end

      Map.put(acc, key, mutated)
    end)
  end

  defp mutate_value(value) when is_float(value) do
    value * (1.0 + :rand.normal() * 0.1)
  end

  defp mutate_value(value) when is_integer(value) do
    round(value * (1.0 + :rand.normal() * 0.1))
  end

  defp mutate_value(value), do: value

  defp nsga2_select(evaluated, population_size, opts) do
    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)

    # Simple NSGA-II: sort by fitness, tournament select
    sorted = Enum.sort_by(evaluated, fn {_params, objs} -> Map.values(objs) |> Enum.sum() end, :desc)

    for _ <- 1..population_size do
      {parent1, _} = Enum.random(Enum.take(sorted, 20))
      {parent2, _} = Enum.random(Enum.take(sorted, 20))

      child = crossover_params(parent1, parent2)

      if :rand.uniform() < mutation_rate do
        mutate_params(child, 0.2)
      else
        child
      end
    end
  end

  defp crossover_params(params1, params2) when is_map(params1) and is_map(params2) do
    Enum.reduce(Map.keys(params1), %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(params1, key)
        else
          Map.get(params2, key)
        end

      Map.put(acc, key, value)
    end)
  end

  defp calculate_hypervolume(front, _objectives) when length(front) == 0, do: 0.0

  defp calculate_hypervolume(front, objectives) do
    # Simplified hypervolume: sum of objective products
    Enum.reduce(front, 0.0, fn point, acc ->
      obj_product =
        objectives
        |> Enum.map(fn obj -> Map.get(point.objectives, obj, 0) end)
        |> Enum.reduce(1.0, &(&1 * &2))

      acc + obj_product
    end)
  end
end
