defmodule Prismatic.Genetics.Operators.Breeding do
  @moduledoc """
  Breeding operator for genetic algorithm operations.

  Handles parent selection and offspring generation through
  controlled breeding strategies.

  ## Strategies

    * Tournament selection
    * Roulette wheel selection
    * Rank-based selection
    * Elite preservation

  """

  alias Prismatic.Genetics.{Individual, Population}

  @doc """
  Selects parents for breeding using tournament selection.

  ## Parameters

    * `population` - Source population
    * `tournament_size` - Number of individuals per tournament (default: 3)

  """
  @spec tournament_select(Population.t(), pos_integer()) :: Individual.t()
  def tournament_select(%Population{individuals: individuals}, tournament_size \\ 3) do
    individuals
    |> Enum.take_random(min(tournament_size, length(individuals)))
    |> Enum.max_by(& &1.fitness, fn -> List.first(individuals) end)
  end

  @doc """
  Breeds two parents to produce offspring.

  ## Parameters

    * `parent1` - First parent individual
    * `parent2` - Second parent individual
    * `opts` - Breeding options

  """
  @spec breed(Individual.t(), Individual.t(), keyword()) ::
          {:ok, Individual.t()} | {:error, term()}
  def breed(%Individual{} = parent1, %Individual{} = parent2, opts \\ []) do
    offspring_id = Keyword.get(opts, :id, "offspring-#{:rand.uniform(1_000_000)}")

    offspring = %Individual{
      id: offspring_id,
      chromosomes: combine_chromosomes(parent1.chromosomes, parent2.chromosomes),
      fitness: 0.0,
      age: 0,
      traits: merge_traits(parent1.traits, parent2.traits),
      parent_ids: [parent1.id, parent2.id],
      generation: max(parent1.generation, parent2.generation) + 1
    }

    {:ok, offspring}
  end

  # Private functions

  defp combine_chromosomes(chromo1, chromo2) do
    # Simple alternating combination
    max_len = max(length(chromo1), length(chromo2))

    Enum.map(0..(max_len - 1), fn i ->
      if rem(i, 2) == 0 do
        Enum.at(chromo1, i) || Enum.at(chromo2, i)
      else
        Enum.at(chromo2, i) || Enum.at(chromo1, i)
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp merge_traits(traits1, traits2) do
    Map.merge(traits1, traits2, fn _k, v1, v2 ->
      (v1 + v2) / 2
    end)
  end
end
