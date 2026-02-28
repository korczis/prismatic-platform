defmodule Prismatic.LLM.RouterV2.Crossover do
  @moduledoc """
  Crossover operations for combining best-performing router configurations.

  ## Crossover Strategies

  1. **Domain Crossover** - Preserves parameter domain boundaries
     - Crossover points occur between domains, not within
     - Preserves correlated parameters within domains
     - Best for production use

  2. **Uniform Crossover** - Per-gene probability
     - Each gene independently selected from either parent
     - Maximum genetic diversity
     - Good for early exploration

  3. **Single-Point Crossover** - Classic genetic crossover
     - One crossover point, all genes before from parent1, after from parent2
     - Simple but effective

  ## Cross-Instance Crossover

  The module supports distributed genetic exchange via the mycelial network:
  - Tournament selection from network instances
  - Cross-instance breeding for genetic diversity
  - Best-genome propagation

  ## Usage

      # Domain crossover (recommended for production)
      {offspring1, offspring2} = Crossover.domain_crossover(parent1, parent2)

      # Uniform crossover
      {offspring1, offspring2} = Crossover.uniform_crossover(parent1, parent2, 0.5)

      # Cross-instance crossover
      {:ok, offspring} = Crossover.cross_instance_crossover(local_best, "remote_instance_123")
  """

  alias Prismatic.LLM.RouterV2.Genome
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  require Logger

  @doc """
  Domain crossover: preserves parameter domain boundaries.

  Crossover points occur between domains, not within. This preserves
  correlated parameters (e.g., cooldown_min and cooldown_max stay together).

  ## Domain Order
  1. Hysteresis
  2. Backoff
  3. Circuit Breaker
  4. Evolution

  ## Parameters
  - `parent1` - First parent genome
  - `parent2` - Second parent genome

  ## Returns
  - `{offspring1, offspring2}` - Two offspring genomes
  """
  @spec domain_crossover(Genome.t(), Genome.t()) :: {Genome.t(), Genome.t()}
  def domain_crossover(%Genome{} = parent1, %Genome{} = parent2) do
    domains = [:hysteresis, :backoff, :circuit_breaker, :evolution]

    # Select random domain boundary (1, 2, or 3)
    crossover_point = :rand.uniform(3)

    {domain_set1, domain_set2} = Enum.split(domains, crossover_point)

    # Create offspring by swapping domain groups
    offspring1_genes = merge_domains(parent1.genes, parent2.genes, domain_set1, domain_set2)
    offspring2_genes = merge_domains(parent2.genes, parent1.genes, domain_set1, domain_set2)

    offspring1 = %Genome{
      genes: offspring1_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent1, parent2),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    offspring2 = %Genome{
      genes: offspring2_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent2, parent1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Validate and repair constraints
    {Genome.repair_constraints(offspring1), Genome.repair_constraints(offspring2)}
  end

  @doc """
  Uniform crossover: per-gene probability selection.

  Each gene is independently inherited from either parent with the
  specified probability. Provides maximum genetic diversity.

  ## Parameters
  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `probability` - Probability of selecting gene from parent1 (default: 0.5)

  ## Returns
  - `{offspring1, offspring2}` - Two offspring genomes
  """
  @spec uniform_crossover(Genome.t(), Genome.t(), float()) :: {Genome.t(), Genome.t()}
  def uniform_crossover(%Genome{} = parent1, %Genome{} = parent2, probability \\ 0.5) do
    gene_names = Map.keys(parent1.genes)

    {genes1, genes2} =
      Enum.reduce(gene_names, {%{}, %{}}, fn name, {acc1, acc2} ->
        if :rand.uniform() < probability do
          # Keep original parent assignment
          {Map.put(acc1, name, parent1.genes[name]), Map.put(acc2, name, parent2.genes[name])}
        else
          # Swap parents
          {Map.put(acc1, name, parent2.genes[name]), Map.put(acc2, name, parent1.genes[name])}
        end
      end)

    offspring1 = %Genome{
      genes: genes1,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent1, parent2),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    offspring2 = %Genome{
      genes: genes2,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent2, parent1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {Genome.repair_constraints(offspring1), Genome.repair_constraints(offspring2)}
  end

  @doc """
  Single-point crossover: classic genetic algorithm approach.

  Selects a random crossover point, genes before the point come from
  parent1, genes after from parent2.

  ## Parameters
  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `point` - Optional specific crossover point (gene index)

  ## Returns
  - `{offspring1, offspring2}` - Two offspring genomes
  """
  @spec single_point_crossover(Genome.t(), Genome.t(), non_neg_integer() | nil) ::
          {Genome.t(), Genome.t()}
  def single_point_crossover(%Genome{} = parent1, %Genome{} = parent2, point \\ nil) do
    gene_list1 = Enum.to_list(parent1.genes)
    gene_list2 = Enum.to_list(parent2.genes)

    len = length(gene_list1)

    crossover_point =
      if point && point > 0 && point < len do
        point
      else
        if len > 1, do: :rand.uniform(len - 1), else: 0
      end

    {head1, tail1} = Enum.split(gene_list1, crossover_point)
    {head2, tail2} = Enum.split(gene_list2, crossover_point)

    offspring1_genes = Enum.into(head1 ++ tail2, %{})
    offspring2_genes = Enum.into(head2 ++ tail1, %{})

    offspring1 = %Genome{
      genes: offspring1_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent1, parent2),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    offspring2 = %Genome{
      genes: offspring2_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent2, parent1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {Genome.repair_constraints(offspring1), Genome.repair_constraints(offspring2)}
  end

  @doc """
  Cross-instance crossover via mycelial network.

  Retrieves best genome from another instance and crosses with local best.
  Enables distributed genetic exchange for population diversity.

  ## Parameters
  - `local_best` - Local best genome
  - `remote_instance_id` - Instance ID to retrieve genome from

  ## Returns
  - `{:ok, offspring}` - Single offspring from domain crossover
  - `{:error, reason}` - Failed to retrieve remote genome
  """
  @spec cross_instance_crossover(Genome.t(), String.t()) :: {:ok, Genome.t()} | {:error, term()}
  def cross_instance_crossover(%Genome{} = local_best, remote_instance_id) do
    case MCPClient.retrieve("router:genetic:genome:#{remote_instance_id}") do
      {:ok, remote_genome_data} ->
        remote_genome = decode_genome(remote_genome_data)

        # Perform domain crossover
        {offspring1, _offspring2} = domain_crossover(local_best, remote_genome)

        Logger.debug(
          "[Crossover] Cross-instance breeding: local (gen #{local_best.generation}) x " <>
            "remote #{remote_instance_id} (gen #{remote_genome.generation})"
        )

        {:ok, offspring1}

      {:error, reason} ->
        Logger.warning("[Crossover] Failed to retrieve remote genome: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Request genomes from top N instances for tournament selection.

  Retrieves the N best-performing genomes from the network for
  selection and crossover operations.

  ## Parameters
  - `n` - Number of top instances to retrieve

  ## Returns
  - `{:ok, [genome]}` - List of top genomes
  - `{:error, reason}` - Failed to retrieve
  """
  @spec request_tournament_genomes(non_neg_integer()) :: {:ok, [Genome.t()]} | {:error, term()}
  def request_tournament_genomes(n) do
    case MCPClient.retrieve("router:genetic:top_instances") do
      {:ok, %{"instances" => instances}} ->
        top_n =
          instances
          |> Enum.sort_by(& &1["fitness"], :desc)
          |> Enum.take(n)

        genomes =
          top_n
          |> Enum.map(fn %{"instance_id" => id} ->
            case MCPClient.retrieve("router:genetic:genome:#{id}") do
              {:ok, data} -> decode_genome(data)
              _ -> nil
            end
          end)
          |> Enum.filter(& &1)

        {:ok, genomes}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Select best parents from a population using tournament selection.

  ## Parameters
  - `population` - List of genomes
  - `tournament_size` - Number of genomes to compare in each tournament (default: 4)

  ## Returns
  - `{parent1, parent2}` - Two selected parent genomes
  """
  @spec tournament_select([Genome.t()], non_neg_integer()) :: {Genome.t(), Genome.t()}
  def tournament_select(population, tournament_size \\ 4) do
    if Enum.count(population) < 2 do
      raise ArgumentError, "Population must have at least 2 members"
    end

    parent1 = run_tournament(population, tournament_size)
    parent2 = run_tournament(population -- [parent1], tournament_size)

    {parent1, parent2}
  end

  @doc """
  Decode genome data from blackboard storage.

  Converts JSON-like map structure back to Genome struct.
  """
  @spec decode_genome(map()) :: Genome.t()
  def decode_genome(data) when is_map(data) do
    %Genome{
      genes: decode_genes(data["genes"]),
      generation: data["generation"] || 0,
      fitness: data["fitness"] || 0.0,
      lineage_id: data["lineage_id"],
      created_at: parse_datetime(data["created_at"])
    }
  end

  @doc """
  Encode genome for blackboard storage.

  Converts Genome struct to JSON-serializable map.
  """
  @spec encode_genome(Genome.t()) :: map()
  def encode_genome(%Genome{} = genome) do
    %{
      "genes" => encode_genes(genome.genes),
      "generation" => genome.generation,
      "fitness" => genome.fitness,
      "lineage_id" => genome.lineage_id,
      "created_at" => DateTime.to_iso8601(genome.created_at)
    }
  end

  # Private helpers

  defp merge_domains(primary, secondary, primary_domains, secondary_domains) do
    primary_genes =
      primary
      |> Enum.filter(fn {_name, gene} -> gene.domain in primary_domains end)
      |> Enum.into(%{})

    secondary_genes =
      secondary
      |> Enum.filter(fn {_name, gene} -> gene.domain in secondary_domains end)
      |> Enum.into(%{})

    Map.merge(primary_genes, secondary_genes)
  end

  defp generate_lineage_id(parent1, parent2) do
    p1_id = parent1.lineage_id || "root"
    p2_id = parent2.lineage_id || "root"

    # Truncate parent IDs to prevent lineage explosion
    p1_short = String.slice(p1_id, -8..-1) || p1_id
    p2_short = String.slice(p2_id, -8..-1) || p2_id

    "#{p1_short}_x_#{p2_short}_#{:rand.uniform(10000)}"
  end

  defp decode_genes(genes_data) when is_map(genes_data) do
    genes_data
    |> Enum.map(fn {name, gene_data} ->
      atom_name = safe_to_atom(name)

      {atom_name,
       %{
         value: gene_data["value"],
         bounds: {gene_data["bounds"]["min"], gene_data["bounds"]["max"]},
         mutation_rate: gene_data["mutation_rate"],
         type: safe_to_atom(gene_data["type"]),
         domain: safe_to_atom(gene_data["domain"])
       }}
    end)
    |> Enum.into(%{})
  end

  defp decode_genes(_), do: %{}

  defp encode_genes(genes) do
    genes
    |> Enum.map(fn {name, gene} ->
      {Atom.to_string(name),
       %{
         "value" => gene.value,
         "bounds" => %{"min" => elem(gene.bounds, 0), "max" => elem(gene.bounds, 1)},
         "mutation_rate" => gene.mutation_rate,
         "type" => Atom.to_string(gene.type),
         "domain" => Atom.to_string(gene.domain)
       }}
    end)
    |> Enum.into(%{})
  end

  defp parse_datetime(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp safe_to_atom(str) when is_binary(str) do
    # Only convert known atoms to prevent atom table exhaustion
    try do
      String.to_existing_atom(str)
    rescue
      ArgumentError ->
        # Return the string instead of creating new atom to prevent atom table exhaustion
        str
    end
  end

  defp safe_to_atom(atom) when is_atom(atom), do: atom

  defp run_tournament(population, tournament_size) do
    population
    |> Enum.take_random(min(tournament_size, length(population)))
    |> Enum.max_by(& &1.fitness)
  end
end
