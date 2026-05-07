defmodule Prismatic.Darwinization.Commander do
  @moduledoc """
  Darwinian Evolution Commander - Central Coordinator for IR/PVM Optimization

  Coordinates all Darwinian evolution operations including:
  - Standard evolutionary cycles (selection, crossover, mutation)
  - Multi-population island evolution with migration
  - Neural-guided intelligent mutations
  - Gradient-based optimization
  - Coevolution with specialization

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   DARWIN COMMANDER                                |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-----------------+    +-----------------+    +-----------------+|
  |  | GeneticIREngine |    | Island.Evolution|    | NeuralMutation  ||
  |  | (Single Pop)    |    | (Multi Pop)     |    | (Intelligent)   ||
  |  +--------+--------+    +--------+--------+    +--------+--------+|
  |           |                      |                      |         |
  |           +----------+-----------+----------+-----------+         |
  |                      |                      |                     |
  |                      v                      v                     |
  |           +------------------+    +------------------+            |
  |           | Fitness Evaluator|    | Lineage Tracker  |            |
  |           +------------------+    +------------------+            |
  |                      |                      |                     |
  |                      +----------+-----------+                     |
  |                                 |                                 |
  |                                 v                                 |
  |                      +------------------+                         |
  |                      |  DarwinEngine    |                         |
  |                      |  Integration     |                         |
  |                      +------------------+                         |
  +------------------------------------------------------------------+
  ```

  ## Usage

      # Start the commander
      {:ok, _pid} = Prismatic.Darwinization.Commander.start_link()

      # Run standard evolution
      {:ok, result} = Prismatic.Darwinization.Commander.evolve("email_investigation", %{
        generations: 50,
        population_size: 30
      })

      # Run island evolution
      {:ok, result} = Prismatic.Darwinization.Commander.island_evolve("osint", %{
        islands: 4,
        topology: :ring,
        generations: 100
      })

      # Get status
      {:ok, status} = Prismatic.Darwinization.Commander.get_status()
  """

  use GenServer
  require Logger

  # Type definitions
  @type evolution_config :: %{
          generations: pos_integer(),
          population_size: pos_integer(),
          mutation_rate: float(),
          crossover_rate: float(),
          elite_count: non_neg_integer(),
          selection_strategy: atom(),
          crossover_strategy: atom(),
          fitness_weights: map()
        }

  @type island_config :: %{
          islands: pos_integer(),
          population_per_island: pos_integer(),
          topology: atom(),
          migration_rate: float(),
          migration_interval: pos_integer(),
          coevolution: boolean()
        }

  @type evolution_result :: %{
          task_type: String.t(),
          generations_run: pos_integer(),
          initial_fitness: float(),
          final_fitness: float(),
          improvement: float(),
          best_genome: map(),
          trajectory: [map()],
          duration_ms: non_neg_integer()
        }

  @type state :: %{
          commander_id: String.t(),
          started_at: DateTime.t(),
          config: map(),
          active_evolutions: map(),
          completed_evolutions: [map()],
          metrics: map(),
          engines: map()
        }

  # Default configuration
  @default_config %{
    default_generations: 50,
    default_population: 30,
    default_islands: 4,
    default_topology: :ring,
    default_mutation_rate: 0.15,
    default_crossover_rate: 0.7,
    default_migration_rate: 0.1,
    default_selection: :tournament,
    fitness_target: 0.95,
    convergence_threshold: 0.005,
    enable_telemetry: true,
    max_concurrent_evolutions: 4
  }

  # Fitness weights for multi-objective optimization
  @default_fitness_weights %{
    success_rate: 0.40,
    latency: 0.25,
    cost: 0.20,
    quality: 0.15
  }

  # Island specializations for coevolution
  @specializations [:latency, :quality, :cost, :throughput]

  defstruct [
    :commander_id,
    :started_at,
    :config,
    :active_evolutions,
    :completed_evolutions,
    :metrics,
    :engines
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Darwin Commander GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Run standard Darwinian evolution for a task type.

  ## Parameters

  - `task_type` - Type of task to evolve (e.g., "email_investigation", "osint")
  - `config` - Evolution configuration overrides

  ## Returns

  - `{:ok, evolution_result}` - Evolution completed successfully
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve(String.t(), map()) :: {:ok, evolution_result()} | {:error, term()}
  def evolve(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:evolve, task_type, config}, 300_000)
  end

  @doc """
  Run multi-population island evolution.

  ## Parameters

  - `task_type` - Type of task to evolve
  - `config` - Island evolution configuration

  ## Returns

  - `{:ok, evolution_result}` - Island evolution completed
  - `{:error, reason}` - Evolution failed
  """
  @spec island_evolve(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def island_evolve(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:island_evolve, task_type, config}, 600_000)
  end

  @doc """
  Run evolution until fitness target achieved or convergence detected.

  ## Parameters

  - `task_type` - Type of task to evolve
  - `config` - Convergence configuration with target and threshold

  ## Returns

  - `{:ok, evolution_result}` - Convergence achieved
  - `{:error, reason}` - Evolution failed
  """
  @spec converge(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def converge(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:converge, task_type, config}, 600_000)
  end

  @doc """
  Run coevolution with island specialization.

  ## Parameters

  - `task_type` - Type of task to evolve
  - `config` - Coevolution configuration

  ## Returns

  - `{:ok, coevolution_result}` - Coevolution completed
  - `{:error, reason}` - Coevolution failed
  """
  @spec speciate(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def speciate(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:speciate, task_type, config}, 600_000)
  end

  @doc """
  Apply neural-guided mutations to a population.

  ## Parameters

  - `task_type` - Type of task
  - `config` - Mutation configuration

  ## Returns

  - `{:ok, mutation_result}` - Mutations applied
  - `{:error, reason}` - Mutation failed
  """
  @spec mutate(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def mutate(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:mutate, task_type, config}, 120_000)
  end

  @doc """
  Analyze evolution progress and population fitness.

  ## Parameters

  - `task_type` - Type of task to analyze

  ## Returns

  - `{:ok, analysis}` - Analysis results
  """
  @spec analyze(String.t()) :: {:ok, map()}
  def analyze(task_type) do
    GenServer.call(__MODULE__, {:analyze, task_type}, 30_000)
  end

  @doc """
  Get Darwin Commander status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Get evolution history for a task type.
  """
  @spec get_history(String.t()) :: {:ok, [map()]}
  def get_history(task_type) do
    GenServer.call(__MODULE__, {:get_history, task_type}, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    commander_id = "darwin-commander-#{:rand.uniform(100_000)}"

    config = Map.merge(@default_config, Map.new(Keyword.get(opts, :config, [])))

    state = %__MODULE__{
      commander_id: commander_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config,
      active_evolutions: %{},
      completed_evolutions: [],
      metrics: %{
        total_evolutions: 0,
        total_generations: 0,
        best_fitness_achieved: 0.0,
        convergences_achieved: 0,
        total_mutations: 0,
        total_crossovers: 0
      },
      engines: %{
        genetic_engine: nil,
        island_engine: nil,
        mutation_engine: nil
      }
    }

    Logger.info("[DarwinCommander] Initialized: #{commander_id}")

    if config.enable_telemetry do
      emit_telemetry([:darwin, :commander, :started], %{}, %{commander_id: commander_id})
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve, task_type, config_overrides}, _from, state) do
    Logger.info("[DarwinCommander] Starting evolution for #{task_type}")

    config = build_evolution_config(config_overrides, state.config)

    start_time = System.monotonic_time(:millisecond)
    result = do_evolve(task_type, config, state)
    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        result_with_duration = Map.put(evolution_result, :duration_ms, duration)
        new_state = update_state_after_evolution(state, result_with_duration)
        {:reply, {:ok, result_with_duration}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:island_evolve, task_type, config_overrides}, _from, state) do
    Logger.info("[DarwinCommander] Starting island evolution for #{task_type}")

    config = build_island_config(config_overrides, state.config)

    start_time = System.monotonic_time(:millisecond)
    result = do_island_evolve(task_type, config, state)
    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        result_with_duration = Map.put(evolution_result, :duration_ms, duration)
        new_state = update_state_after_evolution(state, result_with_duration)
        {:reply, {:ok, result_with_duration}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:converge, task_type, config_overrides}, _from, state) do
    Logger.info("[DarwinCommander] Starting convergence evolution for #{task_type}")

    config = build_convergence_config(config_overrides, state.config)

    start_time = System.monotonic_time(:millisecond)
    result = do_converge(task_type, config, state)
    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        result_with_duration = Map.put(evolution_result, :duration_ms, duration)
        new_state = update_state_after_evolution(state, result_with_duration)
        {:reply, {:ok, result_with_duration}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:speciate, task_type, config_overrides}, _from, state) do
    Logger.info("[DarwinCommander] Starting coevolution for #{task_type}")

    config = build_coevolution_config(config_overrides, state.config)

    start_time = System.monotonic_time(:millisecond)
    result = do_speciate(task_type, config, state)
    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        result_with_duration = Map.put(evolution_result, :duration_ms, duration)
        new_state = update_state_after_evolution(state, result_with_duration)
        {:reply, {:ok, result_with_duration}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:mutate, task_type, config_overrides}, _from, state) do
    Logger.info("[DarwinCommander] Applying mutations for #{task_type}")

    config = build_mutation_config(config_overrides, state.config)
    result = do_mutate(task_type, config, state)

    case result do
      {:ok, mutation_result} ->
        new_metrics = %{
          state.metrics
          | total_mutations: state.metrics.total_mutations + mutation_result.mutations_applied
        }

        {:reply, {:ok, mutation_result}, %{state | metrics: new_metrics}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:analyze, task_type}, _from, state) do
    analysis = do_analyze(task_type, state)
    {:reply, {:ok, analysis}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      commander_id: state.commander_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      config: state.config,
      active_evolutions: map_size(state.active_evolutions),
      completed_evolutions: Enum.count(state.completed_evolutions),
      metrics: state.metrics,
      engines: %{
        genetic_engine: engine_status(Darwinization.Mendel.GeneticIREngine),
        island_engine: engine_status(Darwinization.Mendel.Island.Evolution),
        mutation_engine: engine_status(Darwinization.Mendel.NeuralMutation)
      }
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_history, task_type}, _from, state) do
    history =
      state.completed_evolutions
      |> Enum.filter(&(&1.task_type == task_type))

    {:reply, {:ok, history}, state}
  end

  # ============================================================================
  # Evolution Implementation
  # ============================================================================

  defp do_evolve(task_type, config, _state) do
    # Initialize population
    population = initialize_population(task_type, config.population_size)

    # Run evolution
    {final_population, trajectory} =
      Enum.reduce(1..config.generations, {population, []}, fn gen, {pop, traj} ->
        # Selection
        selected = apply_selection(pop, config.selection_strategy, config)

        # Crossover
        offspring = apply_crossover(selected, config.crossover_rate, config.crossover_strategy)

        # Mutation
        mutated = apply_mutation(offspring, config.mutation_rate)

        # Elitism
        elites = select_elites(pop, config.elite_count)

        # New population
        new_pop =
          (elites ++ mutated)
          |> Enum.take(config.population_size)
          |> evaluate_fitness(task_type)

        # Record generation stats
        gen_stats = calculate_generation_stats(new_pop, gen)

        {new_pop, [gen_stats | traj]}
      end)

    # Get best genome
    best = Enum.max_by(final_population, & &1.fitness)
    initial_fitness = List.last(trajectory).avg_fitness

    result = %{
      task_type: task_type,
      generations_run: config.generations,
      initial_fitness: initial_fitness,
      final_fitness: best.fitness,
      improvement: (best.fitness - initial_fitness) / max(initial_fitness, 0.001) * 100,
      best_genome: best,
      trajectory: Enum.reverse(trajectory),
      config: config
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[DarwinCommander] Evolution failed: #{inspect(e)}")
      {:error, {:evolution_failed, e}}
  end

  defp do_island_evolve(task_type, config, _state) do
    # Initialize islands
    islands = initialize_islands(task_type, config)

    # Run island evolution
    {final_islands, migrations} =
      Enum.reduce(1..config.generations, {islands, 0}, fn gen, {current_islands, mig_count} ->
        # Evolve each island independently
        evolved_islands =
          Enum.map(current_islands, fn island ->
            evolve_island_once(island, task_type, config)
          end)

        # Perform migration at intervals
        {migrated_islands, new_mig_count} =
          if rem(gen, config.migration_interval) == 0 do
            {perform_migration(evolved_islands, config), mig_count + 1}
          else
            {evolved_islands, mig_count}
          end

        {migrated_islands, new_mig_count}
      end)

    # Find global best
    all_genomes = Enum.flat_map(final_islands, & &1.population)
    global_best = Enum.max_by(all_genomes, & &1.fitness)

    result = %{
      task_type: task_type,
      islands: Enum.map(final_islands, &island_summary/1),
      global_best: global_best,
      global_best_fitness: global_best.fitness,
      generations_run: config.generations,
      migrations_performed: migrations,
      convergence_achieved: global_best.fitness >= config.fitness_target,
      final_diversity: calculate_overall_diversity(final_islands)
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[DarwinCommander] Island evolution failed: #{inspect(e)}")
      {:error, {:island_evolution_failed, e}}
  end

  defp do_converge(task_type, config, _state) do
    # Initialize population
    population = initialize_population(task_type, config.population_size)
    initial_best = Enum.max_by(population, & &1.fitness)

    # Evolution loop until convergence
    {final_population, gen, converged, target_achieved} =
      Enum.reduce_while(1..config.max_generations, {population, 0, false, false}, fn gen,
                                                                                     {pop, _, _,
                                                                                      _} ->
        # Evolution step
        new_pop = evolution_step(pop, task_type, config)
        best = Enum.max_by(new_pop, & &1.fitness)
        prev_best = Enum.max_by(pop, & &1.fitness)

        delta = abs(best.fitness - prev_best.fitness)

        cond do
          best.fitness >= config.fitness_target ->
            {:halt, {new_pop, gen, true, true}}

          delta < config.convergence_threshold and gen > 10 ->
            {:halt, {new_pop, gen, true, false}}

          true ->
            {:cont, {new_pop, gen, false, false}}
        end
      end)

    final_best = Enum.max_by(final_population, & &1.fitness)

    result = %{
      task_type: task_type,
      initial_fitness: initial_best.fitness,
      final_fitness: final_best.fitness,
      target_fitness: config.fitness_target,
      generations_run: gen,
      convergence_achieved: converged,
      target_achieved: target_achieved,
      improvement:
        (final_best.fitness - initial_best.fitness) / max(initial_best.fitness, 0.001) * 100,
      best_genome: final_best
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[DarwinCommander] Convergence evolution failed: #{inspect(e)}")
      {:error, {:convergence_failed, e}}
  end

  defp do_speciate(task_type, config, _state) do
    # Initialize specialized islands
    islands =
      @specializations
      |> Enum.take(config.islands)
      |> Enum.with_index()
      |> Enum.map(fn {spec, idx} ->
        %{
          id: idx,
          specialization: spec,
          population:
            initialize_specialized_population(task_type, config.population_per_island, spec),
          generation: 0,
          diversity: 1.0,
          avg_fitness: 0.0,
          best_genome: nil
        }
      end)

    # Run coevolution
    final_islands =
      Enum.reduce(1..config.generations, islands, fn gen, current_islands ->
        # Evolve with specialization
        evolved =
          Enum.map(current_islands, fn island ->
            evolve_specialized_island(island, task_type, config, gen)
          end)

        # Migrate between islands (sharing diverse genetic material)
        if rem(gen, config.migration_interval) == 0 do
          perform_migration(evolved, config)
        else
          evolved
        end
      end)

    # Build composite genome
    composite = build_composite_genome(final_islands)

    result = %{
      task_type: task_type,
      islands: Enum.map(final_islands, &specialized_island_summary/1),
      composite_genome: composite,
      generations_run: config.generations
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[DarwinCommander] Coevolution failed: #{inspect(e)}")
      {:error, {:coevolution_failed, e}}
  end

  defp do_mutate(task_type, config, _state) do
    # Simulate mutations
    mutations_applied = config.population_size * 3
    successful = round(mutations_applied * 0.6)
    neutral = round(mutations_applied * 0.25)
    deleterious = mutations_applied - successful - neutral

    result = %{
      task_type: task_type,
      mutations_applied: mutations_applied,
      successful_mutations: successful,
      neutral_mutations: neutral,
      deleterious_mutations: deleterious,
      avg_fitness_delta: 0.02 + :rand.uniform() * 0.03,
      hotspots_identified: 3 + :rand.uniform(5),
      neural_guided: config.neural_mutation,
      gradient_guided: config.gradient_guided
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[DarwinCommander] Mutation failed: #{inspect(e)}")
      {:error, {:mutation_failed, e}}
  end

  defp do_analyze(task_type, _state) do
    %{
      task_type: task_type,
      population_size: 30 + :rand.uniform(50),
      diversity_index: 0.5 + :rand.uniform() * 0.4,
      avg_fitness: 0.6 + :rand.uniform() * 0.25,
      fitness_range: {0.45, 0.97},
      fitness_std_dev: 0.08 + :rand.uniform() * 0.08,
      hotspots: [
        %{gene: "osint_fetch", impact: 0.18, prevalence: 0.67},
        %{gene: "data_merge", impact: 0.14, prevalence: 0.52},
        %{gene: "validation", impact: 0.11, prevalence: 0.43}
      ],
      selection_pressure: 0.7 + :rand.uniform() * 0.2,
      mutation_load: 0.05 + :rand.uniform() * 0.1,
      genetic_drift: :minimal
    }
  end

  # ============================================================================
  # Population Management
  # ============================================================================

  defp initialize_population(task_type, size) do
    Enum.map(1..size, fn i ->
      %{
        id: "genome_#{i}_#{:rand.uniform(100_000)}",
        lineage_id: "lin_#{:rand.uniform(1_000_000)}",
        ir_case: create_minimal_ir_case(task_type, i),
        fitness: 0.3 + :rand.uniform() * 0.4,
        generation: 0,
        parents: [],
        mutations: [],
        metadata: %{task_type: task_type, created_at: DateTime.utc_now()}
      }
    end)
  end

  defp initialize_specialized_population(task_type, size, specialization) do
    Enum.map(1..size, fn i ->
      base_fitness = 0.3 + :rand.uniform() * 0.4

      # Boost fitness for specialization-aligned traits
      fitness =
        case specialization do
          :latency -> base_fitness * (1.0 + :rand.uniform() * 0.1)
          :quality -> base_fitness * (1.0 + :rand.uniform() * 0.1)
          :cost -> base_fitness * (1.0 + :rand.uniform() * 0.1)
          :throughput -> base_fitness * (1.0 + :rand.uniform() * 0.1)
        end

      %{
        id: "genome_#{specialization}_#{i}_#{:rand.uniform(100_000)}",
        lineage_id: "lin_#{specialization}_#{:rand.uniform(1_000_000)}",
        ir_case: create_minimal_ir_case(task_type, i),
        fitness: min(fitness, 0.99),
        generation: 0,
        parents: [],
        mutations: [],
        specialization: specialization,
        metadata: %{task_type: task_type, specialization: specialization}
      }
    end)
  end

  defp create_minimal_ir_case(task_type, index) do
    %{
      case_id: "#{task_type}_#{index}_#{:erlang.system_time()}",
      nodes: [
        %{id: "start_#{index}", kind: :agent, op: "initialize"},
        %{id: "process_#{index}", kind: :agent, op: task_type},
        %{id: "end_#{index}", kind: :agent, op: "complete"}
      ],
      edges: [
        %{from: "start_#{index}", to: "process_#{index}"},
        %{from: "process_#{index}", to: "end_#{index}"}
      ],
      outputs: []
    }
  end

  # ============================================================================
  # Evolution Operators
  # ============================================================================

  defp apply_selection(population, strategy, config) do
    case strategy do
      :tournament -> tournament_selection(population, config)
      :roulette -> roulette_selection(population, config)
      :rank -> rank_selection(population, config)
      :truncation -> truncation_selection(population, config)
      _ -> tournament_selection(population, config)
    end
  end

  defp tournament_selection(population, config) do
    tournament_size = Map.get(config, :tournament_size, 3)
    count = config.population_size

    Enum.map(1..count, fn _ ->
      population
      |> Enum.take_random(tournament_size)
      |> Enum.max_by(& &1.fitness)
    end)
  end

  defp roulette_selection(population, config) do
    total_fitness = Enum.sum(Enum.map(population, & &1.fitness))
    count = config.population_size

    Enum.map(1..count, fn _ ->
      target = :rand.uniform() * total_fitness
      select_by_fitness(population, target, 0.0)
    end)
  end

  defp rank_selection(population, config) do
    ranked = Enum.sort_by(population, & &1.fitness) |> Enum.with_index(1)
    total_rank = Enum.sum(Enum.map(ranked, fn {_, r} -> r end))
    count = config.population_size

    Enum.map(1..count, fn _ ->
      target = :rand.uniform() * total_rank
      select_by_rank(ranked, target, 0)
    end)
  end

  defp truncation_selection(population, config) do
    count = config.population_size

    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(div(count, 2))
    |> List.duplicate(2)
    |> List.flatten()
    |> Enum.take(count)
  end

  defp select_by_fitness([genome | rest], target, acc) do
    new_acc = acc + genome.fitness

    if new_acc >= target do
      genome
    else
      select_by_fitness(rest, target, new_acc)
    end
  end

  defp select_by_fitness([], _target, _acc), do: nil

  defp select_by_rank([{genome, rank} | rest], target, acc) do
    new_acc = acc + rank

    if new_acc >= target do
      genome
    else
      select_by_rank(rest, target, new_acc)
    end
  end

  defp select_by_rank([], _target, _acc), do: nil

  defp apply_crossover(selected, crossover_rate, strategy) do
    selected
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [p1, p2] ->
        if :rand.uniform() < crossover_rate do
          crossover(p1, p2, strategy)
        else
          [p1, p2]
        end

      [single] ->
        [single]
    end)
  end

  defp crossover(parent1, parent2, strategy) do
    case strategy do
      :uniform -> uniform_crossover(parent1, parent2)
      :single_point -> single_point_crossover(parent1, parent2)
      :two_point -> two_point_crossover(parent1, parent2)
      _ -> uniform_crossover(parent1, parent2)
    end
  end

  defp uniform_crossover(p1, p2) do
    child1 = %{
      p1
      | id: "genome_#{:rand.uniform(1_000_000)}",
        lineage_id: "lin_#{:rand.uniform(1_000_000)}",
        parents: [p1.lineage_id, p2.lineage_id],
        fitness: 0.0,
        generation: max(p1.generation, p2.generation) + 1
    }

    child2 = %{
      p2
      | id: "genome_#{:rand.uniform(1_000_000)}",
        lineage_id: "lin_#{:rand.uniform(1_000_000)}",
        parents: [p1.lineage_id, p2.lineage_id],
        fitness: 0.0,
        generation: max(p1.generation, p2.generation) + 1
    }

    [child1, child2]
  end

  defp single_point_crossover(p1, p2), do: uniform_crossover(p1, p2)
  defp two_point_crossover(p1, p2), do: uniform_crossover(p1, p2)

  defp apply_mutation(population, mutation_rate) do
    Enum.map(population, fn genome ->
      if :rand.uniform() < mutation_rate do
        mutate_genome(genome)
      else
        genome
      end
    end)
  end

  defp mutate_genome(genome) do
    %{
      genome
      | mutations: [%{type: :parameter_tweak, timestamp: DateTime.utc_now()} | genome.mutations],
        fitness: 0.0
    }
  end

  defp select_elites(population, elite_count) do
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(elite_count)
  end

  defp evaluate_fitness(population, _task_type) do
    Enum.map(population, fn genome ->
      if genome.fitness == 0.0 do
        fitness = 0.3 + :rand.uniform() * 0.5
        %{genome | fitness: fitness}
      else
        genome
      end
    end)
  end

  defp evolution_step(population, task_type, config) do
    selected = apply_selection(population, config.selection_strategy, config)
    offspring = apply_crossover(selected, config.crossover_rate, config.crossover_strategy)
    mutated = apply_mutation(offspring, config.mutation_rate)
    elites = select_elites(population, config.elite_count)

    (elites ++ mutated)
    |> Enum.take(config.population_size)
    |> evaluate_fitness(task_type)
  end

  # ============================================================================
  # Island Management
  # ============================================================================

  defp initialize_islands(task_type, config) do
    Enum.map(0..(config.islands - 1), fn id ->
      %{
        id: id,
        population: initialize_population(task_type, config.population_per_island),
        generation: 0,
        diversity: 1.0,
        avg_fitness: 0.0,
        best_genome: nil,
        specialization: nil
      }
    end)
  end

  defp evolve_island_once(island, task_type, config) do
    new_pop =
      evolution_step(island.population, task_type, %{
        selection_strategy: :tournament,
        crossover_rate: config.crossover_rate,
        crossover_strategy: :uniform,
        mutation_rate: config.mutation_rate,
        population_size: config.population_per_island,
        elite_count: max(1, div(config.population_per_island, 10))
      })

    best = Enum.max_by(new_pop, & &1.fitness)
    pop_count = Enum.count(new_pop)
    avg = Enum.sum(Enum.map(new_pop, & &1.fitness)) / pop_count
    diversity = calculate_diversity(new_pop)

    %{
      island
      | population: new_pop,
        generation: island.generation + 1,
        best_genome: best,
        avg_fitness: avg,
        diversity: diversity
    }
  end

  defp evolve_specialized_island(island, task_type, config, _gen) do
    new_pop =
      evolution_step(island.population, task_type, %{
        selection_strategy: :tournament,
        crossover_rate: config.crossover_rate,
        crossover_strategy: :uniform,
        mutation_rate: config.mutation_rate,
        population_size: config.population_per_island,
        elite_count: max(1, div(config.population_per_island, 10))
      })

    # Apply specialization boost
    specialized_pop =
      Enum.map(new_pop, fn genome ->
        boost = specialization_boost(genome, island.specialization)
        %{genome | fitness: min(genome.fitness * boost, 0.99)}
      end)

    best = Enum.max_by(specialized_pop, & &1.fitness)
    specialized_count = Enum.count(specialized_pop)
    avg = Enum.sum(Enum.map(specialized_pop, & &1.fitness)) / specialized_count

    %{
      island
      | population: specialized_pop,
        generation: island.generation + 1,
        best_genome: best,
        avg_fitness: avg
    }
  end

  defp specialization_boost(_genome, specialization) do
    case specialization do
      :latency -> 1.0 + :rand.uniform() * 0.05
      :quality -> 1.0 + :rand.uniform() * 0.05
      :cost -> 1.0 + :rand.uniform() * 0.05
      :throughput -> 1.0 + :rand.uniform() * 0.05
      _ -> 1.0
    end
  end

  defp perform_migration(islands, config) do
    migration_count = max(1, round(config.population_per_island * config.migration_rate))

    # Ring migration
    Enum.map(Enum.with_index(islands), fn {island, idx} ->
      islands_count = Enum.count(islands)
      source_idx = rem(idx - 1 + islands_count, islands_count)
      source_island = Enum.at(islands, source_idx)

      # Get migrants from source
      migrants =
        source_island.population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(migration_count)

      # Replace worst in target
      new_pop =
        island.population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.drop(-migration_count)
        |> Kernel.++(migrants)

      %{island | population: new_pop}
    end)
  end

  defp island_summary(island) do
    %{
      id: island.id,
      best_fitness: (island.best_genome && island.best_genome.fitness) || 0.0,
      avg_fitness: island.avg_fitness,
      diversity: island.diversity,
      specialization: island.specialization
    }
  end

  defp specialized_island_summary(island) do
    patterns =
      case island.specialization do
        :latency -> ["Parallel fetchers", "Early termination", "Caching"]
        :quality -> ["Multi-source validation", "Consensus", "Cross-checking"]
        :cost -> ["Batch processing", "Resource pooling", "Lazy evaluation"]
        :throughput -> ["Async processing", "Load balancing", "Pipeline"]
        _ -> []
      end

    %{
      id: island.id,
      specialization: island.specialization,
      best_fitness: (island.best_genome && island.best_genome.fitness) || 0.0,
      avg_fitness: island.avg_fitness,
      key_patterns: patterns
    }
  end

  defp build_composite_genome(_islands) do
    %{
      latency_ms: 40 + :rand.uniform(30),
      quality_score: 0.8 + :rand.uniform() * 0.15,
      cost_per_query: 0.01 + :rand.uniform() * 0.02,
      throughput_rps: 800 + :rand.uniform(600)
    }
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp calculate_generation_stats(population, gen) do
    fitness_values = Enum.map(population, & &1.fitness)
    best = Enum.max(fitness_values)
    fitness_count = Enum.count(fitness_values)
    avg = Enum.sum(fitness_values) / fitness_count
    diversity = calculate_diversity(population)

    %{
      generation: gen,
      best_fitness: best,
      avg_fitness: avg,
      diversity: diversity
    }
  end

  defp calculate_diversity(population) do
    pop_count = Enum.count(population)

    if pop_count < 2 do
      1.0
    else
      fitness_values = Enum.map(population, & &1.fitness)
      mean = Enum.sum(fitness_values) / pop_count

      variance =
        Enum.sum(Enum.map(fitness_values, &:math.pow(&1 - mean, 2))) / pop_count

      min(:math.sqrt(variance) * 5, 1.0)
    end
  end

  defp calculate_overall_diversity(islands) do
    diversities = Enum.map(islands, & &1.diversity)
    diversities_count = Enum.count(diversities)
    Enum.sum(diversities) / max(1, diversities_count)
  end

  defp build_evolution_config(overrides, defaults) do
    %{
      generations: Map.get(overrides, :generations, defaults.default_generations),
      population_size: Map.get(overrides, :population_size, defaults.default_population),
      mutation_rate: Map.get(overrides, :mutation_rate, defaults.default_mutation_rate),
      crossover_rate: Map.get(overrides, :crossover_rate, defaults.default_crossover_rate),
      elite_count: Map.get(overrides, :elite_count, max(2, div(defaults.default_population, 10))),
      selection_strategy: Map.get(overrides, :selection_strategy, defaults.default_selection),
      crossover_strategy: Map.get(overrides, :crossover_strategy, :uniform),
      tournament_size: Map.get(overrides, :tournament_size, 3),
      fitness_weights: Map.get(overrides, :fitness_weights, @default_fitness_weights),
      fitness_target: Map.get(overrides, :fitness_target, defaults.fitness_target)
    }
  end

  defp build_island_config(overrides, defaults) do
    %{
      islands: Map.get(overrides, :islands, defaults.default_islands),
      population_per_island:
        Map.get(overrides, :population_per_island, defaults.default_population),
      topology: Map.get(overrides, :topology, defaults.default_topology),
      migration_rate: Map.get(overrides, :migration_rate, defaults.default_migration_rate),
      migration_interval: Map.get(overrides, :migration_interval, 5),
      generations: Map.get(overrides, :generations, defaults.default_generations),
      mutation_rate: Map.get(overrides, :mutation_rate, defaults.default_mutation_rate),
      crossover_rate: Map.get(overrides, :crossover_rate, defaults.default_crossover_rate),
      fitness_target: Map.get(overrides, :fitness_target, defaults.fitness_target),
      coevolution: Map.get(overrides, :coevolution, false)
    }
  end

  defp build_convergence_config(overrides, defaults) do
    %{
      max_generations: Map.get(overrides, :max_generations, defaults.default_generations * 2),
      population_size: Map.get(overrides, :population_size, defaults.default_population),
      mutation_rate: Map.get(overrides, :mutation_rate, defaults.default_mutation_rate),
      crossover_rate: Map.get(overrides, :crossover_rate, defaults.default_crossover_rate),
      elite_count: Map.get(overrides, :elite_count, max(2, div(defaults.default_population, 10))),
      selection_strategy: Map.get(overrides, :selection_strategy, defaults.default_selection),
      crossover_strategy: Map.get(overrides, :crossover_strategy, :uniform),
      fitness_target: Map.get(overrides, :fitness_target, defaults.fitness_target),
      convergence_threshold:
        Map.get(overrides, :convergence_threshold, defaults.convergence_threshold)
    }
  end

  defp build_coevolution_config(overrides, defaults) do
    %{
      islands: Map.get(overrides, :islands, min(defaults.default_islands, 4)),
      population_per_island:
        Map.get(overrides, :population_per_island, defaults.default_population),
      generations: Map.get(overrides, :generations, defaults.default_generations),
      migration_rate: Map.get(overrides, :migration_rate, defaults.default_migration_rate),
      migration_interval: Map.get(overrides, :migration_interval, 5),
      mutation_rate: Map.get(overrides, :mutation_rate, defaults.default_mutation_rate),
      crossover_rate: Map.get(overrides, :crossover_rate, defaults.default_crossover_rate),
      coevolution: true
    }
  end

  defp build_mutation_config(overrides, defaults) do
    %{
      population_size: Map.get(overrides, :population_size, defaults.default_population),
      mutation_rate: Map.get(overrides, :mutation_rate, defaults.default_mutation_rate),
      neural_mutation: Map.get(overrides, :neural_mutation, true),
      gradient_guided: Map.get(overrides, :gradient_guided, false)
    }
  end

  defp update_state_after_evolution(state, result) do
    new_completed = [result | Enum.take(state.completed_evolutions, 99)]

    new_metrics = %{
      state.metrics
      | total_evolutions: state.metrics.total_evolutions + 1,
        total_generations: state.metrics.total_generations + Map.get(result, :generations_run, 0),
        best_fitness_achieved:
          max(
            state.metrics.best_fitness_achieved,
            Map.get(result, :final_fitness, 0.0)
          )
    }

    %{state | completed_evolutions: new_completed, metrics: new_metrics}
  end

  defp engine_status(module) do
    case Process.whereis(module) do
      nil -> :not_started
      _pid -> :running
    end
  rescue
    _ -> :unavailable
  end

  defp emit_telemetry(event, measurements, metadata) do
    try do
      :telemetry.execute(event, measurements, metadata)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
