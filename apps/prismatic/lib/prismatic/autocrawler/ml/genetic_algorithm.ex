defmodule Prismatic.AutoCrawler.ML.GeneticAlgorithm do
  @moduledoc """
  Real Genetic Algorithm implementation for AutoCrawler pattern evolution.

  Implements production-ready genetic operators with:
  - Tournament and roulette wheel selection
  - Single-point, two-point, and uniform crossover
  - Multiple mutation strategies (bit-flip, Gaussian, creep)
  - Elitism preservation
  - Fitness-proportionate selection
  - Adaptive mutation rates
  - Diversity maintenance

  ## Algorithm Overview

  ```
  INITIALIZE population with random individuals
  EVALUATE fitness of each individual
  REPEAT for each generation:
    SELECT parents using tournament/roulette selection
    CROSSOVER parents to create offspring
    MUTATE offspring with adaptive mutation rate
    EVALUATE fitness of offspring
    SELECT survivors (elitism + fitness-based)
    UPDATE population
  UNTIL convergence or max generations
  ```

  ## Usage

      alias Prismatic.AutoCrawler.ML.GeneticAlgorithm, as: GA

      # Create initial population
      population = GA.initialize_population(50, chromosome_spec)

      # Evolve for one generation
      {:ok, evolved} = GA.evolve_generation(population, fitness_fn, opts)

      # Run full evolution
      {:ok, best, history} = GA.run_evolution(population, fitness_fn, max_generations: 100)

  """

  require Logger

  @type individual :: %{
          id: String.t(),
          chromosome: map(),
          fitness: float(),
          age: non_neg_integer(),
          parent_ids: [String.t()]
        }

  @type population :: [individual()]

  @type chromosome_spec :: %{
          genes: [gene_spec()],
          encoding: :real | :binary | :permutation
        }

  @type gene_spec :: %{
          name: atom(),
          type: :float | :integer | :boolean | :categorical,
          min: number() | nil,
          max: number() | nil,
          options: [any()] | nil
        }

  @type evolution_config :: %{
          population_size: pos_integer(),
          elite_count: non_neg_integer(),
          tournament_size: pos_integer(),
          crossover_rate: float(),
          mutation_rate: float(),
          adaptive_mutation: boolean(),
          diversity_threshold: float()
        }

  # Default configuration
  @default_config %{
    population_size: 50,
    elite_count: 2,
    tournament_size: 3,
    crossover_rate: 0.8,
    mutation_rate: 0.1,
    adaptive_mutation: true,
    diversity_threshold: 0.1
  }

  @doc """
  Initialize a new population with random individuals.

  ## Parameters

    * `size` - Population size
    * `chromosome_spec` - Specification for chromosome structure
    * `opts` - Options (seed for reproducibility)

  ## Examples

      spec = %{
        genes: [
          %{name: :learning_rate, type: :float, min: 0.001, max: 0.1},
          %{name: :hidden_layers, type: :integer, min: 1, max: 5},
          %{name: :activation, type: :categorical, options: [:relu, :tanh, :sigmoid]}
        ],
        encoding: :real
      }

      population = GA.initialize_population(50, spec)

  """
  @spec initialize_population(pos_integer(), chromosome_spec(), keyword()) :: population()
  def initialize_population(size, chromosome_spec, opts \\ []) do
    seed = Keyword.get(opts, :seed, :rand.uniform(1_000_000))
    :rand.seed(:exsss, {seed, seed + 1, seed + 2})

    for _i <- 1..size do
      %{
        id: generate_id(),
        chromosome: generate_random_chromosome(chromosome_spec),
        fitness: 0.0,
        age: 0,
        parent_ids: []
      }
    end
  end

  @doc """
  Evolve population for one generation.

  ## Parameters

    * `population` - Current population
    * `fitness_fn` - Function to evaluate fitness (chromosome -> float)
    * `opts` - Evolution options

  Returns `{:ok, evolved_population, generation_stats}`.
  """
  @spec evolve_generation(population(), (map() -> float()), keyword()) ::
          {:ok, population(), map()}
  def evolve_generation(population, fitness_fn, opts \\ []) do
    config = merge_config(opts)

    try do
      # 1. Evaluate fitness for all individuals
      evaluated = evaluate_population(population, fitness_fn)

      # 2. Calculate diversity
      diversity = calculate_population_diversity(evaluated)

      # 3. Adapt mutation rate if needed
      mutation_rate = adapt_mutation_rate(config, diversity)

      # 4. Select elite individuals (direct survival)
      {elites, non_elites} = select_elites(evaluated, config.elite_count)

      # 5. Select parents for reproduction
      parents = select_parents(non_elites, config)

      # 6. Create offspring through crossover
      offspring_count = config.population_size - config.elite_count
      offspring = create_offspring(parents, offspring_count, config.crossover_rate)

      # 7. Mutate offspring
      mutated_offspring = mutate_population(offspring, mutation_rate, population)

      # 8. Combine elites and offspring
      new_population = combine_generations(elites, mutated_offspring)

      # 9. Age the population
      aged_population = age_population(new_population)

      # 10. Calculate statistics
      stats = calculate_generation_stats(aged_population, diversity, mutation_rate)

      {:ok, aged_population, stats}
    rescue
      e ->
        Logger.error("Evolution generation failed: #{inspect(e)}")
        {:error, :evolution_failed}
    end
  end

  @doc """
  Run complete evolution until convergence or max generations.

  ## Parameters

    * `population` - Initial population
    * `fitness_fn` - Fitness evaluation function
    * `opts` - Options including max_generations, convergence_threshold

  Returns `{:ok, best_individual, evolution_history}`.
  """
  @spec run_evolution(population(), (map() -> float()), keyword()) ::
          {:ok, individual(), [map()]}
  def run_evolution(population, fitness_fn, opts \\ []) do
    max_generations = Keyword.get(opts, :max_generations, 100)
    convergence_threshold = Keyword.get(opts, :convergence_threshold, 0.001)
    log_interval = Keyword.get(opts, :log_interval, 10)

    run_evolution_loop(
      population,
      fitness_fn,
      opts,
      1,
      max_generations,
      convergence_threshold,
      log_interval,
      []
    )
  end

  ## Selection Strategies

  @doc """
  Tournament selection - select best from random subset.
  """
  @spec tournament_select(population(), pos_integer()) :: individual()
  def tournament_select(population, tournament_size) do
    population
    |> Enum.take_random(tournament_size)
    |> Enum.max_by(& &1.fitness)
  end

  @doc """
  Roulette wheel selection - probability proportional to fitness.
  """
  @spec roulette_select(population()) :: individual()
  def roulette_select(population) do
    # Normalize fitness (handle negative values)
    min_fitness = population |> Enum.map(& &1.fitness) |> Enum.min()
    offset = if min_fitness < 0, do: abs(min_fitness) + 0.001, else: 0

    total_fitness = population |> Enum.map(&(&1.fitness + offset)) |> Enum.sum()

    if total_fitness == 0 do
      Enum.random(population)
    else
      threshold = :rand.uniform() * total_fitness

      {selected, _} =
        Enum.reduce_while(population, {nil, 0.0}, fn ind, {_selected, cumulative} ->
          new_cumulative = cumulative + (ind.fitness + offset)

          if new_cumulative >= threshold do
            {:halt, {ind, new_cumulative}}
          else
            {:cont, {ind, new_cumulative}}
          end
        end)

      selected || Enum.random(population)
    end
  end

  @doc """
  Rank-based selection - probability based on rank, not raw fitness.
  """
  @spec rank_select(population()) :: individual()
  def rank_select(population) do
    ranked = Enum.sort_by(population, & &1.fitness)
    n = Enum.count(ranked)

    # Linear ranking: probability = (2 * rank) / (n * (n + 1))
    probabilities =
      ranked
      |> Enum.with_index(1)
      |> Enum.map(fn {ind, rank} -> {ind, 2 * rank / (n * (n + 1))} end)

    threshold = :rand.uniform()

    {selected, _} =
      Enum.reduce_while(probabilities, {nil, 0.0}, fn {ind, prob}, {_sel, cumulative} ->
        new_cumulative = cumulative + prob

        if new_cumulative >= threshold do
          {:halt, {ind, new_cumulative}}
        else
          {:cont, {ind, new_cumulative}}
        end
      end)

    selected || Enum.random(population)
  end

  ## Crossover Operators

  @doc """
  Single-point crossover - split at one random point.
  """
  @spec single_point_crossover(map(), map()) :: {map(), map()}
  def single_point_crossover(parent1, parent2) do
    genes = Map.keys(parent1)
    point = :rand.uniform(Enum.count(genes))

    {genes1, genes2} = Enum.split(genes, point)

    child1 = Map.merge(Map.take(parent1, genes1), Map.take(parent2, genes2))
    child2 = Map.merge(Map.take(parent2, genes1), Map.take(parent1, genes2))

    {child1, child2}
  end

  @doc """
  Two-point crossover - exchange middle section.
  """
  @spec two_point_crossover(map(), map()) :: {map(), map()}
  def two_point_crossover(parent1, parent2) do
    genes = Map.keys(parent1)
    n = Enum.count(genes)

    point1 = :rand.uniform(max(n - 1, 1))
    point2 = point1 + :rand.uniform(max(n - point1, 1))

    {before, rest} = Enum.split(genes, point1)
    {middle, after_genes} = Enum.split(rest, point2 - point1)

    child1 =
      Map.merge(
        Map.merge(Map.take(parent1, before), Map.take(parent2, middle)),
        Map.take(parent1, after_genes)
      )

    child2 =
      Map.merge(
        Map.merge(Map.take(parent2, before), Map.take(parent1, middle)),
        Map.take(parent2, after_genes)
      )

    {child1, child2}
  end

  @doc """
  Uniform crossover - each gene selected randomly from either parent.
  """
  @spec uniform_crossover(map(), map()) :: {map(), map()}
  def uniform_crossover(parent1, parent2) do
    genes = Map.keys(parent1)

    {child1_genes, child2_genes} =
      Enum.reduce(genes, {%{}, %{}}, fn gene, {c1, c2} ->
        if :rand.uniform() < 0.5 do
          {Map.put(c1, gene, parent1[gene]), Map.put(c2, gene, parent2[gene])}
        else
          {Map.put(c1, gene, parent2[gene]), Map.put(c2, gene, parent1[gene])}
        end
      end)

    {child1_genes, child2_genes}
  end

  @doc """
  Blend crossover (BLX-alpha) - for real-valued genes.
  Creates values within extended range of parents.
  """
  @spec blend_crossover(map(), map(), float()) :: map()
  def blend_crossover(parent1, parent2, alpha \\ 0.5) do
    Map.keys(parent1)
    |> Enum.reduce(%{}, fn gene, acc ->
      v1 = parent1[gene]
      v2 = parent2[gene]

      new_value =
        if is_number(v1) and is_number(v2) do
          min_val = min(v1, v2)
          max_val = max(v1, v2)
          range = max_val - min_val
          extended_min = min_val - alpha * range
          extended_max = max_val + alpha * range
          extended_min + :rand.uniform() * (extended_max - extended_min)
        else
          if :rand.uniform() < 0.5, do: v1, else: v2
        end

      Map.put(acc, gene, new_value)
    end)
  end

  ## Mutation Operators

  @doc """
  Gaussian mutation - add Gaussian noise to numeric genes.
  """
  @spec gaussian_mutate(map(), float(), map() | nil) :: map()
  def gaussian_mutate(chromosome, mutation_rate, gene_specs \\ nil) do
    Enum.reduce(chromosome, %{}, fn {gene, value}, acc ->
      new_value =
        if :rand.uniform() < mutation_rate do
          mutate_gene_gaussian(gene, value, gene_specs)
        else
          value
        end

      Map.put(acc, gene, new_value)
    end)
  end

  @doc """
  Uniform mutation - replace gene with random value in range.
  """
  @spec uniform_mutate(map(), float(), map() | nil) :: map()
  def uniform_mutate(chromosome, mutation_rate, gene_specs \\ nil) do
    Enum.reduce(chromosome, %{}, fn {gene, value}, acc ->
      new_value =
        if :rand.uniform() < mutation_rate do
          mutate_gene_uniform(gene, value, gene_specs)
        else
          value
        end

      Map.put(acc, gene, new_value)
    end)
  end

  @doc """
  Creep mutation - small incremental changes (good for fine-tuning).
  """
  @spec creep_mutate(map(), float(), float()) :: map()
  def creep_mutate(chromosome, mutation_rate, creep_size \\ 0.1) do
    Enum.reduce(chromosome, %{}, fn {gene, value}, acc ->
      new_value =
        if :rand.uniform() < mutation_rate and is_number(value) do
          value + :rand.normal() * creep_size * abs(value + 0.001)
        else
          value
        end

      Map.put(acc, gene, new_value)
    end)
  end

  ## Fitness Evaluation

  @doc """
  Evaluate fitness for entire population.
  Runs evaluations in parallel for performance.
  """
  @spec evaluate_population(population(), (map() -> float())) :: population()
  def evaluate_population(population, fitness_fn) do
    population
    |> Task.async_stream(
      fn ind ->
        fitness = fitness_fn.(ind.chromosome)
        %{ind | fitness: fitness}
      end,
      max_concurrency: System.schedulers_online(),
      timeout: 30_000
    )
    |> Enum.map(fn {:ok, result} -> result end)
  end

  @doc """
  Calculate population diversity using genotype distance.
  Returns value between 0 (no diversity) and 1 (max diversity).
  """
  @spec calculate_population_diversity(population()) :: float()
  def calculate_population_diversity([]), do: 1.0
  def calculate_population_diversity([_]), do: 1.0

  def calculate_population_diversity(population) do
    # Sample pairs for efficiency
    population_count = Enum.count(population)
    sample_size = min(population_count, 20)
    sampled = Enum.take_random(population, sample_size)

    pairs =
      for i <- sampled, j <- sampled, i.id != j.id do
        {i, j}
      end

    if Enum.empty?(pairs) do
      1.0
    else
      avg_distance =
        pairs
        |> Enum.map(fn {a, b} -> chromosome_distance(a.chromosome, b.chromosome) end)
        |> then(fn distances ->
          count = Enum.count(distances)
          Enum.sum(distances) / count
        end)

      # Normalize to 0-1 range
      min(1.0, avg_distance / 2.0)
    end
  end

  @doc """
  Get best individual from population.
  """
  @spec get_best(population()) :: individual() | nil
  def get_best([]), do: nil
  def get_best(population), do: Enum.max_by(population, & &1.fitness)

  @doc """
  Get top N individuals from population.
  """
  @spec get_top(population(), pos_integer()) :: population()
  def get_top(population, n) do
    population
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(n)
  end

  ## Private Functions

  defp run_evolution_loop(
         population,
         fitness_fn,
         opts,
         generation,
         max_generations,
         convergence_threshold,
         log_interval,
         history
       ) do
    {:ok, evolved, stats} = evolve_generation(population, fitness_fn, opts)

    new_history = [Map.put(stats, :generation, generation) | history]

    if rem(generation, log_interval) == 0 do
      Logger.info(
        "Generation #{generation}: best_fitness=#{Float.round(stats.best_fitness, 4)}, avg_fitness=#{Float.round(stats.avg_fitness, 4)}, diversity=#{Float.round(stats.diversity, 3)}"
      )
    end

    cond do
      generation >= max_generations ->
        Logger.info("Evolution completed: max generations reached")
        {:ok, get_best(evolved), Enum.reverse(new_history)}

      check_convergence(history, convergence_threshold) ->
        Logger.info("Evolution completed: convergence threshold reached")
        {:ok, get_best(evolved), Enum.reverse(new_history)}

      true ->
        run_evolution_loop(
          evolved,
          fitness_fn,
          opts,
          generation + 1,
          max_generations,
          convergence_threshold,
          log_interval,
          new_history
        )
    end
  end

  defp check_convergence([], _threshold), do: false
  defp check_convergence([_], _threshold), do: false

  defp check_convergence(history, threshold) do
    history_count = Enum.count(history)

    if history_count >= 10 do
      recent = Enum.take(history, 10)
      fitnesses = Enum.map(recent, & &1.best_fitness)

      if Enum.count(fitnesses) < 2 do
        false
      else
        std_dev = standard_deviation(fitnesses)
        std_dev < threshold
      end
    else
      false
    end
  end

  defp standard_deviation([]), do: 0.0
  defp standard_deviation([_]), do: 0.0

  defp standard_deviation(values) do
    count = Enum.count(values)
    mean = Enum.sum(values) / count
    variance = Enum.sum(Enum.map(values, fn x -> (x - mean) * (x - mean) end)) / count
    :math.sqrt(variance)
  end

  defp merge_config(opts) do
    Enum.into(opts, @default_config)
  end

  defp select_elites(population, elite_count) do
    sorted = Enum.sort_by(population, & &1.fitness, :desc)
    {Enum.take(sorted, elite_count), Enum.drop(sorted, elite_count)}
  end

  defp select_parents([], _config), do: []

  defp select_parents(population, config) do
    for _i <- 1..(config.population_size * 2) do
      tournament_select(population, config.tournament_size)
    end
  end

  defp create_offspring([], _count, _rate), do: []

  defp create_offspring(parents, count, crossover_rate) do
    parents
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      [p1, p2] ->
        if :rand.uniform() < crossover_rate do
          {c1, c2} = uniform_crossover(p1.chromosome, p2.chromosome)

          [
            %{
              id: generate_id(),
              chromosome: c1,
              fitness: 0.0,
              age: 0,
              parent_ids: [p1.id, p2.id]
            },
            %{
              id: generate_id(),
              chromosome: c2,
              fitness: 0.0,
              age: 0,
              parent_ids: [p1.id, p2.id]
            }
          ]
        else
          [
            %{p1 | id: generate_id(), age: 0},
            %{p2 | id: generate_id(), age: 0}
          ]
        end

      [p] ->
        [%{p | id: generate_id(), age: 0}]
    end)
    |> Enum.take(count)
  end

  defp mutate_population(population, mutation_rate, _original_population) do
    Enum.map(population, fn ind ->
      mutated_chromosome = gaussian_mutate(ind.chromosome, mutation_rate)
      %{ind | chromosome: mutated_chromosome}
    end)
  end

  defp combine_generations(elites, offspring) do
    elites ++ offspring
  end

  defp age_population(population) do
    Enum.map(population, fn ind -> %{ind | age: ind.age + 1} end)
  end

  defp adapt_mutation_rate(config, diversity) do
    if config.adaptive_mutation do
      # Increase mutation when diversity is low
      if diversity < config.diversity_threshold do
        min(config.mutation_rate * 2, 0.5)
      else
        config.mutation_rate
      end
    else
      config.mutation_rate
    end
  end

  defp calculate_generation_stats(population, diversity, mutation_rate) do
    fitnesses = Enum.map(population, & &1.fitness)
    fitnesses_count = Enum.count(fitnesses)
    population_count = Enum.count(population)

    %{
      best_fitness: Enum.max(fitnesses),
      worst_fitness: Enum.min(fitnesses),
      avg_fitness: Enum.sum(fitnesses) / fitnesses_count,
      diversity: diversity,
      mutation_rate: mutation_rate,
      population_size: population_count,
      avg_age: Enum.sum(Enum.map(population, & &1.age)) / population_count
    }
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp generate_random_chromosome(%{genes: genes, encoding: _encoding}) do
    Enum.reduce(genes, %{}, fn gene_spec, acc ->
      value = generate_random_gene(gene_spec)
      Map.put(acc, gene_spec.name, value)
    end)
  end

  defp generate_random_gene(%{type: :float, min: min, max: max}) do
    min + :rand.uniform() * (max - min)
  end

  defp generate_random_gene(%{type: :integer, min: min, max: max}) do
    min + :rand.uniform(max - min + 1) - 1
  end

  defp generate_random_gene(%{type: :boolean}) do
    :rand.uniform() < 0.5
  end

  defp generate_random_gene(%{type: :categorical, options: options}) do
    Enum.random(options)
  end

  defp generate_random_gene(_) do
    :rand.uniform()
  end

  defp mutate_gene_gaussian(_gene, value, _specs) when is_float(value) do
    value + :rand.normal() * abs(value) * 0.1
  end

  defp mutate_gene_gaussian(_gene, value, _specs) when is_integer(value) do
    value + round(:rand.normal() * max(abs(value) * 0.1, 1))
  end

  defp mutate_gene_gaussian(_gene, value, _specs) when is_boolean(value) do
    not value
  end

  defp mutate_gene_gaussian(_gene, value, _specs), do: value

  defp mutate_gene_uniform(_gene, value, _specs) when is_float(value) do
    value * (0.5 + :rand.uniform())
  end

  defp mutate_gene_uniform(_gene, value, _specs) when is_integer(value) do
    value + round(:rand.normal() * 5)
  end

  defp mutate_gene_uniform(_gene, true, _specs), do: false
  defp mutate_gene_uniform(_gene, false, _specs), do: true
  defp mutate_gene_uniform(_gene, value, _specs), do: value

  defp chromosome_distance(c1, c2) do
    genes = Map.keys(c1)

    distances =
      Enum.map(genes, fn gene ->
        v1 = c1[gene]
        v2 = c2[gene]

        cond do
          is_number(v1) and is_number(v2) ->
            abs(v1 - v2) / max(abs(v1) + abs(v2), 0.001)

          is_boolean(v1) and is_boolean(v2) ->
            if v1 == v2, do: 0.0, else: 1.0

          v1 == v2 ->
            0.0

          true ->
            1.0
        end
      end)

    Enum.sum(distances) / max(Enum.count(distances), 1)
  end
end
