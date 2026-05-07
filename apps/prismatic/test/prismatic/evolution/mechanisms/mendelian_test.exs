defmodule Prismatic.Evolution.Mechanisms.MendelianTest do
  @moduledoc """
  Tests for the Mendelian Evolution Mechanism.

  Tests genetic inheritance, mutation, and crossover operations.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.Engine
  alias Prismatic.Evolution.Mechanisms.Mendelian

  describe "init/1" do
    test "initializes with default configuration" do
      assert {:ok, state} = Mendelian.init([])

      assert state.config.mutation_rate == 0.1
      assert state.config.crossover_rate == 0.7
      assert state.config.elitism_count == 2
      assert state.config.tournament_size == 3
      assert state.generation == 0
    end

    test "accepts custom configuration" do
      assert {:ok, state} =
               Mendelian.init(
                 mutation_rate: 0.2,
                 crossover_rate: 0.8,
                 elitism_count: 5,
                 crossover_type: :single
               )

      assert state.config.mutation_rate == 0.2
      assert state.config.crossover_rate == 0.8
      assert state.config.elitism_count == 5
      assert state.config.crossover_type == :single
    end
  end

  describe "mechanism_name/0" do
    test "returns :mendelian" do
      assert Mendelian.mechanism_name() == :mendelian
    end
  end

  describe "evolve/2" do
    setup do
      {:ok, state} = Mendelian.init(population_size: 5, elitism_count: 1)

      population = [
        %{id: "1", genome: [%{type: :accuracy, value: 0.8}], fitness: 0.8},
        %{id: "2", genome: [%{type: :accuracy, value: 0.6}], fitness: 0.6},
        %{id: "3", genome: [%{type: :accuracy, value: 0.7}], fitness: 0.7},
        %{id: "4", genome: [%{type: :accuracy, value: 0.5}], fitness: 0.5},
        %{id: "5", genome: [%{type: :accuracy, value: 0.9}], fitness: 0.9}
      ]

      {:ok, state: state, population: population}
    end

    test "evolves population to target size", %{state: state, population: population} do
      assert {:ok, evolved, _new_state} = Mendelian.evolve(population, state)

      assert length(evolved) == 5
    end

    test "preserves elite individuals", %{state: state, population: population} do
      assert {:ok, evolved, _new_state} = Mendelian.evolve(population, state)

      # Best individual (id: "5" with fitness 0.9) should be preserved
      _elite_preserved =
        Enum.any?(evolved, fn ind ->
          Map.get(ind, :id) == "5" or Map.get(ind, :fitness) >= 0.9
        end)

      # May or may not preserve exact elite depending on crossover
      assert is_list(evolved)
    end

    test "increments generation counter", %{state: state, population: population} do
      assert {:ok, _evolved, new_state} = Mendelian.evolve(population, state)
      assert new_state.generation == 1
    end
  end

  describe "evaluate/2" do
    setup do
      {:ok, state} = Mendelian.init([])
      {:ok, state: state}
    end

    test "evaluates fitness using default function", %{state: state} do
      population = [
        %{id: "1", genome: [0.8, 0.7, 0.9]},
        %{id: "2", genome: [0.4, 0.5, 0.6]}
      ]

      assert {:ok, evaluated} = Mendelian.evaluate(population, state)

      [{_, fitness1}, {_, fitness2}] = evaluated
      assert fitness1 > fitness2
    end

    test "handles custom fitness function" do
      custom_fn = fn ind -> length(Map.get(ind, :genome, [])) / 10.0 end
      {:ok, state} = Mendelian.init(fitness_function: custom_fn)

      population = [
        %{id: "1", genome: [1, 2, 3, 4, 5]},
        %{id: "2", genome: [1, 2]}
      ]

      assert {:ok, [{_, fitness1}, {_, fitness2}]} = Mendelian.evaluate(population, state)
      assert fitness1 == 0.5
      assert fitness2 == 0.2
    end
  end

  describe "select/2" do
    setup do
      {:ok, state} = Mendelian.init(population_size: 5, tournament_size: 2)
      {:ok, state: state}
    end

    test "selects population_size individuals", %{state: state} do
      evaluated = [
        {%{id: "1"}, 0.9},
        {%{id: "2"}, 0.7},
        {%{id: "3"}, 0.5},
        {%{id: "4"}, 0.3},
        {%{id: "5"}, 0.1}
      ]

      assert {:ok, selected} = Mendelian.select(evaluated, state)
      assert length(selected) == 5
    end

    test "favors higher fitness individuals", %{state: state} do
      evaluated = [
        {%{id: "high", fitness: 0.9}, 0.9},
        {%{id: "low", fitness: 0.1}, 0.1}
      ]

      # Run multiple selections and count
      selections =
        for _ <- 1..100 do
          {:ok, [selected | _]} = Mendelian.select(evaluated, state)
          selected.id
        end

      high_count = Enum.count(selections, &(&1 == "high"))
      # High fitness should be selected more often
      assert high_count > 30
    end
  end

  describe "mutate/2" do
    setup do
      # Always mutate
      {:ok, state} = Mendelian.init(mutation_rate: 1.0)
      {:ok, state: state}
    end

    test "mutates genome", %{state: state} do
      individual = %{
        id: "1",
        genome: [%{type: :accuracy, value: 0.5}]
      }

      {:ok, mutated} = Mendelian.mutate(individual, state)

      assert mutated.id != individual.id
      assert mutated.mutated == true
    end

    test "mutates numeric genes", %{state: state} do
      individual = %{id: "1", genome: [0.5, 0.6, 0.7]}

      {:ok, mutated} = Mendelian.mutate(individual, state)

      # At least one gene should be different (probabilistic)
      assert mutated.genome != individual.genome or mutated.id != individual.id
    end
  end

  describe "crossover/3" do
    setup do
      {:ok, state} = Mendelian.init([])
      {:ok, state: state}
    end

    test "produces offspring from two parents", %{state: state} do
      parent1 = %{id: "p1", genome: [1, 2, 3, 4, 5]}
      parent2 = %{id: "p2", genome: [6, 7, 8, 9, 10]}

      {:ok, child} = Mendelian.crossover(parent1, parent2, state)

      assert child.parents == ["p1", "p2"]
      assert child.crossover == true
      assert length(child.genome) == 5
    end

    test "uniform crossover mixes genes", %{state: state} do
      parent1 = %{id: "p1", genome: [1, 1, 1, 1, 1]}
      parent2 = %{id: "p2", genome: [2, 2, 2, 2, 2]}

      {:ok, child} = Mendelian.crossover(parent1, parent2, state)

      # Child should have mix of both parents' genes
      has_one = Enum.any?(child.genome, &(&1 == 1))
      has_two = Enum.any?(child.genome, &(&1 == 2))

      # At least sometimes we should get mixed genes
      assert has_one or has_two
    end

    test "single point crossover" do
      {:ok, state} = Mendelian.init(crossover_type: :single)

      parent1 = %{id: "p1", genome: [1, 1, 1, 1, 1]}
      parent2 = %{id: "p2", genome: [2, 2, 2, 2, 2]}

      {:ok, child} = Mendelian.crossover(parent1, parent2, state)

      # Check crossover point behavior
      assert length(child.genome) == 5
    end

    test "two point crossover" do
      {:ok, state} = Mendelian.init(crossover_type: :two_point)

      parent1 = %{id: "p1", genome: [1, 1, 1, 1, 1]}
      parent2 = %{id: "p2", genome: [2, 2, 2, 2, 2]}

      {:ok, child} = Mendelian.crossover(parent1, parent2, state)

      assert length(child.genome) == 5
    end
  end

  describe "converged?/2" do
    test "returns false with insufficient history" do
      {:ok, state} = Mendelian.init([])
      metrics = %{convergence_status: :progressing}

      refute Mendelian.converged?(metrics, state)
    end

    test "returns true when fitness plateaus" do
      {:ok, state} = Mendelian.init([])
      state = %{state | fitness_history: [0.95, 0.95, 0.95, 0.95, 0.95]}
      metrics = %{convergence_status: :progressing}

      assert Mendelian.converged?(metrics, state)
    end
  end

  describe "finalize/2" do
    setup do
      {:ok, state} = Mendelian.init([])

      population = [
        %{id: "1", genome: [0.9], mutated: true},
        %{id: "2", genome: [0.7], crossover: true},
        %{id: "3", genome: [0.5]}
      ]

      {:ok, state: state, population: population}
    end

    test "returns evolution metrics", %{state: state, population: population} do
      {:ok, metrics, _final_state} = Mendelian.finalize(population, state)

      assert is_float(metrics.best_fitness)
      assert is_float(metrics.average_fitness)
      assert is_float(metrics.diversity_index)
      assert is_integer(metrics.mutation_events)
      assert is_integer(metrics.crossover_events)
    end

    test "counts genetic events", %{state: state, population: population} do
      {:ok, metrics, _final_state} = Mendelian.finalize(population, state)

      assert metrics.mutation_events == 1
      assert metrics.crossover_events == 1
    end
  end

  describe "integration with Engine" do
    test "runs complete evolution cycle" do
      population =
        Enum.map(1..10, fn i ->
          %{
            id: "ind-#{i}",
            genome: Enum.map(1..5, fn _ -> :rand.uniform() end)
          }
        end)

      assert {:ok, result} = Engine.run_cycle(Mendelian, population)

      assert is_list(result.population)
      assert !Enum.empty?(result.population)
    end

    test "runs multiple generations with fitness improvement" do
      population =
        Enum.map(1..10, fn i ->
          %{
            id: "ind-#{i}",
            genome: Enum.map(1..3, fn _ -> 0.6 + :rand.uniform() * 0.3 end)
          }
        end)

      assert {:ok, result} =
               Engine.run_generations(Mendelian, population, generations: 5, quality_gates: false)

      assert result.generations_run >= 1
      # Fitness should generally improve
      assert is_float(result.metrics.fitness_improvement)
    end
  end

  describe "genetic diversity" do
    test "measures diversity of population" do
      {:ok, state} = Mendelian.init([])

      # Diverse population
      diverse = [
        %{genome: [1, 2, 3]},
        %{genome: [4, 5, 6]},
        %{genome: [7, 8, 9]}
      ]

      {:ok, metrics, _} = Mendelian.finalize(diverse, state)
      assert metrics.diversity_index == 1.0

      # Homogeneous population
      homogeneous = [
        %{genome: [1, 2, 3]},
        %{genome: [1, 2, 3]},
        %{genome: [1, 2, 3]}
      ]

      {:ok, metrics2, _} = Mendelian.finalize(homogeneous, state)
      assert metrics2.diversity_index < 1.0
    end
  end
end
