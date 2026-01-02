defmodule Darwinization.Mendel.GeneticIREngine do
  @moduledoc """
  MENDEL Genetic Evolution Engine for IR/PVM System

  This module implements Mendelian genetic evolution principles for IR case optimization,
  enabling sophisticated multi-generational evolution with crossover, mutation, and
  selection mechanisms.

  ## Core Concepts

  ### Genetic Representation

  Each IR case is treated as a "genome" with:
  - **Genes**: Individual nodes, edges, and parameters
  - **Chromosomes**: Related node clusters (e.g., OSINT nodes, analysis nodes)
  - **Phenotype**: Executed performance characteristics

  ### Evolution Operators

  1. **Selection**: Tournament and fitness-proportionate selection
  2. **Crossover**: Single-point, two-point, and uniform crossover
  3. **Mutation**: Parameter tweaks, node substitution, flow rewiring
  4. **Elitism**: Preserve top performers across generations

  ## Integration Points

  - **DarwinEngine**: Lineage management and fitness tracking
  - **VariantGenerator**: Mutation operations
  - **MycelialNetwork**: Cross-domain pattern propagation
  - **AIAD Agents**: Intelligent variant evaluation

  ## Usage

      # Initialize genetic engine
      {:ok, _pid} = GeneticIREngine.start_link()

      # Run single generation
      {:ok, generation} = GeneticIREngine.evolve_generation("email_investigation", %{
        population_size: 20,
        elite_count: 2,
        mutation_rate: 0.15,
        crossover_rate: 0.7
      })

      # Run multi-generation evolution
      {:ok, result} = GeneticIREngine.evolve_until_converged("email_investigation", %{
        max_generations: 50,
        convergence_threshold: 0.01,
        fitness_target: 0.95
      })
  """

  use GenServer
  require Logger

  alias Darwinization.DarwinEngine
  alias Darwinization.IR.VariantGenerator

  # Type definitions
  @type genome :: %{
          ir_case: IR.Case.t(),
          lineage_id: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()],
          mutations: [map()],
          metadata: map()
        }

  @type population :: [genome()]

  @type evolution_config :: %{
          population_size: pos_integer(),
          elite_count: non_neg_integer(),
          mutation_rate: float(),
          crossover_rate: float(),
          tournament_size: pos_integer(),
          selection_strategy: atom(),
          crossover_strategy: atom(),
          fitness_weights: map()
        }

  @type generation_result :: %{
          generation: non_neg_integer(),
          population: population(),
          best_fitness: float(),
          average_fitness: float(),
          diversity_score: float(),
          convergence_delta: float()
        }

  # Default configuration
  @default_config %{
    population_size: 20,
    elite_count: 2,
    mutation_rate: 0.15,
    crossover_rate: 0.7,
    tournament_size: 3,
    selection_strategy: :tournament,
    crossover_strategy: :uniform,
    fitness_weights: %{
      success_rate: 0.4,
      latency: 0.25,
      cost: 0.2,
      quality: 0.15
    },
    max_generations: 100,
    convergence_threshold: 0.005,
    fitness_target: 0.95,
    enable_telemetry: true
  }

  # Genetic constants
  @crossover_points [:single, :two_point, :uniform]
  # Available selection strategies: :tournament, :roulette, :rank, :truncation

  defstruct [
    :engine_id,
    :config,
    :populations,
    :generation_history,
    :metrics,
    :started_at
  ]

  # ===== Client API =====

  @doc """
  Start the Genetic IR Engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Mendel.GeneticIREngine.start_link(arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.start_link(arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Evolve a single generation for a task type.

  ## Parameters

  - `task_type` - Type of task to evolve (e.g., "email_investigation")
  - `config` - Evolution configuration overrides

  ## Returns

  - `{:ok, generation_result}` - Generation completed successfully
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve_generation(String.t(), map()) :: {:ok, generation_result()} | {:error, term()}
  @doc """
  Executes evolve generation.

    iex> Darwinization.Mendel.GeneticIREngine.evolve_generation(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.evolve_generation(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.evolve_generation(arg_3, arg_3)
    result
  """
  def evolve_generation(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:evolve_generation, task_type, config}, 120_000)
  end

  @doc """
  Run multi-generation evolution until convergence or target fitness achieved.

  ## Parameters

  - `task_type` - Type of task to evolve
  - `config` - Evolution configuration with convergence criteria

  ## Returns

  - `{:ok, evolution_result}` - Evolution completed
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve_until_converged(String.t(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes evolve until converged.

    iex> Darwinization.Mendel.GeneticIREngine.evolve_until_converged(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.evolve_until_converged(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.evolve_until_converged(arg_3, arg_3)
    result
  """
  def evolve_until_converged(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:evolve_until_converged, task_type, config}, 600_000)
  end

  @doc """
  Initialize population from existing lineages.

  ## Parameters

  - `task_type` - Type of task
  - `population_size` - Desired population size

  ## Returns

  - `{:ok, population}` - Initialized population
  """
  @spec initialize_population(String.t(), pos_integer()) :: {:ok, population()} | {:error, term()}
  @doc """
  Initializes  given task type.

    iex> Darwinization.Mendel.GeneticIREngine.initialize_population(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.initialize_population(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.initialize_population(arg_3, arg_3)
    result
  """
  def initialize_population(task_type, population_size \\ 20) do
    GenServer.call(__MODULE__, {:initialize_population, task_type, population_size}, 60_000)
  end

  @doc """
  Perform crossover between two parent genomes.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `strategy` - Crossover strategy (:single, :two_point, :uniform)

  ## Returns

  - `{:ok, {child1, child2}}` - Two offspring genomes
  """
  @spec crossover(genome(), genome(), atom()) :: {:ok, {genome(), genome()}} | {:error, term()}
  @doc """
  Executes crossover.

    iex> Darwinization.Mendel.GeneticIREngine.crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.crossover(arg_3, arg_3, arg_3)
    result
  """
  def crossover(parent1, parent2, strategy \\ :uniform) do
    GenServer.call(__MODULE__, {:crossover, parent1, parent2, strategy})
  end

  @doc """
  Apply mutation to a genome.

  ## Parameters

  - `genome` - Genome to mutate
  - `mutation_rate` - Probability of mutation per gene

  ## Returns

  - `{:ok, mutated_genome}` - Mutated genome
  """
  @spec mutate(genome(), float()) :: {:ok, genome()} | {:error, term()}
  @doc """
  Executes mutate.

    iex> Darwinization.Mendel.GeneticIREngine.mutate(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.GeneticIREngine.mutate(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.GeneticIREngine.mutate(arg_3, arg_3)
    result
  """
  def mutate(genome, mutation_rate \\ 0.15) do
    GenServer.call(__MODULE__, {:mutate, genome, mutation_rate})
  end

  @doc """
  Get evolution statistics and metrics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Get generation history for a task type.
  """
  @spec get_history(String.t()) :: {:ok, [generation_result()]}
  @doc """
  Gets history given task type.

    iex> Darwinization.Mendel.GeneticIREngine.get_history(arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.GeneticIREngine.get_history(arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.GeneticIREngine.get_history(arg_3)
    {:ok, result}
  """
  def get_history(task_type) do
    GenServer.call(__MODULE__, {:get_history, task_type})
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    engine_id = "mendel-genetic-ir-#{:rand.uniform(100_000)}"
    config = Map.merge(@default_config, Map.new(Keyword.get(opts, :config, [])))

    state = %__MODULE__{
      engine_id: engine_id,
      config: config,
      populations: %{},
      generation_history: %{},
      metrics: %{
        total_generations: 0,
        total_crossovers: 0,
        total_mutations: 0,
        best_fitness_achieved: 0.0,
        convergence_events: 0
      },
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[GeneticIREngine] Initialized: #{engine_id}")

    if config.enable_telemetry do
      :telemetry.execute(
        [:darwinization, :mendel, :engine_started],
        %{timestamp: System.monotonic_time()},
        %{engine_id: engine_id}
      )
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve_generation, task_type, config_overrides}, _from, state) do
    config = Map.merge(state.config, config_overrides)
    result = do_evolve_generation(task_type, config, state)

    case result do
      {:ok, generation_result, new_state} ->
        {:reply, {:ok, generation_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:evolve_until_converged, task_type, config_overrides}, _from, state) do
    config = Map.merge(state.config, config_overrides)
    result = do_evolve_until_converged(task_type, config, state)

    case result do
      {:ok, evolution_result, new_state} ->
        {:reply, {:ok, evolution_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:initialize_population, task_type, population_size}, _from, state) do
    result = do_initialize_population(task_type, population_size, state)

    case result do
      {:ok, population, new_state} ->
        {:reply, {:ok, population}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:crossover, parent1, parent2, strategy}, _from, state) do
    result = do_crossover(parent1, parent2, strategy)

    new_metrics = %{state.metrics | total_crossovers: state.metrics.total_crossovers + 1}
    new_state = %{state | metrics: new_metrics}

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:mutate, genome, mutation_rate}, _from, state) do
    result = do_mutate(genome, mutation_rate)

    new_metrics = %{state.metrics | total_mutations: state.metrics.total_mutations + 1}
    new_state = %{state | metrics: new_metrics}

    {:reply, result, new_state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> Darwinization.Mendel.GeneticIREngine.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> Darwinization.Mendel.GeneticIREngine.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> Darwinization.Mendel.GeneticIREngine.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      config: state.config,
      active_populations: Map.keys(state.populations),
      metrics: state.metrics,
      population_sizes:
        Enum.map(state.populations, fn {k, v} -> {k, length(v)} end) |> Map.new()
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:get_history, task_type}, _from, state) do
    history = Map.get(state.generation_history, task_type, [])
    {:reply, {:ok, history}, state}
  end

  # ===== Private Implementation =====

  defp do_evolve_generation(task_type, config, state) do
    Logger.info("[GeneticIREngine] Evolving generation for #{task_type}")

    # Get or initialize population
    population =
      case Map.get(state.populations, task_type) do
        nil ->
          {:ok, pop, _} = do_initialize_population(task_type, config.population_size, state)
          pop

        existing ->
          existing
      end

    current_generation =
      case Map.get(state.generation_history, task_type) do
        nil -> 0
        history -> length(history)
      end

    # Selection
    selected = select_parents(population, config)

    # Crossover
    offspring = perform_crossover(selected, config)

    # Mutation
    mutated = perform_mutations(offspring, config)

    # Elitism - preserve best individuals
    elites = select_elites(population, config.elite_count)

    # Combine and evaluate
    new_population =
      (elites ++ mutated)
      |> Enum.take(config.population_size)
      |> evaluate_population(task_type)

    # Calculate generation statistics
    fitness_values = Enum.map(new_population, & &1.fitness)
    best_fitness = Enum.max(fitness_values)
    average_fitness = Enum.sum(fitness_values) / length(fitness_values)
    diversity = calculate_diversity(new_population)

    previous_best =
      case Map.get(state.generation_history, task_type) do
        nil -> 0.0
        [] -> 0.0
        [last | _] -> last.best_fitness
      end

    convergence_delta = abs(best_fitness - previous_best)

    generation_result = %{
      generation: current_generation + 1,
      population: new_population,
      best_fitness: best_fitness,
      average_fitness: average_fitness,
      diversity_score: diversity,
      convergence_delta: convergence_delta,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Update state
    history = Map.get(state.generation_history, task_type, [])
    new_history = [generation_result | history]

    new_populations = Map.put(state.populations, task_type, new_population)
    new_generation_history = Map.put(state.generation_history, task_type, new_history)

    new_metrics = %{
      state.metrics
      | total_generations: state.metrics.total_generations + 1,
        best_fitness_achieved: max(state.metrics.best_fitness_achieved, best_fitness)
    }

    new_state = %{
      state
      | populations: new_populations,
        generation_history: new_generation_history,
        metrics: new_metrics
    }

    # Emit telemetry
    if state.config.enable_telemetry do
      :telemetry.execute(
        [:darwinization, :mendel, :generation_complete],
        %{
          generation: current_generation + 1,
          best_fitness: best_fitness,
          average_fitness: average_fitness,
          diversity: diversity
        },
        %{task_type: task_type, engine_id: state.engine_id}
      )
    end

    Logger.info(
      "[GeneticIREngine] Generation #{current_generation + 1}: best=#{Float.round(best_fitness, 4)}, avg=#{Float.round(average_fitness, 4)}, div=#{Float.round(diversity, 4)}"
    )

    {:ok, generation_result, new_state}
  rescue
    e ->
      Logger.error("[GeneticIREngine] Evolution failed: #{inspect(e)}")
      {:error, {:evolution_failed, e}}
  end

  defp do_evolve_until_converged(task_type, config, state) do
    Logger.info(
      "[GeneticIREngine] Starting multi-generation evolution for #{task_type} (max #{config.max_generations} generations)"
    )

    # Run evolution loop
    {final_result, final_state, generations_run} =
      Enum.reduce_while(1..config.max_generations, {nil, state, 0}, fn gen, {_, current_state, _} ->
        case do_evolve_generation(task_type, config, current_state) do
          {:ok, generation_result, new_state} ->
            # Check convergence criteria
            cond do
              # Target fitness achieved
              generation_result.best_fitness >= config.fitness_target ->
                Logger.info(
                  "[GeneticIREngine] Target fitness #{config.fitness_target} achieved at generation #{gen}"
                )

                {:halt, {generation_result, new_state, gen}}

              # Convergence (fitness not improving)
              generation_result.convergence_delta < config.convergence_threshold and gen > 5 ->
                Logger.info(
                  "[GeneticIREngine] Converged at generation #{gen} (delta=#{generation_result.convergence_delta})"
                )

                {:halt, {generation_result, new_state, gen}}

              # Continue evolution
              true ->
                {:cont, {generation_result, new_state, gen}}
            end

          {:error, reason} ->
            Logger.error("[GeneticIREngine] Generation #{gen} failed: #{inspect(reason)}")
            {:halt, {nil, current_state, gen}}
        end
      end)

    if final_result do
      evolution_result = %{
        task_type: task_type,
        generations_run: generations_run,
        final_generation: final_result,
        best_genome: Enum.max_by(final_result.population, & &1.fitness),
        evolution_trajectory:
          Map.get(final_state.generation_history, task_type, []) |> Enum.reverse(),
        convergence_achieved: final_result.convergence_delta < config.convergence_threshold,
        target_achieved: final_result.best_fitness >= config.fitness_target
      }

      # Update convergence metrics
      new_metrics =
        if final_result.convergence_delta < config.convergence_threshold do
          %{final_state.metrics | convergence_events: final_state.metrics.convergence_events + 1}
        else
          final_state.metrics
        end

      {:ok, evolution_result, %{final_state | metrics: new_metrics}}
    else
      {:error, :evolution_failed}
    end
  end

  defp do_initialize_population(task_type, population_size, state) do
    Logger.info("[GeneticIREngine] Initializing population of #{population_size} for #{task_type}")

    # Get existing lineages from Darwin Engine
    lineages = get_lineages_for_task(task_type)

    # Create initial genomes
    genomes =
      if length(lineages) >= population_size do
        # Use existing lineages
        lineages
        |> Enum.take(population_size)
        |> Enum.map(&lineage_to_genome(&1, 0))
      else
        # Bootstrap with existing + generated variants
        existing_genomes = Enum.map(lineages, &lineage_to_genome(&1, 0))
        needed = population_size - length(existing_genomes)

        # Generate variants from best existing
        generated =
          if existing_genomes != [] do
            base_genome = Enum.max_by(existing_genomes, & &1.fitness, fn -> hd(existing_genomes) end)
            generate_variants(base_genome, needed)
          else
            # Create minimal seed genomes
            create_seed_genomes(task_type, needed)
          end

        existing_genomes ++ generated
      end

    # Evaluate initial fitness
    evaluated_genomes = evaluate_population(genomes, task_type)

    # Store population
    new_populations = Map.put(state.populations, task_type, evaluated_genomes)
    new_state = %{state | populations: new_populations}

    {:ok, evaluated_genomes, new_state}
  rescue
    e ->
      Logger.error("[GeneticIREngine] Population initialization failed: #{inspect(e)}")
      {:error, {:initialization_failed, e}}
  end

  defp do_crossover(parent1, parent2, strategy) when strategy in @crossover_points do
    case strategy do
      :single ->
        single_point_crossover(parent1, parent2)

      :two_point ->
        two_point_crossover(parent1, parent2)

      :uniform ->
        uniform_crossover(parent1, parent2)
    end
  end

  defp do_crossover(_parent1, _parent2, strategy) do
    {:error, {:invalid_crossover_strategy, strategy}}
  end

  defp do_mutate(genome, mutation_rate) when mutation_rate >= 0.0 and mutation_rate <= 1.0 do
    # Get available mutations for the IR case
    mutations = VariantGenerator.available_mutations(genome.ir_case)

    # Apply mutations probabilistically
    {mutated_case, applied_mutations} =
      Enum.reduce(mutations, {genome.ir_case, []}, fn mutation, {current_case, applied} ->
        if :rand.uniform() < mutation_rate do
          case VariantGenerator.mutate(current_case, mutation) do
            {:ok, new_case} ->
              {new_case, [mutation | applied]}

            {:error, _} ->
              {current_case, applied}
          end
        else
          {current_case, applied}
        end
      end)

    mutated_genome = %{
      genome
      | ir_case: mutated_case,
        mutations: genome.mutations ++ applied_mutations,
        metadata: Map.put(genome.metadata, :last_mutation, DateTime.utc_now() |> DateTime.truncate(:second))
    }

    {:ok, mutated_genome}
  rescue
    e ->
      Logger.warning("[GeneticIREngine] Mutation failed: #{inspect(e)}")
      {:ok, genome}
  end

  defp do_mutate(_genome, mutation_rate) do
    {:error, {:invalid_mutation_rate, mutation_rate}}
  end

  # ===== Selection Strategies =====

  defp select_parents(population, %{selection_strategy: :tournament} = config) do
    tournament_selection(population, config.tournament_size, config.population_size)
  end

  defp select_parents(population, %{selection_strategy: :roulette} = config) do
    roulette_selection(population, config.population_size)
  end

  defp select_parents(population, %{selection_strategy: :rank} = config) do
    rank_selection(population, config.population_size)
  end

  defp select_parents(population, %{selection_strategy: :truncation} = config) do
    truncation_selection(population, config.population_size)
  end

  defp tournament_selection(population, tournament_size, count) do
    Enum.map(1..count, fn _ ->
      population
      |> Enum.take_random(tournament_size)
      |> Enum.max_by(& &1.fitness)
    end)
  end

  defp roulette_selection(population, count) do
    total_fitness = Enum.sum(Enum.map(population, & &1.fitness))

    Enum.map(1..count, fn _ ->
      target = :rand.uniform() * total_fitness
      select_by_cumulative_fitness(population, target)
    end)
  end

  defp rank_selection(population, count) do
    ranked =
      population
      |> Enum.sort_by(& &1.fitness)
      |> Enum.with_index(1)

    total_rank = Enum.sum(Enum.map(ranked, fn {_, rank} -> rank end))

    Enum.map(1..count, fn _ ->
      target = :rand.uniform() * total_rank
      select_by_cumulative_rank(ranked, target)
    end)
  end

  defp truncation_selection(population, count) do
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(div(count, 2))
    |> List.duplicate(2)
    |> List.flatten()
    |> Enum.take(count)
  end

  defp select_by_cumulative_fitness(population, target) do
    {selected, _} =
      Enum.reduce_while(population, {nil, 0.0}, fn genome, {_, cumulative} ->
        new_cumulative = cumulative + genome.fitness

        if new_cumulative >= target do
          {:halt, {genome, new_cumulative}}
        else
          {:cont, {genome, new_cumulative}}
        end
      end)

    selected || List.last(population)
  end

  defp select_by_cumulative_rank(ranked, target) do
    {selected, _} =
      Enum.reduce_while(ranked, {nil, 0}, fn {genome, rank}, {_, cumulative} ->
        new_cumulative = cumulative + rank

        if new_cumulative >= target do
          {:halt, {genome, new_cumulative}}
        else
          {:cont, {genome, new_cumulative}}
        end
      end)

    case selected do
      nil ->
        {genome, _} = List.last(ranked)
        genome
      genome -> genome
    end
  end

  # ===== Crossover Operations =====

  defp perform_crossover(selected, config) do
    selected
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [parent1, parent2] ->
        if :rand.uniform() < config.crossover_rate do
          case do_crossover(parent1, parent2, config.crossover_strategy) do
            {:ok, {child1, child2}} -> [child1, child2]
            {:error, _} -> [parent1, parent2]
          end
        else
          [parent1, parent2]
        end

      [single] ->
        [single]
    end)
  end

  defp single_point_crossover(parent1, parent2) do
    nodes1 = parent1.ir_case.nodes
    nodes2 = parent2.ir_case.nodes

    min_length = min(length(nodes1), length(nodes2))
    crossover_point = :rand.uniform(max(min_length - 1, 1))

    {nodes1_head, nodes1_tail} = Enum.split(nodes1, crossover_point)
    {nodes2_head, nodes2_tail} = Enum.split(nodes2, crossover_point)

    child1_case = %{parent1.ir_case | nodes: nodes1_head ++ nodes2_tail}
    child2_case = %{parent2.ir_case | nodes: nodes2_head ++ nodes1_tail}

    child1 = create_child_genome(parent1, parent2, child1_case)
    child2 = create_child_genome(parent1, parent2, child2_case)

    {:ok, {child1, child2}}
  end

  defp two_point_crossover(parent1, parent2) do
    nodes1 = parent1.ir_case.nodes
    nodes2 = parent2.ir_case.nodes

    min_length = min(length(nodes1), length(nodes2))

    point1 = :rand.uniform(max(div(min_length, 3), 1))
    point2 = point1 + :rand.uniform(max(div(min_length, 3), 1))

    {head1, rest1} = Enum.split(nodes1, point1)
    {mid1, tail1} = Enum.split(rest1, point2 - point1)

    {head2, rest2} = Enum.split(nodes2, point1)
    {mid2, tail2} = Enum.split(rest2, point2 - point1)

    child1_nodes = head1 ++ mid2 ++ tail1
    child2_nodes = head2 ++ mid1 ++ tail2

    child1_case = %{parent1.ir_case | nodes: child1_nodes}
    child2_case = %{parent2.ir_case | nodes: child2_nodes}

    child1 = create_child_genome(parent1, parent2, child1_case)
    child2 = create_child_genome(parent1, parent2, child2_case)

    {:ok, {child1, child2}}
  end

  defp uniform_crossover(parent1, parent2) do
    nodes1 = parent1.ir_case.nodes
    nodes2 = parent2.ir_case.nodes

    max_length = max(length(nodes1), length(nodes2))

    padded1 = nodes1 ++ List.duplicate(nil, max_length - length(nodes1))
    padded2 = nodes2 ++ List.duplicate(nil, max_length - length(nodes2))

    {child1_nodes, child2_nodes} =
      Enum.zip(padded1, padded2)
      |> Enum.map(fn {n1, n2} ->
        if :rand.uniform() < 0.5 do
          {n1, n2}
        else
          {n2, n1}
        end
      end)
      |> Enum.unzip()

    # Filter out nil nodes and ensure valid structure
    child1_nodes = Enum.reject(child1_nodes, &is_nil/1)
    child2_nodes = Enum.reject(child2_nodes, &is_nil/1)

    child1_case = %{parent1.ir_case | nodes: child1_nodes}
    child2_case = %{parent2.ir_case | nodes: child2_nodes}

    child1 = create_child_genome(parent1, parent2, child1_case)
    child2 = create_child_genome(parent1, parent2, child2_case)

    {:ok, {child1, child2}}
  end

  defp create_child_genome(parent1, parent2, ir_case) do
    %{
      ir_case: ir_case,
      lineage_id: generate_lineage_id(),
      fitness: 0.0,
      generation: max(parent1.generation, parent2.generation) + 1,
      parents: [parent1.lineage_id, parent2.lineage_id],
      mutations: [],
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        crossover_type: :genetic,
        parent_fitness: [parent1.fitness, parent2.fitness]
      }
    }
  end

  # ===== Mutation Operations =====

  defp perform_mutations(offspring, config) do
    Enum.map(offspring, fn genome ->
      case do_mutate(genome, config.mutation_rate) do
        {:ok, mutated} -> mutated
        {:error, _} -> genome
      end
    end)
  end

  # ===== Elitism =====

  defp select_elites(population, elite_count) do
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(elite_count)
  end

  # ===== Fitness Evaluation =====

  defp evaluate_population(genomes, task_type) do
    Enum.map(genomes, fn genome ->
      fitness = calculate_genome_fitness(genome, task_type)
      %{genome | fitness: fitness}
    end)
  end

  defp calculate_genome_fitness(genome, task_type) do
    # Get fitness from Darwin Engine if available
    case get_lineage_fitness(genome.lineage_id) do
      {:ok, fitness} ->
        fitness

      {:error, _} ->
        # Estimate fitness based on IR structure
        estimate_structural_fitness(genome.ir_case, task_type)
    end
  end

  defp estimate_structural_fitness(ir_case, _task_type) do
    # Heuristic fitness based on IR structure
    node_count = length(ir_case.nodes)
    edge_count = length(ir_case.edges)

    # Penalize overly complex or too simple structures
    complexity_score =
      cond do
        node_count < 3 -> 0.3
        node_count > 20 -> 0.5
        true -> 0.8
      end

    # Reward good connectivity
    connectivity_ratio = if node_count > 0, do: edge_count / node_count, else: 0
    connectivity_score = min(connectivity_ratio, 2.0) / 2.0

    # Combined score
    (complexity_score * 0.6 + connectivity_score * 0.4)
    |> Float.round(4)
  end

  # ===== Diversity Calculation =====

  defp calculate_diversity(population) do
    if length(population) < 2 do
      1.0
    else
      # Calculate structural diversity using node/edge variance
      node_counts = Enum.map(population, &length(&1.ir_case.nodes))
      edge_counts = Enum.map(population, &length(&1.ir_case.edges))
      fitness_values = Enum.map(population, & &1.fitness)

      node_variance = calculate_variance(node_counts)
      edge_variance = calculate_variance(edge_counts)
      fitness_variance = calculate_variance(fitness_values)

      # Normalize and combine
      diversity =
        (normalize_variance(node_variance, 100) * 0.3 +
           normalize_variance(edge_variance, 100) * 0.3 +
           normalize_variance(fitness_variance, 1.0) * 0.4)
        |> Float.round(4)

      diversity
    end
  end

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn v -> (v - mean) * (v - mean) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end

  defp normalize_variance(variance, max_expected) do
    min(variance / max_expected, 1.0)
  end

  # ===== Helper Functions =====

  defp get_lineages_for_task(task_type) do
    try do
      DarwinEngine.list_lineages(task_type: task_type)
    rescue
      _ -> []
    catch
      :exit, _ -> []
    end
  end

  defp get_lineage_fitness(lineage_id) do
    try do
      case DarwinEngine.get_stats(lineage_id) do
        {:ok, stats} -> {:ok, Map.get(stats, :raw_fitness_score, 0.0)}
        error -> error
      end
    rescue
      _ -> {:error, :not_found}
    catch
      :exit, _ -> {:error, :not_found}
    end
  end

  defp lineage_to_genome({lineage, stats}, generation) do
    %{
      ir_case: create_ir_case_from_lineage(lineage),
      lineage_id: lineage.id,
      fitness: stats.fitness_score,
      generation: generation,
      parents: if(lineage.origin, do: [lineage.origin], else: []),
      mutations: [],
      metadata: %{
        source: :lineage,
        original_version: lineage.version
      }
    }
  end

  defp create_ir_case_from_lineage(lineage) do
    # Create minimal IR case structure from lineage
    %IR.Case{
      case_id: lineage.ir_case_ref || generate_case_id(),
      version: lineage.version,
      pilot_scenario: lineage.task_type,
      nodes: [],
      edges: [],
      outputs: [],
      metadata: lineage.metadata || %{}
    }
  end

  defp generate_variants(base_genome, count) do
    case VariantGenerator.generate_variants(base_genome.ir_case, count: count) do
      {:ok, variants} ->
        Enum.map(variants, fn variant ->
          %{
            ir_case: variant.ir_case,
            lineage_id: generate_lineage_id(),
            fitness: 0.0,
            generation: 0,
            parents: [base_genome.lineage_id],
            mutations: variant.mutations_applied,
            metadata: %{
              source: :variant_generator,
              parent_case_id: variant.parent_case_id
            }
          }
        end)

      {:error, _} ->
        []
    end
  end

  defp create_seed_genomes(task_type, count) do
    Enum.map(1..count, fn i ->
      %{
        ir_case: create_minimal_ir_case(task_type, i),
        lineage_id: generate_lineage_id(),
        fitness: 0.0,
        generation: 0,
        parents: [],
        mutations: [],
        metadata: %{
          source: :seed,
          seed_index: i
        }
      }
    end)
  end

  defp create_minimal_ir_case(task_type, index) do
    %IR.Case{
      case_id: "#{task_type}_seed_#{index}_#{:erlang.system_time()}",
      version: "1.0.0",
      pilot_scenario: task_type,
      nodes: [
        %IR.Node{
          id: "start_#{index}",
          kind: :agent,
          name: "Initialize #{task_type}",
          op: "initialize",
          inputs: [],
          outputs: [%{artifact: "initialization_result", type: :json}],
          tags: ["start"],
          constraints: %{timeout_ms: 5000, max_retries: 3, required: true}
        },
        %IR.Node{
          id: "process_#{index}",
          kind: :agent,
          name: "Process #{task_type}",
          op: task_type,
          inputs: [%{from: "start_#{index}", artifact: "initialization_result"}],
          outputs: [%{artifact: "process_result", type: :json}],
          tags: ["main"],
          constraints: %{timeout_ms: 30_000, max_retries: 2, required: true}
        },
        %IR.Node{
          id: "finalize_#{index}",
          kind: :agent,
          name: "Finalize #{task_type}",
          op: "complete",
          inputs: [%{from: "process_#{index}", artifact: "process_result"}],
          outputs: [%{artifact: "final_result", type: :json}],
          tags: ["end"],
          constraints: %{timeout_ms: 5000, max_retries: 1, required: true}
        }
      ],
      edges: [
        %IR.Edge{from: "start_#{index}", to: "process_#{index}", kind: :data_flow, artifacts: []},
        %IR.Edge{from: "process_#{index}", to: "finalize_#{index}", kind: :data_flow, artifacts: []}
      ],
      outputs: [
        %{from: "finalize_#{index}", artifact: "final_result", as: "result"}
      ],
      metadata: %{
        created_by: "genetic_ir_engine",
        task_type: task_type
      }
    }
  end

  defp generate_lineage_id do
    "lin_mendel_#{:rand.uniform(1_000_000)}_#{:erlang.system_time()}"
  end

  defp generate_case_id do
    "case_#{:rand.uniform(1_000_000)}_#{:erlang.system_time()}"
  end
end
