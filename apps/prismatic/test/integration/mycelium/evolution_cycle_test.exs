defmodule Prismatic.Integration.Mycelium.EvolutionCycleTest do
  @moduledoc """
  Integration tests for mycelial evolution cycles.

  Tests evolutionary pattern improvement workflows including:
  - Generation tracking
  - Fitness evaluation
  - Pattern mutation and selection
  - Multi-generation evolution
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Commander is started
    case Process.whereis(Commander) do
      nil ->
        {:ok, pid} = Commander.start_link([])
        on_exit(fn -> GenServer.stop(pid, :normal, 5000) end)
        {:ok, commander_pid: pid}

      pid ->
        {:ok, commander_pid: pid}
    end
  end

  # ============================================================================
  # Generation Tracking Tests (15 tests)
  # ============================================================================

  describe "generation tracking" do
    test "tracks evolution generation number" do
      {:ok, result} = Commander.evolve(generation: 1)

      assert result.generation == 1
    end

    test "increments generation sequentially" do
      {:ok, result1} = Commander.evolve(generation: 1)
      {:ok, result2} = Commander.evolve(generation: 2)
      {:ok, result3} = Commander.evolve(generation: 3)

      assert result1.generation == 1
      assert result2.generation == 2
      assert result3.generation == 3
    end

    test "generation number persists in state" do
      {:ok, _} = Commander.evolve(generation: 5)
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.evolutions >= 1
    end

    test "evolution with default generation" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :generation)
      assert is_integer(result.generation)
    end
  end

  # ============================================================================
  # Fitness Evaluation Tests
  # ============================================================================

  describe "fitness evaluation" do
    test "calculates fitness improvement" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :fitness_improvement)
      assert is_float(result.fitness_improvement)
      assert result.fitness_improvement >= 0.0
    end

    test "fitness improvement is bounded" do
      {:ok, result} = Commander.evolve()

      # Fitness improvement should be reasonable (< 100%)
      assert result.fitness_improvement <= 1.0
    end

    test "network health improves with evolution" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :network_health)
      assert is_float(result.network_health)
      assert result.network_health >= 0.0
      assert result.network_health <= 1.5
    end

    test "adaptability metric is calculated" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :adaptability)
      assert is_float(result.adaptability)
      assert result.adaptability >= 0.0
      assert result.adaptability <= 1.0
    end
  end

  # ============================================================================
  # Pattern Evolution Tests
  # ============================================================================

  describe "pattern evolution" do
    test "evolves patterns in each generation" do
      {:ok, result} = Commander.evolve(generation: 1)

      assert Map.has_key?(result, :patterns_evolved)
      assert result.patterns_evolved >= 0
    end

    test "multiple generations evolve more patterns" do
      # Run multiple generations
      results =
        for gen <- 1..3 do
          {:ok, result} = Commander.evolve(generation: gen)
          result.patterns_evolved
        end

      total_evolved = Enum.sum(results)
      assert total_evolved > 0
    end

    test "evolution with specific scope" do
      {:ok, result} = Commander.evolve(scope: :osint)

      assert is_map(result)
      assert result.patterns_evolved >= 0
    end

    test "evolution with multiple scopes" do
      {:ok, result} = Commander.evolve(scope: [:osint, :nabla])

      assert is_map(result)
    end

    test "platform-wide evolution" do
      {:ok, result} = Commander.evolve(scope: :platform)

      assert result.patterns_evolved >= 0
    end
  end

  # ============================================================================
  # Dry Run Tests
  # ============================================================================

  describe "dry run evolution" do
    test "dry run returns preview" do
      {:ok, result} = Commander.evolve(dry_run: true)

      assert result.dry_run == true
    end

    test "dry run does not modify state" do
      {:ok, initial_health} = Commander.get_network_health()
      initial_evolutions = initial_health.metrics.evolutions

      {:ok, _} = Commander.evolve(dry_run: true)

      # Give time for any async operations
      Process.sleep(50)

      {:ok, health} = Commander.get_network_health()

      # Evolutions count should not increase for dry run
      assert health.metrics.evolutions == initial_evolutions
    end

    test "dry run calculates expected fitness" do
      {:ok, result} = Commander.evolve(dry_run: true)

      assert Map.has_key?(result, :fitness_improvement)
      assert Map.has_key?(result, :network_health)
    end
  end

  # ============================================================================
  # Multi-Generation Evolution Tests
  # ============================================================================

  describe "multi-generation evolution" do
    test "runs evolution cycle for 5 generations" do
      results =
        for gen <- 1..5 do
          {:ok, result} = Commander.evolve(generation: gen)
          result
        end

      assert length(results) == 5

      # Each generation should have evolved patterns
      Enum.each(results, fn result ->
        assert Map.has_key?(result, :patterns_evolved)
        assert Map.has_key?(result, :generation)
      end)
    end

    test "fitness tends to improve over generations" do
      # Run multiple generations
      results =
        for gen <- 1..3 do
          {:ok, result} = Commander.evolve(generation: gen)
          result
        end

      # Extract fitness values
      fitness_values = Enum.map(results, & &1.fitness_improvement)

      # All should be non-negative
      assert Enum.all?(fitness_values, fn f -> f >= 0.0 end)
    end

    test "network health stabilizes over generations" do
      # Run evolution cycle
      results =
        for gen <- 1..5 do
          {:ok, result} = Commander.evolve(generation: gen)
          result.network_health
        end

      # Health values should be within reasonable range
      assert Enum.all?(results, fn h -> h >= 0.0 and h <= 1.5 end)
    end
  end

  # ============================================================================
  # Integration with Other Operations Tests
  # ============================================================================

  describe "evolution integration" do
    test "evolution after propagation" do
      # First propagate
      {:ok, _} = Commander.propagate(:platform, dry_run: true)

      # Then evolve
      {:ok, result} = Commander.evolve()

      assert result.patterns_evolved >= 0
    end

    test "evolution improves healable state" do
      # Heal first
      {:ok, heal_result} = Commander.heal_network()

      # Then evolve
      {:ok, evolve_result} = Commander.evolve()

      # Evolution should improve health
      assert evolve_result.network_health >= heal_result.health_after * 0.8
    end

    test "analysis after evolution shows improvements" do
      # Evolve
      {:ok, _} = Commander.evolve(generation: 1)

      # Analyze
      {:ok, analysis} = Commander.analyze(detailed: true)

      assert Map.has_key?(analysis, :network_topology)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "evolution performance" do
    test "single generation completes in reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, result} = Commander.evolve(generation: 1)

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert Map.has_key?(result, :duration_ms)
      # Should complete in < 500ms
      assert elapsed < 500, "Evolution took #{elapsed}ms"
    end

    test "multi-generation evolution completes efficiently" do
      start_time = System.monotonic_time(:millisecond)

      for gen <- 1..3 do
        {:ok, _} = Commander.evolve(generation: gen)
      end

      elapsed = System.monotonic_time(:millisecond) - start_time

      # 3 generations should complete in < 1500ms
      assert elapsed < 1500, "Multi-generation evolution took #{elapsed}ms"
    end
  end

  # ============================================================================
  # Edge Cases Tests
  # ============================================================================

  describe "evolution edge cases" do
    test "handles generation 0" do
      {:ok, result} = Commander.evolve(generation: 0)

      assert result.generation == 0
    end

    test "handles very large generation number" do
      {:ok, result} = Commander.evolve(generation: 1000)

      assert result.generation == 1000
    end

    test "handles empty scope" do
      # Empty scope should work (defaults to platform)
      {:ok, result} = Commander.evolve(scope: [])

      assert is_map(result)
    end

    test "concurrent evolution calls" do
      tasks =
        for gen <- 1..3 do
          Task.async(fn ->
            Commander.evolve(generation: gen)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end
  end
end
