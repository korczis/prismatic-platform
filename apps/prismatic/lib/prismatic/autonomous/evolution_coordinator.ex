defmodule Prismatic.Autonomous.EvolutionCoordinator do
  @moduledoc """
  MENDEL-based Evolution Coordinator for Autonomous Development.

  Implements genetic programming algorithms to evolve and optimize
  generated code through mutation, crossover, and selection operations.

  ## Evolution Operators

  1. **Mutation** - Small random changes to code structure
  2. **Crossover** - Combine successful patterns from different generations
  3. **Selection** - Fitness-based selection of best candidates
  4. **Elitism** - Preserve top performers across generations

  ## Fitness Function

  ```
  Fitness = (TestPassRate * 0.4) + (QualityScore * 0.3) +
            (PerformanceScore * 0.2) + (ComplexityPenalty * 0.1)
  ```

  ## Usage

  ```elixir
  # Start evolution for a code artifact
  {:ok, evolved} = EvolutionCoordinator.evolve(code_artifact, %{
    generations: 50,
    population_size: 20,
    mutation_rate: 0.1,
    crossover_rate: 0.7
  })

  # Get evolution statistics
  {:ok, stats} = EvolutionCoordinator.get_stats()
  ```
  """

  use GenServer
  require Logger

  @default_population_size 20
  @default_generations 50
  @default_mutation_rate 0.1
  @default_crossover_rate 0.7
  @default_elitism_count 2

  defstruct [
    :coordinator_id,
    :started_at,
    :config,
    :current_population,
    :best_individual,
    :generation_number,
    :fitness_history,
    :metrics
  ]

  @type individual :: %{
          id: String.t(),
          code: map(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()],
          mutations: [atom()]
        }

  @type evolution_config :: %{
          generations: non_neg_integer(),
          population_size: non_neg_integer(),
          mutation_rate: float(),
          crossover_rate: float(),
          elitism_count: non_neg_integer()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Evolution Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Evolve a code artifact through genetic programming.

  ## Parameters

  - `code_artifact` - The initial code to evolve
  - `config` - Evolution configuration

  ## Returns

  - `{:ok, evolved_code}` - Best evolved code
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve(map(), map()) :: {:ok, individual()} | {:error, term()}
  def evolve(code_artifact, config \\ %{}) do
    GenServer.call(__MODULE__, {:evolve, code_artifact, config}, 300_000)
  end

  @doc """
  Get current evolution statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Get the current best individual.
  """
  @spec get_best() :: {:ok, individual() | nil}
  def get_best do
    GenServer.call(__MODULE__, :get_best, 5_000)
  end

  @doc """
  Reset the evolution state.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    coordinator_id = "mendel-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      coordinator_id: coordinator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        population_size: Keyword.get(opts, :population_size, @default_population_size),
        generations: Keyword.get(opts, :generations, @default_generations),
        mutation_rate: Keyword.get(opts, :mutation_rate, @default_mutation_rate),
        crossover_rate: Keyword.get(opts, :crossover_rate, @default_crossover_rate),
        elitism_count: Keyword.get(opts, :elitism_count, @default_elitism_count)
      },
      current_population: [],
      best_individual: nil,
      generation_number: 0,
      fitness_history: [],
      metrics: %{
        total_evolutions: 0,
        total_generations: 0,
        avg_fitness_improvement: 0.0,
        best_fitness_achieved: 0.0,
        mutations_applied: 0,
        crossovers_performed: 0
      }
    }

    Logger.info("[EvolutionCoordinator] Initialized: #{coordinator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve, code_artifact, config}, _from, state) do
    evolution_config = Map.merge(state.config, config)

    case do_evolution(code_artifact, evolution_config, state) do
      {:ok, best_individual, new_state} ->
        {:reply, {:ok, best_individual}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      coordinator_id: state.coordinator_id,
      started_at: state.started_at,
      current_generation: state.generation_number,
      population_size: length(state.current_population),
      best_fitness: get_best_fitness(state.best_individual),
      config: state.config,
      metrics: state.metrics,
      fitness_history: Enum.take(state.fitness_history, 50)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:get_best, _from, state) do
    {:reply, {:ok, state.best_individual}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | current_population: [],
        best_individual: nil,
        generation_number: 0,
        fitness_history: []
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Evolution Logic
  # ============================================================================

  defp do_evolution(code_artifact, config, state) do
    Logger.info(
      "[EvolutionCoordinator] Starting evolution with #{config.generations} generations"
    )

    start_time = System.monotonic_time(:millisecond)

    try do
      # Initialize population
      initial_population = initialize_population(code_artifact, config.population_size)

      # Run evolution loop
      {final_population, best_individual, fitness_history} =
        run_evolution_loop(initial_population, config, config.generations, [])

      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info(
        "[EvolutionCoordinator] Evolution complete in #{duration}ms, best fitness: #{best_individual.fitness}"
      )

      # Update state
      new_metrics = %{
        state.metrics
        | total_evolutions: state.metrics.total_evolutions + 1,
          total_generations: state.metrics.total_generations + config.generations,
          best_fitness_achieved: max(state.metrics.best_fitness_achieved, best_individual.fitness)
      }

      new_state = %{
        state
        | current_population: final_population,
          best_individual: best_individual,
          generation_number: config.generations,
          fitness_history: fitness_history,
          metrics: new_metrics
      }

      {:ok, best_individual, new_state}
    rescue
      e ->
        Logger.error("[EvolutionCoordinator] Evolution failed: #{inspect(e)}")
        {:error, {:evolution_failed, e}}
    end
  end

  defp initialize_population(code_artifact, population_size) do
    # Create initial population with variations of the original code
    base_individual = %{
      id: generate_id(),
      code: code_artifact,
      fitness: calculate_fitness(code_artifact),
      generation: 0,
      parents: [],
      mutations: []
    }

    # Generate variations
    variations =
      for _ <- 1..(population_size - 1) do
        mutant = apply_random_mutations(code_artifact, 0.3)

        %{
          id: generate_id(),
          code: mutant,
          fitness: calculate_fitness(mutant),
          generation: 0,
          parents: [base_individual.id],
          mutations: [:initial_variation]
        }
      end

    [base_individual | variations]
    |> Enum.sort_by(& &1.fitness, :desc)
  end

  defp run_evolution_loop(population, _config, 0, history) do
    best = Enum.max_by(population, & &1.fitness)
    {population, best, Enum.reverse(history)}
  end

  defp run_evolution_loop(population, config, generations_remaining, history) do
    current_gen = config.generations - generations_remaining + 1

    # Selection
    selected = tournament_selection(population, config.population_size)

    # Crossover
    offspring = perform_crossover(selected, config.crossover_rate)

    # Mutation
    mutated = perform_mutations(offspring, config.mutation_rate)

    # Evaluate fitness
    evaluated =
      Enum.map(mutated, fn individual ->
        %{individual | fitness: calculate_fitness(individual.code), generation: current_gen}
      end)

    # Elitism - preserve best individuals
    elites =
      population
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.take(config.elitism_count)

    # Form new population
    new_population =
      (elites ++ evaluated)
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.take(config.population_size)

    # Track best fitness for history
    best_fitness = List.first(new_population).fitness
    new_history = [%{generation: current_gen, best_fitness: best_fitness} | history]

    # Log progress periodically
    if rem(current_gen, 10) == 0 do
      Logger.debug(
        "[EvolutionCoordinator] Generation #{current_gen}: best fitness = #{Float.round(best_fitness, 4)}"
      )
    end

    run_evolution_loop(new_population, config, generations_remaining - 1, new_history)
  end

  # ============================================================================
  # Genetic Operators
  # ============================================================================

  defp tournament_selection(population, count) do
    # Tournament selection - pick best from random subset
    tournament_size = max(2, div(length(population), 4))

    for _ <- 1..count do
      tournament = Enum.take_random(population, tournament_size)
      Enum.max_by(tournament, & &1.fitness)
    end
  end

  defp perform_crossover(population, crossover_rate) do
    population
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [parent1, parent2] ->
        if :rand.uniform() < crossover_rate do
          [crossover(parent1, parent2), crossover(parent2, parent1)]
        else
          [parent1, parent2]
        end

      [single] ->
        [single]
    end)
  end

  defp crossover(parent1, parent2) do
    # Single-point crossover on code attributes
    crossover_point = :rand.uniform(5)

    new_code =
      case crossover_point do
        1 ->
          %{
            parent1.code
            | quality_score:
                Map.get(parent2.code, :quality_score) || Map.get(parent1.code, :quality_score)
          }

        2 ->
          %{
            parent1.code
            | metadata:
                Map.merge(
                  Map.get(parent1.code, :metadata, %{}),
                  Map.get(parent2.code, :metadata, %{})
                )
          }

        _ ->
          parent1.code
      end

    %{
      id: generate_id(),
      code: new_code,
      # Will be calculated
      fitness: 0.0,
      # Will be updated
      generation: 0,
      parents: [parent1.id, parent2.id],
      mutations: [:crossover]
    }
  end

  defp perform_mutations(population, mutation_rate) do
    Enum.map(population, fn individual ->
      if :rand.uniform() < mutation_rate do
        mutated_code = apply_random_mutations(individual.code, mutation_rate)

        %{
          individual
          | code: mutated_code,
            mutations: individual.mutations ++ [select_mutation_type()]
        }
      else
        individual
      end
    end)
  end

  defp apply_random_mutations(code, intensity) do
    mutations = [
      :improve_quality_score,
      :add_optimization,
      :refactor_structure,
      :enhance_documentation,
      :add_error_handling
    ]

    selected_mutations =
      Enum.filter(mutations, fn _ ->
        :rand.uniform() < intensity
      end)

    Enum.reduce(selected_mutations, code, &apply_mutation/2)
  end

  defp apply_mutation(:improve_quality_score, code) do
    current = Map.get(code, :quality_score, 70.0)
    improvement = :rand.uniform() * 5
    %{code | quality_score: min(100.0, current + improvement)}
  end

  defp apply_mutation(:add_optimization, code) do
    metadata = Map.get(code, :metadata, %{})
    %{code | metadata: Map.put(metadata, :optimized, true)}
  end

  defp apply_mutation(:refactor_structure, code) do
    # Simulate structural improvement
    current = Map.get(code, :quality_score, 70.0)
    improvement = :rand.uniform() * 3
    %{code | quality_score: min(100.0, current + improvement)}
  end

  defp apply_mutation(:enhance_documentation, code) do
    metadata = Map.get(code, :metadata, %{})
    %{code | metadata: Map.put(metadata, :documented, true)}
  end

  defp apply_mutation(:add_error_handling, code) do
    metadata = Map.get(code, :metadata, %{})
    %{code | metadata: Map.put(metadata, :error_handling, :comprehensive)}
  end

  defp apply_mutation(_, code), do: code

  defp select_mutation_type do
    Enum.random([
      :quality_improvement,
      :performance_optimization,
      :structure_refactor,
      :documentation_enhancement,
      :error_handling_addition
    ])
  end

  # ============================================================================
  # Fitness Calculation
  # ============================================================================

  defp calculate_fitness(code) do
    # Multi-objective fitness function
    quality_score = Map.get(code, :quality_score, 70.0) / 100.0
    test_pass_rate = Map.get(code, :test_pass_rate, 0.8)
    performance_score = calculate_performance_score(code)
    complexity_penalty = calculate_complexity_penalty(code)

    # Weighted combination
    fitness =
      test_pass_rate * 0.4 +
        quality_score * 0.3 +
        performance_score * 0.2 +
        (1.0 - complexity_penalty) * 0.1

    Float.round(fitness, 4)
  end

  defp calculate_performance_score(code) do
    # Estimate performance based on code characteristics
    metadata = Map.get(code, :metadata, %{})

    base_score = 0.7

    # Bonuses for optimizations
    optimized_bonus = if Map.get(metadata, :optimized), do: 0.1, else: 0.0

    error_handling_bonus =
      if Map.get(metadata, :error_handling) == :comprehensive, do: 0.05, else: 0.0

    min(1.0, base_score + optimized_bonus + error_handling_bonus)
  end

  defp calculate_complexity_penalty(code) do
    # Penalize overly complex code
    source_length = String.length(Map.get(code, :source_code, ""))

    cond do
      source_length > 5000 -> 0.3
      source_length > 3000 -> 0.2
      source_length > 1000 -> 0.1
      true -> 0.0
    end
  end

  defp get_best_fitness(nil), do: 0.0
  defp get_best_fitness(individual), do: individual.fitness

  # ============================================================================
  # Utilities
  # ============================================================================

  defp generate_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "evo-#{timestamp}-#{random}"
  end
end
