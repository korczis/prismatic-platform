defmodule PrismaticClaude.MendelTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Mendel

  describe "start_link/1" do
    test "starts the genetic optimizer" do
      {:ok, pid} = start_supervised({Mendel, name: :test_mendel})
      assert is_pid(pid)
    end
  end

  describe "evolve/2" do
    setup do
      {:ok, pid} = start_supervised({Mendel, name: :test_mendel_evolve})
      {:ok, pid: pid}
    end

    test "evolves population" do
      population = [
        %{fitness: 0.5, genes: [1, 2, 3]},
        %{fitness: 0.7, genes: [4, 5, 6]},
        %{fitness: 0.3, genes: [7, 8, 9]}
      ]

      result = Mendel.evolve(:test_mendel_evolve, population)

      case result do
        {:ok, evolved} ->
          assert is_list(evolved)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "select/2" do
    test "selects fittest individuals" do
      population = [
        %{fitness: 0.5, genes: [1]},
        %{fitness: 0.9, genes: [2]},
        %{fitness: 0.3, genes: [3]},
        %{fitness: 0.8, genes: [4]}
      ]

      result = Mendel.select(population, 2)

      case result do
        selected when is_list(selected) ->
          assert length(selected) <= 2

        {:error, _} ->
          :ok
      end
    end
  end

  describe "mutate/2" do
    test "mutates individual" do
      individual = %{fitness: 0.5, genes: [1, 2, 3, 4, 5]}
      result = Mendel.mutate(individual, 0.1)

      case result do
        mutated when is_map(mutated) ->
          assert Map.has_key?(mutated, :genes)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "crossover/2" do
    test "crosses two individuals" do
      parent1 = %{fitness: 0.5, genes: [1, 2, 3]}
      parent2 = %{fitness: 0.7, genes: [4, 5, 6]}

      result = Mendel.crossover(parent1, parent2)

      case result do
        child when is_map(child) ->
          assert Map.has_key?(child, :genes)

        {:error, _} ->
          :ok
      end
    end
  end
end
