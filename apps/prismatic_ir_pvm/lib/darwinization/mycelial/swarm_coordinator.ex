defmodule Darwinization.Mycelial.SwarmCoordinator do
  @moduledoc """
  Mycelial Swarm Intelligence Coordinator for Distributed IR Evolution.

  Implements swarm intelligence algorithms for coordinating multiple
  evolutionary processes across the Prismatic platform, enabling
  emergent optimization through collective behavior.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    MYCELIAL SWARM COORDINATOR                               │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                             │
  │  ┌─────────────────────────────────────────────────────────────────────┐   │
  │  │                        SWARM TOPOLOGY                                │   │
  │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐   │   │
  │  │  │ Node 1  │──│ Node 2  │──│ Node 3  │──│ Node 4  │──│ Node N  │   │   │
  │  │  │ (Local) │  │(Remote) │  │(Remote) │  │(Remote) │  │(Remote) │   │   │
  │  │  └────┬────┘  └────┬────┘  └────┬────┘  └────┬────┘  └────┬────┘   │   │
  │  │       │            │            │            │            │         │   │
  │  │       └────────────┴────────────┴────────────┴────────────┘         │   │
  │  │                              │                                       │   │
  │  │                     ┌────────┴────────┐                              │   │
  │  │                     │ Pheromone       │                              │   │
  │  │                     │ Network         │                              │   │
  │  │                     └────────┬────────┘                              │   │
  │  └─────────────────────────────┬───────────────────────────────────────┘   │
  │                                │                                           │
  │  ┌─────────────────────────────┴───────────────────────────────────────┐   │
  │  │                     INTELLIGENCE LAYER                               │   │
  │  │                                                                      │   │
  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌────────────┐  │   │
  │  │  │ Ant Colony  │  │ Particle    │  │ Bee Colony  │  │ Firefly    │  │   │
  │  │  │ Optimization│  │ Swarm       │  │ Algorithm   │  │ Algorithm  │  │   │
  │  │  └─────────────┘  └─────────────┘  └─────────────┘  └────────────┘  │   │
  │  │                                                                      │   │
  │  └─────────────────────────────────────────────────────────────────────┘   │
  │                                │                                           │
  │                                ▼                                           │
  │  ┌─────────────────────────────────────────────────────────────────────┐   │
  │  │                     COLLECTIVE MEMORY                                │   │
  │  │                                                                      │   │
  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌────────────┐  │   │
  │  │  │ Best        │  │ Pheromone   │  │ Velocity    │  │ Attraction │  │   │
  │  │  │ Solutions   │  │ Trails      │  │ Vectors     │  │ Points     │  │   │
  │  │  └─────────────┘  └─────────────┘  └─────────────┘  └────────────┘  │   │
  │  │                                                                      │   │
  │  └─────────────────────────────────────────────────────────────────────┘   │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Swarm Algorithms

  ### 1. Ant Colony Optimization (ACO)
  - Pheromone trail management
  - Probabilistic path selection
  - Trail evaporation and reinforcement

  ### 2. Particle Swarm Optimization (PSO)
  - Velocity-based movement
  - Personal and global best tracking
  - Inertia weight adaptation

  ### 3. Artificial Bee Colony (ABC)
  - Employed, onlooker, and scout bees
  - Food source exploitation/exploration
  - Abandonment and replacement

  ### 4. Firefly Algorithm
  - Light intensity-based attraction
  - Distance-dependent movement
  - Randomization for exploration

  ## Usage

  ```elixir
  # Start swarm coordinator
  {:ok, pid} = SwarmCoordinator.start_link(
    algorithm: :ant_colony,
    swarm_size: 50,
    topology: :ring
  )

  # Initialize swarm with genomes
  :ok = SwarmCoordinator.initialize_swarm(initial_population)

  # Run swarm optimization
  {:ok, best_solution} = SwarmCoordinator.optimize(
    fitness_fn: &FitnessEvaluator.evaluate/2,
    iterations: 100,
    convergence_threshold: 0.001
  )

  # Get collective intelligence
  {:ok, intelligence} = SwarmCoordinator.get_collective_intelligence()

  # Propagate discoveries through mycelium
  :ok = SwarmCoordinator.propagate_discoveries()
  ```

  ## Configuration

  | Option | Default | Description |
  |--------|---------|-------------|
  | `algorithm` | `:ant_colony` | Swarm algorithm to use |
  | `swarm_size` | 50 | Number of agents in swarm |
  | `topology` | `:fully_connected` | Network topology |
  | `evaporation_rate` | 0.1 | Pheromone evaporation (ACO) |
  | `inertia_weight` | 0.7 | Velocity inertia (PSO) |
  | `cognitive_weight` | 1.5 | Personal best weight (PSO) |
  | `social_weight` | 1.5 | Global best weight (PSO) |
  | `limit` | 100 | Abandonment limit (ABC) |
  | `alpha` | 1.0 | Light absorption (Firefly) |
  | `beta0` | 1.0 | Base attraction (Firefly) |
  | `gamma` | 1.0 | Randomization (Firefly) |

  ## Events

  Emits telemetry events:
  - `[:swarm, :initialize]`
  - `[:swarm, :iteration, :start]`
  - `[:swarm, :iteration, :complete]`
  - `[:swarm, :convergence]`
  - `[:swarm, :discovery]`
  - `[:swarm, :propagate]`
  """

  use GenServer
  require Logger

  alias Darwinization.Mycelial.IRPropagator
  alias Darwinization.Mendel.FitnessEvaluator
  alias IR.Case, as: IRCase

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type genome :: %{
          ir_case: IRCase.t(),
          lineage_id: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()],
          mutations: [map()],
          metadata: map()
        }

  @type swarm_agent :: %{
          id: String.t(),
          genome: genome(),
          position: [float()],
          velocity: [float()],
          personal_best: genome(),
          personal_best_fitness: float(),
          pheromone_deposit: float(),
          status: :employed | :onlooker | :scout | :active
        }

  @type swarm_state :: %{
          agents: [swarm_agent()],
          global_best: genome() | nil,
          global_best_fitness: float(),
          pheromone_trails: map(),
          iteration: non_neg_integer(),
          convergence_history: [float()],
          discoveries: [map()],
          config: map()
        }

  @type optimization_result :: %{
          best_solution: genome(),
          best_fitness: float(),
          iterations: non_neg_integer(),
          convergence_achieved: boolean(),
          discoveries: [map()],
          statistics: map()
        }

  # ============================================================================
  # Configuration
  # ============================================================================

  @default_config %{
    algorithm: :ant_colony,
    swarm_size: 50,
    topology: :fully_connected,
    evaporation_rate: 0.1,
    pheromone_deposit_rate: 1.0,
    inertia_weight: 0.7,
    cognitive_weight: 1.5,
    social_weight: 1.5,
    limit: 100,
    alpha: 1.0,
    beta0: 1.0,
    gamma: 1.0,
    max_iterations: 1000,
    convergence_threshold: 0.001,
    stagnation_limit: 50
  }

  # @topologies [:fully_connected, :ring, :star, :random, :small_world]  # Reserved for future topology selection
  @algorithms [:ant_colony, :particle_swarm, :bee_colony, :firefly]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Swarm Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Mycelial.SwarmCoordinator.start_link(arg_1)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.start_link(arg_2)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Initializes the swarm with an initial population.

  ## Parameters

  - `population` - List of genomes to seed the swarm

  ## Returns

  - `:ok` - Swarm initialized successfully
  """
  @spec initialize_swarm([genome()]) :: :ok | {:error, any()}
  @doc """
  Initializes  given population.

    iex> Darwinization.Mycelial.SwarmCoordinator.initialize_swarm(arg_1)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.initialize_swarm(arg_2)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.initialize_swarm(arg_3)
    result
  """
  def initialize_swarm(population) do
    GenServer.call(__MODULE__, {:initialize_swarm, population}, 60_000)
  end

  @doc """
  Runs the swarm optimization process.

  ## Parameters

  - `opts` - Optimization options

  ## Options

  - `:fitness_fn` - Fitness function `(genome() -> float())`
  - `:iterations` - Maximum iterations
  - `:convergence_threshold` - Convergence threshold
  - `:task_type` - Task type for context

  ## Returns

  - `{:ok, optimization_result()}` - Optimization completed
  - `{:error, reason}` - Optimization failed
  """
  @spec optimize(keyword()) :: {:ok, optimization_result()} | {:error, any()}
  @doc """
  Executes optimize.

    iex> Darwinization.Mycelial.SwarmCoordinator.optimize(arg_1)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.optimize(arg_2)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.optimize(arg_3)
    result
  """
  def optimize(opts \\ []) do
    GenServer.call(__MODULE__, {:optimize, opts}, 600_000)
  end

  @doc """
  Gets the current collective intelligence from the swarm.

  Returns aggregated knowledge including best solutions, pheromone maps,
  and convergence statistics.
  """
  @spec get_collective_intelligence() :: {:ok, map()}
  def get_collective_intelligence do
    GenServer.call(__MODULE__, :get_collective_intelligence, 10_000)
  end

  @doc """
  Propagates discoveries through the mycelial network.
  """
  @spec propagate_discoveries() :: :ok | {:error, any()}
  def propagate_discoveries do
    GenServer.call(__MODULE__, :propagate_discoveries, 30_000)
  end

  @doc """
  Adds a new agent to the swarm.
  """
  @spec add_agent(genome()) :: :ok
  @doc """
  Adds agent given genome.

    iex> Darwinization.Mycelial.SwarmCoordinator.add_agent(arg_1)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.add_agent(arg_2)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.add_agent(arg_3)
    result
  """
  def add_agent(genome) do
    GenServer.cast(__MODULE__, {:add_agent, genome})
  end

  @doc """
  Gets current swarm statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Changes the swarm algorithm dynamically.
  """
  @spec set_algorithm(atom()) :: :ok | {:error, :invalid_algorithm}
  @doc """
  Sets algorithm given algorithm.

    iex> Darwinization.Mycelial.SwarmCoordinator.set_algorithm(arg_1)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.set_algorithm(arg_2)
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.set_algorithm(arg_3)
    result
  """
  def set_algorithm(algorithm) when algorithm in @algorithms do
    GenServer.call(__MODULE__, {:set_algorithm, algorithm}, 5_000)
  end

  def set_algorithm(_), do: {:error, :invalid_algorithm}

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    Logger.info("[SwarmCoordinator] Initializing Mycelial Swarm Coordinator")

    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))
      |> Map.put(:algorithm, Keyword.get(opts, :algorithm, :ant_colony))
      |> Map.put(:swarm_size, Keyword.get(opts, :swarm_size, 50))
      |> Map.put(:topology, Keyword.get(opts, :topology, :fully_connected))

    state = %{
      agents: [],
      global_best: nil,
      global_best_fitness: 0.0,
      pheromone_trails: %{},
      iteration: 0,
      convergence_history: [],
      discoveries: [],
      config: config
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:initialize_swarm, population}, _from, state) do
    Logger.info("[SwarmCoordinator] Initializing swarm with #{length(population)} genomes")

    agents =
      population
      |> Enum.with_index()
      |> Enum.map(fn {genome, idx} ->
        create_agent(genome, idx, state.config)
      end)

    # Initialize pheromone trails
    pheromone_trails = initialize_pheromone_trails(agents, state.config)

    # Find initial global best
    {global_best, global_best_fitness} = find_global_best(agents)

    emit_telemetry(:initialize, %{
      agent_count: length(agents),
      algorithm: state.config.algorithm
    })

    new_state = %{
      state
      | agents: agents,
        global_best: global_best,
        global_best_fitness: global_best_fitness,
        pheromone_trails: pheromone_trails
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:optimize, opts}, _from, state) do
    Logger.info("[SwarmCoordinator] Starting swarm optimization")

    fitness_fn = Keyword.get(opts, :fitness_fn, &default_fitness_fn/1)
    max_iterations = Keyword.get(opts, :iterations, state.config.max_iterations)
    convergence_threshold = Keyword.get(opts, :convergence_threshold, state.config.convergence_threshold)
    task_type = Keyword.get(opts, :task_type, :general)

    {result, final_state} = run_optimization(state, fitness_fn, max_iterations, convergence_threshold, task_type)

    # Update state with optimization results
    new_state = %{
      state
      | agents: final_state.agents,
        global_best: final_state.global_best,
        global_best_fitness: final_state.global_best_fitness,
        pheromone_trails: final_state.pheromone_trails,
        convergence_history: final_state.convergence_history,
        discoveries: final_state.discoveries ++ state.discoveries,
        iteration: final_state.iteration
    }

    {:reply, result, new_state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> Darwinization.Mycelial.SwarmCoordinator.handle_call(arg_1, arg_1, %{})
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.handle_call(arg_2, arg_2, %{})
    result

    iex> Darwinization.Mycelial.SwarmCoordinator.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_collective_intelligence, _from, state) do
    intelligence = %{
      global_best: state.global_best,
      global_best_fitness: state.global_best_fitness,
      pheromone_trails: summarize_pheromone_trails(state.pheromone_trails),
      convergence_history: Enum.take(state.convergence_history, 50),
      discoveries: state.discoveries,
      agent_statistics: calculate_agent_statistics(state.agents),
      iteration: state.iteration
    }

    {:reply, {:ok, intelligence}, state}
  end

  @impl true
  def handle_call(:propagate_discoveries, _from, state) do
    Logger.info("[SwarmCoordinator] Propagating #{length(state.discoveries)} discoveries")

    results =
      Enum.map(state.discoveries, fn discovery ->
        propagate_single_discovery(discovery)
      end)

    success_count = Enum.count(results, &match?({:ok, _}, &1))

    emit_telemetry(:propagate, %{
      total: length(state.discoveries),
      successful: success_count
    })

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      algorithm: state.config.algorithm,
      swarm_size: length(state.agents),
      iteration: state.iteration,
      global_best_fitness: state.global_best_fitness,
      average_fitness: calculate_average_fitness(state.agents),
      diversity: calculate_diversity(state.agents),
      discoveries_count: length(state.discoveries),
      convergence_trend: calculate_convergence_trend(state.convergence_history)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:set_algorithm, algorithm}, _from, state) do
    Logger.info("[SwarmCoordinator] Switching algorithm to #{algorithm}")

    new_config = Map.put(state.config, :algorithm, algorithm)
    new_state = %{state | config: new_config}

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:add_agent, genome}, state) do
    new_agent = create_agent(genome, length(state.agents), state.config)
    new_agents = [new_agent | state.agents]

    {:noreply, %{state | agents: new_agents}}
  end

  # ============================================================================
  # Optimization Core
  # ============================================================================

  defp run_optimization(state, fitness_fn, max_iterations, convergence_threshold, task_type) do
    initial_state = %{
      agents: state.agents,
      global_best: state.global_best,
      global_best_fitness: state.global_best_fitness,
      pheromone_trails: state.pheromone_trails,
      iteration: 0,
      convergence_history: [],
      discoveries: [],
      config: state.config
    }

    final_state =
      Enum.reduce_while(1..max_iterations, initial_state, fn iteration, acc_state ->
        emit_telemetry(:iteration_start, %{iteration: iteration})

        # Run one iteration based on algorithm
        new_state =
          case acc_state.config.algorithm do
            :ant_colony -> ant_colony_iteration(acc_state, fitness_fn, task_type)
            :particle_swarm -> particle_swarm_iteration(acc_state, fitness_fn, task_type)
            :bee_colony -> bee_colony_iteration(acc_state, fitness_fn, task_type)
            :firefly -> firefly_iteration(acc_state, fitness_fn, task_type)
          end

        new_state = %{new_state | iteration: iteration}

        # Check convergence
        convergence_history = [new_state.global_best_fitness | acc_state.convergence_history]
        new_state = %{new_state | convergence_history: convergence_history}

        emit_telemetry(:iteration_complete, %{
          iteration: iteration,
          best_fitness: new_state.global_best_fitness
        })

        if converged?(convergence_history, convergence_threshold) do
          emit_telemetry(:convergence, %{iteration: iteration})
          {:halt, new_state}
        else
          {:cont, new_state}
        end
      end)

    result = %{
      best_solution: final_state.global_best,
      best_fitness: final_state.global_best_fitness,
      iterations: final_state.iteration,
      convergence_achieved: converged?(final_state.convergence_history, convergence_threshold),
      discoveries: final_state.discoveries,
      statistics: %{
        final_diversity: calculate_diversity(final_state.agents),
        average_fitness: calculate_average_fitness(final_state.agents),
        pheromone_concentration: average_pheromone_concentration(final_state.pheromone_trails)
      }
    }

    {{:ok, result}, final_state}
  end

  # ============================================================================
  # Ant Colony Optimization
  # ============================================================================

  defp ant_colony_iteration(state, fitness_fn, task_type) do
    # Each ant constructs a solution
    updated_agents =
      Enum.map(state.agents, fn agent ->
        construct_ant_solution(agent, state, fitness_fn, task_type)
      end)

    # Update pheromones
    new_trails = update_pheromone_trails(state.pheromone_trails, updated_agents, state.config)

    # Update global best
    {new_global_best, new_global_fitness} = update_global_best(updated_agents, state)

    # Record discovery if improvement
    discoveries =
      if new_global_fitness > state.global_best_fitness do
        discovery = %{
          type: :ant_colony_improvement,
          fitness_improvement: new_global_fitness - state.global_best_fitness,
          genome: new_global_best,
          iteration: state.iteration,
          timestamp: DateTime.utc_now()
        }

        [discovery | state.discoveries]
      else
        state.discoveries
      end

    %{
      state
      | agents: updated_agents,
        pheromone_trails: new_trails,
        global_best: new_global_best,
        global_best_fitness: new_global_fitness,
        discoveries: discoveries
    }
  end

  defp construct_ant_solution(agent, state, fitness_fn, task_type) do
    # Probabilistic solution construction based on pheromone trails
    genome = agent.genome

    # Get pheromone-weighted choices
    choices = get_pheromone_weighted_choices(genome, state.pheromone_trails, state.config)

    # Construct new solution
    new_genome = apply_ant_choices(genome, choices)

    # Evaluate fitness
    fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

    # Calculate pheromone deposit
    pheromone_deposit = fitness * state.config.pheromone_deposit_rate

    %{
      agent
      | genome: new_genome,
        personal_best:
          if(fitness > agent.personal_best_fitness, do: new_genome, else: agent.personal_best),
        personal_best_fitness: max(fitness, agent.personal_best_fitness),
        pheromone_deposit: pheromone_deposit
    }
  end

  defp get_pheromone_weighted_choices(genome, trails, config) do
    ir_case = genome.ir_case

    ir_case.nodes
    |> Enum.map(fn node ->
      trail_key = node_trail_key(node)
      pheromone = Map.get(trails, trail_key, 1.0)

      # Probability proportional to pheromone
      probability = :math.pow(pheromone, config.alpha)
      {node.id, probability}
    end)
  end

  defp apply_ant_choices(genome, choices) do
    # Modify genome based on probabilistic choices
    ir_case = genome.ir_case

    modified_nodes =
      Enum.map(ir_case.nodes, fn node ->
        {_, prob} = Enum.find(choices, {node.id, 0.5}, fn {id, _} -> id == node.id end)

        if :rand.uniform() < prob do
          # Apply small modification
          modify_node_slightly(node)
        else
          node
        end
      end)

    %{genome | ir_case: %{ir_case | nodes: modified_nodes}}
  end

  defp update_pheromone_trails(trails, agents, config) do
    # Evaporate existing pheromones
    evaporated =
      Map.new(trails, fn {key, value} ->
        {key, value * (1 - config.evaporation_rate)}
      end)

    # Deposit new pheromones from agents
    Enum.reduce(agents, evaporated, fn agent, acc ->
      deposit_agent_pheromones(acc, agent)
    end)
  end

  defp deposit_agent_pheromones(trails, agent) do
    ir_case = agent.genome.ir_case

    Enum.reduce(ir_case.nodes, trails, fn node, acc ->
      key = node_trail_key(node)
      current = Map.get(acc, key, 0.0)
      Map.put(acc, key, current + agent.pheromone_deposit)
    end)
  end

  # ============================================================================
  # Particle Swarm Optimization
  # ============================================================================

  defp particle_swarm_iteration(state, fitness_fn, task_type) do
    # Update each particle
    updated_agents =
      Enum.map(state.agents, fn agent ->
        update_particle(agent, state, fitness_fn, task_type)
      end)

    # Update global best
    {new_global_best, new_global_fitness} = update_global_best(updated_agents, state)

    discoveries =
      if new_global_fitness > state.global_best_fitness do
        discovery = %{
          type: :pso_improvement,
          fitness_improvement: new_global_fitness - state.global_best_fitness,
          genome: new_global_best,
          iteration: state.iteration
        }

        [discovery | state.discoveries]
      else
        state.discoveries
      end

    %{
      state
      | agents: updated_agents,
        global_best: new_global_best,
        global_best_fitness: new_global_fitness,
        discoveries: discoveries
    }
  end

  defp update_particle(agent, state, fitness_fn, task_type) do
    config = state.config

    # Current position and velocity
    position = agent.position
    velocity = agent.velocity

    # Personal best position
    personal_best_pos = genome_to_position(agent.personal_best)

    # Global best position
    global_best_pos =
      if state.global_best do
        genome_to_position(state.global_best)
      else
        position
      end

    # Update velocity
    r1 = :rand.uniform()
    r2 = :rand.uniform()

    new_velocity =
      Enum.zip([velocity, position, personal_best_pos, global_best_pos])
      |> Enum.map(fn {v, x, p, g} ->
        config.inertia_weight * v +
          config.cognitive_weight * r1 * (p - x) +
          config.social_weight * r2 * (g - x)
      end)

    # Update position
    new_position =
      Enum.zip(position, new_velocity)
      |> Enum.map(fn {x, v} -> x + v end)

    # Convert back to genome
    new_genome = position_to_genome(new_position, agent.genome)

    # Evaluate fitness
    fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

    %{
      agent
      | position: new_position,
        velocity: new_velocity,
        genome: new_genome,
        personal_best: if(fitness > agent.personal_best_fitness, do: new_genome, else: agent.personal_best),
        personal_best_fitness: max(fitness, agent.personal_best_fitness)
    }
  end

  # ============================================================================
  # Artificial Bee Colony
  # ============================================================================

  defp bee_colony_iteration(state, fitness_fn, task_type) do
    # Employed bee phase
    employed_agents =
      state.agents
      |> Enum.filter(&(&1.status == :employed))
      |> Enum.map(&employed_bee_phase(&1, state, fitness_fn, task_type))

    # Calculate probabilities for onlooker phase
    total_fitness = Enum.sum(Enum.map(employed_agents, & &1.personal_best_fitness))

    probabilities =
      Enum.map(employed_agents, fn agent ->
        agent.personal_best_fitness / max(total_fitness, 0.001)
      end)

    # Onlooker bee phase
    onlooker_agents =
      state.agents
      |> Enum.filter(&(&1.status == :onlooker))
      |> Enum.map(&onlooker_bee_phase(&1, employed_agents, probabilities, state, fitness_fn, task_type))

    # Scout bee phase
    scout_agents =
      state.agents
      |> Enum.filter(&(&1.status == :scout))
      |> Enum.map(&scout_bee_phase(&1, state, fitness_fn, task_type))

    all_agents = employed_agents ++ onlooker_agents ++ scout_agents

    # Update global best
    {new_global_best, new_global_fitness} = update_global_best(all_agents, state)

    discoveries =
      if new_global_fitness > state.global_best_fitness do
        [
          %{
            type: :abc_improvement,
            fitness_improvement: new_global_fitness - state.global_best_fitness,
            genome: new_global_best,
            iteration: state.iteration
          }
          | state.discoveries
        ]
      else
        state.discoveries
      end

    %{
      state
      | agents: all_agents,
        global_best: new_global_best,
        global_best_fitness: new_global_fitness,
        discoveries: discoveries
    }
  end

  defp employed_bee_phase(agent, _state, fitness_fn, task_type) do
    # Explore neighborhood
    new_genome = explore_neighborhood(agent.genome)
    fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

    if fitness > agent.personal_best_fitness do
      %{agent | genome: new_genome, personal_best: new_genome, personal_best_fitness: fitness}
    else
      agent
    end
  end

  defp onlooker_bee_phase(agent, employed_agents, probabilities, _state, fitness_fn, task_type) do
    # Select food source based on probability
    selected_idx = roulette_wheel_selection(probabilities)
    selected_agent = Enum.at(employed_agents, selected_idx, agent)

    # Explore around selected food source
    new_genome = explore_neighborhood(selected_agent.genome)
    fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

    if fitness > agent.personal_best_fitness do
      %{agent | genome: new_genome, personal_best: new_genome, personal_best_fitness: fitness}
    else
      agent
    end
  end

  defp scout_bee_phase(agent, _state, fitness_fn, task_type) do
    # Random exploration
    new_genome = randomize_genome(agent.genome)
    fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

    %{agent | genome: new_genome, personal_best: new_genome, personal_best_fitness: fitness}
  end

  # ============================================================================
  # Firefly Algorithm
  # ============================================================================

  defp firefly_iteration(state, fitness_fn, task_type) do
    updated_agents =
      state.agents
      |> Enum.map(fn agent ->
        update_firefly(agent, state.agents, state, fitness_fn, task_type)
      end)

    # Update global best
    {new_global_best, new_global_fitness} = update_global_best(updated_agents, state)

    discoveries =
      if new_global_fitness > state.global_best_fitness do
        [
          %{
            type: :firefly_improvement,
            fitness_improvement: new_global_fitness - state.global_best_fitness,
            genome: new_global_best,
            iteration: state.iteration
          }
          | state.discoveries
        ]
      else
        state.discoveries
      end

    %{
      state
      | agents: updated_agents,
        global_best: new_global_best,
        global_best_fitness: new_global_fitness,
        discoveries: discoveries
    }
  end

  defp update_firefly(agent, all_agents, state, fitness_fn, task_type) do
    config = state.config

    # Find brighter fireflies
    brighter_fireflies =
      Enum.filter(all_agents, fn other ->
        other.personal_best_fitness > agent.personal_best_fitness
      end)

    if brighter_fireflies == [] do
      # Random movement for brightest firefly
      new_position = random_walk(agent.position, config.gamma)
      new_genome = position_to_genome(new_position, agent.genome)
      fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

      %{agent | position: new_position, genome: new_genome, personal_best_fitness: fitness}
    else
      # Move toward brighter fireflies
      brightest = Enum.max_by(brighter_fireflies, & &1.personal_best_fitness)
      distance = euclidean_distance(agent.position, brightest.position)

      # Attraction decreases with distance
      beta = config.beta0 * :math.exp(-config.alpha * distance * distance)

      # Move toward brightest
      new_position =
        Enum.zip(agent.position, brightest.position)
        |> Enum.map(fn {x, y} ->
          x + beta * (y - x) + config.gamma * (:rand.uniform() - 0.5)
        end)

      new_genome = position_to_genome(new_position, agent.genome)
      fitness = evaluate_genome_fitness(new_genome, fitness_fn, task_type)

      %{
        agent
        | position: new_position,
          genome: new_genome,
          personal_best: if(fitness > agent.personal_best_fitness, do: new_genome, else: agent.personal_best),
          personal_best_fitness: max(fitness, agent.personal_best_fitness)
      }
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_agent(genome, idx, config) do
    position = genome_to_position(genome)
    fitness = genome.fitness

    status =
      case config.algorithm do
        :bee_colony ->
          cond do
            idx < div(config.swarm_size, 2) -> :employed
            idx < div(config.swarm_size * 3, 4) -> :onlooker
            true -> :scout
          end

        _ ->
          :active
      end

    %{
      id: "agent-#{idx}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}",
      genome: genome,
      position: position,
      velocity: Enum.map(position, fn _ -> :rand.uniform() - 0.5 end),
      personal_best: genome,
      personal_best_fitness: fitness,
      pheromone_deposit: 0.0,
      status: status
    }
  end

  defp genome_to_position(genome) do
    # Convert genome to position vector
    ir_case = genome.ir_case
    node_count = length(ir_case.nodes)
    edge_count = length(ir_case.edges)

    # Simple encoding: node count, edge count, fitness
    [node_count / 10.0, edge_count / 20.0, genome.fitness]
  end

  defp position_to_genome(_position, template_genome) do
    # Convert position back to genome (simplified - maintains structure)
    # In practice, this would modify genome parameters based on position
    template_genome
  end

  defp initialize_pheromone_trails(agents, _config) do
    agents
    |> Enum.flat_map(fn agent ->
      agent.genome.ir_case.nodes
      |> Enum.map(&{node_trail_key(&1), 1.0})
    end)
    |> Map.new()
  end

  defp node_trail_key(node) do
    "#{node.id}:#{node.op}"
  end

  defp find_global_best([]), do: {nil, 0.0}

  defp find_global_best(agents) do
    best_agent = Enum.max_by(agents, & &1.personal_best_fitness)
    {best_agent.personal_best, best_agent.personal_best_fitness}
  end

  defp update_global_best(agents, state) do
    {candidate, candidate_fitness} = find_global_best(agents)

    if candidate_fitness > state.global_best_fitness do
      {candidate, candidate_fitness}
    else
      {state.global_best, state.global_best_fitness}
    end
  end

  defp evaluate_genome_fitness(genome, fitness_fn, _task_type) do
    fitness_fn.(genome)
  end

  defp default_fitness_fn(genome) do
    case FitnessEvaluator.evaluate(genome.ir_case, :general) do
      {:ok, result} -> result.total_fitness
      {:error, _} -> 0.0
    end
  end

  defp converged?(history, _threshold) when history == [], do: false

  defp converged?(history, threshold) do
    recent = Enum.take(history, 10)
    variance = calculate_variance(recent)
    variance < threshold
  end

  defp calculate_variance([]), do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    sum_sq_diff = Enum.sum(Enum.map(values, fn v -> (v - mean) * (v - mean) end))
    sum_sq_diff / length(values)
  end

  defp modify_node_slightly(node) do
    # Apply small random modification
    constraints = Map.get(node, :constraints, %{})

    if map_size(constraints) > 0 do
      key = constraints |> Map.keys() |> Enum.random()
      value = Map.get(constraints, key)

      new_value =
        if is_number(value) do
          value * (1 + (:rand.uniform() - 0.5) * 0.1)
        else
          value
        end

      Map.put(node, :constraints, Map.put(constraints, key, new_value))
    else
      node
    end
  end

  defp explore_neighborhood(genome) do
    # Make small random changes
    ir_case = genome.ir_case

    modified_nodes =
      Enum.map(ir_case.nodes, fn node ->
        if :rand.uniform() < 0.2 do
          modify_node_slightly(node)
        else
          node
        end
      end)

    %{genome | ir_case: %{ir_case | nodes: modified_nodes}}
  end

  defp randomize_genome(genome) do
    # More aggressive random changes
    ir_case = genome.ir_case

    modified_nodes =
      Enum.map(ir_case.nodes, fn node ->
        if :rand.uniform() < 0.5 do
          modify_node_slightly(node)
        else
          node
        end
      end)

    %{genome | ir_case: %{ir_case | nodes: modified_nodes}}
  end

  defp random_walk(position, gamma) do
    Enum.map(position, fn x ->
      x + gamma * (:rand.uniform() - 0.5)
    end)
  end

  defp euclidean_distance(pos1, pos2) do
    Enum.zip(pos1, pos2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp roulette_wheel_selection(probabilities) do
    total = Enum.sum(probabilities)
    normalized = Enum.map(probabilities, &(&1 / max(total, 0.001)))

    target = :rand.uniform()

    Enum.reduce_while(Enum.with_index(normalized), 0.0, fn {prob, idx}, acc ->
      new_acc = acc + prob

      if new_acc >= target do
        {:halt, idx}
      else
        {:cont, new_acc}
      end
    end)
  end

  defp summarize_pheromone_trails(trails) do
    if trails == %{} do
      %{count: 0, average: 0.0, max: 0.0}
    else
      values = Map.values(trails)

      %{
        count: length(values),
        average: Enum.sum(values) / length(values),
        max: Enum.max(values)
      }
    end
  end

  defp calculate_agent_statistics(agents) do
    fitnesses = Enum.map(agents, & &1.personal_best_fitness)

    case fitnesses do
      [] ->
        %{count: 0, average_fitness: 0.0, max_fitness: 0.0, min_fitness: 0.0}

      [_ | _] ->
        {sum, count} = Enum.reduce(fitnesses, {0.0, 0}, fn f, {s, c} -> {s + f, c + 1} end)

        %{
          count: count,
          average_fitness: sum / count,
          max_fitness: Enum.max(fitnesses),
          min_fitness: Enum.min(fitnesses)
        }
    end
  end

  defp calculate_average_fitness(agents) do
    fitnesses = Enum.map(agents, & &1.personal_best_fitness)

    case fitnesses do
      [] -> 0.0
      [_ | _] ->
        {sum, count} = Enum.reduce(fitnesses, {0.0, 0}, fn f, {s, c} -> {s + f, c + 1} end)
        sum / count
    end
  end

  defp calculate_diversity(agents) do
    # Calculate diversity as variance in positions
    if length(agents) < 2 do
      0.0
    else
      positions = Enum.map(agents, & &1.position)

      # Average position
      dim_count = length(hd(positions))

      avg_pos =
        Enum.map(0..(dim_count - 1), fn dim ->
          values = Enum.map(positions, &Enum.at(&1, dim, 0.0))
          Enum.sum(values) / length(values)
        end)

      # Calculate variance
      variances =
        Enum.map(0..(dim_count - 1), fn dim ->
          values = Enum.map(positions, &Enum.at(&1, dim, 0.0))
          avg = Enum.at(avg_pos, dim, 0.0)
          sq_diffs = Enum.map(values, fn v -> (v - avg) * (v - avg) end)
          Enum.sum(sq_diffs) / length(values)
        end)

      Enum.sum(variances) / dim_count
    end
  end

  defp calculate_convergence_trend(history) when length(history) < 2, do: 0.0

  defp calculate_convergence_trend(history) do
    recent = Enum.take(history, 10)

    if length(recent) < 2 do
      0.0
    else
      # Linear regression slope
      n = length(recent)
      x_values = Enum.to_list(1..n)
      y_values = Enum.reverse(recent)

      x_mean = Enum.sum(x_values) / n
      y_mean = Enum.sum(y_values) / n

      numerator =
        Enum.zip(x_values, y_values)
        |> Enum.map(fn {x, y} -> (x - x_mean) * (y - y_mean) end)
        |> Enum.sum()

      denominator =
        Enum.map(x_values, fn x -> (x - x_mean) * (x - x_mean) end)
        |> Enum.sum()

      if denominator == 0, do: 0.0, else: numerator / denominator
    end
  end

  defp average_pheromone_concentration(trails) do
    if trails == %{} do
      0.0
    else
      values = Map.values(trails)
      Enum.sum(values) / length(values)
    end
  end

  defp propagate_single_discovery(discovery) do
    pattern_spec = %{
      source: :swarm_coordinator,
      discovery_type: discovery.type,
      fitness_improvement: discovery.fitness_improvement,
      genome: discovery.genome,
      timestamp: discovery.timestamp
    }

    IRPropagator.propagate_pattern(pattern_spec)
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:swarm, event],
      measurements,
      %{timestamp: DateTime.utc_now()}
    )
  rescue
    _ -> :ok
  end
end
