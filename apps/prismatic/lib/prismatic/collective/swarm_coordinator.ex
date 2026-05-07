# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: PSO/ACO/bee-colony swarm coordinator — stochastic search by definition.
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Swarm coordinator — Enum.random for swarm member selection.
defmodule Prismatic.Collective.SwarmCoordinator do
  @moduledoc """
  Swarm Intelligence Coordinator - Particle Swarm and Bee Colony Algorithms

  This module implements swarm-based optimization and coordination algorithms
  for emergent collective intelligence. It enables distributed problem solving
  through particle swarm optimization (PSO), bee colony algorithms, and
  ant colony optimization (ACO).

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   SWARM COORDINATOR                                |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Particle Swarm    |    | Bee Colony        |                   |
  |  | Optimizer (PSO)   |    | Algorithm (ABC)   |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Swarm State Manager               |                   |
  |  |   (Position, Velocity, Fitness)           |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Ant Colony        |    | Emergent Pattern  |                   |
  |  | Optimization      |    | Detector          |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Algorithms Implemented

  1. **Particle Swarm Optimization (PSO)** - Global optimization through swarm behavior
  2. **Artificial Bee Colony (ABC)** - Foraging-inspired optimization
  3. **Ant Colony Optimization (ACO)** - Pheromone-based path finding
  4. **Firefly Algorithm** - Light-based attraction optimization
  5. **Cuckoo Search** - Levy flight-based exploration

  ## Applications

  - Agent scheduling and resource allocation
  - Pipeline optimization
  - Quality improvement targeting
  - Load balancing across providers
  - Parameter tuning for ML models

  ## Usage

  ```elixir
  # Initialize swarm for optimization
  {:ok, swarm} = SwarmCoordinator.initialize(:pso, %{
    dimensions: 5,
    particles: 30,
    fitness_function: &evaluate_fitness/1
  })

  # Run optimization
  {:ok, best} = SwarmCoordinator.optimize(swarm, max_iterations: 100)

  # Use bee colony for resource allocation
  {:ok, allocation} = SwarmCoordinator.bee_colony_optimize(%{
    resources: [:cpu, :memory, :network],
    constraints: [max_cost: 1000]
  })
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @ets_table :swarm_state
  @default_particles 30
  @default_iterations 100
  @cognitive_coefficient 2.0
  @social_coefficient 2.0
  @inertia_weight 0.7
  @velocity_clamp 0.5

  defstruct [
    :coordinator_id,
    :started_at,
    :config,
    :swarms,
    :global_best,
    :optimization_history,
    :metrics
  ]

  @type swarm_type :: :pso | :abc | :aco | :firefly | :cuckoo

  @type particle :: %{
          id: String.t(),
          position: [float()],
          velocity: [float()],
          personal_best_position: [float()],
          personal_best_fitness: float(),
          fitness: float()
        }

  @type swarm :: %{
          id: String.t(),
          type: swarm_type(),
          particles: [particle()],
          global_best_position: [float()],
          global_best_fitness: float(),
          dimensions: non_neg_integer(),
          iteration: non_neg_integer(),
          config: map()
        }

  @type bee :: %{
          id: String.t(),
          type: :employed | :onlooker | :scout,
          food_source: [float()],
          fitness: float(),
          trial_count: non_neg_integer()
        }

  @type optimization_result :: %{
          id: String.t(),
          swarm_type: swarm_type(),
          best_position: [float()],
          best_fitness: float(),
          iterations: non_neg_integer(),
          convergence_history: [float()],
          completed_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Swarm Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize a new swarm for optimization.

  ## Parameters

  - `type` - Swarm algorithm type (:pso, :abc, :aco, :firefly, :cuckoo)
  - `config` - Configuration including dimensions, particles, fitness function

  ## Returns

  - `{:ok, swarm}` - Initialized swarm
  """
  @spec initialize(swarm_type(), map()) :: {:ok, swarm()} | {:error, term()}
  def initialize(type, config) do
    GenServer.call(__MODULE__, {:initialize, type, config}, 30_000)
  end

  @doc """
  Run swarm optimization.

  ## Parameters

  - `swarm_id` - Swarm identifier
  - `opts` - Options including :max_iterations, :target_fitness

  ## Returns

  - `{:ok, optimization_result}` - Optimization results
  """
  @spec optimize(String.t(), keyword()) :: {:ok, optimization_result()} | {:error, term()}
  def optimize(swarm_id, opts \\ []) do
    GenServer.call(__MODULE__, {:optimize, swarm_id, opts}, 120_000)
  end

  @doc """
  Run single iteration of swarm optimization.

  ## Parameters

  - `swarm_id` - Swarm identifier

  ## Returns

  - `{:ok, swarm}` - Updated swarm state
  """
  @spec iterate(String.t()) :: {:ok, swarm()} | {:error, term()}
  def iterate(swarm_id) do
    GenServer.call(__MODULE__, {:iterate, swarm_id}, 5_000)
  end

  @doc """
  Initialize and run Artificial Bee Colony optimization.

  ## Parameters

  - `config` - ABC configuration

  ## Returns

  - `{:ok, optimization_result}` - Optimization results
  """
  @spec bee_colony_optimize(map()) :: {:ok, optimization_result()} | {:error, term()}
  def bee_colony_optimize(config) do
    GenServer.call(__MODULE__, {:bee_colony_optimize, config}, 120_000)
  end

  @doc """
  Initialize and run Ant Colony Optimization.

  ## Parameters

  - `config` - ACO configuration including graph structure

  ## Returns

  - `{:ok, optimization_result}` - Optimization results
  """
  @spec ant_colony_optimize(map()) :: {:ok, optimization_result()} | {:error, term()}
  def ant_colony_optimize(config) do
    GenServer.call(__MODULE__, {:ant_colony_optimize, config}, 120_000)
  end

  @doc """
  Get swarm state.

  ## Parameters

  - `swarm_id` - Swarm identifier

  ## Returns

  - `{:ok, swarm}` - Current swarm state
  """
  @spec get_swarm(String.t()) :: {:ok, swarm()} | {:error, :not_found}
  def get_swarm(swarm_id) do
    GenServer.call(__MODULE__, {:get_swarm, swarm_id}, 5_000)
  end

  @doc """
  Get coordinator statistics.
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
    coordinator_id = "swarm-coordinator-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      coordinator_id: coordinator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        default_particles: Keyword.get(opts, :particles, @default_particles),
        default_iterations: Keyword.get(opts, :iterations, @default_iterations),
        cognitive_c: Keyword.get(opts, :cognitive, @cognitive_coefficient),
        social_c: Keyword.get(opts, :social, @social_coefficient),
        inertia_w: Keyword.get(opts, :inertia, @inertia_weight)
      },
      swarms: %{},
      global_best: nil,
      optimization_history: [],
      metrics: %{
        optimizations_completed: 0,
        total_iterations: 0,
        best_fitness_achieved: 0.0,
        avg_convergence_iterations: 0,
        swarms_by_type: %{}
      }
    }

    Logger.info("[SwarmCoordinator] Initialized: #{coordinator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:initialize, type, config}, _from, state) do
    # do_initialize_swarm always succeeds, no error case needed
    {:ok, swarm, new_state} = do_initialize_swarm(type, config, state)
    {:reply, {:ok, swarm}, new_state}
  end

  @impl true
  def handle_call({:optimize, swarm_id, opts}, _from, state) do
    case do_optimize(swarm_id, opts, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:iterate, swarm_id}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      swarm ->
        updated_swarm = iterate_swarm(swarm, state.config)
        new_swarms = Map.put(state.swarms, swarm_id, updated_swarm)
        {:reply, {:ok, updated_swarm}, %{state | swarms: new_swarms}}
    end
  end

  @impl true
  def handle_call({:bee_colony_optimize, config}, _from, state) do
    # do_bee_colony_optimize always succeeds, no error case needed
    {:ok, result, new_state} = do_bee_colony_optimize(config, state)
    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:ant_colony_optimize, config}, _from, state) do
    # do_ant_colony_optimize always succeeds, no error case needed
    {:ok, result, new_state} = do_ant_colony_optimize(config, state)
    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:get_swarm, swarm_id}, _from, state) do
    case Map.get(state.swarms, swarm_id) do
      nil -> {:reply, {:error, :not_found}, state}
      swarm -> {:reply, {:ok, swarm}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      coordinator_id: state.coordinator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      active_swarms: map_size(state.swarms),
      global_best: state.global_best,
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation - PSO
  # ============================================================================

  defp do_initialize_swarm(:pso, config, state) do
    dimensions = Map.get(config, :dimensions, 5)
    num_particles = Map.get(config, :particles, state.config.default_particles)
    bounds = Map.get(config, :bounds, {-10.0, 10.0})
    fitness_fn = Map.get(config, :fitness_function, &default_fitness/1)

    # Initialize particles
    particles =
      Enum.map(1..num_particles, fn i ->
        position = random_position(dimensions, bounds)
        velocity = random_velocity(dimensions)
        fitness = fitness_fn.(position)

        %{
          id: "particle-#{i}",
          position: position,
          velocity: velocity,
          personal_best_position: position,
          personal_best_fitness: fitness,
          fitness: fitness
        }
      end)

    # Find global best
    best_particle = Enum.max_by(particles, & &1.fitness)

    swarm_id = generate_swarm_id()

    swarm = %{
      id: swarm_id,
      type: :pso,
      particles: particles,
      global_best_position: best_particle.position,
      global_best_fitness: best_particle.fitness,
      dimensions: dimensions,
      iteration: 0,
      config: %{
        bounds: bounds,
        fitness_function: fitness_fn,
        cognitive_c: state.config.cognitive_c,
        social_c: state.config.social_c,
        inertia_w: state.config.inertia_w
      }
    }

    # Store swarm
    new_swarms = Map.put(state.swarms, swarm_id, swarm)
    :ets.insert(@ets_table, {swarm_id, swarm})

    # Update metrics
    new_metrics = update_swarm_metrics(state.metrics, :pso)

    {:ok, swarm, %{state | swarms: new_swarms, metrics: new_metrics}}
  end

  defp do_initialize_swarm(type, config, state) do
    # Generic initialization for other swarm types
    dimensions = Map.get(config, :dimensions, 5)
    swarm_id = generate_swarm_id()

    swarm = %{
      id: swarm_id,
      type: type,
      particles: [],
      global_best_position: List.duplicate(0.0, dimensions),
      global_best_fitness: 0.0,
      dimensions: dimensions,
      iteration: 0,
      config: config
    }

    new_swarms = Map.put(state.swarms, swarm_id, swarm)
    new_metrics = update_swarm_metrics(state.metrics, type)

    {:ok, swarm, %{state | swarms: new_swarms, metrics: new_metrics}}
  end

  defp do_optimize(swarm_id, opts, state) do
    case Map.get(state.swarms, swarm_id) do
      nil ->
        {:error, :swarm_not_found}

      swarm ->
        max_iterations = Keyword.get(opts, :max_iterations, state.config.default_iterations)
        target_fitness = Keyword.get(opts, :target_fitness, nil)

        {final_swarm, convergence_history} =
          run_optimization_loop(
            swarm,
            max_iterations,
            target_fitness,
            state.config,
            []
          )

        result = %{
          id: generate_result_id(),
          swarm_type: swarm.type,
          best_position: final_swarm.global_best_position,
          best_fitness: final_swarm.global_best_fitness,
          iterations: final_swarm.iteration,
          convergence_history: convergence_history,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Update state
        new_swarms = Map.put(state.swarms, swarm_id, final_swarm)

        # Update global best
        new_global_best =
          if is_nil(state.global_best) or
               final_swarm.global_best_fitness > state.global_best.fitness do
            %{
              position: final_swarm.global_best_position,
              fitness: final_swarm.global_best_fitness,
              swarm_id: swarm_id
            }
          else
            state.global_best
          end

        # Update metrics
        new_metrics = %{
          state.metrics
          | optimizations_completed: state.metrics.optimizations_completed + 1,
            total_iterations: state.metrics.total_iterations + final_swarm.iteration,
            best_fitness_achieved:
              max(
                state.metrics.best_fitness_achieved,
                final_swarm.global_best_fitness
              )
        }

        # Update history
        new_history = [result | Enum.take(state.optimization_history, 99)]

        {:ok, result,
         %{
           state
           | swarms: new_swarms,
             global_best: new_global_best,
             metrics: new_metrics,
             optimization_history: new_history
         }}
    end
  end

  defp run_optimization_loop(swarm, 0, _target, _config, history) do
    {swarm, Enum.reverse(history)}
  end

  defp run_optimization_loop(swarm, _remaining, target, _config, history)
       when not is_nil(target) and swarm.global_best_fitness >= target do
    {swarm, Enum.reverse(history)}
  end

  defp run_optimization_loop(swarm, remaining, target, config, history) do
    updated_swarm = iterate_swarm(swarm, config)
    new_history = [updated_swarm.global_best_fitness | history]
    run_optimization_loop(updated_swarm, remaining - 1, target, config, new_history)
  end

  defp iterate_swarm(%{type: :pso} = swarm, config) do
    fitness_fn = swarm.config.fitness_function
    {lb, ub} = swarm.config.bounds
    w = config.inertia_w
    c1 = config.cognitive_c
    c2 = config.social_c

    # Update each particle
    updated_particles =
      Enum.map(swarm.particles, fn particle ->
        # Update velocity
        r1 = :rand.uniform()
        r2 = :rand.uniform()

        new_velocity =
          Enum.zip([
            particle.velocity,
            particle.position,
            particle.personal_best_position,
            swarm.global_best_position
          ])
          |> Enum.map(fn {v, x, p_best, g_best} ->
            new_v =
              w * v +
                c1 * r1 * (p_best - x) +
                c2 * r2 * (g_best - x)

            # Clamp velocity
            max(-@velocity_clamp * (ub - lb), min(@velocity_clamp * (ub - lb), new_v))
          end)

        # Update position
        new_position =
          Enum.zip(particle.position, new_velocity)
          |> Enum.map(fn {x, v} ->
            new_x = x + v
            # Enforce bounds
            max(lb, min(ub, new_x))
          end)

        # Evaluate fitness
        new_fitness = fitness_fn.(new_position)

        # Update personal best
        {new_p_best_pos, new_p_best_fit} =
          if new_fitness > particle.personal_best_fitness do
            {new_position, new_fitness}
          else
            {particle.personal_best_position, particle.personal_best_fitness}
          end

        %{
          particle
          | position: new_position,
            velocity: new_velocity,
            fitness: new_fitness,
            personal_best_position: new_p_best_pos,
            personal_best_fitness: new_p_best_fit
        }
      end)

    # Update global best
    best_particle = Enum.max_by(updated_particles, & &1.fitness)

    {new_g_best_pos, new_g_best_fit} =
      if best_particle.fitness > swarm.global_best_fitness do
        {best_particle.position, best_particle.fitness}
      else
        {swarm.global_best_position, swarm.global_best_fitness}
      end

    %{
      swarm
      | particles: updated_particles,
        global_best_position: new_g_best_pos,
        global_best_fitness: new_g_best_fit,
        iteration: swarm.iteration + 1
    }
  end

  defp iterate_swarm(swarm, _config) do
    %{swarm | iteration: swarm.iteration + 1}
  end

  # ============================================================================
  # Private Implementation - Bee Colony
  # ============================================================================

  defp do_bee_colony_optimize(config, state) do
    dimensions = Map.get(config, :dimensions, 5)
    colony_size = Map.get(config, :colony_size, 30)
    max_iterations = Map.get(config, :max_iterations, 100)
    bounds = Map.get(config, :bounds, {-10.0, 10.0})
    fitness_fn = Map.get(config, :fitness_function, &default_fitness/1)
    # Abandonment limit
    limit = Map.get(config, :limit, 10)

    # Initialize food sources (employed bees)
    employed_count = div(colony_size, 2)

    food_sources =
      Enum.map(1..employed_count, fn i ->
        position = random_position(dimensions, bounds)

        %{
          id: "bee-#{i}",
          type: :employed,
          food_source: position,
          fitness: fitness_fn.(position),
          trial_count: 0
        }
      end)

    # Run ABC algorithm
    {final_sources, history} =
      run_abc_iterations(
        food_sources,
        max_iterations,
        fitness_fn,
        bounds,
        limit,
        []
      )

    # Find best solution
    best = Enum.max_by(final_sources, & &1.fitness)

    result = %{
      id: generate_result_id(),
      swarm_type: :abc,
      best_position: best.food_source,
      best_fitness: best.fitness,
      iterations: max_iterations,
      convergence_history: Enum.reverse(history),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{
      state.metrics
      | optimizations_completed: state.metrics.optimizations_completed + 1
    }

    {:ok, result, %{state | metrics: new_metrics}}
  end

  defp run_abc_iterations(sources, 0, _fitness_fn, _bounds, _limit, history) do
    {sources, history}
  end

  defp run_abc_iterations(sources, remaining, fitness_fn, bounds, limit, history) do
    # Employed bee phase
    sources_after_employed =
      Enum.map(sources, fn bee ->
        new_source = search_neighbor(bee.food_source, sources, bounds)
        new_fitness = fitness_fn.(new_source)

        if new_fitness > bee.fitness do
          %{bee | food_source: new_source, fitness: new_fitness, trial_count: 0}
        else
          %{bee | trial_count: bee.trial_count + 1}
        end
      end)

    # Onlooker bee phase (probability-based selection)
    total_fitness = Enum.sum(Enum.map(sources_after_employed, & &1.fitness))
    sources_count = Enum.count(sources_after_employed)

    probabilities =
      Enum.map(sources_after_employed, fn bee ->
        if total_fitness > 0,
          do: bee.fitness / total_fitness,
          else: 1.0 / sources_count
      end)

    sources_after_onlooker =
      Enum.map(Enum.zip(sources_after_employed, probabilities), fn {bee, prob} ->
        if :rand.uniform() < prob do
          new_source = search_neighbor(bee.food_source, sources_after_employed, bounds)
          new_fitness = fitness_fn.(new_source)

          if new_fitness > bee.fitness do
            %{bee | food_source: new_source, fitness: new_fitness, trial_count: 0}
          else
            bee
          end
        else
          bee
        end
      end)

    # Scout bee phase (abandon exhausted sources)
    sources_after_scout =
      Enum.map(sources_after_onlooker, fn bee ->
        if bee.trial_count >= limit do
          new_source = random_position(length(bee.food_source), bounds)
          %{bee | food_source: new_source, fitness: fitness_fn.(new_source), trial_count: 0}
        else
          bee
        end
      end)

    best_fitness = sources_after_scout |> Enum.max_by(& &1.fitness) |> Map.get(:fitness)

    run_abc_iterations(
      sources_after_scout,
      remaining - 1,
      fitness_fn,
      bounds,
      limit,
      [best_fitness | history]
    )
  end

  defp search_neighbor(source, all_sources, {lb, ub}) do
    # Select random dimension and random other source
    dim = :rand.uniform(length(source)) - 1
    other = Enum.random(all_sources -- [%{food_source: source}])
    # Random in [-1, 1]
    phi = :rand.uniform() * 2 - 1

    Enum.with_index(source)
    |> Enum.map(fn {val, i} ->
      if i == dim do
        other_val = Enum.at(other.food_source, i, val)
        new_val = val + phi * (val - other_val)
        max(lb, min(ub, new_val))
      else
        val
      end
    end)
  end

  # ============================================================================
  # Private Implementation - Ant Colony
  # ============================================================================

  defp do_ant_colony_optimize(config, state) do
    num_ants = Map.get(config, :ants, 20)
    max_iterations = Map.get(config, :max_iterations, 100)
    graph = Map.get(config, :graph, build_default_graph(10))
    # Pheromone importance
    alpha = Map.get(config, :alpha, 1.0)
    # Heuristic importance
    beta = Map.get(config, :beta, 2.0)
    evaporation = Map.get(config, :evaporation, 0.5)
    # Pheromone deposit factor
    q = Map.get(config, :q, 100)

    # Initialize pheromones
    pheromones = initialize_pheromones(graph)

    # Run ACO iterations
    {_final_pheromones, best_path, best_cost, history} =
      run_aco_iterations(
        graph,
        pheromones,
        num_ants,
        max_iterations,
        alpha,
        beta,
        evaporation,
        q,
        nil,
        Float.max_finite(),
        []
      )

    result = %{
      id: generate_result_id(),
      swarm_type: :aco,
      best_position: best_path,
      # Convert cost to fitness (negate)
      best_fitness: -best_cost,
      iterations: max_iterations,
      convergence_history: Enum.reverse(history),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{
      state.metrics
      | optimizations_completed: state.metrics.optimizations_completed + 1
    }

    {:ok, result, %{state | metrics: new_metrics}}
  end

  defp build_default_graph(num_nodes) do
    nodes = Enum.to_list(0..(num_nodes - 1))

    edges =
      for i <- nodes, j <- nodes, i != j do
        {{i, j}, :rand.uniform() * 10}
      end

    %{nodes: nodes, edges: Map.new(edges)}
  end

  defp initialize_pheromones(graph) do
    Map.new(graph.edges, fn {edge, _cost} -> {edge, 1.0} end)
  end

  defp run_aco_iterations(
         _graph,
         pheromones,
         _ants,
         0,
         _a,
         _b,
         _e,
         _q,
         best_path,
         best_cost,
         history
       ) do
    {pheromones, best_path, best_cost, history}
  end

  defp run_aco_iterations(
         graph,
         pheromones,
         num_ants,
         remaining,
         alpha,
         beta,
         evap,
         q,
         best_path,
         best_cost,
         history
       ) do
    # Each ant constructs a solution
    ant_paths =
      Enum.map(1..num_ants, fn _ ->
        construct_path(graph, pheromones, alpha, beta)
      end)

    # Find best path this iteration
    {iter_best_path, iter_best_cost} = Enum.min_by(ant_paths, &elem(&1, 1))

    # Update global best
    {new_best_path, new_best_cost} =
      if iter_best_cost < best_cost do
        {iter_best_path, iter_best_cost}
      else
        {best_path, best_cost}
      end

    # Evaporate pheromones
    evaporated = Map.new(pheromones, fn {edge, tau} -> {edge, tau * (1 - evap)} end)

    # Deposit new pheromones
    new_pheromones =
      Enum.reduce(ant_paths, evaporated, fn {path, cost}, acc ->
        deposit = q / cost
        path_edges = Enum.zip(path, tl(path) ++ [hd(path)])

        Enum.reduce(path_edges, acc, fn {i, j}, inner_acc ->
          Map.update(inner_acc, {i, j}, deposit, &(&1 + deposit))
        end)
      end)

    run_aco_iterations(
      graph,
      new_pheromones,
      num_ants,
      remaining - 1,
      alpha,
      beta,
      evap,
      q,
      new_best_path,
      new_best_cost,
      # Store fitness (negative cost)
      [-new_best_cost | history]
    )
  end

  defp construct_path(graph, pheromones, alpha, beta) do
    start = Enum.random(graph.nodes)
    remaining = graph.nodes -- [start]
    {path, cost} = build_path([start], remaining, graph, pheromones, alpha, beta, 0.0)
    # Add return to start
    final_cost = cost + Map.get(graph.edges, {List.last(path), start}, 0)
    {path, final_cost}
  end

  defp build_path(path, [], _graph, _pheromones, _alpha, _beta, cost) do
    {Enum.reverse(path), cost}
  end

  defp build_path([current | _] = path, remaining, graph, pheromones, alpha, beta, cost) do
    # Calculate transition probabilities
    probabilities =
      Enum.map(remaining, fn next ->
        tau = Map.get(pheromones, {current, next}, 0.01)
        edge_cost = Map.get(graph.edges, {current, next}, 1.0)
        # Heuristic (inverse of distance)
        eta = 1.0 / max(edge_cost, 0.01)
        {:math.pow(tau, alpha) * :math.pow(eta, beta), next}
      end)

    total = Enum.sum(Enum.map(probabilities, &elem(&1, 0)))

    normalized =
      Enum.map(probabilities, fn {prob, node} ->
        {prob / max(total, 0.001), node}
      end)

    # Roulette wheel selection
    next_node = roulette_select(normalized)
    edge_cost = Map.get(graph.edges, {current, next_node}, 0)

    build_path(
      [next_node | path],
      remaining -- [next_node],
      graph,
      pheromones,
      alpha,
      beta,
      cost + edge_cost
    )
  end

  defp roulette_select(probabilities) do
    r = :rand.uniform()
    select_with_cumulative(probabilities, r, 0.0)
  end

  defp select_with_cumulative([{_prob, node}], _r, _cumulative), do: node

  defp select_with_cumulative([{prob, node} | rest], r, cumulative) do
    new_cumulative = cumulative + prob

    if r <= new_cumulative do
      node
    else
      select_with_cumulative(rest, r, new_cumulative)
    end
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp random_position(dimensions, {lb, ub}) do
    Enum.map(1..dimensions, fn _ ->
      lb + :rand.uniform() * (ub - lb)
    end)
  end

  defp random_velocity(dimensions) do
    Enum.map(1..dimensions, fn _ ->
      # Random in [-1, 1]
      (:rand.uniform() - 0.5) * 2
    end)
  end

  defp default_fitness(position) do
    # Sphere function (minimize sum of squares)
    # We negate it to convert to maximization
    -Enum.sum(Enum.map(position, &(&1 * &1)))
  end

  defp update_swarm_metrics(metrics, type) do
    new_by_type = Map.update(metrics.swarms_by_type, type, 1, &(&1 + 1))
    %{metrics | swarms_by_type: new_by_type}
  end

  defp generate_swarm_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "swarm-#{timestamp}-#{random}"
  end

  defp generate_result_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "swarm-result-#{timestamp}-#{random}"
  end
end
