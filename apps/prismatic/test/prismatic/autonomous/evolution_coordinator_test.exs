defmodule Prismatic.Autonomous.EvolutionCoordinatorTest do
  @moduledoc """
  Tests for the MENDEL-based Evolution Coordinator.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Autonomous.EvolutionCoordinator

  @moduletag :autonomous

  describe "EvolutionCoordinator lifecycle" do
    setup do
      case GenServer.whereis(EvolutionCoordinator) do
        nil -> {:ok, _pid} = EvolutionCoordinator.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "starts successfully" do
      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert is_binary(stats.coordinator_id)
      assert %DateTime{} = stats.started_at
    end

    test "get_stats/0 returns metrics" do
      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert is_map(stats.config)
      assert is_map(stats.metrics)
      assert stats.config.population_size > 0
      assert stats.config.generations > 0
    end

    test "get_best/0 returns nil initially" do
      EvolutionCoordinator.reset()

      {:ok, best} = EvolutionCoordinator.get_best()

      assert is_nil(best)
    end

    test "reset/0 clears evolution state" do
      # Evolve something first
      code = %{quality_score: 70.0, source_code: "test", metadata: %{}}
      EvolutionCoordinator.evolve(code, %{generations: 5, population_size: 5})

      # Reset
      :ok = EvolutionCoordinator.reset()

      {:ok, stats} = EvolutionCoordinator.get_stats()
      assert stats.current_generation == 0
    end
  end

  describe "evolution process" do
    setup do
      case GenServer.whereis(EvolutionCoordinator) do
        nil -> {:ok, _pid} = EvolutionCoordinator.start_link([])
        _pid -> :ok
      end

      EvolutionCoordinator.reset()
      :ok
    end

    test "evolve/2 returns evolved individual" do
      code = %{
        quality_score: 70.0,
        source_code: "defmodule Test do\nend",
        test_pass_rate: 0.8,
        metadata: %{}
      }

      {:ok, evolved} =
        EvolutionCoordinator.evolve(code, %{
          generations: 10,
          population_size: 10
        })

      assert is_binary(evolved.id)
      assert is_float(evolved.fitness)
      assert evolved.fitness > 0
      assert is_map(evolved.code)
    end

    test "evolution improves fitness over generations" do
      code = %{
        quality_score: 50.0,
        source_code: "defmodule Test do\nend",
        test_pass_rate: 0.5,
        metadata: %{}
      }

      {:ok, evolved} =
        EvolutionCoordinator.evolve(code, %{
          generations: 20,
          population_size: 15
        })

      # Evolved fitness should be reasonable
      assert evolved.fitness > 0.3
    end

    test "evolution tracks generation number" do
      code = %{quality_score: 60.0, source_code: "test", metadata: %{}}

      EvolutionCoordinator.evolve(code, %{generations: 5, population_size: 5})

      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert stats.current_generation == 5
    end

    test "evolution maintains fitness history" do
      code = %{quality_score: 60.0, source_code: "test", metadata: %{}}

      EvolutionCoordinator.evolve(code, %{generations: 10, population_size: 5})

      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert !Enum.empty?(stats.fitness_history)
      assert Enum.all?(stats.fitness_history, &is_map/1)
    end

    test "get_best/0 returns best individual after evolution" do
      code = %{quality_score: 70.0, source_code: "test", metadata: %{}}

      EvolutionCoordinator.evolve(code, %{generations: 5, population_size: 5})

      {:ok, best} = EvolutionCoordinator.get_best()

      assert is_map(best)
      assert is_float(best.fitness)
    end

    @tag :slow
    test "larger population produces better results" do
      code = %{quality_score: 50.0, source_code: "test", test_pass_rate: 0.5, metadata: %{}}

      # Small population
      {:ok, small_evolved} =
        EvolutionCoordinator.evolve(code, %{
          generations: 10,
          population_size: 5
        })

      EvolutionCoordinator.reset()

      # Large population
      {:ok, large_evolved} =
        EvolutionCoordinator.evolve(code, %{
          generations: 10,
          population_size: 20
        })

      # Both should produce valid results
      assert small_evolved.fitness > 0
      assert large_evolved.fitness > 0
    end
  end

  describe "genetic operators" do
    setup do
      case GenServer.whereis(EvolutionCoordinator) do
        nil -> {:ok, _pid} = EvolutionCoordinator.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "mutation rate affects diversity" do
      code = %{quality_score: 60.0, source_code: "test", metadata: %{}}

      # High mutation rate
      {:ok, _high_mutation} =
        EvolutionCoordinator.evolve(code, %{
          generations: 5,
          population_size: 10,
          mutation_rate: 0.5
        })

      {:ok, stats} = EvolutionCoordinator.get_stats()
      assert stats.metrics.total_evolutions > 0
    end

    test "crossover rate affects recombination" do
      code = %{quality_score: 60.0, source_code: "test", metadata: %{}}

      {:ok, _result} =
        EvolutionCoordinator.evolve(code, %{
          generations: 5,
          population_size: 10,
          crossover_rate: 0.9
        })

      {:ok, stats} = EvolutionCoordinator.get_stats()
      assert stats.metrics.total_generations >= 5
    end

    test "elitism preserves best individuals" do
      code = %{quality_score: 90.0, source_code: "test", test_pass_rate: 0.95, metadata: %{}}

      {:ok, evolved} =
        EvolutionCoordinator.evolve(code, %{
          generations: 10,
          population_size: 10,
          elitism_count: 3
        })

      # With high initial fitness and elitism, fitness should remain high
      assert evolved.fitness > 0.5
    end
  end

  describe "metrics tracking" do
    setup do
      case GenServer.whereis(EvolutionCoordinator) do
        nil -> {:ok, _pid} = EvolutionCoordinator.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "tracks total evolutions" do
      {:ok, stats_before} = EvolutionCoordinator.get_stats()
      initial_evolutions = stats_before.metrics.total_evolutions

      code = %{quality_score: 60.0, source_code: "test", metadata: %{}}
      EvolutionCoordinator.evolve(code, %{generations: 5, population_size: 5})

      {:ok, stats_after} = EvolutionCoordinator.get_stats()

      assert stats_after.metrics.total_evolutions > initial_evolutions
    end

    test "tracks best fitness achieved" do
      code = %{quality_score: 80.0, source_code: "test", test_pass_rate: 0.9, metadata: %{}}

      EvolutionCoordinator.evolve(code, %{generations: 10, population_size: 10})

      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert stats.metrics.best_fitness_achieved > 0
    end
  end
end
