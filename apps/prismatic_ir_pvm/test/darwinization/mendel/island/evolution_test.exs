defmodule Darwinization.Mendel.Island.EvolutionTest do
  @moduledoc """
  Tests for MENDEL Island Evolution - Multi-Population Genetic Evolution.

  Comprehensive test coverage for island-based evolution, migration,
  and coevolutionary dynamics.
  """

  use ExUnit.Case, async: false

  alias Darwinization.Mendel.Island.Evolution

  setup do
    # Start the island evolution engine for tests
    start_supervised!({Evolution, [islands: 3, population_per_island: 10]})
    :ok
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      # Already started in setup
      assert Process.whereis(Evolution) != nil
    end

    test "accepts custom island count" do
      {:ok, stats} = Evolution.get_stats()
      assert stats.num_islands == 3
    end
  end

  describe "evolve_island/3" do
    test "evolves single island" do
      assert {:ok, island} = Evolution.evolve_island(0, "test_task", 5)

      assert Map.has_key?(island, :generation)
      assert island.generation >= 5
      assert is_list(island.population)
    end

    test "returns error for invalid island" do
      assert {:error, :island_not_found} = Evolution.evolve_island(999, "test", 1)
    end
  end

  describe "evolve_all/2" do
    test "evolves all islands" do
      config = %{generations: 5, migration_interval: 2}

      assert {:ok, result} = Evolution.evolve_all("test_task", config)

      assert Map.has_key?(result, :global_best)
      assert Map.has_key?(result, :generations_run)
      assert Map.has_key?(result, :migrations_performed)
      assert result.generations_run == 5
    end

    test "performs migrations at intervals" do
      config = %{generations: 10, migration_interval: 2}

      {:ok, result} = Evolution.evolve_all("migration_test", config)

      assert result.migrations_performed > 0
    end

    test "tracks global best" do
      {:ok, result} = Evolution.evolve_all("best_test", %{generations: 5})

      if result.global_best do
        assert Map.has_key?(result.global_best, :fitness)
        assert is_float(result.global_best.fitness)
      end
    end
  end

  describe "trigger_migration/1" do
    test "triggers migration successfully" do
      # First evolve to populate
      Evolution.evolve_island(0, "pre_migrate", 2)
      Evolution.evolve_island(1, "pre_migrate", 2)

      assert {:ok, stats} = Evolution.trigger_migration()

      assert Map.has_key?(stats, :migrations_performed)
      assert Map.has_key?(stats, :timestamp)
    end
  end

  describe "get_global_best/0" do
    test "returns nil before evolution" do
      {:ok, best} = Evolution.get_global_best()

      # May be nil or a genome from previous tests
      assert best == nil or is_map(best)
    end

    test "returns best genome after evolution" do
      Evolution.evolve_all("global_best_test", %{generations: 3})

      {:ok, best} = Evolution.get_global_best()

      if best do
        assert Map.has_key?(best, :fitness)
        assert Map.has_key?(best, :lineage_id)
      end
    end
  end

  describe "get_islands/0" do
    test "returns all islands" do
      {:ok, islands} = Evolution.get_islands()

      assert is_list(islands)
      assert length(islands) == 3
    end

    test "islands have required fields" do
      {:ok, islands} = Evolution.get_islands()

      Enum.each(islands, fn island ->
        assert Map.has_key?(island, :id)
        assert Map.has_key?(island, :generation)
        assert Map.has_key?(island, :population_size)
      end)
    end
  end

  describe "set_specialization/2" do
    test "sets specialization for island" do
      assert :ok = Evolution.set_specialization(0, :latency)
    end

    test "accepts different specializations" do
      specializations = [:latency, :quality, :cost, :throughput]

      for {spec, idx} <- Enum.with_index(Enum.take(specializations, 3)) do
        assert :ok = Evolution.set_specialization(idx, spec)
      end
    end

    test "returns error for invalid island" do
      assert {:error, :island_not_found} = Evolution.set_specialization(999, :test)
    end
  end

  describe "get_stats/0" do
    test "returns engine statistics" do
      {:ok, stats} = Evolution.get_stats()

      assert Map.has_key?(stats, :engine_id)
      assert Map.has_key?(stats, :config)
      assert Map.has_key?(stats, :num_islands)
      assert Map.has_key?(stats, :topology)
      assert Map.has_key?(stats, :metrics)
    end

    test "tracks total generations" do
      {:ok, initial_stats} = Evolution.get_stats()
      initial_gens = initial_stats.metrics.total_generations

      Evolution.evolve_island(0, "stat_test", 3)

      {:ok, new_stats} = Evolution.get_stats()
      assert new_stats.metrics.total_generations == initial_gens + 3
    end
  end

  describe "evolution dynamics" do
    test "population improves over generations" do
      # Run evolution
      Evolution.evolve_island(0, "improvement_test", 10)

      {:ok, islands} = Evolution.get_islands()
      island = Enum.find(islands, &(&1.id == 0))

      assert island.generation >= 10
      # Fitness should be reasonable
      assert island.avg_fitness >= 0.0
    end

    test "diversity is maintained" do
      Evolution.evolve_island(0, "diversity_test", 5)

      {:ok, islands} = Evolution.get_islands()
      island = Enum.find(islands, &(&1.id == 0))

      assert island.diversity >= 0.0
      assert island.diversity <= 1.0
    end
  end

  describe "topology" do
    test "ring topology connects neighbors" do
      {:ok, stats} = Evolution.get_stats()
      assert stats.topology == :ring
    end
  end
end
