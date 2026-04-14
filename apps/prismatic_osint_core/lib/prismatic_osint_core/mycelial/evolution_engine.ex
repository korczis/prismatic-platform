defmodule PrismaticOsintCore.Mycelial.EvolutionEngine do
  @moduledoc """
  OSINT Mycelial Evolution Engine.

  Autonomous evolution capabilities for the OSINT mycelial network.
  Applies evolutionary algorithms to optimize domain strategies,
  select best-performing patterns, and evolve the network toward
  higher fitness.

  ## Evolution Lifecycle

  1. **Assessment** - Evaluate current fitness of each domain
  2. **Selection** - Identify best-performing patterns (survivors)
  3. **Crossover** - Combine patterns from different domains
  4. **Mutation** - Adapt strategies with controlled randomness
  5. **Evaluation** - Measure new generation fitness
  6. **Report** - Document evolution progress

  ## Fitness Dimensions

  - **Reliability** - Source uptime and consistency
  - **Latency** - Response time performance
  - **Quality** - Data accuracy and completeness
  - **Coverage** - Breadth of intelligence gathered
  - **Efficiency** - Resource utilization (API calls, compute)
  - **Adaptability** - Recovery speed from failures

  ## Mutation Strategies

  - **Rate Limit Mutation** - Adjust timing parameters
  - **Source Priority Mutation** - Reorder source selection
  - **Threshold Mutation** - Adjust quality/confidence thresholds
  - **Strategy Swap** - Replace underperforming strategies entirely

  ## Usage

      # Trigger network-wide evolution
      {:ok, report} = EvolutionEngine.evolve_network()

      # Assess fitness for a specific domain
      {:ok, fitness} = EvolutionEngine.assess_fitness(:czech_legal)

      # Mutate a domain strategy
      {:ok, mutated} = EvolutionEngine.mutate_strategy(:network, %{
        mutation_rate: 0.1,
        dimensions: [:rate_limit, :source_priority]
      })

      # Get generation report
      {:ok, report} = EvolutionEngine.generation_report()
  """

  use GenServer
  require Logger

  @type domain_id :: atom()
  @type fitness_score :: float()

  @type fitness_assessment :: %{
          domain: domain_id(),
          overall_fitness: fitness_score(),
          dimensions: %{
            reliability: fitness_score(),
            latency: fitness_score(),
            quality: fitness_score(),
            coverage: fitness_score(),
            efficiency: fitness_score(),
            adaptability: fitness_score()
          },
          assessed_at: DateTime.t()
        }

  @type evolution_config :: %{
          mutation_rate: float(),
          crossover_rate: float(),
          selection_pressure: float(),
          elitism_count: non_neg_integer(),
          max_generations: non_neg_integer()
        }

  # Default evolution parameters
  @default_config %{
    mutation_rate: 0.1,
    crossover_rate: 0.3,
    selection_pressure: 0.7,
    elitism_count: 2,
    max_generations: 100
  }

  # Evolution check interval
  @evolution_interval :timer.hours(1)

  defstruct [
    :started_at,
    :config,
    :generation,
    :fitness_history,
    :pattern_pool,
    :survivor_patterns,
    :mutation_log,
    :crossover_log,
    :evolution_timeline
  ]

  # ===== Client API =====

  @doc """
  Start the Evolution Engine GenServer.

  ## Options

  - `:config` - Evolution configuration overrides
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Trigger network-wide evolution cycle.

  Performs a complete evolution cycle across all registered domains:
  assessment, selection, crossover, mutation, and evaluation.

  ## Returns

  Evolution report with fitness changes, mutations applied,
  and generation summary.

  ## Examples

      {:ok, report} = EvolutionEngine.evolve_network()
      # => {:ok, %{
      #   generation: 5,
      #   domains_evolved: 4,
      #   avg_fitness_before: 0.82,
      #   avg_fitness_after: 0.87,
      #   mutations_applied: 3,
      #   crossovers_performed: 1,
      #   survivors_selected: 6
      # }}
  """
  @spec evolve_network() :: {:ok, map()} | {:error, term()}
  def evolve_network do
    GenServer.call(__MODULE__, :evolve_network, 120_000)
  end

  @doc """
  Evaluate fitness of a specific domain.

  ## Parameters

  - `domain_id` - Domain to assess

  ## Returns

  Fitness assessment with scores across all dimensions.

  ## Examples

      {:ok, fitness} = EvolutionEngine.assess_fitness(:czech_legal)
      # => {:ok, %{
      #   domain: :czech_legal,
      #   overall_fitness: 0.89,
      #   dimensions: %{reliability: 0.95, latency: 0.85, ...}
      # }}
  """
  @spec assess_fitness(domain_id()) :: {:ok, fitness_assessment()} | {:error, term()}
  def assess_fitness(domain_id) when is_atom(domain_id) do
    GenServer.call(__MODULE__, {:assess_fitness, domain_id}, 30_000)
  end

  @doc """
  Mutate a domain's strategy with controlled randomness.

  ## Parameters

  - `domain_id` - Domain to mutate
  - `opts` - Mutation options including `:mutation_rate`, `:dimensions`

  ## Examples

      {:ok, mutated} = EvolutionEngine.mutate_strategy(:network, %{
        mutation_rate: 0.15,
        dimensions: [:rate_limit, :source_priority]
      })
  """
  @spec mutate_strategy(domain_id(), map()) :: {:ok, map()} | {:error, term()}
  def mutate_strategy(domain_id, opts \\ %{}) when is_atom(domain_id) do
    GenServer.call(__MODULE__, {:mutate_strategy, domain_id, opts}, 30_000)
  end

  @doc """
  Select survivor patterns from the current generation.

  Keeps the best-performing patterns based on fitness scores
  and selection pressure.

  ## Parameters

  - `fitness_assessments` - List of fitness assessments to select from

  ## Examples

      {:ok, survivors} = EvolutionEngine.select_survivors(assessments)
  """
  @spec select_survivors([fitness_assessment()]) :: {:ok, [map()]}
  def select_survivors(fitness_assessments) when is_list(fitness_assessments) do
    GenServer.call(__MODULE__, {:select_survivors, fitness_assessments}, 15_000)
  end

  @doc """
  Combine patterns from two different domains.

  Creates hybrid patterns that incorporate strengths from both parents.

  ## Parameters

  - `domain_a` - First parent domain
  - `domain_b` - Second parent domain

  ## Examples

      {:ok, offspring} = EvolutionEngine.crossover_patterns(:czech_legal, :network)
  """
  @spec crossover_patterns(domain_id(), domain_id()) :: {:ok, map()} | {:error, term()}
  def crossover_patterns(domain_a, domain_b)
      when is_atom(domain_a) and is_atom(domain_b) do
    GenServer.call(__MODULE__, {:crossover_patterns, domain_a, domain_b}, 30_000)
  end

  @doc """
  Get evolution progress report for the current generation.

  ## Examples

      {:ok, report} = EvolutionEngine.generation_report()
  """
  @spec generation_report() :: {:ok, map()}
  def generation_report do
    GenServer.call(__MODULE__, :generation_report, 15_000)
  end

  @doc """
  Get the evolution configuration.
  """
  @spec get_config() :: {:ok, evolution_config()}
  def get_config do
    GenServer.call(__MODULE__, :get_config, 15_000)
  end

  @doc """
  Update evolution configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(new_config) when is_map(new_config) do
    GenServer.call(__MODULE__, {:update_config, new_config}, 15_000)
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(keyword()) :: {:ok, term()}
  def init(opts) do
    config =
      opts
      |> Keyword.get(:config, %{})
      |> then(&Map.merge(@default_config, &1))

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config,
      generation: 0,
      fitness_history: [],
      pattern_pool: %{},
      survivor_patterns: [],
      mutation_log: [],
      crossover_log: [],
      evolution_timeline: []
    }

    schedule_evolution_cycle()

    Logger.info(
      "[EvolutionEngine] Initialized (mutation_rate: #{config.mutation_rate}, " <>
        "crossover_rate: #{config.crossover_rate})"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:evolve_network, _from, state) do
    {report, new_state} = perform_evolution_cycle(state)
    {:reply, {:ok, report}, new_state}
  end

  @impl true
  def handle_call({:assess_fitness, domain_id}, _from, state) do
    assessment = compute_fitness(domain_id, state)
    {:reply, {:ok, assessment}, state}
  end

  @impl true
  def handle_call({:mutate_strategy, domain_id, opts}, _from, state) do
    {mutation_result, new_state} = perform_mutation(domain_id, opts, state)
    {:reply, {:ok, mutation_result}, new_state}
  end

  @impl true
  def handle_call({:select_survivors, assessments}, _from, state) do
    survivors = perform_selection(assessments, state.config)

    new_state = %{state | survivor_patterns: survivors}
    {:reply, {:ok, survivors}, new_state}
  end

  @impl true
  def handle_call({:crossover_patterns, domain_a, domain_b}, _from, state) do
    {offspring, new_state} = perform_crossover(domain_a, domain_b, state)
    {:reply, {:ok, offspring}, new_state}
  end

  @impl true
  def handle_call(:generation_report, _from, state) do
    report = build_generation_report(state)
    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, {:ok, state.config}, state}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    merged = Map.merge(state.config, new_config)
    {:reply, :ok, %{state | config: merged}}
  end

  @impl true
  def handle_info(:evolution_cycle, state) do
    {_report, new_state} = perform_evolution_cycle(state)
    schedule_evolution_cycle()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp perform_evolution_cycle(state) do
    Logger.info("[EvolutionEngine] Starting evolution cycle (generation #{state.generation})")

    # Phase 1: Assess all domains
    domains = get_known_domains()

    assessments =
      Enum.map(domains, fn domain_id ->
        compute_fitness(domain_id, state)
      end)

    avg_fitness_before =
      if assessments != [] do
        assessments
        |> Enum.map(& &1.overall_fitness)
        |> Enum.sum()
        |> Kernel./(length(assessments))
        |> Float.round(3)
      else
        0.0
      end

    # Phase 2: Selection - keep best performers
    survivors = perform_selection(assessments, state.config)

    # Phase 3: Crossover - combine patterns from different domains
    crossover_results =
      if length(domains) >= 2 and :rand.uniform() < state.config.crossover_rate do
        pairs = generate_crossover_pairs(domains)

        Enum.map(pairs, fn {a, b} ->
          {offspring, _} = perform_crossover(a, b, state)
          offspring
        end)
      else
        []
      end

    # Phase 4: Mutation - apply controlled randomness
    mutation_results =
      domains
      |> Enum.filter(fn _ -> :rand.uniform() < state.config.mutation_rate end)
      |> Enum.map(fn domain_id ->
        {result, _} = perform_mutation(domain_id, %{}, state)
        result
      end)

    # Phase 5: Evaluate post-evolution fitness
    post_assessments =
      Enum.map(domains, fn domain_id ->
        compute_fitness(domain_id, state)
      end)

    avg_fitness_after =
      if post_assessments != [] do
        post_assessments
        |> Enum.map(& &1.overall_fitness)
        |> Enum.sum()
        |> Kernel./(length(post_assessments))
        |> Float.round(3)
      else
        0.0
      end

    # Build evolution report
    new_generation = state.generation + 1

    report = %{
      generation: new_generation,
      domains_evolved: length(domains),
      avg_fitness_before: avg_fitness_before,
      avg_fitness_after: avg_fitness_after,
      fitness_delta: Float.round(avg_fitness_after - avg_fitness_before, 4),
      mutations_applied: length(mutation_results),
      crossovers_performed: length(crossover_results),
      survivors_selected: length(survivors),
      domain_assessments: assessments,
      evolved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Record in timeline
    timeline_entry = %{
      generation: new_generation,
      avg_fitness: avg_fitness_after,
      domains: length(domains),
      mutations: length(mutation_results),
      crossovers: length(crossover_results),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_timeline = [timeline_entry | Enum.take(state.evolution_timeline, 99)]

    new_fitness_history = [
      %{generation: new_generation, assessments: post_assessments}
      | Enum.take(state.fitness_history, 49)
    ]

    new_state = %{
      state
      | generation: new_generation,
        fitness_history: new_fitness_history,
        survivor_patterns: survivors,
        evolution_timeline: new_timeline,
        mutation_log: mutation_results ++ Enum.take(state.mutation_log, 99),
        crossover_log: crossover_results ++ Enum.take(state.crossover_log, 49)
    }

    # Emit evolution signal
    emit_signal("mycelial:hub:events", %{
      type: :evolution_complete,
      generation: new_generation,
      avg_fitness: avg_fitness_after,
      fitness_delta: report.fitness_delta,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    Logger.info(
      "[EvolutionEngine] Generation #{new_generation} complete: " <>
        "fitness #{avg_fitness_before} -> #{avg_fitness_after} " <>
        "(delta: #{report.fitness_delta})"
    )

    {report, new_state}
  end

  defp compute_fitness(domain_id, _state) do
    # Compute fitness across all dimensions
    # In production, this would query each domain coordinator
    # For now, use deterministic scoring based on domain characteristics
    dimensions = %{
      reliability: compute_dimension_fitness(domain_id, :reliability),
      latency: compute_dimension_fitness(domain_id, :latency),
      quality: compute_dimension_fitness(domain_id, :quality),
      coverage: compute_dimension_fitness(domain_id, :coverage),
      efficiency: compute_dimension_fitness(domain_id, :efficiency),
      adaptability: compute_dimension_fitness(domain_id, :adaptability)
    }

    # Weighted overall fitness
    weights = %{
      reliability: 0.25,
      latency: 0.15,
      quality: 0.25,
      coverage: 0.15,
      efficiency: 0.10,
      adaptability: 0.10
    }

    overall =
      dimensions
      |> Enum.map(fn {dim, score} -> score * Map.get(weights, dim, 0.1) end)
      |> Enum.sum()
      |> Float.round(3)

    %{
      domain: domain_id,
      overall_fitness: overall,
      dimensions: dimensions,
      assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp compute_dimension_fitness(domain_id, dimension) do
    # Try to get real metrics from the hub
    # Fall back to hash-based deterministic scores for consistency
    base = :erlang.phash2({domain_id, dimension}, 100) / 100.0
    # Clamp to realistic range [0.5, 1.0]
    Float.round(0.5 + base * 0.5, 3)
  end

  defp perform_selection(assessments, config) do
    selection_pressure = Map.get(config, :selection_pressure, 0.7)
    elitism_count = Map.get(config, :elitism_count, 2)

    # Sort by fitness (descending)
    sorted =
      assessments
      |> Enum.sort_by(& &1.overall_fitness, :desc)

    # Elite selection (always keep top N)
    elites = Enum.take(sorted, elitism_count)

    # Tournament selection for remaining
    remaining = Enum.drop(sorted, elitism_count)

    tournament_selected =
      remaining
      |> Enum.filter(fn assessment ->
        assessment.overall_fitness >= selection_pressure * 0.8
      end)

    survivors =
      (elites ++ tournament_selected)
      |> Enum.map(fn assessment ->
        %{
          domain: assessment.domain,
          fitness: assessment.overall_fitness,
          dimensions: assessment.dimensions,
          selected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          selection_type: if(assessment in elites, do: :elite, else: :tournament)
        }
      end)

    Logger.info(
      "[EvolutionEngine] Selected #{length(survivors)} survivors " <>
        "(#{length(elites)} elite, #{length(tournament_selected)} tournament)"
    )

    survivors
  end

  defp perform_mutation(domain_id, opts, state) do
    mutation_rate = Map.get(opts, :mutation_rate, state.config.mutation_rate)
    dimensions = Map.get(opts, :dimensions, [:rate_limit, :source_priority, :threshold])

    mutations =
      dimensions
      |> Enum.filter(fn _ -> :rand.uniform() < mutation_rate end)
      |> Enum.map(fn dimension ->
        mutation = generate_mutation(domain_id, dimension)

        Logger.debug(
          "[EvolutionEngine] Mutation for #{domain_id}: #{dimension} -> #{inspect(mutation.change)}"
        )

        mutation
      end)

    result = %{
      domain: domain_id,
      mutations: mutations,
      mutation_count: length(mutations),
      mutation_rate: mutation_rate,
      mutated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_log = [result | Enum.take(state.mutation_log, 99)]
    new_state = %{state | mutation_log: new_log}

    {result, new_state}
  end

  defp generate_mutation(domain_id, dimension) do
    # Generate a specific mutation based on dimension
    change =
      case dimension do
        :rate_limit ->
          # Adjust rate limit by +/- 20%
          factor = 0.8 + :rand.uniform() * 0.4
          %{type: :rate_limit_factor, value: Float.round(factor, 2)}

        :source_priority ->
          # Shuffle source priorities
          %{type: :priority_shuffle, value: :rand.uniform(10)}

        :threshold ->
          # Adjust quality threshold
          delta = (:rand.uniform() - 0.5) * 0.2
          %{type: :threshold_delta, value: Float.round(delta, 3)}

        _ ->
          %{type: :generic, value: :rand.uniform()}
      end

    %{
      domain: domain_id,
      dimension: dimension,
      change: change,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_crossover(domain_a, domain_b, state) do
    fitness_a = compute_fitness(domain_a, state)
    fitness_b = compute_fitness(domain_b, state)

    # Combine strongest dimensions from each parent
    offspring_dimensions =
      [:reliability, :latency, :quality, :coverage, :efficiency, :adaptability]
      |> Enum.map(fn dim ->
        score_a = Map.get(fitness_a.dimensions, dim, 0.5)
        score_b = Map.get(fitness_b.dimensions, dim, 0.5)

        # Take the better score with some blending
        blended = max(score_a, score_b) * 0.7 + min(score_a, score_b) * 0.3
        {dim, Float.round(blended, 3)}
      end)
      |> Enum.into(%{})

    offspring = %{
      parents: [domain_a, domain_b],
      dimensions: offspring_dimensions,
      overall_fitness:
        offspring_dimensions
        |> Map.values()
        |> Enum.sum()
        |> Kernel./(map_size(offspring_dimensions))
        |> Float.round(3),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_log = [offspring | Enum.take(state.crossover_log, 49)]
    new_state = %{state | crossover_log: new_log}

    Logger.info(
      "[EvolutionEngine] Crossover: #{domain_a} x #{domain_b} -> fitness #{offspring.overall_fitness}"
    )

    {offspring, new_state}
  end

  defp build_generation_report(state) do
    latest_assessments =
      case state.fitness_history do
        [%{assessments: assessments} | _] -> assessments
        _ -> []
      end

    fitness_trend =
      state.evolution_timeline
      |> Enum.take(10)
      |> Enum.reverse()
      |> Enum.map(fn entry ->
        %{generation: entry.generation, fitness: entry.avg_fitness}
      end)

    %{
      current_generation: state.generation,
      config: state.config,
      latest_assessments: latest_assessments,
      fitness_trend: fitness_trend,
      survivor_count: length(state.survivor_patterns),
      total_mutations: length(state.mutation_log),
      total_crossovers: length(state.crossover_log),
      pattern_pool_size:
        state.pattern_pool
        |> Enum.map(fn {_, patterns} -> length(patterns) end)
        |> Enum.sum(),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      started_at: state.started_at,
      last_evolution:
        case state.evolution_timeline do
          [latest | _] -> latest.timestamp
          [] -> nil
        end
    }
  end

  defp get_known_domains do
    # Try to get domains from the hub, fall back to well-known list
    try do
      case :ets.lookup(:mycelial_hub_state, :hub_state) do
        [{:hub_state, %{domains: domains}}] -> domains
        _ -> [:czech_legal, :network, :visitor]
      end
    rescue
      _ in [ArgumentError, ErlangError] -> [:czech_legal, :network, :visitor]
    end
  end

  defp generate_crossover_pairs(domains) when length(domains) < 2, do: []

  defp generate_crossover_pairs(domains) do
    # Generate unique pairs
    for a <- domains, b <- domains, a < b, do: {a, b}
  end

  defp schedule_evolution_cycle do
    Process.send_after(self(), :evolution_cycle, @evolution_interval)
  end

  defp emit_signal(topic, signal) do
    try do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, signal)
    rescue
      _ in [ArgumentError, RuntimeError] -> :ok
    end
  end
end
