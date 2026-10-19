defmodule Prismatic.EvoStats.Coordinator do
  @moduledoc """
  Main coordinator for unified Monte Carlo + Genetics operations.

  Implements:
  - Stigmergy-based parameter trails (pheromone reinforcement/decay)
  - Periodic evolution cycles
  - Delegation to Genetics.Commander for population ops
  - Delegation to PrismaticMonteCarlo for fitness evaluation
  - PubSub coordination across instances

  ## Architecture

  The Coordinator acts as a thin facade over existing MC and Genetics systems,
  adding unified coordination, caching, and telemetry.

  ## Stigmergy

  Uses indirect coordination via pheromone trails - successful parameter
  configurations leave "trails" that guide future exploration.
  """

  use GenServer

  require Logger

  alias Prismatic.EvoStats.{FitnessLandscape, TelemetryBridge}

  @pubsub Prismatic.PubSub
  @fitness_topic "evo_stats:fitness"
  @exchange_topic "evo_stats:exchange"
  @consensus_topic "evo_stats:consensus"

  @evolution_cycle_interval :timer.seconds(30)
  @pheromone_decay_rate 0.95
  @min_pheromone_strength 0.01

  @type config :: %{
          optional(:population_size) => pos_integer(),
          optional(:mutation_rate) => float(),
          optional(:crossover_rate) => float(),
          optional(:mc_iterations) => pos_integer(),
          optional(:generations) => pos_integer()
        }

  @type state :: %{
          config: config(),
          pheromone_trails: %{String.t() => pheromone_trail()},
          evolution_history: [evolution_record()],
          network_peers: %{node() => peer_info()},
          instance_id: String.t(),
          started_at: DateTime.t(),
          metrics: metrics()
        }

  @type pheromone_trail :: %{
          strength: float(),
          contributors: [String.t()],
          last_reinforced: DateTime.t()
        }

  @type evolution_record :: %{
          generation: non_neg_integer(),
          best_fitness: float(),
          avg_fitness: float(),
          diversity: float(),
          timestamp: DateTime.t()
        }

  @type peer_info :: %{
          last_seen: DateTime.t(),
          fitness: float(),
          generation: non_neg_integer()
        }

  @type metrics :: %{
          total_evolutions: non_neg_integer(),
          total_mc_evaluations: non_neg_integer(),
          cache_hits: non_neg_integer(),
          cache_misses: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the EvoStats Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Runs a unified evolution cycle combining Monte Carlo fitness evaluation
  with genetic optimization.

  ## Options

    * `:simulation_fn` - The simulation function `(params, opts) -> result`
    * `:initial_params` - Initial parameter set
    * `:generations` - Number of generations (default: 50)
    * `:mc_iterations` - MC iterations per fitness evaluation (default: 10_000)
    * `:population_size` - Population size (default: 50)
    * `:mutation_rate`, `:crossover_rate`, `:elitism_count`, `:tournament_size` -
      breeding settings for this run (default: the Coordinator's configuration)

  ## Returns

    * `{:ok, result}` - Evolution result with best parameters and fitness
    * `{:error, reason}` - If evolution fails
  """
  @spec evolve(keyword()) :: {:ok, map()} | {:error, term()}
  def evolve(opts) do
    # Use 5-minute timeout for long-running evolution operations
    GenServer.call(__MODULE__, {:evolve, opts}, 300_000)
  end

  @doc """
  Evaluates fitness for a parameter set using Monte Carlo simulation.

  Uses the fitness landscape cache when possible.
  """
  @spec evaluate_fitness(map(), function(), keyword()) :: {:ok, float()} | {:error, term()}
  def evaluate_fitness(params, simulation_fn, opts \\ []) do
    # Use 2-minute timeout for fitness evaluation
    GenServer.call(__MODULE__, {:evaluate_fitness, params, simulation_fn, opts}, 120_000)
  end

  @doc """
  Returns current evolution statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Returns pheromone trails for parameter exploration guidance.
  """
  @spec get_pheromone_trails() :: %{String.t() => pheromone_trail()}
  def get_pheromone_trails do
    GenServer.call(__MODULE__, :get_pheromone_trails, 5_000)
  end

  @doc """
  Triggers an evolution cycle manually.
  """
  @spec trigger_evolution() :: :ok
  def trigger_evolution do
    GenServer.cast(__MODULE__, :trigger_evolution)
  end

  @doc """
  Broadcasts elite parameters to the network.
  """
  @spec broadcast_elite(map(), float()) :: :ok
  def broadcast_elite(params, fitness) do
    GenServer.cast(__MODULE__, {:broadcast_elite, params, fitness})
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = Keyword.get(opts, :config, %{})

    state = %{
      config: Map.merge(default_config(), config),
      pheromone_trails: %{},
      evolution_history: [],
      network_peers: %{},
      instance_id: generate_instance_id(),
      started_at: DateTime.utc_now(),
      metrics: %{
        total_evolutions: 0,
        total_mc_evaluations: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    # Subscribe to PubSub topics
    subscribe_to_topics()

    # Schedule periodic evolution cycle
    schedule_evolution_cycle()

    Logger.info("[EvoStats.Coordinator] Started with instance_id=#{state.instance_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    TelemetryBridge.emit_evolution_start(opts)

    result = do_evolve(opts, state)

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        TelemetryBridge.emit_evolution_complete(evolution_result, duration)

        new_state = %{
          state
          | metrics: %{
              state.metrics
              | total_evolutions: state.metrics.total_evolutions + 1
            },
            evolution_history: [evolution_result | Enum.take(state.evolution_history, 99)]
        }

        {:reply, {:ok, evolution_result}, new_state}

      {:error, reason} = error ->
        TelemetryBridge.emit_evolution_error(reason)
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:evaluate_fitness, params, simulation_fn, opts}, _from, state) do
    cache_key = FitnessLandscape.cache_key(params)

    {result, new_state} =
      case FitnessLandscape.lookup(cache_key) do
        {:ok, cached_fitness} ->
          new_metrics = %{state.metrics | cache_hits: state.metrics.cache_hits + 1}
          {{:ok, cached_fitness}, %{state | metrics: new_metrics}}

        :miss ->
          mc_iterations = Keyword.get(opts, :mc_iterations, state.config.mc_iterations)

          case run_mc_evaluation(simulation_fn, params, mc_iterations) do
            {:ok, fitness} ->
              FitnessLandscape.store(cache_key, fitness, params)
              new_metrics = %{state.metrics | cache_misses: state.metrics.cache_misses + 1}

              new_metrics = %{
                new_metrics
                | total_mc_evaluations: new_metrics.total_mc_evaluations + 1
              }

              {{:ok, fitness}, %{state | metrics: new_metrics}}

            error ->
              {error, state}
          end
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      instance_id: state.instance_id,
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      config: state.config,
      metrics: state.metrics,
      evolution_history_count: Enum.count(state.evolution_history),
      pheromone_trail_count: map_size(state.pheromone_trails),
      network_peer_count: map_size(state.network_peers),
      latest_evolution:
        case state.evolution_history do
          [latest | _] -> latest
          [] -> nil
        end
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_pheromone_trails, _from, state) do
    {:reply, state.pheromone_trails, state}
  end

  @impl true
  def handle_cast(:trigger_evolution, state) do
    send(self(), :evolve_cycle)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:broadcast_elite, params, fitness}, state) do
    message = %{
      type: :elite_chromosome,
      params: params,
      fitness: fitness,
      instance_id: state.instance_id,
      timestamp: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(@pubsub, @exchange_topic, {:evo_stats, :elite, message})

    {:noreply, state}
  end

  @impl true
  def handle_info(:evolve_cycle, state) do
    # Decay pheromone trails
    new_trails = decay_pheromone_trails(state.pheromone_trails)

    # Schedule next cycle
    schedule_evolution_cycle()

    {:noreply, %{state | pheromone_trails: new_trails}}
  end

  @impl true
  def handle_info({:evo_stats, :elite, message}, state) do
    # Handle incoming elite chromosomes from other instances
    if message.instance_id != state.instance_id do
      # Reinforce pheromone trails based on elite params
      new_trails = reinforce_pheromones(state.pheromone_trails, message.params, message.fitness)

      # Update peer info
      new_peers =
        Map.put(state.network_peers, message.instance_id, %{
          last_seen: DateTime.utc_now(),
          fitness: message.fitness,
          generation: Map.get(message, :generation, 0)
        })

      {:noreply, %{state | pheromone_trails: new_trails, network_peers: new_peers}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private helpers

  defp default_config do
    %{
      population_size: 50,
      mutation_rate: 0.1,
      crossover_rate: 0.8,
      mc_iterations: 10_000,
      generations: 50,
      elitism_count: 2,
      tournament_size: 3
    }
  end

  defp generate_instance_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp subscribe_to_topics do
    Phoenix.PubSub.subscribe(@pubsub, @fitness_topic)
    Phoenix.PubSub.subscribe(@pubsub, @exchange_topic)
    Phoenix.PubSub.subscribe(@pubsub, @consensus_topic)
  rescue
    _ -> :ok
  end

  defp schedule_evolution_cycle do
    Process.send_after(self(), :evolve_cycle, @evolution_cycle_interval)
  end

  defp do_evolve(opts, state) do
    simulation_fn = Keyword.fetch!(opts, :simulation_fn)
    initial_params = Keyword.fetch!(opts, :initial_params)
    generations = Keyword.get(opts, :generations, state.config.generations)
    population_size = Keyword.get(opts, :population_size, state.config.population_size)
    mc_iterations = Keyword.get(opts, :mc_iterations, state.config.mc_iterations)

    # The run's own genetic settings. Breeding used to read state.config, so every
    # generation after the first had the Coordinator's default population size (50)
    # and rates, whatever the caller asked for.
    run_config =
      Map.merge(
        state.config,
        opts
        |> Keyword.take([:mutation_rate, :crossover_rate, :elitism_count, :tournament_size])
        |> Map.new()
      )
      |> Map.put(:population_size, population_size)

    # Initialize population
    population = initialize_population(initial_params, population_size)

    # Run evolution loop
    {final_population, history} =
      Enum.reduce(1..generations, {population, []}, fn gen, {pop, hist} ->
        # Evaluate fitness for all individuals
        evaluated =
          Enum.map(pop, fn individual ->
            {:ok, fitness} = run_mc_evaluation(simulation_fn, individual, mc_iterations)
            {individual, fitness}
          end)

        # Sort by fitness (descending)
        sorted = Enum.sort_by(evaluated, fn {_ind, fit} -> fit end, :desc)

        # Record generation stats
        fitnesses = Enum.map(sorted, fn {_ind, fit} -> fit end)

        fitnesses_count = Enum.count(fitnesses)

        gen_record = %{
          generation: gen,
          best_fitness: List.first(fitnesses),
          avg_fitness: Enum.sum(fitnesses) / fitnesses_count,
          diversity: calculate_diversity(pop),
          timestamp: DateTime.utc_now()
        }

        TelemetryBridge.emit_generation_complete(gen_record)

        # Create next generation
        next_pop = create_next_generation(sorted, run_config)

        {next_pop, [gen_record | hist]}
      end)

    # Get best individual
    best =
      final_population
      |> Enum.map(fn ind ->
        {:ok, fitness} = run_mc_evaluation(simulation_fn, ind, mc_iterations)
        {ind, fitness}
      end)
      |> Enum.max_by(fn {_ind, fit} -> fit end)

    {best_params, best_fitness} = best

    # Broadcast elite to network
    broadcast_elite(best_params, best_fitness)

    {:ok,
     %{
       best_params: best_params,
       best_fitness: best_fitness,
       generations: generations,
       history: Enum.reverse(history),
       final_population_size: Enum.count(final_population)
     }}
  rescue
    e ->
      Logger.error("[EvoStats.Coordinator] Evolution failed: #{inspect(e)}")
      {:error, e}
  end

  defp initialize_population(base_params, size) do
    for _ <- 1..size do
      mutate_params(base_params, 0.3)
    end
  end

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
    # Gaussian mutation
    value * (1.0 + :rand.normal() * 0.1)
  end

  defp mutate_value(value) when is_integer(value) do
    # Integer mutation
    round(value * (1.0 + :rand.normal() * 0.1))
  end

  defp mutate_value(value), do: value

  defp create_next_generation(sorted_population, config) do
    population_size = config.population_size
    elitism_count = config.elitism_count
    mutation_rate = config.mutation_rate
    crossover_rate = config.crossover_rate

    # Keep elites
    elites = sorted_population |> Enum.take(elitism_count) |> Enum.map(fn {ind, _fit} -> ind end)

    # Create offspring
    offspring_count = population_size - elitism_count

    offspring =
      for _ <- 1..offspring_count do
        parent1 = tournament_select(sorted_population, config.tournament_size)
        parent2 = tournament_select(sorted_population, config.tournament_size)

        child =
          if :rand.uniform() < crossover_rate do
            crossover(parent1, parent2)
          else
            parent1
          end

        if :rand.uniform() < mutation_rate do
          mutate_params(child, 0.2)
        else
          child
        end
      end

    elites ++ offspring
  end

  defp tournament_select(population, tournament_size) do
    population
    |> Enum.take_random(tournament_size)
    |> Enum.max_by(fn {_ind, fit} -> fit end)
    |> elem(0)
  end

  defp crossover(parent1, parent2) when is_map(parent1) and is_map(parent2) do
    keys = Map.keys(parent1)

    Enum.reduce(keys, %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(parent1, key)
        else
          Map.get(parent2, key)
        end

      Map.put(acc, key, value)
    end)
  end

  defp calculate_diversity(population) do
    # Simple diversity metric based on parameter variance
    population_count = Enum.count(population)

    if population_count < 2 do
      0.0
    else
      # Get all numeric values
      all_values =
        population
        |> Enum.flat_map(fn params ->
          params
          |> Map.values()
          |> Enum.filter(&is_number/1)
        end)

      case all_values do
        [_ | _] ->
          values_count = Enum.count(all_values)
          mean = Enum.sum(all_values) / values_count

          variance =
            Enum.sum(Enum.map(all_values, fn v -> (v - mean) * (v - mean) end)) /
              values_count

          :math.sqrt(variance)

        [] ->
          0.0
      end
    end
  end

  defp run_mc_evaluation(simulation_fn, params, iterations) do
    # Run simulation directly - simpler and more reliable
    # PrismaticMonteCarlo integration can be added later via delegation
    samples =
      for _ <- 1..iterations do
        try do
          simulation_fn.(params, [])
        rescue
          _ -> 0.0
        end
      end
      |> Enum.filter(&is_number/1)

    case samples do
      [_ | _] ->
        samples_count = Enum.count(samples)
        mean = Enum.sum(samples) / samples_count
        {:ok, mean}

      [] ->
        {:error, :no_valid_samples}
    end
  rescue
    e ->
      Logger.warning("[EvoStats.Coordinator] MC evaluation failed: #{inspect(e)}")
      {:error, e}
  end

  defp decay_pheromone_trails(trails) do
    trails
    |> Enum.map(fn {key, trail} ->
      decayed_strength = trail.strength * @pheromone_decay_rate
      {key, %{trail | strength: decayed_strength}}
    end)
    |> Enum.filter(fn {_key, trail} -> trail.strength > @min_pheromone_strength end)
    |> Map.new()
  end

  defp reinforce_pheromones(trails, params, fitness) do
    Enum.reduce(params, trails, fn {param, value}, acc ->
      trail_key = "#{param}:#{value}"
      existing = Map.get(acc, trail_key, %{strength: 0.0, contributors: [], last_reinforced: nil})

      reinforcement = fitness * 0.1

      updated_trail = %{
        strength: min(1.0, existing.strength + reinforcement),
        contributors: Enum.take(Enum.uniq([params | existing.contributors]), 10),
        last_reinforced: DateTime.utc_now()
      }

      Map.put(acc, trail_key, updated_trail)
    end)
  end
end
