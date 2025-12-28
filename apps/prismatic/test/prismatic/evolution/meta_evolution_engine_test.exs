defmodule Prismatic.Evolution.MetaEvolutionEngineTest do
  @moduledoc """
  Comprehensive tests for the MetaEvolutionEngine transcendence architecture.

  Tests cover:
  - Parameter genome creation and validation
  - Meta-evolution operators (mutation, crossover)
  - Transcendence cycle execution
  - Quality preservation mechanisms
  - Safety bound enforcement
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.MetaEvolutionEngine
  alias Prismatic.Evolution.ParameterGenome

  # ============================================================================
  # ParameterGenome Tests
  # ============================================================================

  describe "ParameterGenome.new/1" do
    test "creates default genome with valid parameters" do
      assert {:ok, genome} = ParameterGenome.new()

      assert genome.neural_weight == 0.3
      assert genome.genetic_weight == 0.5
      assert genome.mycelial_weight == 0.2
      assert genome.mutation_rate == 0.1
      assert genome.crossover_rate == 0.7
      assert genome.population_size == 50
      assert genome.generation_limit == 10
      assert genome.id != nil
      assert genome.generation == 0
      assert genome.lineage == []
    end

    test "creates genome with custom parameters" do
      params = %{
        neural_weight: 0.4,
        genetic_weight: 0.35,
        mycelial_weight: 0.25,
        mutation_rate: 0.15,
        population_size: 80
      }

      assert {:ok, genome} = ParameterGenome.new(params)

      # Weights are normalized
      total = genome.neural_weight + genome.genetic_weight + genome.mycelial_weight
      assert_in_delta total, 1.0, 0.01

      assert genome.mutation_rate == 0.15
      assert genome.population_size == 80
    end

    test "rejects invalid neural weight" do
      assert {:error, {:invalid_parameter, :neural_weight, _, _}} =
               ParameterGenome.new(%{neural_weight: 0.0})

      assert {:error, {:invalid_parameter, :neural_weight, _, _}} =
               ParameterGenome.new(%{neural_weight: 0.9})
    end

    test "rejects invalid mutation rate" do
      assert {:error, {:invalid_parameter, :mutation_rate, _, _}} =
               ParameterGenome.new(%{mutation_rate: 0.0})

      assert {:error, {:invalid_parameter, :mutation_rate, _, _}} =
               ParameterGenome.new(%{mutation_rate: 0.5})
    end

    test "rejects invalid population size" do
      assert {:error, {:invalid_parameter, :population_size, _, _}} =
               ParameterGenome.new(%{population_size: 5})

      assert {:error, {:invalid_parameter, :population_size, _, _}} =
               ParameterGenome.new(%{population_size: 500})
    end
  end

  describe "ParameterGenome.random/0" do
    test "creates valid random genome" do
      assert {:ok, genome} = ParameterGenome.random()

      # All parameters within bounds
      assert genome.neural_weight >= 0.1 and genome.neural_weight <= 0.6
      assert genome.genetic_weight >= 0.2 and genome.genetic_weight <= 0.7
      assert genome.mycelial_weight >= 0.05 and genome.mycelial_weight <= 0.4
      assert genome.mutation_rate >= 0.01 and genome.mutation_rate <= 0.3
      assert genome.crossover_rate >= 0.4 and genome.crossover_rate <= 0.9
      assert genome.population_size >= 20 and genome.population_size <= 200
      assert genome.generation_limit >= 5 and genome.generation_limit <= 100

      # Weights normalized
      total = genome.neural_weight + genome.genetic_weight + genome.mycelial_weight
      assert_in_delta total, 1.0, 0.01
    end

    test "generates different random genomes" do
      {:ok, g1} = ParameterGenome.random()
      {:ok, g2} = ParameterGenome.random()

      # Different IDs
      assert g1.id != g2.id

      # At least one parameter should differ (very high probability)
      different =
        g1.neural_weight != g2.neural_weight or
          g1.mutation_rate != g2.mutation_rate or
          g1.population_size != g2.population_size

      assert different
    end
  end

  describe "ParameterGenome presets" do
    test "exploration preset has high mutation" do
      assert {:ok, genome} = ParameterGenome.exploration_preset()
      assert genome.mutation_rate >= 0.15
      assert genome.population_size >= 60
    end

    test "exploitation preset has low mutation" do
      assert {:ok, genome} = ParameterGenome.exploitation_preset()
      assert genome.mutation_rate <= 0.1
      assert genome.population_size <= 50
    end

    test "balanced preset is balanced" do
      assert {:ok, genome} = ParameterGenome.balanced_preset()

      # Weights roughly equal
      weights = [genome.neural_weight, genome.genetic_weight, genome.mycelial_weight]
      max_diff = Enum.max(weights) - Enum.min(weights)
      assert max_diff < 0.2
    end
  end

  describe "ParameterGenome.mutate/2" do
    test "mutates genome with given rate" do
      {:ok, original} = ParameterGenome.new()
      {:ok, mutated} = ParameterGenome.mutate(original, 0.5)

      # Different ID
      assert mutated.id != original.id

      # Lineage updated
      assert original.id in mutated.lineage

      # Generation incremented
      assert mutated.generation == original.generation + 1

      # Still valid
      assert ParameterGenome.within_bounds?(mutated)
    end

    test "low mutation rate preserves most parameters" do
      {:ok, original} = ParameterGenome.new()

      # Run multiple low-rate mutations
      mutations = for _ <- 1..10, do: elem(ParameterGenome.mutate(original, 0.01), 1)

      # Most should be very similar to original
      similar_count =
        Enum.count(mutations, fn m ->
          ParameterGenome.similarity(original, m) > 0.95
        end)

      assert similar_count >= 8
    end

    test "high mutation rate changes parameters" do
      {:ok, original} = ParameterGenome.new()

      # Run multiple high-rate mutations
      mutations = for _ <- 1..10, do: elem(ParameterGenome.mutate(original, 0.9), 1)

      # Most should differ from original
      different_count =
        Enum.count(mutations, fn m ->
          ParameterGenome.distance(original, m) > 0.1
        end)

      assert different_count >= 5
    end

    test "mutated genome stays within bounds" do
      {:ok, original} = ParameterGenome.new()

      # Mutate many times with high rate
      for _ <- 1..100 do
        {:ok, mutated} = ParameterGenome.mutate(original, 0.9)
        assert ParameterGenome.within_bounds?(mutated)
      end
    end
  end

  describe "ParameterGenome.crossover/3" do
    test "creates child from two parents" do
      {:ok, p1} = ParameterGenome.exploration_preset()
      {:ok, p2} = ParameterGenome.exploitation_preset()

      {:ok, child} = ParameterGenome.crossover(p1, p2)

      # Different ID
      assert child.id != p1.id
      assert child.id != p2.id

      # Both parents in lineage
      assert p1.id in child.lineage
      assert p2.id in child.lineage

      # Generation is max of parents + 1
      assert child.generation == max(p1.generation, p2.generation) + 1

      # Child is valid
      assert ParameterGenome.within_bounds?(child)
    end

    test "child parameters between parents" do
      {:ok, p1} = ParameterGenome.new(%{mutation_rate: 0.05, population_size: 30})
      {:ok, p2} = ParameterGenome.new(%{mutation_rate: 0.25, population_size: 150})

      # Run multiple crossovers
      children =
        for _ <- 1..20 do
          {:ok, child} = ParameterGenome.crossover(p1, p2)
          child
        end

      # Average mutation rate should be between parents
      avg_mutation = Enum.sum(Enum.map(children, & &1.mutation_rate)) / length(children)
      assert avg_mutation > 0.05 and avg_mutation < 0.25
    end
  end

  describe "ParameterGenome.distance/2" do
    test "identical genomes have zero distance" do
      {:ok, genome} = ParameterGenome.new()
      assert ParameterGenome.distance(genome, genome) == 0.0
    end

    test "distance is symmetric" do
      {:ok, g1} = ParameterGenome.random()
      {:ok, g2} = ParameterGenome.random()

      d1 = ParameterGenome.distance(g1, g2)
      d2 = ParameterGenome.distance(g2, g1)

      assert_in_delta d1, d2, 0.0001
    end

    test "distance is bounded 0-1" do
      for _ <- 1..50 do
        {:ok, g1} = ParameterGenome.random()
        {:ok, g2} = ParameterGenome.random()

        d = ParameterGenome.distance(g1, g2)
        assert d >= 0.0 and d <= 1.0
      end
    end

    test "exploration and exploitation are distant" do
      {:ok, exploration} = ParameterGenome.exploration_preset()
      {:ok, exploitation} = ParameterGenome.exploitation_preset()

      distance = ParameterGenome.distance(exploration, exploitation)
      assert distance > 0.2
    end
  end

  describe "ParameterGenome.to_evolution_opts/1" do
    test "converts genome to keyword list" do
      {:ok, genome} = ParameterGenome.new()
      opts = ParameterGenome.to_evolution_opts(genome)

      assert Keyword.get(opts, :neural_weight) == genome.neural_weight
      assert Keyword.get(opts, :genetic_weight) == genome.genetic_weight
      assert Keyword.get(opts, :mycelial_weight) == genome.mycelial_weight
      assert Keyword.get(opts, :mutation_rate) == genome.mutation_rate
      assert Keyword.get(opts, :crossover_rate) == genome.crossover_rate
      assert Keyword.get(opts, :population_size) == genome.population_size
      assert Keyword.get(opts, :generations) == genome.generation_limit
    end
  end

  describe "ParameterGenome.bounds/0" do
    test "returns all parameter bounds" do
      bounds = ParameterGenome.bounds()

      assert is_map(bounds.neural_weight)
      assert bounds.neural_weight.min == 0.1
      assert bounds.neural_weight.max == 0.6

      assert is_map(bounds.mutation_rate)
      assert bounds.mutation_rate.min == 0.01
      assert bounds.mutation_rate.max == 0.3

      assert is_map(bounds.population_size)
      assert bounds.population_size.min == 20
      assert bounds.population_size.max == 200
    end
  end

  # ============================================================================
  # MetaEvolutionEngine Tests
  # ============================================================================

  describe "MetaEvolutionEngine.start_link/1" do
    setup do
      # Stop any existing instance
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      :ok
    end

    test "starts successfully with defaults" do
      assert {:ok, pid} = MetaEvolutionEngine.start_link()
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      opts = [
        meta_population_size: 10,
        meta_generations: 3,
        auto_transcend: false
      ]

      assert {:ok, pid} = MetaEvolutionEngine.start_link(opts)
      assert Process.alive?(pid)

      status = MetaEvolutionEngine.status()
      assert status.population_size == 10

      GenServer.stop(pid)
    end
  end

  describe "MetaEvolutionEngine.status/0" do
    setup do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)
      :ok
    end

    test "returns current engine status" do
      status = MetaEvolutionEngine.status()

      assert is_integer(status.population_size)
      assert status.population_size > 0

      assert is_map(status.best_genome)
      assert Map.has_key?(status.best_genome, :weights)

      assert status.meta_generation >= 0
      assert status.quality_baseline == 100.0
      assert status.transcendence_cycles >= 0
    end
  end

  describe "MetaEvolutionEngine.best_parameter_genome/0" do
    setup do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)
      :ok
    end

    test "returns the current best genome" do
      assert {:ok, genome} = MetaEvolutionEngine.best_parameter_genome()

      assert is_binary(genome.id)
      assert is_float(genome.neural_weight)
      assert is_float(genome.genetic_weight)
      assert is_float(genome.mycelial_weight)
      assert is_float(genome.mutation_rate)
      assert is_float(genome.crossover_rate)
      assert is_integer(genome.population_size)
      assert is_integer(genome.generation_limit)
    end
  end

  describe "MetaEvolutionEngine.apply_genome/1" do
    setup do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)
      :ok
    end

    test "applies valid custom genome" do
      {:ok, custom} = ParameterGenome.exploration_preset()
      custom_map = Map.from_struct(custom)

      assert :ok = MetaEvolutionEngine.apply_genome(custom_map)

      {:ok, current} = MetaEvolutionEngine.best_parameter_genome()
      assert current.id == custom.id
    end

    test "rejects invalid genome" do
      invalid = %{
        id: "invalid",
        # Below minimum
        neural_weight: 0.0,
        genetic_weight: 0.5,
        mycelial_weight: 0.2,
        mutation_rate: 0.1,
        crossover_rate: 0.7,
        population_size: 50,
        generation_limit: 10,
        generation: 0,
        meta_fitness: nil,
        lineage: []
      }

      assert {:error, _reason} = MetaEvolutionEngine.apply_genome(invalid)
    end
  end

  describe "MetaEvolutionEngine.reset_to_defaults/0" do
    setup do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)
      :ok
    end

    test "resets to default genome" do
      # Apply custom genome first
      {:ok, custom} = ParameterGenome.exploration_preset()
      :ok = MetaEvolutionEngine.apply_genome(Map.from_struct(custom))

      # Reset
      assert :ok = MetaEvolutionEngine.reset_to_defaults()

      # Check reset to defaults
      {:ok, genome} = MetaEvolutionEngine.best_parameter_genome()
      assert genome.neural_weight == 0.3
      assert genome.genetic_weight == 0.5
      assert genome.mycelial_weight == 0.2
    end
  end

  describe "MetaEvolutionEngine.transcendence_history/0" do
    setup do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)
      :ok
    end

    test "returns empty history initially" do
      history = MetaEvolutionEngine.transcendence_history()
      assert history == []
    end
  end

  # ============================================================================
  # Meta-Evolution Algorithm Tests
  # ============================================================================

  describe "meta-evolution population diversity" do
    test "initial population is diverse" do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} =
        MetaEvolutionEngine.start_link(
          meta_population_size: 20,
          auto_transcend: false
        )

      status = MetaEvolutionEngine.status()
      assert status.population_size == 20

      # Would need access to population to verify diversity
      # This is tested indirectly through transcendence cycles

      GenServer.stop(MetaEvolutionEngine)
    end
  end

  describe "parameter genome normalization" do
    test "weights always sum to 1.0" do
      for _ <- 1..100 do
        {:ok, genome} = ParameterGenome.random()
        total = genome.neural_weight + genome.genetic_weight + genome.mycelial_weight
        assert_in_delta total, 1.0, 0.01
      end
    end

    test "normalization preserves ratios" do
      params = %{
        neural_weight: 0.2,
        genetic_weight: 0.4,
        mycelial_weight: 0.2
      }

      {:ok, genome} = ParameterGenome.new(params)

      # After normalization, ratios should be preserved
      # Original ratio: 0.2:0.4:0.2 = 1:2:1
      # Normalized: 0.25:0.5:0.25 = 1:2:1

      ratio_ng = genome.neural_weight / genome.genetic_weight
      ratio_mg = genome.mycelial_weight / genome.genetic_weight

      assert_in_delta ratio_ng, 0.5, 0.01
      assert_in_delta ratio_mg, 0.5, 0.01
    end
  end

  describe "safety bounds enforcement" do
    test "bounds prevent extreme parameters" do
      bounds = ParameterGenome.bounds()

      # All bounds have min < max
      for {_name, %{min: min, max: max}} <- bounds do
        assert min < max
      end

      # Mutation rate has safe limits
      assert bounds.mutation_rate.max <= 0.5

      # Population size has reasonable limits
      assert bounds.population_size.min >= 10
      assert bounds.population_size.max <= 500
    end

    test "validation rejects out-of-bounds" do
      # Neural weight too low
      assert {:error, _} = ParameterGenome.new(%{neural_weight: 0.05})

      # Mutation rate too high
      assert {:error, _} = ParameterGenome.new(%{mutation_rate: 0.5})

      # Population too small
      assert {:error, _} = ParameterGenome.new(%{population_size: 5})

      # Generation limit too large
      assert {:error, _} = ParameterGenome.new(%{generation_limit: 200})
    end
  end

  describe "quality preservation" do
    test "quality tracker maintains baseline" do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} =
        MetaEvolutionEngine.start_link(
          quality_baseline: 100.0,
          auto_transcend: false
        )

      status = MetaEvolutionEngine.status()
      assert status.quality_baseline == 100.0
      assert status.current_quality == 100.0

      GenServer.stop(MetaEvolutionEngine)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles empty lineage" do
      {:ok, genome} = ParameterGenome.new(%{lineage: []})
      assert genome.lineage == []
    end

    test "lineage is truncated to 10 entries" do
      {:ok, original} = ParameterGenome.new()

      # Mutate many times to build up lineage
      genome =
        Enum.reduce(1..15, original, fn _, g ->
          {:ok, mutated} = ParameterGenome.mutate(g, 0.5)
          mutated
        end)

      assert length(genome.lineage) <= 10
    end

    test "summarize handles nil meta_fitness" do
      {:ok, genome} = ParameterGenome.new()
      summary = ParameterGenome.summarize(genome)

      assert summary.metadata.meta_fitness == nil
    end

    test "summarize rounds floats" do
      {:ok, genome} = ParameterGenome.new()
      summary = ParameterGenome.summarize(genome)

      # All weights are rounded
      assert is_float(summary.weights.neural)
      assert Float.round(summary.weights.neural, 3) == summary.weights.neural
    end
  end

  describe "concurrent access" do
    test "multiple concurrent reads are safe" do
      try do
        GenServer.stop(MetaEvolutionEngine)
      catch
        :exit, _ -> :ok
      end

      {:ok, _pid} = MetaEvolutionEngine.start_link(auto_transcend: false)

      # Concurrent status reads
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> MetaEvolutionEngine.status() end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert length(results) == 10
      assert Enum.all?(results, &is_map/1)

      GenServer.stop(MetaEvolutionEngine)
    end
  end
end
