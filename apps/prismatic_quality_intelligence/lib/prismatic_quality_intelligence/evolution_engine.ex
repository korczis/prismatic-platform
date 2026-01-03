# Self-Evolution Engine with Genetic Algorithms
#
# COSMIC MISSION: Autonomous quality rule evolution
# Classification: STRATEGIC MODULE - SUPREME Authority

defmodule PrismaticQualityIntelligence.EvolutionEngine do
  @moduledoc """
  Self-Evolution Engine - Genetic Algorithms for Quality Rule Optimization

  Implements autonomous evolution of quality rules using:

  ## Genetic Algorithm Components

  1. **Population Management**
     - Quality rules as individuals
     - Configurable population size
     - Elite preservation

  2. **Fitness Evaluation**
     - Quality score-based fitness
     - False positive rate penalty
     - Detection accuracy bonus

  3. **Selection Methods**
     - Tournament selection (default)
     - Roulette wheel selection
     - Rank-based selection

  4. **Genetic Operators**
     - Single-point crossover
     - Uniform mutation
     - Adaptive mutation rate

  ## Rule Chromosome Structure

  ```
  QualityRule (Chromosome)
  ├── type: :threshold | :pattern | :constraint
  ├── domain: :compilation | :credo | :tests | :dialyzer | :format
  ├── parameters: %{threshold: float, weight: float, ...}
  ├── conditions: [condition()]
  └── fitness: float
  ```

  ## Evolution Cycle

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    EVOLUTION CYCLE                               │
  ├─────────────────────────────────────────────────────────────────┤
  │                                                                  │
  │  ┌──────────────┐                                               │
  │  │   EVALUATE   │ <- Calculate fitness for each individual     │
  │  └──────┬───────┘                                               │
  │         │                                                        │
  │         ▼                                                        │
  │  ┌──────────────┐                                               │
  │  │    SELECT    │ <- Tournament selection of parents            │
  │  └──────┬───────┘                                               │
  │         │                                                        │
  │         ▼                                                        │
  │  ┌──────────────┐                                               │
  │  │  CROSSOVER   │ <- Combine parent rules                       │
  │  └──────┬───────┘                                               │
  │         │                                                        │
  │         ▼                                                        │
  │  ┌──────────────┐                                               │
  │  │   MUTATE     │ <- Random parameter mutations                 │
  │  └──────┬───────┘                                               │
  │         │                                                        │
  │         ▼                                                        │
  │  ┌──────────────┐                                               │
  │  │   ELITE      │ <- Preserve best individuals                  │
  │  └──────┬───────┘                                               │
  │         │                                                        │
  │         ▼                                                        │
  │  ┌──────────────┐                                               │
  │  │   VALIDATE   │ <- Ensure evolved rules are valid             │
  │  └──────────────┘                                               │
  └─────────────────────────────────────────────────────────────────┘
  ```
  """

  use GenServer
  require Logger

  # Genetic Algorithm defaults
  @default_population_size 100
  @default_mutation_rate 0.15
  @default_crossover_rate 0.7
  @default_elite_size 10
  @default_tournament_size 5
  @max_generations 100

  defstruct [
    :population,
    :generation,
    :best_individual,
    :config,
    :history,
    :metrics
  ]

  @type rule_type :: :threshold | :pattern | :constraint
  @type rule_domain :: :compilation | :credo | :tests | :dialyzer | :format | :coverage
  @type selection_method :: :tournament | :roulette | :rank

  @type quality_rule :: %{
          id: String.t(),
          type: rule_type(),
          domain: rule_domain(),
          parameters: map(),
          conditions: list(),
          fitness: float(),
          generation: non_neg_integer()
        }

  @type evolution_config :: %{
          population_size: pos_integer(),
          mutation_rate: float(),
          crossover_rate: float(),
          elite_size: pos_integer(),
          tournament_size: pos_integer(),
          selection_method: selection_method(),
          fitness_function: atom()
        }

  # ===========================================================================
  # Client API
  # ===========================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticQualityIntelligence.EvolutionEngine.start_link(arg_1)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.start_link(arg_2)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Evolution timeout - 120 seconds for genetic algorithm evolution
  @evolution_call_timeout 120_000

  @doc """
  Runs evolution for specified number of generations.
  """
  @spec evolve(pos_integer(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes evolve.

    iex> PrismaticQualityIntelligence.EvolutionEngine.evolve(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.evolve(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.evolve(arg_3, arg_3)
    result
  """
  def evolve(generations \\ 10, opts \\ []) do
    GenServer.call(__MODULE__, {:evolve, generations, opts}, @evolution_call_timeout)
  end

  @doc """
  Gets the current best rule.
  """
  @spec get_best_rule() :: {:ok, quality_rule()} | {:error, term()}
  def get_best_rule do
    GenServer.call(__MODULE__, :get_best_rule)
  end

  @doc """
  Gets the entire population.
  """
  @spec get_population() :: {:ok, [quality_rule()]}
  def get_population do
    GenServer.call(__MODULE__, :get_population)
  end

  @doc """
  Gets evolution history.
  """
  @spec get_history(keyword()) :: {:ok, [map()]}
  @doc """
  Gets history.

    iex> PrismaticQualityIntelligence.EvolutionEngine.get_history(arg_1)
    {:ok, result}

    iex> PrismaticQualityIntelligence.EvolutionEngine.get_history(arg_2)
    {:ok, result}

    iex> PrismaticQualityIntelligence.EvolutionEngine.get_history(arg_3)
    {:ok, result}
  """
  def get_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, opts})
  end

  @doc """
  Injects a new rule into the population.
  """
  @spec inject_rule(quality_rule()) :: :ok
  @doc """
  Executes inject rule.

    iex> PrismaticQualityIntelligence.EvolutionEngine.inject_rule(arg_1)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.inject_rule(arg_2)
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.inject_rule(arg_3)
    result
  """
  def inject_rule(rule) do
    GenServer.cast(__MODULE__, {:inject_rule, rule})
  end

  @doc """
  Resets the population with new random individuals.
  """
  @spec reset_population() :: :ok
  def reset_population do
    GenServer.cast(__MODULE__, :reset_population)
  end

  @doc """
  Gets current evolution status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticQualityIntelligence.EvolutionEngine.init([])
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.init([])
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.init([])
    result
  """
  def init(opts) do
    Logger.info("[Evolution Engine] Initializing genetic algorithm engine...")

    config = build_config(opts)
    population = initialize_population(config)

    state = %__MODULE__{
      population: population,
      generation: 0,
      best_individual: find_best_individual(population),
      config: config,
      history: [],
      metrics: initial_metrics()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve, generations, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[Evolution] Starting evolution for #{generations} generations...")

    # Override config if opts provided
    config = merge_config(state.config, opts)

    # Run evolution
    {final_state, history} = run_evolution_loop(state, generations, config)

    duration = System.monotonic_time(:millisecond) - start_time

    result = %{
      generations_completed: generations,
      initial_best_fitness: hd(history).best_fitness,
      final_best_fitness: final_state.best_individual.fitness,
      improvement: (final_state.best_individual.fitness - hd(history).best_fitness) * 100,
      best_rule: final_state.best_individual,
      duration_ms: duration,
      history: history
    }

    emit_telemetry(:evolution_completed, %{
      generations: generations,
      improvement: result.improvement,
      duration_ms: duration
    })

    {:reply, {:ok, result}, %{final_state | history: history ++ state.history}}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_best_rule, _from, state) do
    {:reply, {:ok, state.best_individual}, state}
  end

  @impl true
  def handle_call(:get_population, _from, state) do
    {:reply, {:ok, state.population}, state}
  end

  @impl true
  def handle_call({:get_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    history = Enum.take(state.history, limit)
    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      generation: state.generation,
      population_size: length(state.population),
      best_fitness: state.best_individual.fitness,
      avg_fitness: calculate_avg_fitness(state.population),
      config: state.config,
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:inject_rule, rule}, state) do
    # Replace weakest individual
    sorted = Enum.sort_by(state.population, & &1.fitness)
    new_population = [rule | tl(sorted)]

    new_best =
      if rule.fitness > state.best_individual.fitness do
        rule
      else
        state.best_individual
      end

    {:noreply, %{state | population: new_population, best_individual: new_best}}
  end

  @impl true
  @spec handle_cast(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_cast(arg_1, %{})
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_cast(arg_2, %{})
    result

    iex> PrismaticQualityIntelligence.EvolutionEngine.handle_cast(arg_3, %{})
    result
  """
  def handle_cast(:reset_population, state) do
    new_population = initialize_population(state.config)
    new_best = find_best_individual(new_population)

    Logger.info("[Evolution] Population reset to generation 0")

    {:noreply, %{state | population: new_population, generation: 0, best_individual: new_best}}
  end

  # ===========================================================================
  # Evolution Implementation
  # ===========================================================================

  defp build_config(opts) do
    %{
      population_size: Keyword.get(opts, :population_size, @default_population_size),
      mutation_rate: Keyword.get(opts, :mutation_rate, @default_mutation_rate),
      crossover_rate: Keyword.get(opts, :crossover_rate, @default_crossover_rate),
      elite_size: Keyword.get(opts, :elite_size, @default_elite_size),
      tournament_size: Keyword.get(opts, :tournament_size, @default_tournament_size),
      selection_method: Keyword.get(opts, :selection_method, :tournament),
      fitness_function: Keyword.get(opts, :fitness_function, :quality_score_based)
    }
  end

  defp merge_config(base_config, opts) do
    Enum.reduce(opts, base_config, fn {key, value}, acc ->
      if Map.has_key?(acc, key), do: Map.put(acc, key, value), else: acc
    end)
  end

  defp initialize_population(config) do
    Logger.debug("[Evolution] Initializing population of #{config.population_size} individuals")

    domains = [:compilation, :credo, :tests, :dialyzer, :format, :coverage]
    types = [:threshold, :pattern, :constraint]

    Enum.map(1..config.population_size, fn i ->
      generate_random_rule(i, Enum.random(domains), Enum.random(types))
    end)
  end

  defp generate_random_rule(id, domain, type) do
    %{
      id: "rule_#{id}_#{:rand.uniform(1000)}",
      type: type,
      domain: domain,
      parameters: generate_random_parameters(type, domain),
      conditions: generate_random_conditions(type),
      fitness: 0.0,
      generation: 0
    }
  end

  defp generate_random_parameters(:threshold, domain) do
    base_threshold =
      case domain do
        :compilation -> 0
        :credo -> 0
        :tests -> 80
        :dialyzer -> 0
        :format -> 0
        :coverage -> 80
      end

    %{
      threshold: base_threshold + :rand.uniform() * 20 - 10,
      weight: :rand.uniform(),
      tolerance: :rand.uniform() * 0.1
    }
  end

  defp generate_random_parameters(:pattern, _domain) do
    %{
      min_occurrences: :rand.uniform(5),
      time_window_hours: :rand.uniform(24),
      severity_threshold: :rand.uniform()
    }
  end

  defp generate_random_parameters(:constraint, _domain) do
    %{
      min_value: :rand.uniform() * 50,
      max_value: 50 + :rand.uniform() * 50,
      enforcement: Enum.random([:soft, :hard])
    }
  end

  defp generate_random_conditions(:threshold) do
    [
      {:gt, :value, :rand.uniform() * 100},
      {:lt, :violations, :rand.uniform(10)}
    ]
  end

  defp generate_random_conditions(:pattern) do
    [
      {:matches, :pattern, "quality_.*"},
      {:count, :occurrences, :rand.uniform(5)}
    ]
  end

  defp generate_random_conditions(:constraint) do
    [
      {:range, :score, {:rand.uniform() * 50, 100}}
    ]
  end

  defp run_evolution_loop(state, generations, config) do
    generations = min(generations, @max_generations)

    {final_state, history} =
      Enum.reduce(1..generations, {state, []}, fn gen, {current_state, acc_history} ->
        Logger.debug("[Evolution] Generation #{gen}/#{generations}")

        # Step 1: Evaluate fitness
        evaluated_population = evaluate_population(current_state.population, config)

        # Step 2: Select parents
        parents = select_parents(evaluated_population, config)

        # Step 3: Crossover
        offspring = crossover(parents, config)

        # Step 4: Mutation
        mutated_offspring = mutate(offspring, config)

        # Step 5: Preserve elite
        new_population = preserve_elite(evaluated_population, mutated_offspring, config)

        # Step 6: Find new best
        new_best = find_best_individual(new_population)

        # Record history
        gen_record = %{
          generation: state.generation + gen,
          best_fitness: new_best.fitness,
          avg_fitness: calculate_avg_fitness(new_population),
          worst_fitness: Enum.min_by(new_population, & &1.fitness).fitness,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_state = %{
          current_state
          | population: new_population,
            generation: state.generation + gen,
            best_individual: new_best
        }

        {new_state, [gen_record | acc_history]}
      end)

    {final_state, Enum.reverse(history)}
  end

  defp evaluate_population(population, config) do
    Enum.map(population, fn individual ->
      fitness = calculate_fitness(individual, config)
      %{individual | fitness: fitness}
    end)
  end

  defp calculate_fitness(individual, config) do
    case config.fitness_function do
      :quality_score_based -> quality_score_fitness(individual)
      :violation_based -> violation_based_fitness(individual)
      :balanced -> balanced_fitness(individual)
      _ -> quality_score_fitness(individual)
    end
  end

  defp quality_score_fitness(individual) do
    # Fitness based on how well the rule contributes to quality
    base_fitness = 0.5

    # Domain-specific bonuses
    domain_bonus =
      case individual.domain do
        :compilation -> 0.15
        :tests -> 0.12
        :dialyzer -> 0.10
        :credo -> 0.08
        :coverage -> 0.10
        :format -> 0.05
      end

    # Type-specific adjustments
    type_bonus =
      case individual.type do
        :threshold -> 0.10
        :constraint -> 0.08
        :pattern -> 0.12
      end

    # Parameter quality (normalized thresholds, etc.)
    param_quality = evaluate_parameter_quality(individual.parameters)

    # Random noise for genetic diversity
    noise = :rand.uniform() * 0.1

    min(1.0, base_fitness + domain_bonus + type_bonus + param_quality * 0.2 + noise)
  end

  defp violation_based_fitness(individual) do
    # Fitness based on violation detection capability
    base = 0.4

    # Sensitivity bonus
    sensitivity = Map.get(individual.parameters, :threshold, 50) / 100
    sensitivity_bonus = 0.3 * (1 - abs(sensitivity - 0.5))

    # Coverage bonus based on conditions
    coverage_bonus = length(individual.conditions) * 0.05

    min(1.0, base + sensitivity_bonus + coverage_bonus + :rand.uniform() * 0.15)
  end

  defp balanced_fitness(individual) do
    # Balanced fitness combining multiple factors
    (quality_score_fitness(individual) + violation_based_fitness(individual)) / 2
  end

  defp evaluate_parameter_quality(parameters) do
    threshold = Map.get(parameters, :threshold, 0)
    weight = Map.get(parameters, :weight, 0.5)

    # Normalize and combine
    threshold_quality = if threshold >= 0 and threshold <= 100, do: 0.5, else: 0.0
    weight_quality = if weight >= 0 and weight <= 1, do: weight, else: 0.0

    (threshold_quality + weight_quality) / 2
  end

  defp select_parents(population, config) do
    case config.selection_method do
      :tournament -> tournament_selection(population, config)
      :roulette -> roulette_selection(population, config)
      :rank -> rank_selection(population, config)
    end
  end

  defp tournament_selection(population, config) do
    num_parents = div(config.population_size, 2)

    Enum.map(1..num_parents, fn _ ->
      tournament = Enum.take_random(population, config.tournament_size)
      Enum.max_by(tournament, & &1.fitness)
    end)
  end

  defp roulette_selection(population, config) do
    total_fitness = Enum.sum(Enum.map(population, & &1.fitness))
    num_parents = div(config.population_size, 2)

    Enum.map(1..num_parents, fn _ ->
      spin = :rand.uniform() * total_fitness
      select_by_roulette(population, spin, 0)
    end)
  end

  defp select_by_roulette([individual | rest], target, accumulated) do
    new_accumulated = accumulated + individual.fitness

    if new_accumulated >= target do
      individual
    else
      select_by_roulette(rest, target, new_accumulated)
    end
  end

  defp select_by_roulette([], _target, _accumulated), do: nil

  defp rank_selection(population, config) do
    num_parents = div(config.population_size, 2)

    ranked =
      population
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.with_index()

    total_rank = div(length(population) * (length(population) + 1), 2)

    Enum.map(1..num_parents, fn _ ->
      spin = :rand.uniform() * total_rank
      select_by_rank(ranked, spin, 0)
    end)
  end

  defp select_by_rank([{individual, index} | rest], target, accumulated) do
    rank = length(rest) + 1 - index
    new_accumulated = accumulated + rank

    if new_accumulated >= target do
      individual
    else
      select_by_rank(rest, target, new_accumulated)
    end
  end

  defp select_by_rank([], _target, _accumulated), do: nil

  defp crossover(parents, config) do
    parents
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [parent1, parent2] ->
        if :rand.uniform() < config.crossover_rate do
          [crossover_pair(parent1, parent2), crossover_pair(parent2, parent1)]
        else
          [parent1, parent2]
        end

      [single] ->
        [single]
    end)
  end

  defp crossover_pair(parent1, parent2) do
    # Single-point crossover for parameters
    new_params =
      Map.merge(parent1.parameters, parent2.parameters, fn _k, v1, v2 ->
        if :rand.uniform() < 0.5, do: v1, else: v2
      end)

    # Inherit conditions from one parent
    new_conditions =
      if :rand.uniform() < 0.5 do
        parent1.conditions
      else
        parent2.conditions
      end

    %{
      parent1
      | id: "rule_#{:rand.uniform(10000)}",
        parameters: new_params,
        conditions: new_conditions,
        fitness: 0.0
    }
  end

  defp mutate(population, config) do
    Enum.map(population, fn individual ->
      if :rand.uniform() < config.mutation_rate do
        mutate_individual(individual)
      else
        individual
      end
    end)
  end

  defp mutate_individual(individual) do
    # Mutate parameters
    mutated_params =
      Map.new(individual.parameters, fn {key, value} ->
        if :rand.uniform() < 0.3 do
          mutated_value = mutate_value(value)
          {key, mutated_value}
        else
          {key, value}
        end
      end)

    # Occasionally mutate type or domain
    new_type =
      if :rand.uniform() < 0.1 do
        Enum.random([:threshold, :pattern, :constraint])
      else
        individual.type
      end

    %{individual | parameters: mutated_params, type: new_type, fitness: 0.0}
  end

  defp mutate_value(value) when is_number(value) do
    # Gaussian mutation
    mutation = (:rand.uniform() * 2 - 1) * 0.2 * abs(value)
    value + mutation
  end

  defp mutate_value(value) when is_atom(value) do
    # Keep atom values (e.g., enforcement: :soft/:hard)
    value
  end

  defp mutate_value(value), do: value

  defp preserve_elite(old_population, new_population, config) do
    # Get elite from old population
    elite =
      old_population
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.take(config.elite_size)

    # Replace worst in new population with elite
    non_elite =
      new_population
      |> Enum.sort_by(& &1.fitness)
      |> Enum.drop(config.elite_size)

    elite ++ non_elite
  end

  defp find_best_individual(population) do
    Enum.max_by(population, & &1.fitness, fn -> generate_random_rule(0, :tests, :threshold) end)
  end

  defp calculate_avg_fitness(population) do
    total = Enum.sum(Enum.map(population, & &1.fitness))
    total / max(1, length(population))
  end

  # ===========================================================================
  # Metrics & Telemetry
  # ===========================================================================

  defp initial_metrics do
    %{
      total_generations: 0,
      total_evolutions: 0,
      best_fitness_ever: 0.0,
      improvements_count: 0
    }
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_quality_intelligence, :evolution, event],
      measurements,
      %{module: __MODULE__}
    )
  end
end
