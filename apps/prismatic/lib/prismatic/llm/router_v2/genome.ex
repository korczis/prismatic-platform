defmodule Prismatic.LLM.RouterV2.Genome do
  @moduledoc """
  Genetic encoding of RouterV2 configuration parameters.

  The Genome represents a complete RouterV2 configuration as a collection of genes,
  enabling genetic operations (mutation, crossover, selection) for parameter optimization.

  ## Gene Structure

  Each gene encodes a single parameter with:
  - `value` - Current parameter value
  - `bounds` - `{min, max}` valid range
  - `mutation_rate` - Per-gene mutation probability
  - `type` - `:float | :integer | :boolean`
  - `domain` - Functional domain (`:hysteresis | :backoff | :circuit_breaker | :evolution`)

  ## Parameter Domains

  1. **Hysteresis Domain** - Controls hand-off prevention
     - `threshold` - Score improvement threshold
     - `cooldown_min/max` - Cooldown timing
     - `sticky_lease_cycles` - Minimum lease duration

  2. **Backoff Domain** - Controls exponential backoff
     - `max_backoff` - Maximum backoff duration
     - `backoff_multiplier` - Exponential factor

  3. **Circuit Breaker Domain** - Controls failure isolation
     - `circuit_breaker_threshold` - Failure count to open
     - `circuit_breaker_reset_timeout` - Recovery timeout

  4. **Evolution Domain** - Meta-parameters for genetic optimization
     - `mutation_rate` - Global mutation probability
     - `crossover_rate` - Crossover probability
     - `evolution_interval_ms` - Evolution cycle timing

  ## Usage

      # Create default genome
      genome = Genome.default()

      # Create from RouterV2 config
      genome = Genome.from_config(router_config)

      # Convert back to config
      config = Genome.to_config(genome)

      # Access specific gene
      threshold = Genome.get_gene(genome, :threshold)
  """

  alias __MODULE__

  @type gene :: %{
          value: number() | boolean(),
          bounds: {number(), number()},
          mutation_rate: float(),
          type: :float | :integer | :boolean,
          domain: :hysteresis | :backoff | :circuit_breaker | :evolution
        }

  @type t :: %__MODULE__{
          genes: %{atom() => gene()},
          generation: non_neg_integer(),
          fitness: float(),
          lineage_id: String.t() | nil,
          created_at: DateTime.t()
        }

  @enforce_keys [:genes, :generation]
  defstruct [
    :genes,
    :generation,
    fitness: 0.0,
    lineage_id: nil,
    created_at: nil
  ]

  # Default parameter definitions with bounds
  @gene_definitions %{
    # Hysteresis Domain
    threshold: %{
      default: 0.10,
      bounds: {0.03, 0.25},
      mutation_rate: 0.15,
      type: :float,
      domain: :hysteresis
    },
    cooldown_min: %{
      default: 300,
      bounds: {100, 1000},
      mutation_rate: 0.12,
      type: :integer,
      domain: :hysteresis
    },
    cooldown_max: %{
      default: 800,
      bounds: {500, 2000},
      mutation_rate: 0.12,
      type: :integer,
      domain: :hysteresis
    },
    sticky_lease_cycles: %{
      default: 1,
      bounds: {1, 5},
      mutation_rate: 0.08,
      type: :integer,
      domain: :hysteresis
    },

    # Backoff Domain
    max_backoff: %{
      default: 5000,
      bounds: {2000, 15_000},
      mutation_rate: 0.10,
      type: :integer,
      domain: :backoff
    },
    backoff_multiplier: %{
      default: 2.0,
      bounds: {1.2, 4.0},
      mutation_rate: 0.10,
      type: :float,
      domain: :backoff
    },

    # Circuit Breaker Domain
    circuit_breaker_threshold: %{
      default: 5,
      bounds: {2, 15},
      mutation_rate: 0.05,
      type: :integer,
      domain: :circuit_breaker
    },
    circuit_breaker_reset_timeout: %{
      default: 30_000,
      bounds: {10_000, 120_000},
      mutation_rate: 0.05,
      type: :integer,
      domain: :circuit_breaker
    },

    # Evolution Domain (meta-parameters)
    mutation_rate: %{
      default: 0.15,
      bounds: {0.05, 0.40},
      mutation_rate: 0.20,
      type: :float,
      domain: :evolution
    },
    crossover_rate: %{
      default: 0.30,
      bounds: {0.10, 0.60},
      mutation_rate: 0.15,
      type: :float,
      domain: :evolution
    },
    evolution_interval_ms: %{
      default: 300_000,
      bounds: {60_000, 900_000},
      mutation_rate: 0.08,
      type: :integer,
      domain: :evolution
    }
  }

  @doc """
  Creates a genome with default parameter values.

  ## Examples

      iex> genome = Genome.default()
      iex> genome.genes.threshold.value
      0.10
  """
  @spec default() :: t()
  def default do
    genes =
      @gene_definitions
      |> Enum.map(fn {name, def} ->
        {name,
         %{
           value: def.default,
           bounds: def.bounds,
           mutation_rate: def.mutation_rate,
           type: def.type,
           domain: def.domain
         }}
      end)
      |> Enum.into(%{})

    %Genome{
      genes: genes,
      generation: 0,
      fitness: 0.0,
      lineage_id: generate_lineage_id(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Creates a genome from RouterV2 config map.

  ## Parameters
  - `config` - RouterV2 configuration map

  ## Examples

      config = %{threshold: 0.12, cooldown_min: 400, ...}
      genome = Genome.from_config(config)
  """
  @spec from_config(map()) :: t()
  def from_config(config) when is_map(config) do
    genes =
      @gene_definitions
      |> Enum.map(fn {name, def} ->
        value = Map.get(config, name, def.default)
        clamped_value = clamp_to_bounds(value, def.bounds, def.type)

        {name,
         %{
           value: clamped_value,
           bounds: def.bounds,
           mutation_rate: def.mutation_rate,
           type: def.type,
           domain: def.domain
         }}
      end)
      |> Enum.into(%{})

    %Genome{
      genes: genes,
      generation: 0,
      fitness: 0.0,
      lineage_id: generate_lineage_id(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Converts genome back to RouterV2 config map.

  ## Examples

      config = Genome.to_config(genome)
      # => %{threshold: 0.12, cooldown_min: 400, ...}
  """
  @spec to_config(t()) :: map()
  def to_config(%Genome{genes: genes}) do
    genes
    |> Enum.map(fn {name, gene} -> {name, gene.value} end)
    |> Enum.into(%{})
  end

  @doc """
  Gets a specific gene from the genome.

  ## Examples

      gene = Genome.get_gene(genome, :threshold)
      gene.value
      # => 0.12
  """
  @spec get_gene(t(), atom()) :: gene() | nil
  def get_gene(%Genome{genes: genes}, gene_name) do
    Map.get(genes, gene_name)
  end

  @doc """
  Sets a gene value with bounds validation.

  ## Examples

      {:ok, updated} = Genome.set_gene_value(genome, :threshold, 0.15)
      {:error, :out_of_bounds} = Genome.set_gene_value(genome, :threshold, 0.50)
  """
  @spec set_gene_value(t(), atom(), number()) ::
          {:ok, t()} | {:error, :out_of_bounds | :unknown_gene}
  def set_gene_value(%Genome{genes: genes} = genome, gene_name, value) do
    case Map.get(genes, gene_name) do
      nil ->
        {:error, :unknown_gene}

      gene ->
        {min_val, max_val} = gene.bounds

        if value >= min_val and value <= max_val do
          updated_gene = %{gene | value: cast_to_type(value, gene.type)}
          updated_genes = Map.put(genes, gene_name, updated_gene)
          {:ok, %{genome | genes: updated_genes}}
        else
          {:error, :out_of_bounds}
        end
    end
  end

  @doc """
  Gets all genes for a specific domain.

  ## Examples

      hysteresis_genes = Genome.genes_for_domain(genome, :hysteresis)
      # => %{threshold: %{...}, cooldown_min: %{...}, ...}
  """
  @spec genes_for_domain(t(), atom()) :: %{atom() => gene()}
  def genes_for_domain(%Genome{genes: genes}, domain) do
    genes
    |> Enum.filter(fn {_name, gene} -> gene.domain == domain end)
    |> Enum.into(%{})
  end

  @doc """
  Validates genome constraints (e.g., cooldown_min < cooldown_max).

  ## Returns
  - `:ok` - All constraints satisfied
  - `{:error, violations}` - List of violated constraint names
  """
  @spec validate_constraints(t()) :: :ok | {:error, [atom()]}
  def validate_constraints(%Genome{genes: genes}) do
    violations = []

    # Constraint: cooldown_min < cooldown_max
    violations =
      if genes.cooldown_min.value >= genes.cooldown_max.value do
        [:cooldown_ordering | violations]
      else
        violations
      end

    # Constraint: max_backoff > cooldown_max
    violations =
      if genes.max_backoff.value <= genes.cooldown_max.value do
        [:backoff_progression | violations]
      else
        violations
      end

    # Constraint: reasonable circuit breaker values
    violations =
      if genes.circuit_breaker_threshold.value < 2 do
        [:circuit_breaker_threshold | violations]
      else
        violations
      end

    if Enum.empty?(violations) do
      :ok
    else
      {:error, violations}
    end
  end

  @doc """
  Repairs constraint violations by adjusting values.

  ## Examples

      repaired = Genome.repair_constraints(genome)
  """
  @spec repair_constraints(t()) :: t()
  def repair_constraints(%Genome{genes: genes} = genome) do
    repaired_genes = genes

    # Repair cooldown ordering
    repaired_genes =
      if repaired_genes.cooldown_min.value >= repaired_genes.cooldown_max.value do
        mid = (repaired_genes.cooldown_min.value + repaired_genes.cooldown_max.value) / 2

        repaired_genes
        |> put_in([:cooldown_min, :value], round(mid - 100))
        |> put_in([:cooldown_max, :value], round(mid + 100))
      else
        repaired_genes
      end

    # Repair backoff progression
    repaired_genes =
      if repaired_genes.max_backoff.value <= repaired_genes.cooldown_max.value do
        new_backoff = repaired_genes.cooldown_max.value + 1000
        put_in(repaired_genes, [:max_backoff, :value], new_backoff)
      else
        repaired_genes
      end

    %{genome | genes: repaired_genes}
  end

  @doc """
  Creates a copy of the genome with incremented generation.
  """
  @spec next_generation(t()) :: t()
  def next_generation(%Genome{} = genome) do
    %{
      genome
      | generation: genome.generation + 1,
        fitness: 0.0,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Returns the gene definition for all parameters.
  """
  @spec gene_definitions() :: map()
  def gene_definitions, do: @gene_definitions

  @doc """
  Calculates genomic distance between two genomes.

  Distance is normalized Euclidean distance across all parameter values.
  """
  @spec distance(t(), t()) :: float()
  def distance(%Genome{genes: genes1}, %Genome{genes: genes2}) do
    sum_squared =
      Enum.reduce(genes1, 0.0, fn {name, gene1}, acc ->
        gene2 = genes2[name]

        if gene2 do
          # Normalize by range
          {min_val, max_val} = gene1.bounds
          range = max_val - min_val

          if range > 0 do
            diff = (gene1.value - gene2.value) / range
            acc + diff * diff
          else
            acc
          end
        else
          acc
        end
      end)

    :math.sqrt(sum_squared / map_size(genes1))
  end

  # Private helpers

  defp clamp_to_bounds(value, {min_val, max_val}, type) do
    value
    |> max(min_val)
    |> min(max_val)
    |> cast_to_type(type)
  end

  defp cast_to_type(value, :integer), do: round(value)
  defp cast_to_type(value, :float), do: value * 1.0
  defp cast_to_type(value, :boolean), do: !!value
  defp cast_to_type(value, _), do: value

  defp generate_lineage_id do
    "gen_#{System.system_time(:millisecond)}_#{:rand.uniform(10000)}"
  end
end
