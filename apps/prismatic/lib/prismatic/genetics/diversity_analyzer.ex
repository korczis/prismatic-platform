defmodule Prismatic.Genetics.DiversityAnalyzer do
  @moduledoc """
  Analyzes genetic diversity within populations.

  The DiversityAnalyzer measures how varied the genetic material
  is within a population, which is crucial for maintaining
  exploration capability during evolution.

  ## Diversity Metrics

    * Genotypic diversity - Variety in genetic sequences
    * Phenotypic diversity - Variety in expressed traits
    * Fitness diversity - Distribution of fitness values
    * Lineage diversity - Variety in ancestral origins

  """

  alias Prismatic.Genetics.{Individual, Population}

  @doc """
  Calculates comprehensive diversity metrics for a population.

  ## Parameters

    * `population` - Population to analyze

  ## Returns

    * Map with diversity metrics

  """
  @spec analyze(Population.t()) :: {:ok, map()} | {:error, term()}
  def analyze(%Population{individuals: individuals}) when length(individuals) == 0 do
    {:ok,
     %{
       genotypic_diversity: 0.0,
       phenotypic_diversity: 0.0,
       fitness_diversity: 0.0,
       lineage_diversity: 0.0,
       overall_diversity: 0.0
     }}
  end

  def analyze(%Population{individuals: individuals}) do
    metrics = %{
      genotypic_diversity: calculate_genotypic_diversity(individuals),
      phenotypic_diversity: calculate_phenotypic_diversity(individuals),
      fitness_diversity: calculate_fitness_diversity(individuals),
      lineage_diversity: calculate_lineage_diversity(individuals)
    }

    overall =
      (metrics.genotypic_diversity * 0.4 +
         metrics.phenotypic_diversity * 0.25 +
         metrics.fitness_diversity * 0.2 +
         metrics.lineage_diversity * 0.15)
      |> Float.round(4)

    {:ok, Map.put(metrics, :overall_diversity, overall)}
  end

  @doc """
  Calculates Shannon diversity index for fitness values.

  ## Parameters

    * `population` - Population to analyze

  """
  @spec shannon_index(Population.t()) :: float()
  def shannon_index(%Population{individuals: individuals}) when length(individuals) == 0, do: 0.0

  def shannon_index(%Population{individuals: individuals}) do
    fitness_values = Enum.map(individuals, & &1.fitness)
    total = length(fitness_values)

    fitness_values
    |> Enum.frequencies()
    |> Map.values()
    |> Enum.map(fn count ->
      p = count / total
      if p > 0, do: -p * :math.log2(p), else: 0.0
    end)
    |> Enum.sum()
    |> normalize_entropy(total)
  end

  @doc """
  Identifies genetic clusters within the population.

  ## Parameters

    * `population` - Population to analyze
    * `num_clusters` - Number of clusters to identify (default: 3)

  """
  @spec identify_clusters(Population.t(), pos_integer()) :: {:ok, list(list(Individual.t()))}
  def identify_clusters(%Population{individuals: individuals}, num_clusters \\ 3) do
    # Simple clustering based on fitness ranges
    sorted = Enum.sort_by(individuals, & &1.fitness)
    chunk_size = max(div(length(sorted), num_clusters), 1)

    clusters = Enum.chunk_every(sorted, chunk_size)
    {:ok, clusters}
  end

  # Private functions

  defp calculate_genotypic_diversity(individuals) do
    # Based on unique chromosome patterns
    unique_patterns =
      individuals
      |> Enum.map(&chromosome_signature/1)
      |> Enum.uniq()
      |> length()

    unique_patterns / length(individuals)
  end

  defp chromosome_signature(%Individual{chromosomes: chromosomes}) do
    chromosomes
    |> Enum.map(fn c -> {length(c.genes), c.mutations} end)
    |> :erlang.phash2()
  end

  defp calculate_phenotypic_diversity(individuals) do
    # Based on trait variation
    all_traits =
      individuals
      |> Enum.flat_map(fn ind -> Map.keys(ind.traits) end)
      |> Enum.uniq()

    if length(all_traits) == 0 do
      0.5
    else
      trait_variances =
        Enum.map(all_traits, fn trait ->
          values =
            individuals
            |> Enum.map(fn ind -> Map.get(ind.traits, trait, 0) end)
            |> Enum.filter(&is_number/1)

          calculate_variance(values)
        end)

      (Enum.sum(trait_variances) / length(trait_variances))
      |> min(1.0)
    end
  end

  defp calculate_fitness_diversity(individuals) do
    fitness_values = Enum.map(individuals, & &1.fitness)
    variance = calculate_variance(fitness_values)

    # Normalize variance to 0-1 (assuming fitness is 0-1)
    min(variance * 4, 1.0)
  end

  defp calculate_lineage_diversity(individuals) do
    unique_parents =
      individuals
      |> Enum.flat_map(& &1.parent_ids)
      |> Enum.uniq()
      |> length()

    # Normalize by population size
    min(unique_parents / length(individuals), 1.0)
  end

  defp calculate_variance([]), do: 0.0
  defp calculate_variance([_]), do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    values
    |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  defp normalize_entropy(_entropy, population_size) when population_size <= 1, do: 0.0

  defp normalize_entropy(entropy, population_size) do
    max_entropy = :math.log2(population_size)
    if max_entropy > 0, do: entropy / max_entropy, else: 0.0
  end
end
