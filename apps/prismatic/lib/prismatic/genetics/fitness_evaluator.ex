defmodule Prismatic.Genetics.FitnessEvaluator do
  @moduledoc """
  Evaluates fitness of genetic individuals based on multiple objectives.

  The FitnessEvaluator applies domain-specific fitness functions to
  assess the quality of genetic patterns.

  ## Fitness Dimensions

    * Performance - Speed, memory efficiency
    * Quality - Maintainability, readability
    * Reliability - Error rates, test coverage
    * Domain-specific - Intelligence quality, UX

  """

  alias Prismatic.Genetics.{Individual, Population}

  @doc """
  Evaluates fitness of an individual.

  ## Parameters

    * `individual` - Individual to evaluate
    * `opts` - Evaluation options

  ## Options

    * `:domain` - Specific domain for evaluation
    * `:weights` - Custom fitness dimension weights

  """
  @spec evaluate(Individual.t(), keyword()) :: {:ok, float()} | {:error, term()}
  def evaluate(%Individual{} = individual, opts \\ []) do
    domain = Keyword.get(opts, :domain, :platform)
    weights = Keyword.get(opts, :weights, default_weights())

    fitness = calculate_fitness(individual, domain, weights)
    {:ok, fitness}
  end

  @doc """
  Evaluates fitness of all individuals in a population.

  ## Parameters

    * `population` - Population to evaluate
    * `opts` - Evaluation options

  """
  @spec evaluate_population(Population.t(), keyword()) :: {:ok, Population.t()} | {:error, term()}
  def evaluate_population(%Population{individuals: individuals} = population, opts \\ []) do
    evaluated_individuals =
      Enum.map(individuals, fn ind ->
        {:ok, fitness} = evaluate(ind, opts)
        %{ind | fitness: fitness}
      end)

    {:ok, Population.new(evaluated_individuals, generation: population.generation)}
  end

  @doc """
  Returns default fitness weights.
  """
  @spec default_weights() :: map()
  def default_weights do
    %{
      performance: 0.3,
      quality: 0.3,
      reliability: 0.25,
      domain_specific: 0.15
    }
  end

  # Private functions

  defp calculate_fitness(%Individual{chromosomes: chromosomes, traits: traits}, domain, weights) do
    # Base fitness from chromosomes
    chromosome_fitness =
      if length(chromosomes) > 0 do
        Enum.sum(Enum.map(chromosomes, & &1.fitness)) / length(chromosomes)
      else
        0.5
      end

    # Trait-based fitness
    trait_fitness = calculate_trait_fitness(traits)

    # Domain bonus
    domain_bonus = calculate_domain_bonus(domain, traits)

    # Weighted combination
    base_fitness = chromosome_fitness * 0.6 + trait_fitness * 0.3 + domain_bonus * 0.1

    # Apply weights and normalize
    weighted_fitness =
      weights.performance * base_fitness +
        weights.quality * trait_fitness +
        weights.reliability * chromosome_fitness +
        weights.domain_specific * domain_bonus

    # Normalize to 0.0-1.0
    min(max(weighted_fitness, 0.0), 1.0)
  end

  defp calculate_trait_fitness(traits) when map_size(traits) == 0, do: 0.5

  defp calculate_trait_fitness(traits) do
    values = Map.values(traits)

    numeric_values =
      Enum.filter(values, fn v ->
        is_number(v) and v >= 0 and v <= 1
      end)

    if length(numeric_values) > 0 do
      Enum.sum(numeric_values) / length(numeric_values)
    else
      0.5
    end
  end

  defp calculate_domain_bonus(domain, traits) do
    domain_trait = Map.get(traits, domain, Map.get(traits, :domain, 0.0))

    if is_number(domain_trait) do
      domain_trait * 0.2
    else
      0.0
    end
  end
end
