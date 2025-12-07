defmodule Prismatic.Genetics.Population do
  @moduledoc """
  Represents a genetic population in the Mendelian genetic algorithm system.

  A Population is a collection of individuals that undergo evolutionary
  operations together. The population tracks genetic diversity, average
  fitness, and generation information.

  ## Structure

      %Population{
        individuals: [%Individual{}, ...],
        size: 50,
        generation: 5,
        diversity: 0.73,
        avg_fitness: 0.84
      }

  """

  @enforce_keys [:individuals, :size, :generation]
  defstruct [
    :individuals,
    :size,
    :generation,
    diversity: 0.0,
    avg_fitness: 0.0,
    max_fitness: 0.0,
    min_fitness: 0.0,
    fitness_std: 0.0,
    lineage_depth: 0,
    created_at: nil
  ]

  alias Prismatic.Genetics.Individual

  @type t :: %__MODULE__{
          individuals: list(Individual.t()),
          size: pos_integer(),
          generation: non_neg_integer(),
          diversity: float(),
          avg_fitness: float(),
          max_fitness: float(),
          min_fitness: float(),
          fitness_std: float(),
          lineage_depth: non_neg_integer(),
          created_at: DateTime.t() | nil
        }

  @doc """
  Creates a new population with the given individuals.

  ## Parameters

    * `individuals` - List of Individual structs
    * `opts` - Optional parameters

  ## Options

    * `:generation` - Generation number (default: 0)
    * `:calculate_stats` - Whether to calculate fitness statistics (default: true)

  ## Examples

      individuals = [%Individual{}, %Individual{}]
      population = Population.new(individuals, generation: 1)

  """
  @spec new(list(Individual.t()), keyword()) :: t()
  def new(individuals, opts \\ []) when is_list(individuals) do
    generation = Keyword.get(opts, :generation, 0)
    calculate_stats = Keyword.get(opts, :calculate_stats, true)

    base_population = %__MODULE__{
      individuals: individuals,
      size: length(individuals),
      generation: generation,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if calculate_stats and length(individuals) > 0 do
      calculate_statistics(base_population)
    else
      base_population
    end
  end

  @doc """
  Calculates population statistics including fitness metrics and diversity.

  Updates the population with calculated average fitness, min/max fitness,
  standard deviation, and genetic diversity index.

  ## Parameters

    * `population` - Population to analyze

  ## Returns

    * Updated population with calculated statistics

  """
  @spec calculate_statistics(t()) :: t()
  def calculate_statistics(%__MODULE__{individuals: []} = population) do
    %{
      population
      | avg_fitness: 0.0,
        max_fitness: 0.0,
        min_fitness: 0.0,
        fitness_std: 0.0,
        diversity: 0.0
    }
  end

  def calculate_statistics(%__MODULE__{individuals: individuals} = population) do
    fitness_values = Enum.map(individuals, & &1.fitness)

    avg_fitness = Enum.sum(fitness_values) / length(fitness_values)
    max_fitness = Enum.max(fitness_values)
    min_fitness = Enum.min(fitness_values)

    # Calculate standard deviation
    variance =
      fitness_values
      |> Enum.map(fn x -> :math.pow(x - avg_fitness, 2) end)
      |> Enum.sum()
      |> Kernel./(length(fitness_values))

    fitness_std = :math.sqrt(variance)

    # Calculate genetic diversity (simplified)
    diversity = calculate_genetic_diversity(individuals)

    %{
      population
      | avg_fitness: avg_fitness,
        max_fitness: max_fitness,
        min_fitness: min_fitness,
        fitness_std: fitness_std,
        diversity: diversity
    }
  end

  @doc """
  Selects the elite individuals from the population based on fitness.

  ## Parameters

    * `population` - Population to select from
    * `count` - Number of elite individuals to select

  ## Returns

    * List of elite Individual structs

  """
  @spec select_elite(t(), pos_integer()) :: list(Individual.t())
  def select_elite(%__MODULE__{individuals: individuals}, count) do
    individuals
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(count)
  end

  @doc """
  Filters individuals by minimum fitness threshold.

  ## Parameters

    * `population` - Population to filter
    * `threshold` - Minimum fitness threshold (0.0-1.0)

  ## Returns

    * List of Individual structs meeting the threshold

  """
  @spec filter_by_fitness(t(), float()) :: list(Individual.t())
  def filter_by_fitness(%__MODULE__{individuals: individuals}, threshold)
      when is_float(threshold) do
    Enum.filter(individuals, fn individual ->
      individual.fitness >= threshold
    end)
  end

  @doc """
  Advances the population to the next generation.

  Updates generation number and recalculates statistics.

  ## Parameters

    * `population` - Current population
    * `new_individuals` - Individuals for the next generation

  ## Returns

    * New population with advanced generation

  """
  @spec advance_generation(t(), list(Individual.t())) :: t()
  def advance_generation(%__MODULE__{generation: gen} = _population, new_individuals) do
    new(new_individuals, generation: gen + 1)
  end

  @doc """
  Gets population health metrics.

  ## Parameters

    * `population` - Population to analyze

  ## Returns

    * Map with health metrics

  """
  @spec get_health_metrics(t()) :: map()
  def get_health_metrics(%__MODULE__{} = population) do
    %{
      size: population.size,
      generation: population.generation,
      avg_fitness: population.avg_fitness,
      max_fitness: population.max_fitness,
      min_fitness: population.min_fitness,
      diversity: population.diversity,
      fitness_std: population.fitness_std,
      age_distribution: calculate_age_distribution(population),
      lineage_depth: population.lineage_depth,
      health_score: calculate_health_score(population)
    }
  end

  # Private Functions

  @spec calculate_genetic_diversity(list(Individual.t())) :: float()
  defp calculate_genetic_diversity([]), do: 0.0

  defp calculate_genetic_diversity(individuals) do
    # Simplified diversity calculation based on fitness distribution
    # In a real implementation, this would analyze genetic sequences

    fitness_values = Enum.map(individuals, & &1.fitness)
    unique_fitness_count = Enum.uniq(fitness_values) |> length()

    # Normalize by population size
    diversity_ratio = unique_fitness_count / length(individuals)

    # Add entropy component
    fitness_entropy = calculate_fitness_entropy(fitness_values)

    # Combine ratio and entropy (weighted average)
    0.6 * diversity_ratio + 0.4 * fitness_entropy
  end

  @spec calculate_fitness_entropy(list(float())) :: float()
  defp calculate_fitness_entropy(fitness_values) do
    # Simple entropy calculation based on fitness distribution
    total = length(fitness_values)

    fitness_values
    |> Enum.frequencies()
    |> Map.values()
    |> Enum.map(fn count ->
      probability = count / total
      if probability > 0, do: -probability * :math.log2(probability), else: 0.0
    end)
    |> Enum.sum()
    # Normalize to 0-1 range
    |> Kernel./(10)
    |> min(1.0)
  end

  @spec calculate_age_distribution(t()) :: map()
  defp calculate_age_distribution(%__MODULE__{individuals: individuals}) do
    ages = Enum.map(individuals, & &1.age)

    %{
      min_age: if(length(ages) > 0, do: Enum.min(ages), else: 0),
      max_age: if(length(ages) > 0, do: Enum.max(ages), else: 0),
      avg_age: if(length(ages) > 0, do: Enum.sum(ages) / length(ages), else: 0),
      age_std: calculate_age_std(ages)
    }
  end

  @spec calculate_age_std(list(non_neg_integer())) :: float()
  defp calculate_age_std([]), do: 0.0

  defp calculate_age_std(ages) do
    avg_age = Enum.sum(ages) / length(ages)

    variance =
      ages
      |> Enum.map(fn age -> :math.pow(age - avg_age, 2) end)
      |> Enum.sum()
      |> Kernel./(length(ages))

    :math.sqrt(variance)
  end

  @spec calculate_health_score(t()) :: float()
  defp calculate_health_score(%__MODULE__{} = population) do
    # Composite health score based on multiple factors
    fitness_score = min(population.avg_fitness, 1.0)
    diversity_score = min(population.diversity, 1.0)
    # Normalize around 50 individuals
    size_score = min(population.size / 50.0, 1.0)

    # Weighted combination
    0.4 * fitness_score + 0.4 * diversity_score + 0.2 * size_score
  end
end
