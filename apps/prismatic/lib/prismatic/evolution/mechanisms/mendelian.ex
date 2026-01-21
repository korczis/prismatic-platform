defmodule Prismatic.Evolution.Mechanisms.Mendelian do
  @moduledoc """
  Mendelian Evolution Mechanism - Genetic inheritance and mutation.

  Implements evolution through classic genetic principles:
  - Inheritance: Offspring inherit traits from parents
  - Variation: Mutations introduce new variations
  - Selection: Fitter individuals reproduce more
  - Dominance: Some traits dominate over others

  ## Genetic Model

  Each individual has a genome composed of genes representing traits.
  Genes can be:
  - **Dominant**: Always expressed when present
  - **Recessive**: Only expressed when homozygous
  - **Codominant**: Both alleles contribute to phenotype

  ## Evolution Strategy

  1. **Selection**: Tournament or fitness-proportional selection
  2. **Crossover**: Single-point, two-point, or uniform crossover
  3. **Mutation**: Random gene mutations at specified rate
  4. **Elitism**: Preserve best individuals across generations

  ## Usage

      {:ok, state} = Mendelian.init(mutation_rate: 0.1, crossover_rate: 0.7)
      {:ok, evolved, new_state} = Mendelian.evolve(population, state)

  ## Configuration

  - `:mutation_rate` - Probability of gene mutation (default: 0.1)
  - `:crossover_rate` - Probability of crossover (default: 0.7)
  - `:elitism_count` - Number of elite individuals to preserve (default: 2)
  - `:tournament_size` - Size of tournament selection (default: 3)
  - `:crossover_type` - Type of crossover: :single, :two_point, :uniform (default: :uniform)
  """

  use Prismatic.Evolution.Behaviour

  @mutation_rate 0.1
  @crossover_rate 0.7
  @elitism_count 2
  @tournament_size 3

  @type gene :: term()
  @type genome :: [gene()]
  @type individual :: %{
          id: String.t(),
          genome: genome(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()]
        }

  @type trait_type :: :dominant | :recessive | :codominant

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    config = %{
      mutation_rate: Keyword.get(opts, :mutation_rate, @mutation_rate),
      crossover_rate: Keyword.get(opts, :crossover_rate, @crossover_rate),
      elitism_count: Keyword.get(opts, :elitism_count, @elitism_count),
      tournament_size: Keyword.get(opts, :tournament_size, @tournament_size),
      crossover_type: Keyword.get(opts, :crossover_type, :uniform),
      population_size: Keyword.get(opts, :population_size, 50),
      gene_pool: Keyword.get(opts, :gene_pool, default_gene_pool()),
      fitness_function: Keyword.get(opts, :fitness_function, nil),
      telemetry_enabled: Keyword.get(opts, :telemetry_enabled, true)
    }

    state = %{
      config: config,
      generation: 0,
      best_fitness: 0.0,
      fitness_history: [],
      convergence_threshold: Keyword.get(opts, :convergence_threshold, 0.001)
    }

    Logger.info("[Mendelian] Initialized with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl true
  def mechanism_name, do: :mendelian

  @impl true
  def default_config do
    %{
      population_size: 50,
      mutation_rate: @mutation_rate,
      crossover_rate: @crossover_rate,
      elitism_count: @elitism_count,
      max_generations: 100,
      convergence_threshold: 0.001,
      fitness_function: nil,
      telemetry_enabled: true
    }
  end

  @impl true
  def evolve(population, state) do
    Logger.debug("[Mendelian] Evolving population of #{Enum.count(population)}")
    start_time = System.monotonic_time(:millisecond)

    # Step 1: Evaluate fitness
    {:ok, evaluated} = evaluate(population, state)

    # Step 2: Sort by fitness
    sorted = Enum.sort_by(evaluated, fn {_, fitness} -> fitness end, :desc)

    # Step 3: Elitism - preserve best individuals
    elite_count = min(state.config.elitism_count, Enum.count(sorted))
    elite = sorted |> Enum.take(elite_count) |> Enum.map(fn {ind, _} -> ind end)

    # Step 4: Selection and reproduction
    offspring_count = state.config.population_size - elite_count

    offspring =
      Enum.map(1..offspring_count, fn _ ->
        # Tournament selection
        parent1 = tournament_select(sorted, state.config.tournament_size)
        parent2 = tournament_select(sorted, state.config.tournament_size)

        # Crossover
        {:ok, child} =
          if :rand.uniform() < state.config.crossover_rate do
            crossover(parent1, parent2, state)
          else
            {:ok, parent1}
          end

        # Mutation
        {:ok, mutated} = mutate(child, state)

        # Tag with generation
        Map.put(mutated, :generation, state.generation + 1)
      end)

    evolved_population = elite ++ offspring

    duration = System.monotonic_time(:millisecond) - start_time

    new_state = %{
      state
      | generation: state.generation + 1,
        fitness_history: [best_fitness(sorted) | Enum.take(state.fitness_history, 99)]
    }

    emit_telemetry(:evolved, %{duration_ms: duration, offspring: offspring_count}, %{
      elite_preserved: elite_count
    })

    {:ok, evolved_population, new_state}
  end

  @impl true
  def evaluate(population, state) do
    fitness_fn = state.config.fitness_function || (&default_fitness/1)

    evaluated =
      Enum.map(population, fn individual ->
        fitness = fitness_fn.(individual)
        {individual, fitness}
      end)

    {:ok, evaluated}
  end

  @impl true
  def select(evaluated_population, state) do
    # Select parents using tournament selection
    population_size = state.config.population_size
    tournament_size = state.config.tournament_size

    selected =
      Enum.map(1..population_size, fn _ ->
        tournament_select(evaluated_population, tournament_size)
      end)

    {:ok, selected}
  end

  @impl true
  def propagate(population, state) do
    # Mendelian propagation: spread successful gene combinations
    {:ok, evaluated} = evaluate(population, state)

    successful =
      evaluated
      |> Enum.filter(fn {_, fitness} -> fitness >= 0.7 end)
      |> Enum.map(fn {ind, _} -> ind end)

    successful_count = Enum.count(successful)
    population_count = Enum.count(population)

    {:ok,
     %{
       patterns_propagated: successful_count,
       success_rate:
         if(population_count > 0, do: successful_count / population_count, else: 0),
       target_domains: [:genetic_pool],
       duration_ms: 0
     }}
  end

  @impl true
  def finalize(population, state) do
    {:ok, evaluated} = evaluate(population, state)

    {_best, best_fitness} = get_best_individual(evaluated)
    avg_fitness = calculate_average_fitness(evaluated)

    metrics = %{
      generation: state.generation,
      best_fitness: best_fitness,
      average_fitness: avg_fitness,
      diversity_index: genetic_diversity(population),
      convergence_status: determine_convergence(best_fitness, state),
      duration_ms: 0,
      mutation_events: count_mutations(population),
      crossover_events: count_crossovers(population)
    }

    final_state = %{state | best_fitness: best_fitness}

    {:ok, metrics, final_state}
  end

  @impl true
  def mutate(individual, state) do
    genome = Map.get(individual, :genome, [])

    mutated_genome =
      Enum.map(genome, fn gene ->
        if :rand.uniform() < state.config.mutation_rate do
          mutate_gene(gene, state)
        else
          gene
        end
      end)

    mutated =
      individual
      |> Map.put(:genome, mutated_genome)
      |> Map.put(:id, generate_id())
      |> Map.put(:mutated, true)

    {:ok, mutated}
  end

  @impl true
  def crossover(parent1, parent2, state) do
    genome1 = Map.get(parent1, :genome, [])
    genome2 = Map.get(parent2, :genome, [])

    child_genome =
      case state.config.crossover_type do
        :single -> single_point_crossover(genome1, genome2)
        :two_point -> two_point_crossover(genome1, genome2)
        :uniform -> uniform_crossover(genome1, genome2)
        _ -> uniform_crossover(genome1, genome2)
      end

    child = %{
      id: generate_id(),
      genome: child_genome,
      fitness: 0.0,
      generation: state.generation + 1,
      parents: [Map.get(parent1, :id), Map.get(parent2, :id)],
      crossover: true
    }

    {:ok, child}
  end

  @impl true
  def converged?(_metrics, state) do
    # Check if fitness improvement has stalled
    history = state.fitness_history

    if Enum.count(history) >= 5 do
      recent = Enum.take(history, 5)
      improvement = abs(hd(recent) - List.last(recent))
      improvement < state.convergence_threshold
    else
      false
    end
  end

  # ============================================================================
  # Crossover Implementations
  # ============================================================================

  defp single_point_crossover(genome1, genome2) do
    len = min(Enum.count(genome1), Enum.count(genome2))

    if len == 0 do
      genome1
    else
      point = :rand.uniform(len)
      Enum.take(genome1, point) ++ Enum.drop(genome2, point)
    end
  end

  defp two_point_crossover(genome1, genome2) do
    len = min(Enum.count(genome1), Enum.count(genome2))

    if len < 2 do
      genome1
    else
      point1 = :rand.uniform(div(len, 2))
      point2 = point1 + :rand.uniform(len - point1)

      Enum.take(genome1, point1) ++
        Enum.slice(genome2, point1, point2 - point1) ++
        Enum.drop(genome1, point2)
    end
  end

  defp uniform_crossover(genome1, genome2) do
    max_len = max(Enum.count(genome1), Enum.count(genome2))

    Enum.map(0..(max_len - 1), fn i ->
      g1 = Enum.at(genome1, i)
      g2 = Enum.at(genome2, i)

      cond do
        is_nil(g1) -> g2
        is_nil(g2) -> g1
        :rand.uniform() < 0.5 -> g1
        true -> g2
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # ============================================================================
  # Selection Implementations
  # ============================================================================

  defp tournament_select(evaluated_population, tournament_size) do
    tournament =
      evaluated_population
      |> Enum.take_random(tournament_size)

    {winner, _} = Enum.max_by(tournament, fn {_, fitness} -> fitness end)
    winner
  end

  # ============================================================================
  # Mutation Implementations
  # ============================================================================

  defp mutate_gene(gene, state) when is_map(gene) do
    gene_pool = state.config.gene_pool
    gene_type = Map.get(gene, :type, :unknown)

    case Map.get(gene_pool, gene_type) do
      nil ->
        # Random modification
        Map.update(gene, :value, 0, fn v ->
          if is_number(v), do: v + (:rand.uniform() - 0.5) * 0.2, else: v
        end)

      possible_values when is_list(possible_values) ->
        Map.put(gene, :value, Enum.random(possible_values))

      {min, max} when is_number(min) and is_number(max) ->
        Map.put(gene, :value, min + :rand.uniform() * (max - min))
    end
  end

  defp mutate_gene(gene, _state) when is_number(gene) do
    gene + (:rand.uniform() - 0.5) * gene * 0.2
  end

  defp mutate_gene(gene, _state), do: gene

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp default_fitness(individual) do
    genome = Map.get(individual, :genome, [])

    if Enum.empty?(genome) do
      0.5
    else
      # Simple fitness based on genome values
      values =
        genome
        |> Enum.map(fn
          g when is_map(g) -> Map.get(g, :value, 0.5)
          g when is_number(g) -> g
          _ -> 0.5
        end)

      Enum.sum(values) / Enum.count(values)
    end
  end

  defp default_gene_pool do
    %{
      accuracy: {0.0, 1.0},
      speed: {100, 10_000},
      efficiency: {0.0, 1.0},
      reliability: {0.0, 1.0}
    }
  end

  defp genetic_diversity(population) do
    if Enum.empty?(population) do
      0.0
    else
      unique_genomes =
        population
        |> Enum.map(&Map.get(&1, :genome, []))
        |> Enum.uniq()
        |> Enum.count()

      unique_genomes / Enum.count(population)
    end
  end

  defp best_fitness([]), do: 0.0
  defp best_fitness([{_, fitness} | _]), do: fitness

  defp determine_convergence(current_fitness, state) do
    previous = state.best_fitness
    threshold = state.convergence_threshold

    improvement = abs(current_fitness - previous)

    cond do
      current_fitness > 0.95 and improvement < threshold -> :converged
      improvement < threshold * 0.1 -> :stalled
      true -> :progressing
    end
  end

  defp count_mutations(population) do
    Enum.count(population, &Map.get(&1, :mutated, false))
  end

  defp count_crossovers(population) do
    Enum.count(population, &Map.get(&1, :crossover, false))
  end

  defp generate_id do
    "mendel-#{System.unique_integer([:positive])}-#{:rand.uniform(10_000)}"
  end
end
