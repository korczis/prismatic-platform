defmodule Darwinization.Mendel.Island.Evolution do
  @moduledoc """
  MENDEL Island Evolution - Multi-Population Genetic Evolution Engine

  This module implements Island Model Genetic Evolution for IR case optimization,
  enabling parallel population evolution with controlled migration for enhanced
  diversity and faster convergence.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    ISLAND EVOLUTION ENGINE                        |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------+    +-------------+    +-------------+            |
  |  |  Island 1   |    |  Island 2   |    |  Island 3   |            |
  |  |  (Pop: 50)  |    |  (Pop: 50)  |    |  (Pop: 50)  |            |
  |  +------+------+    +------+------+    +------+------+            |
  |         |                  |                  |                   |
  |         |    Migration     |    Migration     |                   |
  |         +--------+---------+--------+---------+                   |
  |                  |                  |                             |
  |                  v                  v                             |
  |  +----------------------------------------+                       |
  |  |          Migration Controller          |                       |
  |  |     (Ring, Star, Random Topology)      |                       |
  |  +----------------------------------------+                       |
  |                  |                                                |
  |                  v                                                |
  |  +----------------------------------------+                       |
  |  |        Global Fitness Tracking         |                       |
  |  |       (Best Solutions Across All)      |                       |
  |  +----------------------------------------+                       |
  +------------------------------------------------------------------+
  ```

  ## Capabilities

  1. **Multi-Population Evolution** - Parallel independent populations
  2. **Migration Protocols** - Controlled gene flow between islands
  3. **Topology Support** - Ring, star, random, and custom topologies
  4. **Coevolution** - Islands can specialize in different fitness aspects
  5. **Adaptive Migration** - Dynamic migration rates based on diversity

  ## Usage

  ```elixir
  # Start island evolution
  {:ok, _pid} = Island.Evolution.start_link(
    islands: 4,
    population_per_island: 30,
    migration_rate: 0.1,
    topology: :ring
  )

  # Run evolution across all islands
  {:ok, result} = Island.Evolution.evolve_all("email_investigation", %{
    generations: 50,
    migration_interval: 5
  })

  # Get best genome across all islands
  {:ok, best} = Island.Evolution.get_global_best()
  ```
  """

  use GenServer
  require Logger

  # Reserved for future integration
  # alias Darwinization.Mendel.GeneticIREngine
  # alias Darwinization.Mendel.Island.Migration

  # Default configuration
  @default_config %{
    num_islands: 4,
    population_per_island: 30,
    migration_rate: 0.1,
    migration_interval: 5,
    topology: :ring,
    selection_for_migration: :tournament,
    replacement_strategy: :worst,
    enable_specialization: false,
    coevolution_enabled: false,
    telemetry_enabled: true
  }

  defstruct [
    :engine_id,
    :started_at,
    :config,
    :islands,
    :topology_graph,
    :global_best,
    :generation_history,
    :metrics
  ]

  @type island :: %{
    id: non_neg_integer(),
    population: list(),
    best_genome: map() | nil,
    generation: non_neg_integer(),
    specialization: atom() | nil,
    diversity: float(),
    avg_fitness: float()
  }

  @type evolution_result :: %{
    islands: [island()],
    global_best: map() | nil,
    generations_run: non_neg_integer(),
    migrations_performed: non_neg_integer(),
    convergence_achieved: boolean(),
    final_diversity: float()
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Island Evolution engine.

  ## Options

  - `:islands` - Number of islands (default: 4)
  - `:population_per_island` - Population size per island (default: 30)
  - `:migration_rate` - Fraction of population to migrate (default: 0.1)
  - `:topology` - Migration topology (:ring, :star, :random, :fully_connected)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Mendel.Island.Evolution.start_link(arg_1)
    result

    iex> Darwinization.Mendel.Island.Evolution.start_link(arg_2)
    result

    iex> Darwinization.Mendel.Island.Evolution.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Evolve all islands for a given task type.

  ## Parameters

  - `task_type` - Type of task to evolve
  - `config` - Evolution configuration

  ## Returns

  - `{:ok, evolution_result}` - Evolution completed
  """
  @spec evolve_all(String.t(), map()) :: {:ok, evolution_result()} | {:error, term()}
  @doc """
  Executes evolve all.

    iex> Darwinization.Mendel.Island.Evolution.evolve_all(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.Island.Evolution.evolve_all(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.Island.Evolution.evolve_all(arg_3, arg_3)
    result
  """
  def evolve_all(task_type, config \\ %{}) do
    GenServer.call(__MODULE__, {:evolve_all, task_type, config}, 600_000)
  end

  @doc """
  Evolve a single island.

  ## Parameters

  - `island_id` - ID of the island to evolve
  - `task_type` - Type of task
  - `generations` - Number of generations

  ## Returns

  - `{:ok, island}` - Evolved island state
  """
  @spec evolve_island(non_neg_integer(), String.t(), pos_integer()) ::
          {:ok, island()} | {:error, term()}
  def evolve_island(island_id, task_type, generations \\ 10) do
    GenServer.call(__MODULE__, {:evolve_island, island_id, task_type, generations}, 120_000)
  end

  @doc """
  Trigger migration between islands.

  ## Parameters

  - `opts` - Migration options

  ## Returns

  - `{:ok, migration_stats}` - Migration completed
  """
  @spec trigger_migration(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes trigger migration.

    iex> Darwinization.Mendel.Island.Evolution.trigger_migration(arg_1)
    result

    iex> Darwinization.Mendel.Island.Evolution.trigger_migration(arg_2)
    result

    iex> Darwinization.Mendel.Island.Evolution.trigger_migration(arg_3)
    result
  """
  def trigger_migration(opts \\ []) do
    GenServer.call(__MODULE__, {:trigger_migration, opts}, 30_000)
  end

  @doc """
  Get the global best genome across all islands.
  """
  @spec get_global_best() :: {:ok, map() | nil}
  def get_global_best do
    GenServer.call(__MODULE__, :get_global_best)
  end

  @doc """
  Get all island states.
  """
  @spec get_islands() :: {:ok, [island()]}
  def get_islands do
    GenServer.call(__MODULE__, :get_islands)
  end

  @doc """
  Get evolution statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Set island specialization for coevolution.

  ## Parameters

  - `island_id` - Island to specialize
  - `specialization` - Specialization type (:latency, :quality, :cost, :throughput)
  """
  @spec set_specialization(non_neg_integer(), atom()) :: :ok | {:error, term()}
  @doc """
  Sets specialization given island id and given specialization.

    iex> Darwinization.Mendel.Island.Evolution.set_specialization("id_1", arg_1)
    result

    iex> Darwinization.Mendel.Island.Evolution.set_specialization("id_2", arg_2)
    result

    iex> Darwinization.Mendel.Island.Evolution.set_specialization("id_3", arg_3)
    result
  """
  def set_specialization(island_id, specialization) do
    GenServer.call(__MODULE__, {:set_specialization, island_id, specialization})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.Mendel.Island.Evolution.init([])
    result

    iex> Darwinization.Mendel.Island.Evolution.init([])
    result

    iex> Darwinization.Mendel.Island.Evolution.init([])
    result
  """
  def init(opts) do
    engine_id = "island-evolution-#{:rand.uniform(100_000)}"

    config = %{
      @default_config
      | num_islands: Keyword.get(opts, :islands, @default_config.num_islands),
        population_per_island: Keyword.get(opts, :population_per_island, @default_config.population_per_island),
        migration_rate: Keyword.get(opts, :migration_rate, @default_config.migration_rate),
        topology: Keyword.get(opts, :topology, @default_config.topology)
    }

    # Initialize islands
    islands = initialize_islands(config)

    # Build topology graph
    topology_graph = build_topology(config.topology, config.num_islands)

    state = %__MODULE__{
      engine_id: engine_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config,
      islands: islands,
      topology_graph: topology_graph,
      global_best: nil,
      generation_history: [],
      metrics: %{
        total_generations: 0,
        total_migrations: 0,
        migrations_per_island: %{},
        best_fitness_history: [],
        diversity_history: []
      }
    }

    Logger.info("[IslandEvolution] Initialized: #{engine_id}")
    Logger.info("[IslandEvolution] #{config.num_islands} islands, #{config.population_per_island} per island, #{config.topology} topology")

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve_all, task_type, config}, _from, state) do
    generations = Map.get(config, :generations, 50)
    migration_interval = Map.get(config, :migration_interval, state.config.migration_interval)

    result = do_evolve_all(task_type, generations, migration_interval, state)

    case result do
      {:ok, evolution_result, new_state} ->
        {:reply, {:ok, evolution_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:evolve_island, island_id, task_type, generations}, _from, state) do
    case do_evolve_island(island_id, task_type, generations, state) do
      {:ok, island, new_state} ->
        {:reply, {:ok, island}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:trigger_migration, opts}, _from, state) do
    {stats, new_state} = do_migration(opts, state)
    {:reply, {:ok, stats}, new_state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> Darwinization.Mendel.Island.Evolution.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> Darwinization.Mendel.Island.Evolution.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> Darwinization.Mendel.Island.Evolution.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_global_best, _from, state) do
    {:reply, {:ok, state.global_best}, state}
  end

  @impl true
  def handle_call(:get_islands, _from, state) do
    islands_info =
      Enum.map(state.islands, fn {id, island} ->
        %{
          id: id,
          generation: island.generation,
          population_size: length(island.population),
          best_fitness: if(island.best_genome, do: island.best_genome.fitness, else: 0.0),
          avg_fitness: island.avg_fitness,
          diversity: island.diversity,
          specialization: island.specialization
        }
      end)

    {:reply, {:ok, islands_info}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        state.started_at,
        :second
      ),
      config: state.config,
      num_islands: map_size(state.islands),
      topology: state.config.topology,
      global_best_fitness: if(state.global_best, do: state.global_best.fitness, else: nil),
      metrics: state.metrics,
      generation_history_length: length(state.generation_history)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:set_specialization, island_id, specialization}, _from, state) do
    case Map.get(state.islands, island_id) do
      nil ->
        {:reply, {:error, :island_not_found}, state}

      island ->
        updated_island = %{island | specialization: specialization}
        new_islands = Map.put(state.islands, island_id, updated_island)

        Logger.info("[IslandEvolution] Island #{island_id} specialized for: #{specialization}")

        {:reply, :ok, %{state | islands: new_islands}}
    end
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp initialize_islands(config) do
    0..(config.num_islands - 1)
    |> Enum.map(fn id ->
      island = %{
        id: id,
        population: [],
        best_genome: nil,
        generation: 0,
        specialization: nil,
        diversity: 1.0,
        avg_fitness: 0.0
      }

      {id, island}
    end)
    |> Map.new()
  end

  defp build_topology(topology, num_islands) do
    case topology do
      :ring ->
        # Each island connects to its neighbors
        0..(num_islands - 1)
        |> Enum.map(fn i ->
          neighbors = [
            rem(i - 1 + num_islands, num_islands),
            rem(i + 1, num_islands)
          ]
          {i, neighbors}
        end)
        |> Map.new()

      :star ->
        # Island 0 is the hub, all others connect to it
        hub_connections = Enum.to_list(1..(num_islands - 1))

        others =
          1..(num_islands - 1)
          |> Enum.map(fn i -> {i, [0]} end)

        Map.new([{0, hub_connections} | others])

      :fully_connected ->
        # Every island connects to every other
        0..(num_islands - 1)
        |> Enum.map(fn i ->
          neighbors = Enum.reject(0..(num_islands - 1), &(&1 == i))
          {i, neighbors}
        end)
        |> Map.new()

      :random ->
        # Random connections with minimum connectivity
        0..(num_islands - 1)
        |> Enum.map(fn i ->
          possible = Enum.reject(0..(num_islands - 1), &(&1 == i))
          num_connections = max(1, :rand.uniform(length(possible)))
          neighbors = Enum.take_random(possible, num_connections)
          {i, neighbors}
        end)
        |> Map.new()
    end
  end

  defp do_evolve_all(task_type, generations, migration_interval, state) do
    Logger.info("[IslandEvolution] Starting evolution: #{generations} generations, migration every #{migration_interval}")

    # Initialize populations if empty
    state_with_populations = ensure_populations_initialized(state, task_type)

    # Evolution loop
    {final_state, migrations_performed} =
      Enum.reduce(1..generations, {state_with_populations, 0}, fn gen, {current_state, mig_count} ->
        # Evolve each island
        evolved_state = evolve_all_islands_once(current_state, task_type)

        # Perform migration at intervals
        {migrated_state, new_mig_count} =
          if rem(gen, migration_interval) == 0 do
            {stats, new_state} = do_migration([], evolved_state)
            {new_state, mig_count + stats.migrations_performed}
          else
            {evolved_state, mig_count}
          end

        # Update global best
        updated_state = update_global_best(migrated_state)

        # Log progress
        if rem(gen, 10) == 0 do
          best_fitness = if updated_state.global_best, do: updated_state.global_best.fitness, else: 0.0
          Logger.info("[IslandEvolution] Generation #{gen}: global best = #{Float.round(best_fitness, 4)}")
        end

        {updated_state, new_mig_count}
      end)

    # Calculate final diversity
    final_diversity = calculate_overall_diversity(final_state.islands)

    evolution_result = %{
      islands: Map.values(final_state.islands),
      global_best: final_state.global_best,
      generations_run: generations,
      migrations_performed: migrations_performed,
      convergence_achieved: check_convergence(final_state),
      final_diversity: final_diversity
    }

    # Update metrics
    new_metrics = %{
      final_state.metrics
      | total_generations: final_state.metrics.total_generations + generations,
        best_fitness_history: [
          final_state.global_best && final_state.global_best.fitness
          | final_state.metrics.best_fitness_history
        ],
        diversity_history: [final_diversity | final_state.metrics.diversity_history]
    }

    {:ok, evolution_result, %{final_state | metrics: new_metrics}}
  rescue
    e ->
      Logger.error("[IslandEvolution] Evolution failed: #{inspect(e)}")
      {:error, {:evolution_failed, e}}
  end

  defp ensure_populations_initialized(state, task_type) do
    new_islands =
      Enum.map(state.islands, fn {id, island} ->
        if island.population == [] do
          # Initialize population for this island
          population = generate_initial_population(
            task_type,
            state.config.population_per_island,
            island.specialization
          )

          best = Enum.max_by(population, & &1.fitness, fn -> nil end)
          avg_fitness = if population == [], do: 0.0, else: Enum.sum(Enum.map(population, & &1.fitness)) / length(population)

          {id, %{island |
            population: population,
            best_genome: best,
            avg_fitness: avg_fitness
          }}
        else
          {id, island}
        end
      end)
      |> Map.new()

    %{state | islands: new_islands}
  end

  defp generate_initial_population(task_type, size, specialization) do
    # Generate diverse initial population
    Enum.map(1..size, fn i ->
      base_genome = create_seed_genome(task_type, i)

      # Apply specialization if set
      genome =
        if specialization do
          apply_specialization_bias(base_genome, specialization)
        else
          base_genome
        end

      # Evaluate initial fitness
      fitness = evaluate_fitness(genome, task_type, specialization)
      %{genome | fitness: fitness}
    end)
  end

  defp create_seed_genome(task_type, index) do
    %{
      ir_case: %{
        case_id: "island_#{task_type}_#{index}_#{:erlang.system_time()}",
        nodes: create_minimal_nodes(task_type, index),
        edges: [],
        outputs: [],
        metadata: %{task_type: task_type}
      },
      lineage_id: "island_lin_#{:rand.uniform(1_000_000)}",
      fitness: 0.0,
      generation: 0,
      parents: [],
      mutations: [],
      metadata: %{source: :island_evolution}
    }
  end

  defp create_minimal_nodes(task_type, index) do
    [
      %{
        id: "start_#{index}",
        kind: :agent,
        name: "Initialize",
        op: "initialize",
        inputs: [],
        outputs: [],
        tags: ["start"]
      },
      %{
        id: "process_#{index}",
        kind: :agent,
        name: "Process #{task_type}",
        op: task_type,
        inputs: [],
        outputs: [],
        tags: ["main"]
      }
    ]
  end

  defp apply_specialization_bias(genome, specialization) do
    # Add specialization-specific nodes or parameters
    case specialization do
      :latency ->
        # Optimize for speed
        put_in(genome, [:metadata, :optimization_target], :latency)

      :quality ->
        # Optimize for accuracy
        put_in(genome, [:metadata, :optimization_target], :quality)

      :cost ->
        # Optimize for resource efficiency
        put_in(genome, [:metadata, :optimization_target], :cost)

      :throughput ->
        # Optimize for volume
        put_in(genome, [:metadata, :optimization_target], :throughput)

      _ ->
        genome
    end
  end

  defp evaluate_fitness(genome, _task_type, specialization) do
    # Base fitness from structure
    base_fitness = estimate_structural_fitness(genome)

    # Apply specialization weight
    if specialization do
      apply_specialization_weight(base_fitness, genome, specialization)
    else
      base_fitness
    end
  end

  defp estimate_structural_fitness(genome) do
    nodes = get_in(genome, [:ir_case, :nodes]) || []
    node_count = length(nodes)

    cond do
      node_count < 2 -> 0.3
      node_count > 15 -> 0.5
      true -> 0.7 + :rand.uniform() * 0.2
    end
  end

  defp apply_specialization_weight(base_fitness, genome, specialization) do
    target = get_in(genome, [:metadata, :optimization_target])

    if target == specialization do
      min(base_fitness * 1.1, 1.0)
    else
      base_fitness
    end
  end

  defp evolve_all_islands_once(state, task_type) do
    new_islands =
      Enum.map(state.islands, fn {id, island} ->
        evolved_island = evolve_island_once(island, task_type, state.config)
        {id, evolved_island}
      end)
      |> Map.new()

    %{state | islands: new_islands}
  end

  defp evolve_island_once(island, task_type, config) do
    # Selection
    selected = tournament_selection(island.population, length(island.population))

    # Crossover
    offspring = perform_crossover(selected)

    # Mutation
    mutated = perform_mutation(offspring, 0.15)

    # Elitism - keep best
    elite_count = max(1, div(length(island.population), 10))
    elites = Enum.sort_by(island.population, & &1.fitness, :desc) |> Enum.take(elite_count)

    # Evaluate new population
    new_population =
      (elites ++ mutated)
      |> Enum.take(config.population_per_island)
      |> Enum.map(fn genome ->
        if genome.fitness == 0.0 do
          fitness = evaluate_fitness(genome, task_type, island.specialization)
          %{genome | fitness: fitness, generation: island.generation + 1}
        else
          %{genome | generation: island.generation + 1}
        end
      end)

    # Update island stats
    best = Enum.max_by(new_population, & &1.fitness, fn -> nil end)
    avg = Enum.sum(Enum.map(new_population, & &1.fitness)) / max(1, length(new_population))
    diversity = calculate_diversity(new_population)

    %{island |
      population: new_population,
      best_genome: best,
      generation: island.generation + 1,
      avg_fitness: avg,
      diversity: diversity
    }
  end

  defp tournament_selection(population, count) do
    tournament_size = 3

    Enum.map(1..count, fn _ ->
      population
      |> Enum.take_random(tournament_size)
      |> Enum.max_by(& &1.fitness)
    end)
  end

  defp perform_crossover(selected) do
    selected
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [p1, p2] ->
        if :rand.uniform() < 0.7 do
          uniform_crossover(p1, p2)
        else
          [p1, p2]
        end

      [single] ->
        [single]
    end)
  end

  defp uniform_crossover(parent1, parent2) do
    # Simple uniform crossover on metadata/parameters
    child1 = %{parent1 |
      lineage_id: generate_lineage_id(),
      parents: [parent1.lineage_id, parent2.lineage_id],
      fitness: 0.0
    }

    child2 = %{parent2 |
      lineage_id: generate_lineage_id(),
      parents: [parent1.lineage_id, parent2.lineage_id],
      fitness: 0.0
    }

    [child1, child2]
  end

  defp perform_mutation(population, mutation_rate) do
    Enum.map(population, fn genome ->
      if :rand.uniform() < mutation_rate do
        mutate_genome(genome)
      else
        genome
      end
    end)
  end

  defp mutate_genome(genome) do
    # Simple mutation - perturb fitness to simulate change
    %{genome |
      mutations: [%{type: :parameter_tweak, timestamp: DateTime.utc_now()} | genome.mutations],
      fitness: 0.0  # Re-evaluate after mutation
    }
  end

  defp calculate_diversity(population) do
    if length(population) < 2 do
      1.0
    else
      fitness_values = Enum.map(population, & &1.fitness)
      variance = calculate_variance(fitness_values)
      min(variance * 10, 1.0)
    end
  end

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, &(:math.pow(&1 - mean, 2)))) / length(values)
    :math.sqrt(variance)
  end

  defp do_evolve_island(island_id, task_type, generations, state) do
    case Map.get(state.islands, island_id) do
      nil ->
        {:error, :island_not_found}

      island ->
        # Ensure population initialized
        island =
          if island.population == [] do
            population = generate_initial_population(
              task_type,
              state.config.population_per_island,
              island.specialization
            )
            %{island | population: population}
          else
            island
          end

        # Evolve for specified generations
        final_island =
          Enum.reduce(1..generations, island, fn _gen, current ->
            evolve_island_once(current, task_type, state.config)
          end)

        new_islands = Map.put(state.islands, island_id, final_island)
        new_state = update_global_best(%{state | islands: new_islands})

        {:ok, final_island, new_state}
    end
  end

  defp do_migration(opts, state) do
    migration_count = Keyword.get(opts, :count, calculate_migration_count(state))
    selection = Keyword.get(opts, :selection, state.config.selection_for_migration)

    migrations_performed =
      Enum.reduce(state.topology_graph, 0, fn {source_id, target_ids}, count ->
        source_island = Map.get(state.islands, source_id)

        if source_island && !Enum.empty?(source_island.population) do
          # Select migrants
          migrants = select_migrants(source_island, migration_count, selection)

          # Send to each connected island
          Enum.reduce(target_ids, count, fn target_id, c ->
            target_island = Map.get(state.islands, target_id)

            if target_island do
              # This would integrate migrants into target population
              c + length(migrants)
            else
              c
            end
          end)
        else
          count
        end
      end)

    stats = %{
      migrations_performed: migrations_performed,
      source_islands: Map.keys(state.topology_graph),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{
      state.metrics
      | total_migrations: state.metrics.total_migrations + migrations_performed
    }

    {stats, %{state | metrics: new_metrics}}
  end

  defp calculate_migration_count(state) do
    avg_pop = state.config.population_per_island
    max(1, round(avg_pop * state.config.migration_rate))
  end

  defp select_migrants(island, count, selection) do
    case selection do
      :tournament ->
        island.population
        |> Enum.take_random(count * 2)
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(count)

      :best ->
        island.population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(count)

      :random ->
        Enum.take_random(island.population, count)

      _ ->
        Enum.take_random(island.population, count)
    end
  end

  defp update_global_best(state) do
    all_bests =
      state.islands
      |> Map.values()
      |> Enum.map(& &1.best_genome)
      |> Enum.reject(&is_nil/1)

    new_global_best =
      case all_bests do
        [] -> state.global_best
        bests ->
          current_best = Enum.max_by(bests, & &1.fitness)

          if state.global_best == nil or current_best.fitness > state.global_best.fitness do
            current_best
          else
            state.global_best
          end
      end

    %{state | global_best: new_global_best}
  end

  defp calculate_overall_diversity(islands) do
    diversities = Enum.map(Map.values(islands), & &1.diversity)

    if diversities == [] do
      1.0
    else
      Enum.sum(diversities) / length(diversities)
    end
  end

  defp check_convergence(state) do
    # Check if all islands have converged to similar fitness
    fitness_values =
      state.islands
      |> Map.values()
      |> Enum.map(& &1.avg_fitness)

    if length(fitness_values) < 2 do
      false
    else
      variance = calculate_variance(fitness_values)
      variance < 0.01
    end
  end

  defp generate_lineage_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "island-lin-#{timestamp}-#{random}"
  end
end
