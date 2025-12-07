defmodule Prismatic.Genetics.Individual do
  @moduledoc """
  Represents an individual in the genetic population.

  An Individual is a complete genetic unit containing one or more chromosomes.
  Each individual has a fitness score that determines its survival and
  reproduction probability.

  ## Structure

      %Individual{
        id: "individual-abc123",
        chromosomes: [%Chromosome{}, ...],
        fitness: 0.89,
        age: 3,
        traits: %{performance: 0.91, readability: 0.86}
      }

  """

  @enforce_keys [:id, :chromosomes]
  defstruct [
    :id,
    :chromosomes,
    fitness: 0.0,
    age: 0,
    traits: %{},
    lineage: [],
    generation: 0,
    parent_ids: [],
    mutation_count: 0,
    created_at: nil
  ]

  alias Prismatic.Genetics.Chromosome

  @type t :: %__MODULE__{
          id: String.t(),
          chromosomes: list(Chromosome.t()),
          fitness: float(),
          age: non_neg_integer(),
          traits: map(),
          lineage: list(String.t()),
          generation: non_neg_integer(),
          parent_ids: list(String.t()),
          mutation_count: non_neg_integer(),
          created_at: DateTime.t() | nil
        }

  @doc """
  Creates a new individual with the given chromosomes.

  ## Parameters

    * `id` - Unique identifier for the individual
    * `chromosomes` - List of Chromosome structs
    * `opts` - Optional parameters

  ## Options

    * `:generation` - Generation number (default: 0)
    * `:parent_ids` - Parent individual IDs (default: [])
    * `:calculate_fitness` - Whether to calculate fitness (default: true)

  ## Examples

      chromosomes = [%Chromosome{}, %Chromosome{}]
      individual = Individual.new("indiv-123", chromosomes)

  """
  @spec new(String.t(), list(Chromosome.t()), keyword()) :: t()
  def new(id, chromosomes, opts \\ []) when is_binary(id) and is_list(chromosomes) do
    generation = Keyword.get(opts, :generation, 0)
    parent_ids = Keyword.get(opts, :parent_ids, [])
    calculate_fitness = Keyword.get(opts, :calculate_fitness, true)

    base_individual = %__MODULE__{
      id: id,
      chromosomes: chromosomes,
      generation: generation,
      parent_ids: parent_ids,
      lineage: if(length(parent_ids) > 0, do: parent_ids, else: []),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if calculate_fitness and length(chromosomes) > 0 do
      calculate_fitness(base_individual)
    else
      base_individual
    end
  end

  @doc """
  Calculates the overall fitness of the individual.

  Fitness is computed as a weighted combination of chromosome fitness values
  and individual traits.

  ## Parameters

    * `individual` - Individual to evaluate

  ## Returns

    * Updated individual with calculated fitness and traits

  """
  @spec calculate_fitness(t()) :: t()
  def calculate_fitness(%__MODULE__{chromosomes: []} = individual) do
    %{individual | fitness: 0.0, traits: %{}}
  end

  def calculate_fitness(%__MODULE__{chromosomes: chromosomes} = individual) do
    # Calculate chromosome-based fitness
    chromosome_fitness_values = Enum.map(chromosomes, & &1.fitness)

    avg_chromosome_fitness =
      Enum.sum(chromosome_fitness_values) / length(chromosome_fitness_values)

    # Calculate traits based on chromosome characteristics
    traits = calculate_traits(chromosomes)

    # Combine chromosome fitness and trait-based fitness
    trait_fitness = calculate_trait_fitness(traits)
    overall_fitness = 0.6 * avg_chromosome_fitness + 0.4 * trait_fitness

    %{
      individual
      | fitness: overall_fitness,
        traits: traits
    }
  end

  @doc """
  Ages the individual by incrementing its age counter.

  ## Parameters

    * `individual` - Individual to age

  ## Returns

    * Individual with incremented age

  """
  @spec age(t()) :: t()
  def age(%__MODULE__{age: current_age} = individual) do
    %{individual | age: current_age + 1}
  end

  @doc """
  Applies a mutation to the individual.

  Increments mutation count and may modify chromosomes or traits.

  ## Parameters

    * `individual` - Individual to mutate
    * `opts` - Mutation options

  ## Options

    * `:chromosome_index` - Specific chromosome to mutate (optional)
    * `:mutation_type` - Type of mutation to apply

  ## Returns

    * Mutated individual

  """
  @spec mutate(t(), keyword()) :: t()
  def mutate(%__MODULE__{mutation_count: count} = individual, opts \\ []) do
    chromosome_index = Keyword.get(opts, :chromosome_index)
    mutation_type = Keyword.get(opts, :mutation_type, :random)

    # Apply mutation to specific chromosome or random chromosome
    new_chromosomes =
      if chromosome_index do
        apply_chromosome_mutation(individual.chromosomes, chromosome_index, mutation_type)
      else
        random_index = :rand.uniform(length(individual.chromosomes)) - 1
        apply_chromosome_mutation(individual.chromosomes, random_index, mutation_type)
      end

    # Recalculate fitness after mutation
    mutated_individual = %{
      individual
      | chromosomes: new_chromosomes,
        mutation_count: count + 1
    }

    calculate_fitness(mutated_individual)
  end

  @doc """
  Creates offspring from two parent individuals through crossover.

  ## Parameters

    * `parent1` - First parent individual
    * `parent2` - Second parent individual
    * `opts` - Crossover options

  ## Options

    * `:crossover_type` - Type of crossover (:single_point, :multi_point, :uniform)
    * `:mutation_rate` - Probability of mutation in offspring (default: 0.1)

  ## Returns

    * Tuple of two offspring individuals

  """
  @spec crossover(t(), t(), keyword()) :: {t(), t()}
  def crossover(%__MODULE__{} = parent1, %__MODULE__{} = parent2, opts \\ []) do
    crossover_type = Keyword.get(opts, :crossover_type, :single_point)
    mutation_rate = Keyword.get(opts, :mutation_rate, 0.1)

    # Generate unique IDs for offspring
    offspring1_id = generate_offspring_id(parent1.id, parent2.id, 1)
    offspring2_id = generate_offspring_id(parent1.id, parent2.id, 2)

    # Perform chromosome crossover
    {child1_chromosomes, child2_chromosomes} =
      perform_chromosome_crossover(parent1.chromosomes, parent2.chromosomes, crossover_type)

    # Create offspring with parent lineage
    generation = max(parent1.generation, parent2.generation) + 1
    parent_ids = [parent1.id, parent2.id]

    offspring1 =
      new(offspring1_id, child1_chromosomes,
        generation: generation,
        parent_ids: parent_ids
      )

    offspring2 =
      new(offspring2_id, child2_chromosomes,
        generation: generation,
        parent_ids: parent_ids
      )

    # Apply mutations if probability triggers
    offspring1 =
      if :rand.uniform() < mutation_rate do
        mutate(offspring1)
      else
        offspring1
      end

    offspring2 =
      if :rand.uniform() < mutation_rate do
        mutate(offspring2)
      else
        offspring2
      end

    {offspring1, offspring2}
  end

  @doc """
  Gets the genetic signature of the individual.

  Used for diversity calculations and lineage tracking.

  ## Parameters

    * `individual` - Individual to analyze

  ## Returns

    * Binary representing genetic signature

  """
  @spec get_genetic_signature(t()) :: binary()
  def get_genetic_signature(%__MODULE__{chromosomes: chromosomes}) do
    signature_data =
      Enum.map(chromosomes, fn chromosome ->
        "#{chromosome.id}-#{chromosome.length}-#{Float.round(chromosome.fitness, 3)}"
      end)

    Enum.join(signature_data, "|")
    |> :crypto.hash(:md5)
    |> Base.encode16()
  end

  @doc """
  Compares genetic similarity between two individuals.

  ## Parameters

    * `individual1` - First individual
    * `individual2` - Second individual

  ## Returns

    * Similarity score between 0.0 and 1.0

  """
  @spec genetic_similarity(t(), t()) :: float()
  def genetic_similarity(%__MODULE__{} = ind1, %__MODULE__{} = ind2) do
    if length(ind1.chromosomes) != length(ind2.chromosomes) do
      0.0
    else
      similarities =
        Enum.zip(ind1.chromosomes, ind2.chromosomes)
        |> Enum.map(fn {c1, c2} ->
          chromosome_similarity(c1, c2)
        end)

      Enum.sum(similarities) / length(similarities)
    end
  end

  # Private Functions

  @spec calculate_traits(list(Chromosome.t())) :: map()
  defp calculate_traits(chromosomes) do
    total_length = Enum.sum(Enum.map(chromosomes, & &1.length))
    avg_fitness = Enum.sum(Enum.map(chromosomes, & &1.fitness)) / length(chromosomes)
    total_mutations = Enum.sum(Enum.map(chromosomes, & &1.mutations))

    %{
      complexity: min(total_length / 50.0, 1.0),
      stability: max(0.0, 1.0 - total_mutations / 10.0),
      performance: avg_fitness,
      adaptability: min(total_mutations / 5.0, 1.0)
    }
  end

  @spec calculate_trait_fitness(map()) :: float()
  defp calculate_trait_fitness(traits) do
    # Weighted combination of traits
    performance_weight = 0.4
    stability_weight = 0.3
    adaptability_weight = 0.2
    complexity_weight = 0.1

    # Lower complexity is better
    performance_weight * Map.get(traits, :performance, 0.0) +
      stability_weight * Map.get(traits, :stability, 0.0) +
      adaptability_weight * Map.get(traits, :adaptability, 0.0) +
      complexity_weight * (1.0 - Map.get(traits, :complexity, 0.0))
  end

  @spec apply_chromosome_mutation(list(Chromosome.t()), non_neg_integer(), atom()) ::
          list(Chromosome.t())
  defp apply_chromosome_mutation(chromosomes, index, mutation_type) do
    if index >= 0 and index < length(chromosomes) do
      List.update_at(chromosomes, index, fn chromosome ->
        apply_mutation_to_chromosome(chromosome, mutation_type)
      end)
    else
      chromosomes
    end
  end

  @spec apply_mutation_to_chromosome(Chromosome.t(), atom()) :: Chromosome.t()
  defp apply_mutation_to_chromosome(chromosome, :random) do
    mutation_types = [:point, :insertion, :deletion, :inversion]
    mutation_type = Enum.random(mutation_types)
    apply_mutation_to_chromosome(chromosome, mutation_type)
  end

  defp apply_mutation_to_chromosome(chromosome, :point) do
    # Point mutation: slightly adjust fitness
    new_fitness = chromosome.fitness + (:rand.uniform() - 0.5) * 0.1
    new_fitness = max(0.0, min(1.0, new_fitness))

    %{chromosome | fitness: new_fitness, mutations: chromosome.mutations + 1}
  end

  defp apply_mutation_to_chromosome(chromosome, :insertion) do
    # Insertion mutation: increase length
    %{chromosome | length: chromosome.length + 1, mutations: chromosome.mutations + 1}
  end

  defp apply_mutation_to_chromosome(chromosome, :deletion) do
    # Deletion mutation: decrease length (minimum 1)
    new_length = max(1, chromosome.length - 1)
    %{chromosome | length: new_length, mutations: chromosome.mutations + 1}
  end

  defp apply_mutation_to_chromosome(chromosome, :inversion) do
    # Inversion mutation: change fitness more dramatically
    new_fitness = 1.0 - chromosome.fitness
    %{chromosome | fitness: new_fitness, mutations: chromosome.mutations + 1}
  end

  @spec generate_offspring_id(String.t(), String.t(), pos_integer()) :: String.t()
  defp generate_offspring_id(parent1_id, parent2_id, offspring_number) do
    timestamp = System.system_time(:millisecond)
    hash_input = "#{parent1_id}-#{parent2_id}-#{offspring_number}-#{timestamp}"

    hash =
      :crypto.hash(:md5, hash_input)
      |> Base.encode16()
      |> String.slice(0, 8)

    "offspring-#{hash}"
  end

  @spec perform_chromosome_crossover(list(Chromosome.t()), list(Chromosome.t()), atom()) ::
          {list(Chromosome.t()), list(Chromosome.t())}
  defp perform_chromosome_crossover(chroms1, chroms2, :single_point) do
    # Simple single-point crossover
    crossover_point = div(min(length(chroms1), length(chroms2)), 2)

    child1_chroms = Enum.take(chroms1, crossover_point) ++ Enum.drop(chroms2, crossover_point)
    child2_chroms = Enum.take(chroms2, crossover_point) ++ Enum.drop(chroms1, crossover_point)

    {child1_chroms, child2_chroms}
  end

  defp perform_chromosome_crossover(chroms1, chroms2, :multi_point) do
    # Multi-point crossover with 2 points
    min_length = min(length(chroms1), length(chroms2))

    if min_length < 3 do
      perform_chromosome_crossover(chroms1, chroms2, :single_point)
    else
      point1 = div(min_length, 3)
      point2 = div(min_length * 2, 3)

      # Alternate segments
      segment1_1 = Enum.slice(chroms1, 0, point1)
      segment1_2 = Enum.slice(chroms2, point1, point2 - point1)
      segment1_3 = Enum.slice(chroms1, point2, min_length - point2)

      segment2_1 = Enum.slice(chroms2, 0, point1)
      segment2_2 = Enum.slice(chroms1, point1, point2 - point1)
      segment2_3 = Enum.slice(chroms2, point2, min_length - point2)

      child1_chroms = segment1_1 ++ segment1_2 ++ segment1_3
      child2_chroms = segment2_1 ++ segment2_2 ++ segment2_3

      {child1_chroms, child2_chroms}
    end
  end

  defp perform_chromosome_crossover(chroms1, chroms2, :uniform) do
    # Uniform crossover: randomly select from each parent
    min_length = min(length(chroms1), length(chroms2))

    {child1_chroms, child2_chroms} =
      Enum.zip(
        Enum.take(chroms1, min_length),
        Enum.take(chroms2, min_length)
      )
      |> Enum.map(fn {c1, c2} ->
        if :rand.uniform() < 0.5 do
          {c1, c2}
        else
          {c2, c1}
        end
      end)
      |> Enum.unzip()

    {child1_chroms, child2_chroms}
  end

  @spec chromosome_similarity(Chromosome.t(), Chromosome.t()) :: float()
  defp chromosome_similarity(c1, c2) do
    # Simple similarity based on fitness and length
    fitness_diff = abs(c1.fitness - c2.fitness)
    length_diff = abs(c1.length - c2.length) / max(c1.length, c2.length)

    # Similarity decreases with differences
    fitness_similarity = 1.0 - fitness_diff
    length_similarity = 1.0 - length_diff

    0.6 * fitness_similarity + 0.4 * length_similarity
  end
end
