defmodule Prismatic.LLM.RouterV2.GeneticOptimizer do
  @moduledoc """
  Genetic optimization engine for RouterV2 parameters.

  This GenServer coordinates the genetic optimization lifecycle:
  1. Fitness evaluation from performance metrics
  2. Selection of best-performing configurations
  3. Mutation and crossover operations
  4. A/B testing of evolved variants
  5. Promotion of successful variants to production

  ## Architecture

  The GeneticOptimizer runs as part of the RouterV2 supervision tree and
  integrates with:
  - RouterV2 state for performance metrics
  - MycelialCoordinator for cross-instance coordination
  - ABTesting for variant validation
  - SafetyController for rollback protection

  ## Evolution Cycle

  1. **Fitness Evaluation** - Calculate fitness from performance window
  2. **Selection** - Tournament selection of best configurations
  3. **Crossover** - Domain crossover of selected parents
  4. **Mutation** - Adaptive mutation of offspring
  5. **A/B Testing** - Statistical validation of evolved variant
  6. **Promotion** - Apply winning variant to production

  ## Configuration

      config :prismatic, Prismatic.LLM.RouterV2.GeneticOptimizer,
        enabled: true,
        evolution_interval_ms: 300_000,  # 5 minutes
        population_size: 10,
        tournament_size: 4,
        crossover_rate: 0.30,
        mutation_rate: 0.15,
        min_samples_for_evolution: 100

  ## Usage

      # Start optimizer (typically done by supervisor)
      {:ok, pid} = GeneticOptimizer.start_link([])

      # Manual evolution trigger
      GeneticOptimizer.trigger_evolution()

      # Get current genome
      {:ok, genome} = GeneticOptimizer.get_current_genome()

      # Get optimization status
      status = GeneticOptimizer.get_status()
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.RouterV2.{ABTesting, Crossover, Fitness, Genome, Mutation}
  alias Prismatic.SessionContext.MycelialCoordinator
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @default_config %{
    enabled: true,
    evolution_interval_ms: 300_000,
    population_size: 10,
    tournament_size: 4,
    crossover_rate: 0.30,
    mutation_rate: 0.15,
    min_samples_for_evolution: 100,
    fitness_improvement_threshold: 0.02,
    max_stagnant_generations: 10
  }

  defstruct [
    :instance_id,
    :current_genome,
    :population,
    :fitness_history,
    :generation,
    :stagnant_generations,
    :last_evolution,
    :config,
    # :idle | :evolving | :testing | :paused
    :status
  ]

  @type t :: %__MODULE__{
          instance_id: String.t(),
          current_genome: Genome.t(),
          population: [Genome.t()],
          fitness_history: [float()],
          generation: non_neg_integer(),
          stagnant_generations: non_neg_integer(),
          last_evolution: DateTime.t() | nil,
          config: map(),
          status: :idle | :evolving | :testing | :paused
        }

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the current production genome configuration.
  """
  @spec get_current_genome() :: {:ok, Genome.t()} | {:error, term()}
  def get_current_genome do
    GenServer.call(__MODULE__, :get_current_genome, 15_000)
  end

  @doc """
  Get the current RouterV2 configuration (genome converted to config map).
  """
  @spec get_current_config() :: {:ok, map()} | {:error, term()}
  def get_current_config do
    GenServer.call(__MODULE__, :get_current_config, 15_000)
  end

  @doc """
  Manually trigger an evolution cycle.
  """
  @spec trigger_evolution() :: :ok | {:error, term()}
  def trigger_evolution do
    GenServer.call(__MODULE__, :trigger_evolution, 15_000)
  end

  @doc """
  Update fitness based on recent performance data.

  Called by RouterV2 after each request to update fitness metrics.
  """
  @spec report_performance(map()) :: :ok
  def report_performance(performance_data) do
    GenServer.cast(__MODULE__, {:report_performance, performance_data})
  end

  @doc """
  Get optimizer status and metrics.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Pause genetic optimization.
  """
  @spec pause() :: :ok
  def pause do
    GenServer.call(__MODULE__, :pause, 15_000)
  end

  @doc """
  Resume genetic optimization.
  """
  @spec resume() :: :ok
  def resume do
    GenServer.call(__MODULE__, :resume, 15_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}))
      |> Map.merge(Enum.into(opts, %{}))

    instance_id = generate_instance_id()

    # Initialize with default genome or load from storage
    current_genome = load_or_create_genome()

    # Initialize population
    population = initialize_population(current_genome, config.population_size)

    state = %__MODULE__{
      instance_id: instance_id,
      current_genome: current_genome,
      population: population,
      fitness_history: [],
      generation: 0,
      stagnant_generations: 0,
      last_evolution: nil,
      config: config,
      status: if(config.enabled, do: :idle, else: :paused)
    }

    # Schedule evolution cycles
    if config.enabled do
      schedule_evolution(config.evolution_interval_ms)
    end

    Logger.info(
      "[GeneticOptimizer] Initialized instance #{instance_id}, " <>
        "generation #{state.generation}, status: #{state.status}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_current_genome, _from, state) do
    {:reply, {:ok, state.current_genome}, state}
  end

  @impl GenServer
  def handle_call(:get_current_config, _from, state) do
    config = Genome.to_config(state.current_genome)
    {:reply, {:ok, config}, state}
  end

  @impl GenServer
  def handle_call(:trigger_evolution, _from, %{status: :paused} = state) do
    {:reply, {:error, :optimizer_paused}, state}
  end

  @impl GenServer
  def handle_call(:trigger_evolution, _from, state) do
    new_state = perform_evolution_cycle(state)
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      instance_id: state.instance_id,
      status: state.status,
      generation: state.generation,
      current_fitness: state.current_genome.fitness,
      fitness_history: Enum.take(state.fitness_history, 10),
      population_size: length(state.population),
      stagnant_generations: state.stagnant_generations,
      last_evolution: state.last_evolution,
      config: Map.take(state.config, [:evolution_interval_ms, :mutation_rate, :crossover_rate])
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:pause, _from, state) do
    Logger.info("[GeneticOptimizer] Paused")
    {:reply, :ok, %{state | status: :paused}}
  end

  @impl GenServer
  def handle_call(:resume, _from, state) do
    Logger.info("[GeneticOptimizer] Resumed")

    # Reschedule evolution
    schedule_evolution(state.config.evolution_interval_ms)

    {:reply, :ok, %{state | status: :idle}}
  end

  @impl GenServer
  def handle_cast({:report_performance, _performance_data}, state) do
    # Performance data is collected by RouterV2 state
    # We just track that we have activity
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:evolution_cycle, %{status: :paused} = state) do
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:evolution_cycle, state) do
    new_state = perform_evolution_cycle(state)

    # Schedule next cycle
    schedule_evolution(state.config.evolution_interval_ms)

    {:noreply, new_state}
  end

  ## Private Functions

  defp perform_evolution_cycle(state) do
    Logger.info("[GeneticOptimizer] Starting evolution cycle, generation #{state.generation + 1}")

    state = %{state | status: :evolving}

    # 1. Evaluate fitness for current genome
    fitness = evaluate_current_fitness(state)
    updated_genome = %{state.current_genome | fitness: fitness}

    # 2. Update fitness history
    fitness_history = [fitness | Enum.take(state.fitness_history, 20)]

    # 3. Check for improvement
    {_is_improved, stagnant_count} =
      check_improvement(fitness, state.fitness_history, state.stagnant_generations)

    # 4. Perform genetic operations
    new_population =
      if stagnant_count >= state.config.max_stagnant_generations do
        # Too much stagnation - inject diversity
        Logger.info(
          "[GeneticOptimizer] Injecting diversity after #{stagnant_count} stagnant generations"
        )

        inject_diversity(state.population, updated_genome)
      else
        # Normal evolution
        evolve_population(state.population, updated_genome, state.config, fitness_history)
      end

    # 5. Select best from new population
    best_candidate = Enum.max_by(new_population, & &1.fitness)

    # 6. Consider A/B testing if significant improvement
    final_genome =
      if best_candidate.fitness >
           updated_genome.fitness + state.config.fitness_improvement_threshold do
        consider_ab_test(updated_genome, best_candidate)
      else
        updated_genome
      end

    # 7. Propagate to mycelial network
    propagate_evolution_result(state.instance_id, final_genome)

    # 8. Persist state
    persist_genome(final_genome)

    %{
      state
      | current_genome: final_genome,
        population: new_population,
        fitness_history: fitness_history,
        generation: state.generation + 1,
        stagnant_generations: stagnant_count,
        last_evolution: DateTime.utc_now() |> DateTime.truncate(:second),
        status: :idle
    }
  end

  defp evaluate_current_fitness(_state) do
    # In production, this would read from RouterV2's performance window
    # For now, return a placeholder that will be updated by actual metrics
    case MCPClient.retrieve("router:performance:window") do
      {:ok, %{"records" => records, "handoffs" => handoffs}} when is_list(records) ->
        Fitness.calculate(records, handoffs)

      _ ->
        # No performance data yet
        0.5
    end
  end

  defp check_improvement(_fitness, [], stagnant_count) do
    {false, stagnant_count}
  end

  defp check_improvement(fitness, [prev_fitness | _rest], stagnant_count) do
    improvement = fitness - prev_fitness

    if improvement > 0.01 do
      {true, 0}
    else
      {false, stagnant_count + 1}
    end
  end

  defp evolve_population(population, current_best, config, fitness_history) do
    # Ensure current best is in population
    population = ensure_in_population(population, current_best, config.population_size)

    # Generate new individuals through crossover and mutation
    new_individuals =
      1..div(config.population_size, 2)
      |> Enum.flat_map(fn _ ->
        # Tournament selection
        {parent1, parent2} = Crossover.tournament_select(population, config.tournament_size)

        # Crossover with probability
        offspring =
          if :rand.uniform() < config.crossover_rate do
            {o1, o2} = Crossover.domain_crossover(parent1, parent2)
            [o1, o2]
          else
            [parent1, parent2]
          end

        # Mutation with adaptive strategy
        Enum.map(offspring, fn genome ->
          Mutation.mutate(genome, :adaptive, fitness_history: fitness_history)
        end)
      end)

    # Elitism: keep best from previous generation
    [current_best | new_individuals]
    |> Enum.take(config.population_size)
  end

  defp inject_diversity(population, current_best) do
    # Keep best, randomize rest
    random_individuals =
      1..(length(population) - 1)
      |> Enum.map(fn _ ->
        Genome.default()
        |> Mutation.mutate(:uniform, rate_modifier: 2.0)
      end)

    [current_best | random_individuals]
  end

  defp consider_ab_test(control_genome, variant_genome) do
    case ABTesting.check_experiment_status() do
      :no_experiment ->
        # Start new A/B test
        case ABTesting.create_experiment(control_genome, variant_genome, {0.9, 0.1}) do
          {:ok, experiment_id} ->
            Logger.info(
              "[GeneticOptimizer] Started A/B test #{experiment_id} for evolved variant"
            )

            # Keep control as current while testing
            control_genome

          {:error, reason} ->
            Logger.warning("[GeneticOptimizer] Failed to start A/B test: #{inspect(reason)}")
            control_genome
        end

      {:running, _status} ->
        # Test in progress, keep control
        control_genome

      {:completed, :variant} ->
        # Variant won, adopt it
        Logger.info("[GeneticOptimizer] A/B test winner: variant adopted")
        variant_genome

      {:completed, :control} ->
        # Control won, keep it
        Logger.info("[GeneticOptimizer] A/B test winner: control retained")
        control_genome
    end
  end

  defp propagate_evolution_result(instance_id, genome) do
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :genetic_evolution,
      learning: %{
        instance_id: instance_id,
        generation: genome.generation,
        fitness: genome.fitness,
        lineage_id: genome.lineage_id
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Store in blackboard for cross-instance access
    MCPClient.store("router:genetic:genome:#{instance_id}", Crossover.encode_genome(genome))
  end

  defp persist_genome(genome) do
    MCPClient.store("router:genetic:production_genome", Crossover.encode_genome(genome))
  end

  defp load_or_create_genome do
    case MCPClient.retrieve("router:genetic:production_genome") do
      {:ok, genome_data} ->
        Crossover.decode_genome(genome_data)

      {:error, :not_found} ->
        Genome.default()

      {:error, reason} ->
        Logger.warning("[GeneticOptimizer] Failed to load genome: #{inspect(reason)}")
        Genome.default()
    end
  end

  defp initialize_population(base_genome, size) do
    # Create diverse initial population through mutations
    1..size
    |> Enum.map(fn _ ->
      base_genome
      |> Mutation.mutate(:uniform, rate_modifier: 1.5)
      |> Genome.next_generation()
    end)
    |> Kernel.++([base_genome])
    |> Enum.take(size)
  end

  defp ensure_in_population(population, genome, max_size) do
    if Enum.any?(population, fn g -> g.lineage_id == genome.lineage_id end) do
      population
    else
      [genome | Enum.take(population, max_size - 1)]
    end
  end

  defp schedule_evolution(interval_ms) do
    Process.send_after(self(), :evolution_cycle, interval_ms)
  end

  defp generate_instance_id do
    node_name = node() |> to_string() |> String.replace(~r/[^a-zA-Z0-9]/, "_")
    "router_#{node_name}_#{System.system_time(:millisecond)}"
  end
end
