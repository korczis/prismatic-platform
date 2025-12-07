defmodule Prismatic.Genetics.Operators.Crossover do
  @moduledoc """
  Crossover operator for genetic algorithm operations.

  Combines genetic material from two parents to create
  offspring with characteristics from both.

  ## Crossover Types

    * Single-point crossover
    * Multi-point crossover
    * Uniform crossover

  """

  alias Prismatic.Genetics.Chromosome

  @doc """
  Performs single-point crossover between two chromosomes.

  ## Parameters

    * `chromo1` - First parent chromosome
    * `chromo2` - Second parent chromosome
    * `point` - Crossover point (optional, random if not specified)

  """
  @spec single_point(Chromosome.t(), Chromosome.t(), non_neg_integer() | nil) ::
          {Chromosome.t(), Chromosome.t()}
  def single_point(%Chromosome{genes: genes1} = c1, %Chromosome{genes: genes2} = c2, point \\ nil) do
    min_len = min(length(genes1), length(genes2))

    crossover_point =
      if point && point > 0 && point < min_len do
        point
      else
        if min_len > 1, do: :rand.uniform(min_len - 1), else: 0
      end

    {head1, tail1} = Enum.split(genes1, crossover_point)
    {head2, tail2} = Enum.split(genes2, crossover_point)

    offspring1 = %{c1 | genes: head1 ++ tail2, crossover_points: [crossover_point]}
    offspring2 = %{c2 | genes: head2 ++ tail1, crossover_points: [crossover_point]}

    {offspring1, offspring2}
  end

  @doc """
  Performs uniform crossover between two chromosomes.

  Each gene is independently inherited from either parent
  with 50% probability.

  ## Parameters

    * `chromo1` - First parent chromosome
    * `chromo2` - Second parent chromosome

  """
  @spec uniform(Chromosome.t(), Chromosome.t()) :: {Chromosome.t(), Chromosome.t()}
  def uniform(%Chromosome{genes: genes1} = c1, %Chromosome{genes: genes2} = c2) do
    min_len = min(length(genes1), length(genes2))

    {new_genes1, new_genes2} =
      Enum.reduce(0..(min_len - 1), {[], []}, fn i, {acc1, acc2} ->
        g1 = Enum.at(genes1, i)
        g2 = Enum.at(genes2, i)

        if :rand.uniform() < 0.5 do
          {acc1 ++ [g1], acc2 ++ [g2]}
        else
          {acc1 ++ [g2], acc2 ++ [g1]}
        end
      end)

    offspring1 = %{c1 | genes: new_genes1}
    offspring2 = %{c2 | genes: new_genes2}

    {offspring1, offspring2}
  end

  @doc """
  Performs multi-point crossover between two chromosomes.

  ## Parameters

    * `chromo1` - First parent chromosome
    * `chromo2` - Second parent chromosome
    * `num_points` - Number of crossover points (default: 2)

  """
  @spec multi_point(Chromosome.t(), Chromosome.t(), pos_integer()) ::
          {Chromosome.t(), Chromosome.t()}
  def multi_point(
        %Chromosome{genes: genes1} = c1,
        %Chromosome{genes: genes2} = c2,
        num_points \\ 2
      ) do
    min_len = min(length(genes1), length(genes2))

    points =
      1..(min_len - 1)
      |> Enum.take_random(min(num_points, min_len - 1))
      |> Enum.sort()

    {new_genes1, new_genes2, _} =
      Enum.reduce(0..(min_len - 1), {[], [], false}, fn i, {acc1, acc2, swap} ->
        swap = if i in points, do: not swap, else: swap

        g1 = Enum.at(genes1, i)
        g2 = Enum.at(genes2, i)

        if swap do
          {acc1 ++ [g2], acc2 ++ [g1], swap}
        else
          {acc1 ++ [g1], acc2 ++ [g2], swap}
        end
      end)

    offspring1 = %{c1 | genes: new_genes1, crossover_points: points}
    offspring2 = %{c2 | genes: new_genes2, crossover_points: points}

    {offspring1, offspring2}
  end
end
