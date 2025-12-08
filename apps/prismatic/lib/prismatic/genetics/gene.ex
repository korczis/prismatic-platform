defmodule Prismatic.Genetics.Gene do
  @moduledoc """
  Represents a single gene containing genetic sequence information.

  A Gene is the fundamental unit of heredity in the genetic algorithm,
  containing a sequence of values that encode a specific trait or behavior.

  ## Structure

      %Gene{
        id: "gene-1-789012",
        sequence: [1, 0.5, :a, "pattern-42"],
        fitness: 0.82,
        domain: :osint,
        generation: 3,
        lineage: ["gene-parent-1", "gene-parent-2"]
      }

  ## Domains

  Genes are associated with specific platform domains:
  - `:osint` - Intelligence gathering patterns
  - `:storage` - Data storage strategies
  - `:web` - UI/UX patterns
  - `:agents` - Agent behavior patterns
  - `:platform` - System-wide optimization

  """

  @valid_domains ~w(osint nabla catch societies storage web agents platform all)a

  @enforce_keys [:id]
  defstruct [
    :id,
    sequence: [],
    fitness: 0.0,
    domain: :platform,
    generation: 0,
    lineage: [],
    expression_level: 1.0,
    is_dominant: true,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          sequence: list(term()),
          fitness: float(),
          domain: atom(),
          generation: non_neg_integer(),
          lineage: list(String.t()),
          expression_level: float(),
          is_dominant: boolean(),
          metadata: map()
        }

  @doc """
  Creates a new gene with the given id.

  ## Parameters

    * `id` - Unique identifier for the gene
    * `opts` - Optional parameters

  ## Options

    * `:sequence` - Genetic sequence (default: [])
    * `:fitness` - Initial fitness value (default: 0.0)
    * `:domain` - Platform domain (default: :platform)

  """
  @spec new(String.t(), keyword()) :: t()
  def new(id, opts \\ []) do
    domain = Keyword.get(opts, :domain, :platform)
    validated_domain = if domain in @valid_domains, do: domain, else: :platform

    %__MODULE__{
      id: id,
      sequence: Keyword.get(opts, :sequence, []),
      fitness: Keyword.get(opts, :fitness, 0.0),
      domain: validated_domain,
      generation: Keyword.get(opts, :generation, 0),
      lineage: Keyword.get(opts, :lineage, []),
      expression_level: Keyword.get(opts, :expression_level, 1.0),
      is_dominant: Keyword.get(opts, :is_dominant, true),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Mutates a single element in the sequence at the given index.
  """
  @spec mutate_at(t(), non_neg_integer(), term()) :: t()
  def mutate_at(%__MODULE__{sequence: sequence} = gene, index, new_value)
      when index >= 0 and index < length(sequence) do
    new_sequence = List.replace_at(sequence, index, new_value)
    %{gene | sequence: new_sequence}
  end

  def mutate_at(gene, _index, _new_value), do: gene

  @doc """
  Updates the fitness value of a gene.
  """
  @spec update_fitness(t(), float()) :: t()
  def update_fitness(%__MODULE__{} = gene, fitness) when is_float(fitness) do
    %{gene | fitness: fitness}
  end

  @doc """
  Applies a mutation to the gene.

  ## Parameters

    * `gene` - Gene to mutate
    * `mutation_type` - Type of mutation to apply

  ## Returns

    * Mutated gene

  """
  @spec mutate(t(), atom()) :: t()
  def mutate(%__MODULE__{} = gene, :point) do
    if length(gene.sequence) > 0 do
      index = :rand.uniform(length(gene.sequence)) - 1
      new_value = generate_random_value_for_domain(gene.domain)
      mutate_at(gene, index, new_value)
    else
      gene
    end
  end

  def mutate(%__MODULE__{} = gene, :insertion) do
    new_value = generate_random_value_for_domain(gene.domain)
    insertion_point = :rand.uniform(length(gene.sequence) + 1) - 1
    new_sequence = List.insert_at(gene.sequence, insertion_point, new_value)
    %{gene | sequence: new_sequence}
  end

  def mutate(%__MODULE__{} = gene, :deletion) do
    if length(gene.sequence) > 1 do
      index = :rand.uniform(length(gene.sequence)) - 1
      new_sequence = List.delete_at(gene.sequence, index)
      %{gene | sequence: new_sequence}
    else
      gene
    end
  end

  def mutate(%__MODULE__{} = gene, :inversion) do
    if length(gene.sequence) > 1 do
      # Reverse fitness value as simple inversion
      %{gene | fitness: 1.0 - gene.fitness}
    else
      gene
    end
  end

  def mutate(%__MODULE__{} = gene, _mutation_type) do
    # Default to point mutation for unknown types
    mutate(gene, :point)
  end

  @doc """
  Gets the genetic signature of the gene for diversity calculations.

  ## Parameters

    * `gene` - Gene to analyze

  ## Returns

    * Binary representing genetic signature

  """
  @spec get_genetic_signature(t()) :: binary()
  def get_genetic_signature(%__MODULE__{} = gene) do
    domain_str = Atom.to_string(gene.domain)
    sequence_str = gene.sequence |> Enum.map(&inspect/1) |> Enum.join(",")
    fitness_str = Float.to_string(gene.fitness)

    signature_data = "#{domain_str}:#{sequence_str}:#{fitness_str}"

    :crypto.hash(:md5, signature_data)
    |> Base.encode16()
    # Use shorter signature for genes
    |> String.slice(0, 16)
  end

  @doc """
  Returns the valid domains for genes.
  """
  @spec valid_domains() :: list(atom())
  def valid_domains, do: @valid_domains

  # Private Functions

  @spec generate_random_value_for_domain(atom()) :: term()
  defp generate_random_value_for_domain(:osint) do
    values = [
      :query_optimization,
      :source_correlation,
      :threat_assessment,
      :data_fusion,
      :pattern_recognition,
      :anomaly_detection
    ]

    Enum.random(values)
  end

  defp generate_random_value_for_domain(:storage) do
    values = [
      :caching_strategy,
      :indexing_method,
      :query_optimization,
      :data_partitioning,
      :consistency_model,
      :replication_strategy
    ]

    Enum.random(values)
  end

  defp generate_random_value_for_domain(:web) do
    values = [
      :component_pattern,
      :state_management,
      :user_interaction,
      :rendering_optimization,
      :event_handling,
      :responsive_design
    ]

    Enum.random(values)
  end

  defp generate_random_value_for_domain(:agents) do
    values = [
      :coordination_protocol,
      :message_passing,
      :task_delegation,
      :load_balancing,
      :behavior_adaptation,
      :failure_recovery
    ]

    Enum.random(values)
  end

  defp generate_random_value_for_domain(_) do
    # Default values for other domains
    values = [:optimization, :pattern, :strategy, :algorithm, :heuristic, :rule]
    Enum.random(values)
  end
end
