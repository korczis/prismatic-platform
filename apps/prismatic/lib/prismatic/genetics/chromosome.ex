defmodule Prismatic.Genetics.Chromosome do
  @moduledoc """
  Represents a chromosome in the genetic algorithm system.

  A Chromosome is a collection of genes that work together to represent
  a specific aspect or domain of genetic material. Chromosomes undergo
  genetic operations like mutation and crossover.

  ## Structure

      %Chromosome{
        id: "chromo-abc123",
        genes: [%Gene{}, %Gene{}, %Gene{}],
        fitness: 0.92,
        length: 3,
        mutations: 2,
        domain: :osint,
        created_at: ~U[2025-12-08 12:30:45Z]
      }

  """

  @enforce_keys [:id, :genes]
  defstruct [
    :id,
    :genes,
    :domain,
    :created_at,
    fitness: 0.0,
    length: 0,
    mutations: 0,
    age: 0,
    parent_ids: [],
    lineage: [],
    crossover_points: [],
    metadata: %{}
  ]

  alias Prismatic.Genetics.Gene

  @type t :: %__MODULE__{
          id: String.t(),
          genes: list(Gene.t()),
          fitness: float(),
          length: non_neg_integer(),
          mutations: non_neg_integer(),
          age: non_neg_integer(),
          domain: atom() | nil,
          parent_ids: list(String.t()),
          lineage: list(String.t()),
          crossover_points: list(non_neg_integer()),
          created_at: DateTime.t() | nil,
          metadata: map()
        }

  @doc """
  Creates a new chromosome with the given genes.

  ## Parameters

    * `id` - Unique identifier for the chromosome
    * `genes` - List of Gene structs
    * `opts` - Optional parameters

  ## Options

    * `:domain` - Domain classification (:osint, :storage, :web, :agents)
    * `:parent_ids` - Parent chromosome IDs for lineage tracking
    * `:calculate_fitness` - Whether to calculate fitness (default: true)

  ## Examples

      genes = [%Gene{id: "gene1"}, %Gene{id: "gene2"}]
      chromosome = Chromosome.new("chromo-123", genes, domain: :osint)

  """
  @spec new(String.t(), list(Gene.t()), keyword()) :: t()
  def new(id, genes, opts \\ []) when is_binary(id) and is_list(genes) do
    domain = Keyword.get(opts, :domain)
    parent_ids = Keyword.get(opts, :parent_ids, [])
    calculate_fitness = Keyword.get(opts, :calculate_fitness, true)

    base_chromosome = %__MODULE__{
      id: id,
      genes: genes,
      length: length(genes),
      domain: domain,
      parent_ids: parent_ids,
      lineage: if(length(parent_ids) > 0, do: parent_ids, else: []),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if calculate_fitness and length(genes) > 0 do
      calculate_fitness(base_chromosome)
    else
      base_chromosome
    end
  end

  @doc """
  Calculates the overall fitness of the chromosome.

  Fitness is computed as a weighted combination of gene fitness values
  and chromosome-level characteristics.

  ## Parameters

    * `chromosome` - Chromosome to evaluate

  ## Returns

    * Updated chromosome with calculated fitness

  """
  @spec calculate_fitness(t()) :: t()
  def calculate_fitness(%__MODULE__{genes: []} = chromosome) do
    %{chromosome | fitness: 0.0}
  end

  def calculate_fitness(%__MODULE__{genes: genes} = chromosome) do
    # Calculate gene-based fitness
    gene_fitness_values = Enum.map(genes, & &1.fitness)
    avg_gene_fitness = Enum.sum(gene_fitness_values) / length(gene_fitness_values)

    # Apply domain-specific fitness modifiers
    domain_modifier = get_domain_fitness_modifier(chromosome.domain)

    # Apply age penalty (older chromosomes slightly penalized)
    age_penalty = min(chromosome.age * 0.01, 0.1)

    # Apply mutation penalty (too many mutations reduce fitness)
    mutation_penalty = min(chromosome.mutations * 0.005, 0.05)

    # Calculate overall fitness
    overall_fitness = avg_gene_fitness * domain_modifier - age_penalty - mutation_penalty
    overall_fitness = max(0.0, min(1.0, overall_fitness))

    %{chromosome | fitness: overall_fitness}
  end

  @doc """
  Adds a new gene to the chromosome.

  ## Parameters

    * `chromosome` - Chromosome to modify
    * `gene` - Gene to add

  ## Returns

    * Updated chromosome with new gene

  """
  @spec add_gene(t(), Gene.t()) :: t()
  def add_gene(%__MODULE__{genes: genes} = chromosome, %Gene{} = gene) do
    new_genes = genes ++ [gene]

    %{chromosome | genes: new_genes, length: length(new_genes)}
    |> calculate_fitness()
  end

  @doc """
  Removes a gene from the chromosome by index.

  ## Parameters

    * `chromosome` - Chromosome to modify
    * `gene_index` - Index of gene to remove

  ## Returns

    * Updated chromosome with gene removed

  """
  @spec remove_gene(t(), non_neg_integer()) :: t()
  def remove_gene(%__MODULE__{genes: genes} = chromosome, gene_index)
      when gene_index >= 0 and gene_index < length(genes) do
    new_genes = List.delete_at(genes, gene_index)

    %{chromosome | genes: new_genes, length: length(new_genes)}
    |> calculate_fitness()
  end

  def remove_gene(%__MODULE__{} = chromosome, _invalid_index) do
    chromosome
  end

  @doc """
  Applies a mutation to a specific gene in the chromosome.

  ## Parameters

    * `chromosome` - Chromosome to mutate
    * `gene_index` - Index of gene to mutate
    * `mutation_type` - Type of mutation to apply

  ## Returns

    * Mutated chromosome

  """
  @spec mutate_gene(t(), non_neg_integer(), atom()) :: t()
  def mutate_gene(
        %__MODULE__{genes: genes, mutations: mutations} = chromosome,
        gene_index,
        mutation_type
      )
      when gene_index >= 0 and gene_index < length(genes) do
    new_genes =
      List.update_at(genes, gene_index, fn gene ->
        Gene.mutate(gene, mutation_type)
      end)

    %{chromosome | genes: new_genes, mutations: mutations + 1}
    |> calculate_fitness()
  end

  def mutate_gene(%__MODULE__{} = chromosome, _invalid_index, _mutation_type) do
    chromosome
  end

  @doc """
  Creates offspring chromosomes through crossover with another chromosome.

  ## Parameters

    * `chromosome1` - First parent chromosome
    * `chromosome2` - Second parent chromosome
    * `crossover_type` - Type of crossover (:single_point, :multi_point, :uniform)

  ## Returns

    * Tuple of two offspring chromosomes

  """
  @spec crossover(t(), t(), atom()) :: {t(), t()}
  def crossover(%__MODULE__{} = chromo1, %__MODULE__{} = chromo2, crossover_type) do
    # Generate unique IDs for offspring
    offspring1_id = generate_offspring_id(chromo1.id, chromo2.id, 1)
    offspring2_id = generate_offspring_id(chromo1.id, chromo2.id, 2)

    # Perform gene crossover
    {child1_genes, child2_genes} =
      perform_gene_crossover(
        chromo1.genes,
        chromo2.genes,
        crossover_type
      )

    # Create offspring with parent lineage
    parent_ids = [chromo1.id, chromo2.id]

    offspring1 =
      new(offspring1_id, child1_genes,
        domain: determine_offspring_domain(chromo1.domain, chromo2.domain),
        parent_ids: parent_ids
      )

    offspring2 =
      new(offspring2_id, child2_genes,
        domain: determine_offspring_domain(chromo1.domain, chromo2.domain),
        parent_ids: parent_ids
      )

    {offspring1, offspring2}
  end

  @doc """
  Ages the chromosome by incrementing its age counter.

  ## Parameters

    * `chromosome` - Chromosome to age

  ## Returns

    * Chromosome with incremented age

  """
  @spec age(t()) :: t()
  def age(%__MODULE__{age: current_age} = chromosome) do
    %{chromosome | age: current_age + 1}
  end

  @doc """
  Records a mutation operation on the chromosome.
  """
  @spec record_mutation(t()) :: t()
  def record_mutation(%__MODULE__{mutations: mutations} = chromosome) do
    %{chromosome | mutations: mutations + 1}
  end

  @doc """
  Gets the genetic signature of the chromosome for diversity calculations.

  ## Parameters

    * `chromosome` - Chromosome to analyze

  ## Returns

    * Binary representing genetic signature

  """
  @spec get_genetic_signature(t()) :: binary()
  def get_genetic_signature(%__MODULE__{genes: genes, domain: domain}) do
    gene_signatures = Enum.map(genes, &Gene.get_genetic_signature/1)
    domain_str = if domain, do: Atom.to_string(domain), else: "none"

    signature_data = [domain_str | gene_signatures]

    Enum.join(signature_data, "|")
    |> :crypto.hash(:md5)
    |> Base.encode16()
  end

  # Private Functions

  @spec get_domain_fitness_modifier(atom() | nil) :: float()
  # Intelligence operations get bonus
  defp get_domain_fitness_modifier(:osint), do: 1.1
  # Storage efficiency bonus
  defp get_domain_fitness_modifier(:storage), do: 1.05
  # Standard fitness
  defp get_domain_fitness_modifier(:web), do: 1.0
  # Agent coordination gets highest bonus
  defp get_domain_fitness_modifier(:agents), do: 1.15
  # Unknown domain standard
  defp get_domain_fitness_modifier(_), do: 1.0

  @spec generate_offspring_id(String.t(), String.t(), pos_integer()) :: String.t()
  defp generate_offspring_id(parent1_id, parent2_id, offspring_number) do
    timestamp = System.system_time(:millisecond)
    hash_input = "#{parent1_id}-#{parent2_id}-#{offspring_number}-#{timestamp}"

    hash =
      :crypto.hash(:md5, hash_input)
      |> Base.encode16()
      |> String.slice(0, 8)

    "chromo-#{hash}"
  end

  @spec perform_gene_crossover(list(Gene.t()), list(Gene.t()), atom()) ::
          {list(Gene.t()), list(Gene.t())}
  defp perform_gene_crossover(genes1, genes2, :single_point) do
    # Simple single-point crossover
    min_length = min(length(genes1), length(genes2))
    crossover_point = div(min_length, 2)

    child1_genes = Enum.take(genes1, crossover_point) ++ Enum.drop(genes2, crossover_point)
    child2_genes = Enum.take(genes2, crossover_point) ++ Enum.drop(genes1, crossover_point)

    {child1_genes, child2_genes}
  end

  defp perform_gene_crossover(genes1, genes2, :multi_point) do
    # Multi-point crossover with 2 points
    min_length = min(length(genes1), length(genes2))

    if min_length < 3 do
      perform_gene_crossover(genes1, genes2, :single_point)
    else
      point1 = div(min_length, 3)
      point2 = div(min_length * 2, 3)

      # Alternate segments
      segment1_1 = Enum.slice(genes1, 0, point1)
      segment1_2 = Enum.slice(genes2, point1, point2 - point1)
      segment1_3 = Enum.slice(genes1, point2, min_length - point2)

      segment2_1 = Enum.slice(genes2, 0, point1)
      segment2_2 = Enum.slice(genes1, point1, point2 - point1)
      segment2_3 = Enum.slice(genes2, point2, min_length - point2)

      child1_genes = segment1_1 ++ segment1_2 ++ segment1_3
      child2_genes = segment2_1 ++ segment2_2 ++ segment2_3

      {child1_genes, child2_genes}
    end
  end

  defp perform_gene_crossover(genes1, genes2, :uniform) do
    # Uniform crossover: randomly select from each parent
    min_length = min(length(genes1), length(genes2))

    {child1_genes, child2_genes} =
      Enum.zip(
        Enum.take(genes1, min_length),
        Enum.take(genes2, min_length)
      )
      |> Enum.map(fn {g1, g2} ->
        if :rand.uniform() < 0.5 do
          {g1, g2}
        else
          {g2, g1}
        end
      end)
      |> Enum.unzip()

    {child1_genes, child2_genes}
  end

  @spec determine_offspring_domain(atom() | nil, atom() | nil) :: atom() | nil
  defp determine_offspring_domain(domain1, domain2) when domain1 == domain2, do: domain1

  defp determine_offspring_domain(domain1, domain2) when is_atom(domain1) and is_atom(domain2) do
    # If domains differ, randomly select one
    if :rand.uniform() < 0.5, do: domain1, else: domain2
  end

  defp determine_offspring_domain(domain1, nil), do: domain1
  defp determine_offspring_domain(nil, domain2), do: domain2
  # Note: (nil, nil) case is handled by line above returning nil
end
