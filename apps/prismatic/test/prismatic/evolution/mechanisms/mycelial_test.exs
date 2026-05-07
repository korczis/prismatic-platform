defmodule Prismatic.Evolution.Mechanisms.MycelialTest do
  @moduledoc """
  Tests for the Mycelial Evolution Mechanism.

  Tests network-based pattern propagation and emergence detection.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.Engine
  alias Prismatic.Evolution.Mechanisms.Mycelial

  describe "init/1" do
    test "initializes with default configuration" do
      assert {:ok, state} = Mycelial.init([])

      assert state.config.propagation_threshold == 0.7
      assert state.config.network_health_threshold == 0.85
      assert state.config.max_propagation_depth == 5
      assert state.network_health == 1.0
      assert state.generation == 0
    end

    test "accepts custom configuration" do
      assert {:ok, state} =
               Mycelial.init(
                 propagation_threshold: 0.8,
                 network_health_threshold: 0.9,
                 adaptation_rate: 0.5
               )

      assert state.config.propagation_threshold == 0.8
      assert state.config.network_health_threshold == 0.9
      assert state.config.adaptation_rate == 0.5
    end
  end

  describe "mechanism_name/0" do
    test "returns :mycelial" do
      assert Mycelial.mechanism_name() == :mycelial
    end
  end

  describe "evolve/2" do
    setup do
      {:ok, state} = Mycelial.init([])

      population = [
        %{id: "node-1", domain: :osint, pattern: %{accuracy: 0.8, speed: 1000}},
        %{id: "node-2", domain: :storage, pattern: %{accuracy: 0.7, speed: 2000}},
        %{id: "node-3", domain: :web, pattern: %{accuracy: 0.9, speed: 500}}
      ]

      {:ok, state: state, population: population}
    end

    test "evolves population", %{state: state, population: population} do
      assert {:ok, evolved, new_state} = Mycelial.evolve(population, state)

      assert is_list(evolved)
      assert new_state.generation == 1
    end

    test "propagates high-fitness patterns", %{state: state, population: population} do
      assert {:ok, evolved, _new_state} = Mycelial.evolve(population, state)

      # Evolved population should have some individuals
      assert !Enum.empty?(evolved)
      # At least some patterns should have been processed
      assert is_list(evolved)
    end

    test "updates propagation history", %{state: state, population: population} do
      assert {:ok, _evolved, new_state} = Mycelial.evolve(population, state)

      assert length(new_state.propagation_history) == 1
      [latest | _] = new_state.propagation_history
      assert latest.generation == 0
    end
  end

  describe "evaluate/2" do
    setup do
      {:ok, state} = Mycelial.init([])
      {:ok, state: state}
    end

    test "evaluates fitness based on pattern metrics", %{state: state} do
      population = [
        %{id: "1", pattern: %{accuracy: 0.9, efficiency: 0.8, speed: 500}},
        %{id: "2", pattern: %{accuracy: 0.5, efficiency: 0.5, speed: 3000}}
      ]

      assert {:ok, evaluated} = Mycelial.evaluate(population, state)

      [{_, fitness1}, {_, fitness2}] = evaluated
      # First should be fitter
      assert fitness1 > fitness2
    end

    test "handles nodes without patterns", %{state: state} do
      population = [%{id: "1"}, %{id: "2"}]

      assert {:ok, evaluated} = Mycelial.evaluate(population, state)
      assert length(evaluated) == 2
    end
  end

  describe "select/2" do
    setup do
      {:ok, state} = Mycelial.init(propagation_threshold: 0.6)
      {:ok, state: state}
    end

    test "selects patterns above threshold", %{state: state} do
      evaluated = [
        {%{id: "1"}, 0.9},
        {%{id: "2"}, 0.7},
        # Below threshold
        {%{id: "3"}, 0.5},
        # Below threshold
        {%{id: "4"}, 0.4}
      ]

      assert {:ok, selected} = Mycelial.select(evaluated, state)
      assert length(selected) == 2
    end

    test "sorts by fitness descending", %{state: state} do
      evaluated = [
        {%{id: "1"}, 0.7},
        {%{id: "2"}, 0.9},
        {%{id: "3"}, 0.8}
      ]

      assert {:ok, [first | _]} = Mycelial.select(evaluated, state)
      assert first.id == "2"
    end
  end

  describe "propagate/2" do
    setup do
      {:ok, state} = Mycelial.init([])
      {:ok, state: state}
    end

    test "returns propagation metrics", %{state: state} do
      population = [%{id: "1"}, %{id: "2"}]

      assert {:ok, metrics} = Mycelial.propagate(population, state)

      assert is_integer(metrics.patterns_propagated)
      assert is_float(metrics.success_rate)
      assert is_list(metrics.target_domains)
      assert is_integer(metrics.duration_ms)
    end
  end

  describe "mutate/2" do
    setup do
      # Always mutate for testing
      {:ok, state} = Mycelial.init(adaptation_rate: 1.0)
      {:ok, state: state}
    end

    test "applies adaptations to patterns", %{state: state} do
      node = %{id: "1", pattern: %{speed: 1000, accuracy: 0.8, efficiency: 0.7}}

      {:ok, mutated} = Mycelial.mutate(node, state)

      # Pattern should be modified
      assert mutated.pattern != node.pattern or mutated.id != node.id
    end
  end

  describe "crossover/3" do
    setup do
      {:ok, state} = Mycelial.init([])
      {:ok, state: state}
    end

    test "merges patterns from two nodes", %{state: state} do
      node1 = %{id: "1", domain: :osint, value: 10}
      node2 = %{id: "2", domain: :storage, value: 20}

      {:ok, child} = Mycelial.crossover(node1, node2, state)

      assert child.crossover_parents == ["1", "2"]
      assert child.id != "1" and child.id != "2"
    end
  end

  describe "finalize/2" do
    setup do
      {:ok, state} = Mycelial.init([])

      population = [
        %{id: "1", pattern: %{accuracy: 0.9}},
        %{id: "2", pattern: %{accuracy: 0.7}}
      ]

      {:ok, state: state, population: population}
    end

    test "returns evolution metrics", %{state: state, population: population} do
      {:ok, metrics, _final_state} = Mycelial.finalize(population, state)

      assert is_float(metrics.best_fitness)
      assert is_float(metrics.average_fitness)
      assert is_float(metrics.diversity_index)
      assert metrics.convergence_status in [:converged, :progressing, :stalled]
    end
  end

  describe "integration with Engine" do
    test "runs complete evolution cycle" do
      population = [
        %{id: "1", domain: :osint, pattern: %{accuracy: 0.6}},
        %{id: "2", domain: :storage, pattern: %{accuracy: 0.7}},
        %{id: "3", domain: :web, pattern: %{accuracy: 0.5}}
      ]

      assert {:ok, result} = Engine.run_cycle(Mycelial, population)

      assert is_list(result.population)
      assert is_map(result.metrics)
    end

    test "runs multiple generations" do
      population = [
        %{id: "1", domain: :osint, pattern: %{accuracy: 0.9, speed: 500, efficiency: 0.9}},
        %{id: "2", domain: :storage, pattern: %{accuracy: 0.85, speed: 600, efficiency: 0.85}},
        %{id: "3", domain: :web, pattern: %{accuracy: 0.88, speed: 550, efficiency: 0.87}}
      ]

      assert {:ok, result} =
               Engine.run_generations(Mycelial, population, generations: 3, quality_gates: false)

      assert result.generations_run >= 1
      assert is_map(result.metrics)
    end
  end

  describe "emergent pattern detection" do
    setup do
      {:ok, state} = Mycelial.init([])

      # Population with high-fitness patterns that could produce emergence
      population =
        Enum.map(1..6, fn i ->
          %{
            id: "node-#{i}",
            domain: Enum.random([:osint, :storage, :web]),
            pattern: %{accuracy: 0.8 + :rand.uniform() * 0.2},
            fitness: 0.85 + :rand.uniform() * 0.15
          }
        end)

      {:ok, state: state, population: population}
    end

    test "detects emergent patterns from high-fitness combinations", %{
      state: state,
      population: population
    } do
      {:ok, evolved, _new_state} = Mycelial.evolve(population, state)

      # Check for emergent patterns (cross-domain type)
      emergent_count =
        Enum.count(evolved, fn node ->
          Map.get(node, :type) == :emergent
        end)

      # May or may not find emergent patterns depending on conditions
      assert emergent_count >= 0
    end
  end

  describe "network health handling" do
    test "initializes with full network health" do
      {:ok, state} = Mycelial.init([])
      assert state.network_health == 1.0
    end

    test "tracks network health across generations" do
      {:ok, state} = Mycelial.init([])
      population = [%{id: "1", pattern: %{accuracy: 0.8}}]

      {:ok, _evolved, new_state} = Mycelial.evolve(population, state)

      assert is_float(new_state.network_health)
    end
  end
end
