# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mendelian IR evolution — randomness drives genetic variation operators.
defmodule Prismatic.Mycelium.Living.MendelIREvolution do
  @moduledoc """
  MENDEL genetic evolution engine for IR/PVM instructions.

  This module applies genetic algorithms to evolve and optimize IR instructions,
  specifically focusing on `:external_issue_tracking` and related external
  side-effect operations.

  ## Genetic Evolution Capabilities

  - **Instruction Optimization**: Evolve more efficient instruction sequences
  - **Pattern Evolution**: Discover optimal patterns for external operations
  - **Fitness-Based Selection**: Select best-performing instruction variants
  - **Cross-Domain Learning**: Apply successful patterns across operations

  ## IR Instruction Evolution

  Specifically evolves:
  - `:external_issue_tracking` - Issue creation operations
  - `:git_commit` - Git operations
  - `:ticket_create` - Ticket management
  - External API interactions

  ## Genetic Operations

  - **Crossover**: Combine successful instruction patterns
  - **Mutation**: Introduce variations for exploration
  - **Selection**: Tournament selection based on fitness
  - **Elitism**: Preserve top performers across generations
  """

  use GenServer
  require Logger

  # Aliases for future evolution (unused in current implementation)
  # alias Prismatic.Evidence.Ref
  # alias Prismatic.Mycelium.Living.EvidenceIntrospection

  @type gene :: %{
          instruction_type: atom(),
          parameters: map(),
          fitness: float(),
          generation: non_neg_integer()
        }

  @type population :: [gene()]

  # === Client API ===

  @doc """
  Start the MENDEL IR Evolution engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Evolve external issue tracking instruction parameters.

  Uses genetic algorithms to find optimal parameters for issue tracking
  based on historical performance data.
  """
  @spec evolve_issue_tracking_params(map()) :: {:ok, map()} | {:error, term()}
  def evolve_issue_tracking_params(base_params) do
    GenServer.call(__MODULE__, {:evolve_issue_tracking, base_params}, :timer.seconds(30))
  end

  @doc """
  Record instruction execution for fitness evaluation.
  """
  @spec record_execution(atom(), map(), map()) :: :ok
  def record_execution(instruction_type, params, result) do
    GenServer.cast(__MODULE__, {:record_execution, instruction_type, params, result})
  end

  @doc """
  Get current best parameters for an instruction type.
  """
  @spec get_best_params(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_best_params(instruction_type) do
    GenServer.call(__MODULE__, {:get_best, instruction_type}, 5_000)
  end

  @doc """
  Trigger evolution cycle manually.
  """
  @spec trigger_evolution() :: :ok
  def trigger_evolution do
    GenServer.cast(__MODULE__, :trigger_evolution)
  end

  @doc """
  Get evolution statistics.
  """
  @spec get_evolution_stats() :: map()
  def get_evolution_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      populations: %{
        external_issue_tracking: initialize_population(:external_issue_tracking),
        git_commit: initialize_population(:git_commit),
        ticket_create: initialize_population(:ticket_create)
      },
      execution_history: %{},
      generation: 0,
      config: %{
        population_size: Keyword.get(opts, :population_size, 50),
        mutation_rate: Keyword.get(opts, :mutation_rate, 0.1),
        crossover_rate: Keyword.get(opts, :crossover_rate, 0.7),
        elitism_count: Keyword.get(opts, :elitism_count, 2),
        tournament_size: Keyword.get(opts, :tournament_size, 3)
      },
      stats: %{
        generations_evolved: 0,
        fitness_improvement: 0.0,
        best_fitness_ever: 0.0
      }
    }

    # Schedule periodic evolution
    schedule_evolution_cycle()

    Logger.info(
      "MENDEL IR Evolution engine started with population size: #{state.config.population_size}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:evolve_issue_tracking, base_params}, _from, state) do
    population = Map.get(state.populations, :external_issue_tracking, [])

    # Evaluate fitness for current population
    evaluated = evaluate_population(population, state.execution_history)

    # Evolve population
    evolved = evolve_population(evaluated, state.config)

    # Select best individual
    best = Enum.max_by(evolved, & &1.fitness, fn -> %{parameters: base_params, fitness: 0.0} end)

    # Merge best parameters with base
    optimized_params = Map.merge(base_params, best.parameters)

    # Update population
    new_populations = Map.put(state.populations, :external_issue_tracking, evolved)
    new_state = %{state | populations: new_populations, generation: state.generation + 1}

    {:reply, {:ok, optimized_params}, new_state}
  end

  @impl true
  def handle_call({:get_best, instruction_type}, _from, state) do
    case Map.get(state.populations, instruction_type) do
      nil ->
        {:reply, {:error, :not_found}, state}

      population ->
        best = Enum.max_by(population, & &1.fitness, fn -> nil end)

        if best do
          {:reply, {:ok, best.parameters}, state}
        else
          {:reply, {:error, :not_found}, state}
        end
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      generation: state.generation,
      populations: Map.keys(state.populations),
      population_sizes: Enum.map(state.populations, fn {k, v} -> {k, length(v)} end) |> Map.new(),
      config: state.config,
      stats: state.stats
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record_execution, instruction_type, params, result}, state) do
    # Calculate fitness from result
    fitness = calculate_fitness(result)

    # Record in history
    execution = %{
      params: params,
      result: result,
      fitness: fitness,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    history = Map.get(state.execution_history, instruction_type, [])
    new_history = [execution | Enum.take(history, 999)]

    new_execution_history = Map.put(state.execution_history, instruction_type, new_history)

    {:noreply, %{state | execution_history: new_execution_history}}
  end

  @impl true
  def handle_cast(:trigger_evolution, state) do
    new_state = run_evolution_cycle(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:evolution_cycle, state) do
    new_state = run_evolution_cycle(state)
    schedule_evolution_cycle()
    {:noreply, new_state}
  end

  # === Private Functions - Genetic Operations ===

  defp initialize_population(instruction_type) do
    # Create initial population with random variations
    Enum.map(1..50, fn _ ->
      %{
        instruction_type: instruction_type,
        parameters: generate_random_params(instruction_type),
        fitness: 0.0,
        generation: 0
      }
    end)
  end

  defp generate_random_params(:external_issue_tracking) do
    %{
      retry_count: Enum.random(0..3),
      timeout_ms: Enum.random([5000, 10_000, 15_000, 30_000]),
      batch_size: Enum.random([1, 5, 10, 20]),
      parallel_execution: Enum.random([true, false]),
      rate_limit_delay_ms: Enum.random([0, 100, 500, 1000]),
      evidence_mode: Enum.random([:anon, :internal]),
      idempotency_key_strategy: Enum.random([:hash, :uuid, :timestamp])
    }
  end

  defp generate_random_params(:git_commit) do
    %{
      auto_stage: Enum.random([true, false]),
      message_style: Enum.random([:conventional, :descriptive, :minimal]),
      sign_commits: Enum.random([true, false])
    }
  end

  defp generate_random_params(:ticket_create) do
    %{
      priority_auto_detect: Enum.random([true, false]),
      label_inference: Enum.random([true, false]),
      assignee_suggestion: Enum.random([true, false])
    }
  end

  defp generate_random_params(_) do
    %{}
  end

  defp evaluate_population(population, execution_history) do
    Enum.map(population, fn gene ->
      fitness = calculate_gene_fitness(gene, execution_history)
      %{gene | fitness: fitness}
    end)
  end

  defp calculate_gene_fitness(gene, execution_history) do
    # Get historical executions for similar params
    history = Map.get(execution_history, gene.instruction_type, [])

    if Enum.empty?(history) do
      # No history - random initial fitness
      0.5 + :rand.uniform() * 0.1
    else
      # Find executions with similar parameters
      similar =
        Enum.filter(history, fn exec ->
          param_similarity(exec.params, gene.parameters) > 0.7
        end)

      if !Enum.empty?(similar) do
        # Average fitness of similar executions
        Enum.sum(Enum.map(similar, & &1.fitness)) / length(similar)
      else
        # Base fitness with small random variation
        0.5 + :rand.uniform() * 0.1
      end
    end
  end

  defp param_similarity(params1, params2) do
    # Simple Jaccard-like similarity
    keys1 = Map.keys(params1) |> MapSet.new()
    keys2 = Map.keys(params2) |> MapSet.new()

    common_keys = MapSet.intersection(keys1, keys2)

    if MapSet.size(common_keys) == 0 do
      0.0
    else
      matching_values =
        Enum.count(common_keys, fn key ->
          Map.get(params1, key) == Map.get(params2, key)
        end)

      matching_values / MapSet.size(common_keys)
    end
  end

  defp calculate_fitness(result) do
    cond do
      match?({:ok, _}, result) ->
        # Success - base fitness 0.8
        base = 0.8

        # Bonus for fast execution
        duration_bonus =
          case Map.get(result, :duration_ms) do
            nil -> 0.0
            d when d < 1000 -> 0.1
            d when d < 5000 -> 0.05
            _ -> 0.0
          end

        # Bonus for idempotent success
        idempotent_bonus = if Map.get(result, :idempotent_success), do: 0.1, else: 0.0

        min(1.0, base + duration_bonus + idempotent_bonus)

      match?({:error, _}, result) ->
        # Failure - base fitness 0.2
        0.2

      true ->
        0.5
    end
  end

  defp evolve_population(population, config) do
    # Sort by fitness
    sorted = Enum.sort_by(population, & &1.fitness, :desc)

    # Elitism - keep best individuals
    elite = Enum.take(sorted, config.elitism_count)

    # Selection and reproduction
    offspring_count = config.population_size - config.elitism_count

    offspring =
      Enum.map(1..offspring_count, fn _ ->
        # Tournament selection
        parent1 = tournament_select(sorted, config.tournament_size)
        parent2 = tournament_select(sorted, config.tournament_size)

        # Crossover
        child =
          if :rand.uniform() < config.crossover_rate do
            crossover(parent1, parent2)
          else
            parent1
          end

        # Mutation
        if :rand.uniform() < config.mutation_rate do
          mutate(child)
        else
          child
        end
      end)

    elite ++ offspring
  end

  defp tournament_select(population, tournament_size) do
    population
    |> Enum.take_random(tournament_size)
    |> Enum.max_by(& &1.fitness, fn -> hd(population) end)
  end

  defp crossover(parent1, parent2) do
    # Uniform crossover of parameters
    params1 = parent1.parameters
    params2 = parent2.parameters

    new_params =
      Map.merge(params1, params2, fn _key, v1, v2 ->
        if :rand.uniform() < 0.5, do: v1, else: v2
      end)

    %{
      parent1
      | parameters: new_params,
        # Reset fitness for reevaluation
        fitness: 0.0,
        generation: parent1.generation + 1
    }
  end

  defp mutate(gene) do
    # Mutate random parameter
    params = gene.parameters
    keys = Map.keys(params)

    if Enum.empty?(keys) do
      gene
    else
      key_to_mutate = Enum.random(keys)
      current_value = Map.get(params, key_to_mutate)

      mutated_value = mutate_value(key_to_mutate, current_value)
      new_params = Map.put(params, key_to_mutate, mutated_value)

      %{gene | parameters: new_params, fitness: 0.0}
    end
  end

  defp mutate_value(:retry_count, value) when is_integer(value) do
    max(0, min(5, value + Enum.random([-1, 0, 1])))
  end

  defp mutate_value(:timeout_ms, value) when is_integer(value) do
    max(1000, min(60_000, value + Enum.random([-5000, -1000, 0, 1000, 5000])))
  end

  defp mutate_value(:batch_size, value) when is_integer(value) do
    max(1, min(100, value + Enum.random([-5, -1, 0, 1, 5])))
  end

  defp mutate_value(_key, value) when is_boolean(value) do
    not value
  end

  defp mutate_value(_key, value) when is_atom(value) do
    # Keep atom values unchanged
    value
  end

  defp mutate_value(_key, value), do: value

  defp run_evolution_cycle(state) do
    Logger.debug("Running MENDEL evolution cycle, generation #{state.generation}")

    # Evolve all populations
    new_populations =
      Enum.map(state.populations, fn {type, population} ->
        evaluated = evaluate_population(population, state.execution_history)
        evolved = evolve_population(evaluated, state.config)
        {type, evolved}
      end)
      |> Map.new()

    # Update stats
    best_fitness =
      new_populations
      |> Enum.flat_map(fn {_, pop} -> Enum.map(pop, & &1.fitness) end)
      |> Enum.max(fn -> 0.0 end)

    new_stats = %{
      state.stats
      | generations_evolved: state.stats.generations_evolved + 1,
        best_fitness_ever: max(state.stats.best_fitness_ever, best_fitness)
    }

    %{state | populations: new_populations, generation: state.generation + 1, stats: new_stats}
  end

  defp schedule_evolution_cycle do
    # Run evolution every 5 minutes
    Process.send_after(self(), :evolution_cycle, :timer.minutes(5))
  end
end
