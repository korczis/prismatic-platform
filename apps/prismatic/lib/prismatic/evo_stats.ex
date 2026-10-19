# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Evolution statistics — normal-distribution sampling is intrinsic to stats module.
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

  # Session management (ETS-backed for now)
  @sessions_table :evo_stats_sessions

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

    volume = hypervolume(final_front, objectives)

    {:ok,
     %{
       pareto_front: final_front,
       hypervolume: volume,
       generations: generations
     }}
  rescue
    e -> {:error, e}
  end

  @doc """
  Hypervolume dominated by a Pareto front, for objectives that are maximised.

  The volume of the union of the boxes spanned by each point and the origin, which is
  the reference point; objective values at or below zero, and missing objectives,
  contribute nothing, as does a point without an `:objectives` map; a front of
  negative-valued objectives (a negated error, say) therefore has volume 0.0, so
  shift such objectives to positive values first. Adding a point that another point
  dominates leaves the volume unchanged, and adding any point never decreases it.

      iex> front = [%{objectives: %{a: 2.0, b: 1.0}}, %{objectives: %{a: 1.0, b: 2.0}}]
      iex> Prismatic.EvoStats.hypervolume(front, [:a, :b])
      3.0

      iex> Prismatic.EvoStats.hypervolume([], [:a, :b])
      0.0
  """
  @spec hypervolume([map()], [atom()]) :: float()
  def hypervolume(front, objectives) when is_list(front) and is_list(objectives) do
    if front == [] or objectives == [] do
      0.0
    else
      front
      |> Enum.map(fn point -> Enum.map(objectives, &objective_value(point, &1)) end)
      |> dominated_volume()
    end
  end

  defp objective_value(%{objectives: values}, objective) when is_map(values) do
    case Map.get(values, objective) do
      value when is_number(value) and value > 0 -> value * 1.0
      _ -> 0.0
    end
  end

  # A point without an objectives map (none, nil, a list) dominates nothing.
  defp objective_value(_point, _objective), do: 0.0

  # Slices along the first objective: between two consecutive distinct levels, the
  # dominated region is the hypervolume, in the remaining objectives, of the points
  # that reach the upper level.
  defp dominated_volume([[_single] | _] = vectors) do
    vectors |> Enum.map(&hd/1) |> Enum.max()
  end

  defp dominated_volume(vectors) do
    levels = vectors |> Enum.map(&hd/1) |> Enum.uniq() |> Enum.sort(:desc)

    levels
    |> Enum.zip(tl(levels) ++ [0.0])
    |> Enum.reduce(0.0, fn {level, next_level}, acc ->
      slice = for [value | rest] <- vectors, value >= level, do: rest
      acc + (level - next_level) * dominated_volume(slice)
    end)
  end

  @doc """
  Distributed evolution across Mycelial network nodes.

  Spreads population across nodes for parallel fitness evaluation.
  """
  @spec distributed_evolve(function(), map(), [node()], keyword()) ::
          {:ok, evolution_result()} | {:error, term()}
  def distributed_evolve(simulation_fn, initial_params, nodes, opts \\ []) do
    case nodes do
      [] ->
        # Fall back to local evolution
        evolve_and_validate(simulation_fn, initial_params, opts)

      [_ | _] ->
        # Distribute population across nodes
        population_size = Keyword.get(opts, :population_size, 50)
        per_node = div(population_size, length(nodes))

        # This would integrate with Mycelial network
        # For now, just run locally
        evolve_and_validate(
          simulation_fn,
          initial_params,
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

  # =============================================================================
  # Session Management API (Used by EvoStatsController and EvoStatsLive)
  # =============================================================================

  @doc """
  Starts a new evolution session with the given configuration.

  Returns `{:ok, session_id}` on success, `{:error, reason}` on failure.
  """
  @spec start_evolution(map()) :: {:ok, String.t()} | {:error, term()}
  def start_evolution(config) do
    session_id = generate_session_id()

    session = %{
      id: session_id,
      config: config,
      status: :running,
      generation: 0,
      best_fitness: 0.0,
      avg_fitness: 0.0,
      diversity: 1.0,
      convergence: false,
      aiad_recommendations: [],
      started_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      timestamp: DateTime.utc_now()
    }

    ensure_sessions_table()
    :ets.insert(@sessions_table, {session_id, session})

    {:ok, session_id}
  rescue
    e -> {:error, e}
  end

  @doc """
  Gets the status of an evolution session.
  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_status(session_id) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        {:ok,
         %{
           state: session.status,
           generation: session.generation,
           best_fitness: session.best_fitness,
           avg_fitness: session.avg_fitness,
           diversity: session.diversity,
           convergence: session.convergence,
           aiad_recommendations: session.aiad_recommendations,
           timestamp: session.timestamp
         }}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Stops an evolution session.
  """
  @spec stop_evolution(String.t()) :: {:ok, map()} | {:error, :not_found | :already_stopped}
  def stop_evolution(session_id) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        if session.status == :stopped do
          {:error, :already_stopped}
        else
          updated_session = %{session | status: :stopped, updated_at: DateTime.utc_now()}
          :ets.insert(@sessions_table, {session_id, updated_session})

          {:ok,
           %{
             generation: updated_session.generation,
             best_fitness: updated_session.best_fitness
           }}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets the fitness landscape data for a session.
  """
  @spec get_fitness_landscape(String.t(), keyword()) :: {:ok, map()} | {:error, :not_found}
  def get_fitness_landscape(session_id, opts \\ []) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, _session}] ->
        _limit = Keyword.get(opts, :limit, 100)
        _include_history = Keyword.get(opts, :include_history, false)

        # Return fitness landscape data from cache
        pareto_front = FitnessLandscape.get_pareto_front()
        objectives = pareto_objectives(pareto_front)

        {:ok,
         %{
           points: FitnessLandscape.get_all(),
           best: %{params: %{}, fitness: 0.0},
           pareto_front: pareto_front,
           objectives: objectives,
           confidence_intervals: %{},
           # The front's real hypervolume (FitnessLandscape maximises, as does
           # hypervolume/2). This used to report the number of points on the front.
           hypervolume: hypervolume(pareto_front, objectives)
         }}

      [] ->
        {:error, :not_found}
    end
  end

  # Objective names present on a Pareto front, in a stable order.
  defp pareto_objectives(pareto_front) do
    pareto_front
    |> Enum.flat_map(fn
      %{objectives: values} when is_map(values) -> Map.keys(values)
      _point -> []
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc """
  Gets the current population for a session.
  """
  @spec get_population(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_population(session_id) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        {:ok,
         %{
           generation: session.generation,
           individuals: [],
           diversity: %{genetic: session.diversity, phenotypic: session.diversity},
           elite: []
         }}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets convergence diagnostics for a session.
  """
  @spec get_convergence_diagnostics(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_convergence_diagnostics(session_id) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        {:ok,
         %{
           session_id: session_id,
           converged: session.convergence,
           geweke_test: %{converged: false, z_score: 0.0, p_value: 1.0},
           gelman_rubin_test: %{converged: false, r_hat: 1.0, effective_size: 0},
           effective_sample_size: session.generation,
           adaptive_recommendations: %{
             mutation_rate: 0.1,
             population_size: 50,
             mc_iterations: 1000,
             diversity_injection: false
           },
           stagnation_detected: false,
           confidence_level: 0.95
         }}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Gets AIAD agent recommendations for a session.
  """
  @spec get_aiad_recommendations(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_aiad_recommendations(session_id) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        {:ok,
         %{
           agents: session.aiad_recommendations,
           summary: "No active recommendations",
           performance_metrics: %{}
         }}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Updates Bayesian genetics configuration for a session.
  """
  @spec update_bayesian_config(String.t(), map()) :: {:ok, map()} | {:error, :not_found | term()}
  def update_bayesian_config(session_id, config) do
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        updated_config = Map.merge(session.config, %{bayesian: config})
        updated_session = %{session | config: updated_config, updated_at: DateTime.utc_now()}
        :ets.insert(@sessions_table, {session_id, updated_session})

        {:ok, updated_config}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Exports evolution results for a session.
  """
  @spec export_results(String.t(), keyword()) ::
          {:ok, String.t(), String.t()} | {:error, :not_found | :unsupported_format}
  def export_results(session_id, opts \\ []) do
    format = Keyword.get(opts, :format, "json")
    ensure_sessions_table()

    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        case format do
          "json" ->
            data = Jason.encode!(session)
            {:ok, data, "application/json"}

          "csv" ->
            data =
              "session_id,generation,best_fitness,status\n#{session_id},#{session.generation},#{session.best_fitness},#{session.status}"

            {:ok, data, "text/csv"}

          _ ->
            {:error, :unsupported_format}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all evolution sessions.
  """
  @spec list_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_sessions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    status_filter = Keyword.get(opts, :status)
    ensure_sessions_table()

    sessions =
      @sessions_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, session} -> session end)
      |> Enum.filter(fn session ->
        is_nil(status_filter) or session.status == String.to_existing_atom(status_filter)
      end)
      |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
      |> Enum.drop(offset)
      |> Enum.take(limit)
      |> Enum.map(fn session ->
        %{
          id: session.id,
          objective: Map.get(session.config, :objective, :performance),
          status: session.status,
          current_generation: session.generation,
          best_fitness: session.best_fitness,
          started_at: session.started_at,
          updated_at: session.updated_at,
          converged?: session.convergence
        }
      end)

    {:ok, sessions}
  rescue
    e -> {:error, e}
  end

  @doc """
  Performs a health check on the EvoStats system.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    ensure_sessions_table()

    coordinator_healthy = Process.whereis(Coordinator) != nil
    fitness_landscape_healthy = Process.whereis(FitnessLandscape) != nil
    telemetry_healthy = Process.whereis(TelemetryBridge) != nil

    active_sessions =
      @sessions_table
      |> :ets.tab2list()
      |> Enum.count(fn {_id, session} -> session.status == :running end)

    if coordinator_healthy and fitness_landscape_healthy do
      {:ok,
       %{
         coordinator: %{status: :healthy, pid: Process.whereis(Coordinator)},
         fitness_landscape: %{status: :healthy, pid: Process.whereis(FitnessLandscape)},
         telemetry_bridge: %{status: if(telemetry_healthy, do: :healthy, else: :degraded)},
         active_sessions: active_sessions,
         system_resources: %{
           memory_mb: :erlang.memory(:total) / 1_000_000,
           process_count: :erlang.system_info(:process_count)
         }
       }}
    else
      {:error, :unhealthy}
    end
  rescue
    e -> {:error, e}
  end

  # =============================================================================
  # Private Helpers for Session Management
  # =============================================================================

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp ensure_sessions_table do
    case :ets.whereis(@sessions_table) do
      :undefined ->
        :ets.new(@sessions_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end
  rescue
    ArgumentError -> :ok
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
    sorted =
      Enum.sort_by(evaluated, fn {_params, objs} -> Map.values(objs) |> Enum.sum() end, :desc)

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
end
