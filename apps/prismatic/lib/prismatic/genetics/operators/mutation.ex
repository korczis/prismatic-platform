defmodule Prismatic.Genetics.Operators.Mutation do
  @moduledoc """
  Mutation operator for genetic algorithm operations.

  Applies controlled random variations to genetic material
  to maintain diversity and enable exploration.

  ## Mutation Types

    * Point mutation - single gene value change
    * Insertion mutation - new gene addition
    * Deletion mutation - gene removal
    * Inversion mutation - sequence reversal

  """

  alias Prismatic.Genetics.{Chromosome, Gene, Individual}

  @doc """
  Applies mutation to an individual with given probability.

  ## Parameters

    * `individual` - Individual to mutate
    * `mutation_rate` - Probability of mutation (0.0-1.0)
    * `opts` - Mutation options

  """
  @spec mutate(Individual.t(), float(), keyword()) :: Individual.t()
  def mutate(%Individual{} = individual, mutation_rate, opts \\ [])
      when is_float(mutation_rate) and mutation_rate >= 0.0 and mutation_rate <= 1.0 do
    if :rand.uniform() < mutation_rate do
      apply_mutation(individual, opts)
    else
      individual
    end
  end

  @doc """
  Applies point mutation to a chromosome.

  ## Parameters

    * `chromosome` - Chromosome to mutate
    * `gene_index` - Index of gene to mutate

  """
  @spec point_mutate(Chromosome.t(), non_neg_integer()) :: Chromosome.t()
  def point_mutate(%Chromosome{genes: genes} = chromosome, gene_index)
      when gene_index >= 0 and gene_index < length(genes) do
    gene = Enum.at(genes, gene_index)
    mutated_gene = mutate_gene(gene)

    new_genes = List.replace_at(genes, gene_index, mutated_gene)

    %{chromosome | genes: new_genes, mutations: chromosome.mutations + 1}
  end

  def point_mutate(chromosome, _gene_index), do: chromosome

  # Private functions

  defp apply_mutation(%Individual{chromosomes: chromosomes} = individual, _opts) do
    if chromosomes != [] do
      chromo_index = :rand.uniform(length(chromosomes)) - 1
      chromosome = Enum.at(chromosomes, chromo_index)

      if chromosome.genes != [] do
        gene_index = :rand.uniform(length(chromosome.genes)) - 1
        mutated_chromosome = point_mutate(chromosome, gene_index)
        new_chromosomes = List.replace_at(chromosomes, chromo_index, mutated_chromosome)

        %{
          individual
          | chromosomes: new_chromosomes,
            mutation_count: individual.mutation_count + 1
        }
      else
        individual
      end
    else
      individual
    end
  end

  defp mutate_gene(%Gene{sequence: sequence} = gene) when is_list(sequence) and sequence != [] do
    index = :rand.uniform(length(sequence)) - 1
    current_value = Enum.at(sequence, index)
    new_value = mutate_value(current_value)

    Gene.mutate_at(gene, index, new_value)
  end

  defp mutate_gene(gene), do: gene

  defp mutate_value(value) when is_integer(value), do: value + :rand.uniform(21) - 11
  defp mutate_value(value) when is_float(value), do: value + (:rand.uniform() - 0.5) * 0.2
  defp mutate_value(value) when is_atom(value), do: value
  defp mutate_value(value) when is_binary(value), do: "mutated-#{value}"
  defp mutate_value(value), do: value
end
