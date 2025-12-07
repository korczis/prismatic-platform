defmodule Prismatic.Genetics.Operators.Selection do
  @moduledoc """
  Selection operator for genetic algorithm operations.

  Applies selection pressure to favor individuals with
  higher fitness scores.

  ## Selection Methods

    * Tournament selection
    * Roulette wheel selection
    * Rank-based selection
    * Truncation selection
    * Elite selection

  """

  alias Prismatic.Genetics.{Individual, Population}

  @doc """
  Performs tournament selection.

  ## Parameters

    * `population` - Source population
    * `count` - Number of individuals to select
    * `tournament_size` - Size of each tournament (default: 3)

  """
  @spec tournament(Population.t(), pos_integer(), pos_integer()) :: list(Individual.t())
  def tournament(%Population{individuals: individuals}, count, tournament_size \\ 3) do
    Enum.map(1..count, fn _ ->
      individuals
      |> Enum.take_random(min(tournament_size, length(individuals)))
      |> Enum.max_by(& &1.fitness, fn -> List.first(individuals) end)
    end)
  end

  @doc """
  Performs roulette wheel (fitness proportionate) selection.

  ## Parameters

    * `population` - Source population
    * `count` - Number of individuals to select

  """
  @spec roulette(Population.t(), pos_integer()) :: list(Individual.t())
  def roulette(%Population{individuals: individuals}, count) do
    total_fitness = Enum.sum(Enum.map(individuals, & &1.fitness))

    if total_fitness > 0 do
      Enum.map(1..count, fn _ ->
        spin = :rand.uniform() * total_fitness
        select_by_fitness(individuals, spin, 0.0)
      end)
    else
      Enum.take_random(individuals, count)
    end
  end

  @doc """
  Performs truncation selection, keeping top N individuals.

  ## Parameters

    * `population` - Source population
    * `count` - Number of top individuals to select

  """
  @spec truncation(Population.t(), pos_integer()) :: list(Individual.t())
  def truncation(%Population{individuals: individuals}, count) do
    individuals
    |> Enum.sort_by(& &1.fitness, :desc)
    |> Enum.take(count)
  end

  @doc """
  Performs elite selection, preserving best individuals.

  ## Parameters

    * `population` - Source population
    * `elite_count` - Number of elite individuals to preserve

  """
  @spec elite(Population.t(), pos_integer()) :: list(Individual.t())
  def elite(%Population{} = population, elite_count) do
    truncation(population, elite_count)
  end

  @doc """
  Applies survival selection based on fitness threshold.

  ## Parameters

    * `population` - Source population
    * `threshold` - Minimum fitness for survival (0.0-1.0)

  """
  @spec survival(Population.t(), float()) :: list(Individual.t())
  def survival(%Population{individuals: individuals}, threshold)
      when is_float(threshold) and threshold >= 0.0 and threshold <= 1.0 do
    Enum.filter(individuals, fn ind -> ind.fitness >= threshold end)
  end

  # Private functions

  defp select_by_fitness([individual | rest], target, cumulative) do
    new_cumulative = cumulative + individual.fitness

    if new_cumulative >= target do
      individual
    else
      select_by_fitness(rest, target, new_cumulative)
    end
  end

  defp select_by_fitness([], _target, _cumulative), do: nil
end
