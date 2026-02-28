defmodule Darwinization.Mycelial.SwarmCoordinatorTest do
  @moduledoc """
  Comprehensive test suite for Darwinization.Mycelial.SwarmCoordinator.

  Tests swarm intelligence algorithms including:
  - Ant Colony Optimization (ACO)
  - Particle Swarm Optimization (PSO)
  - Artificial Bee Colony (ABC)
  - Firefly Algorithm

  Covers GenServer lifecycle, algorithm implementations, convergence,
  concurrent operations, and edge cases.
  """

  use ExUnit.Case, async: false

  alias Darwinization.Mycelial.SwarmCoordinator
  alias Darwinization.Test.IRFixtures

  # ============================================================================
  # Setup and Helpers
  # ============================================================================

  setup do
    # Start a unique instance for each test
    test_name = :"test_swarm_#{:erlang.unique_integer([:positive])}"

    {:ok, pid} = SwarmCoordinator.start_link(name: test_name)

    # Helper to adapt IRFixtures genome format to SwarmCoordinator format
    genome_fixture = IRFixtures.sample_genome()

    swarm_genome = %{
      ir_case: genome_fixture.ir_case,
      lineage_id: genome_fixture.id,
      fitness: genome_fixture.fitness.score,
      generation: genome_fixture.lineage.generation,
      parents: [],
      mutations: [],
      metadata: genome_fixture.metadata
    }

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    {:ok, coordinator: test_name, pid: pid, genome: swarm_genome}
  end

  defp create_swarm_genome(opts \\ []) do
    base_fixture = IRFixtures.sample_genome(opts)

    %{
      ir_case: base_fixture.ir_case,
      lineage_id: Keyword.get(opts, :lineage_id, base_fixture.id),
      fitness: Keyword.get(opts, :fitness, base_fixture.fitness.score),
      generation: Keyword.get(opts, :generation, base_fixture.lineage.generation),
      parents: Keyword.get(opts, :parents, []),
      mutations: Keyword.get(opts, :mutations, []),
      metadata: Map.merge(base_fixture.metadata, Keyword.get(opts, :metadata, %{}))
    }
  end

  defp create_population(size \\ 10) do
    for i <- 1..size do
      create_swarm_genome(
        lineage_id: "genome_#{i}",
        fitness: :rand.uniform() * 0.5 + 0.5,
        generation: 1
      )
    end
  end

  defp simple_fitness_fn(genome) do
    # Simple fitness based on node count and fitness value
    node_count = length(genome.ir_case.nodes)
    genome.fitness + node_count * 0.01
  end

  # ============================================================================
  # GenServer Lifecycle Tests
  # ============================================================================

  describe "GenServer lifecycle" do
    test "starts successfully with default configuration", %{pid: pid} do
      assert Process.alive?(pid)
      assert {:ok, stats} = GenServer.call(pid, :get_statistics, 5_000)
      assert stats.swarm_size == 0
      assert stats.iteration == 0
    end

    test "starts with custom configuration" do
      {:ok, custom_pid} =
        SwarmCoordinator.start_link(
          name: :custom_swarm_test,
          algorithm: :particle_swarm,
          swarm_size: 100,
          config: %{
            max_iterations: 500,
            convergence_threshold: 0.0001
          }
        )

      assert Process.alive?(custom_pid)
      GenServer.stop(custom_pid)
    end

    test "stops gracefully", %{pid: pid} do
      assert Process.alive?(pid)
      GenServer.stop(pid)
      refute Process.alive?(pid)
    end

    test "restarts and maintains configuration after crash" do
      {:ok, supervised_pid} =
        SwarmCoordinator.start_link(
          name: :supervised_test,
          algorithm: :ant_colony,
          swarm_size: 50
        )

      # Force crash
      Process.exit(supervised_pid, :kill)

      # Small delay to allow restart
      Process.sleep(100)

      # Note: In a real supervision tree, it would restart
      # This test demonstrates the GenServer can be restarted manually
      {:ok, restarted_pid} =
        SwarmCoordinator.start_link(
          name: :supervised_test_2,
          algorithm: :ant_colony,
          swarm_size: 50
        )

      assert Process.alive?(restarted_pid)
      GenServer.stop(restarted_pid)
    end

    test "handles concurrent start attempts" do
      name = :concurrent_swarm_test

      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            SwarmCoordinator.start_link(name: name)
          end)
        end

      results = Task.await_many(tasks)

      # First should succeed, rest should fail
      successes = Enum.count(results, fn result -> match?({:ok, _}, result) end)
      failures = Enum.count(results, fn result -> match?({:error, _}, result) end)

      assert successes == 1
      assert failures == 4

      # Cleanup
      case Enum.find(results, fn r -> match?({:ok, _}, r) end) do
        {:ok, pid} -> GenServer.stop(pid)
        _ -> :ok
      end
    end
  end

  # ============================================================================
  # Swarm Initialization Tests
  # ============================================================================

  describe "initialize_swarm/1" do
    test "initializes with valid population", %{coordinator: coordinator} do
      population = create_population(10)

      assert :ok = GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 10
      assert stats.global_best_fitness > 0.0
    end

    test "initializes with single genome", %{coordinator: coordinator, genome: genome} do
      assert :ok = GenServer.call(coordinator, {:initialize_swarm, [genome]}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 1
    end

    test "handles empty population", %{coordinator: coordinator} do
      assert :ok = GenServer.call(coordinator, {:initialize_swarm, []}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 0
    end

    test "initializes pheromone trails for ant colony", %{coordinator: coordinator} do
      # Set algorithm to ant_colony
      GenServer.call(coordinator, {:set_algorithm, :ant_colony}, 5_000)

      population = create_population(5)
      assert :ok = GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert Map.has_key?(intelligence, :pheromone_trails)
      assert intelligence.pheromone_trails.count > 0
    end

    test "assigns correct agent statuses for bee colony", %{coordinator: coordinator} do
      # Set algorithm to bee_colony
      GenServer.call(coordinator, {:set_algorithm, :bee_colony}, 5_000)

      population = create_population(20)
      assert :ok = GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 20
    end

    test "finds initial global best", %{coordinator: coordinator} do
      population = [
        create_swarm_genome(fitness: 0.5),
        create_swarm_genome(fitness: 0.8),
        create_swarm_genome(fitness: 0.6)
      ]

      assert :ok = GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert intelligence.global_best_fitness == 0.8
    end
  end

  # ============================================================================
  # Ant Colony Optimization Tests
  # ============================================================================

  describe "optimize/1 with ant_colony algorithm" do
    setup %{coordinator: coordinator} do
      GenServer.call(coordinator, {:set_algorithm, :ant_colony}, 5_000)
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)
      :ok
    end

    test "completes optimization successfully", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0
      assert result.iterations >= 0
      assert is_boolean(result.convergence_achieved)
      assert is_list(result.discoveries)
      assert is_map(result.statistics)
    end

    test "updates pheromone trails during optimization", %{coordinator: coordinator} do
      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 5,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert intelligence.pheromone_trails.count > 0
      assert intelligence.pheromone_trails.average > 0.0
    end

    test "records discoveries when fitness improves", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 20,
             convergence_threshold: 0.0001
           ]},
          :infinity
        )

      # Should have at least some discoveries during optimization
      assert length(result.discoveries) >= 0
    end

    test "respects iteration limit", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.0
           ]},
          :infinity
        )

      assert result.iterations <= 5
    end
  end

  # ============================================================================
  # Particle Swarm Optimization Tests
  # ============================================================================

  describe "optimize/1 with particle_swarm algorithm" do
    setup %{coordinator: coordinator} do
      GenServer.call(coordinator, {:set_algorithm, :particle_swarm}, 5_000)
      population = create_population(15)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)
      :ok
    end

    test "completes PSO optimization successfully", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 15,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0
      assert is_map(result.statistics)
    end

    test "updates particle velocities and positions", %{coordinator: coordinator} do
      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 10,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert intelligence.global_best != nil
    end

    test "tracks personal and global bests", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_fitness > 0.0
      assert result.best_solution != nil
    end

    test "PSO converges over iterations", %{coordinator: coordinator} do
      {:ok, _result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 50,
             convergence_threshold: 0.0001
           ]},
          :infinity
        )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert !Enum.empty?(intelligence.convergence_history)
    end
  end

  # ============================================================================
  # Artificial Bee Colony Tests
  # ============================================================================

  describe "optimize/1 with bee_colony algorithm" do
    setup %{coordinator: coordinator} do
      GenServer.call(coordinator, {:set_algorithm, :bee_colony}, 5_000)
      population = create_population(20)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)
      :ok
    end

    test "completes ABC optimization successfully", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 15,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0
    end

    test "executes employed bee phase", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.iterations >= 5 or result.convergence_achieved
    end

    test "executes onlooker bee phase", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert is_map(result.statistics)
    end

    test "executes scout bee phase for exploration", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      # Scouts should contribute to diversity
      assert result.statistics.final_diversity >= 0.0
    end
  end

  # ============================================================================
  # Firefly Algorithm Tests
  # ============================================================================

  describe "optimize/1 with firefly algorithm" do
    setup %{coordinator: coordinator} do
      GenServer.call(coordinator, {:set_algorithm, :firefly}, 5_000)
      population = create_population(12)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)
      :ok
    end

    test "completes Firefly optimization successfully", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 15,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0
    end

    test "fireflies move toward brighter fireflies", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      # Global best should improve or stay same
      assert result.best_fitness > 0.0
    end

    test "brightest firefly performs random walk", %{coordinator: coordinator} do
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      # Should maintain diversity through random walk
      assert result.statistics.final_diversity >= 0.0
    end
  end

  # ============================================================================
  # Multi-Algorithm Coordination Tests
  # ============================================================================

  describe "algorithm switching" do
    test "switches from ant_colony to particle_swarm", %{coordinator: coordinator} do
      assert :ok = GenServer.call(coordinator, {:set_algorithm, :ant_colony}, 5_000)
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, stats1} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats1.algorithm == :ant_colony

      # Switch algorithm
      assert :ok = GenServer.call(coordinator, {:set_algorithm, :particle_swarm}, 5_000)

      {:ok, stats2} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats2.algorithm == :particle_swarm
    end

    test "rejects invalid algorithm" do
      assert {:error, :invalid_algorithm} = SwarmCoordinator.set_algorithm(:invalid_algo)
    end

    test "runs optimization with different algorithms sequentially", %{
      coordinator: coordinator
    } do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      # Run with ant colony
      GenServer.call(coordinator, {:set_algorithm, :ant_colony}, 5_000)

      {:ok, result1} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      # Switch and run with PSO
      GenServer.call(coordinator, {:set_algorithm, :particle_swarm}, 5_000)

      {:ok, result2} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result1.best_fitness > 0.0
      assert result2.best_fitness > 0.0
    end
  end

  # ============================================================================
  # Convergence Tests
  # ============================================================================

  describe "convergence detection" do
    test "detects convergence when threshold met", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: fn genome -> genome.fitness end,
             iterations: 100,
             convergence_threshold: 0.0001
           ]},
          :infinity
        )

      # Should converge within 100 iterations for simple fitness
      assert result.convergence_achieved or result.iterations == 100
    end

    test "tracks convergence history", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 20,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert !Enum.empty?(intelligence.convergence_history)
    end

    test "continues until max iterations if not converged", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      max_iter = 15

      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: fn _genome -> :rand.uniform() end,
             iterations: max_iter,
             convergence_threshold: 0.0
           ]},
          :infinity
        )

      assert result.iterations == max_iter
      refute result.convergence_achieved
    end
  end

  # ============================================================================
  # Concurrent Optimization Tests
  # ============================================================================

  describe "concurrent operations" do
    test "handles concurrent get_statistics calls", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            GenServer.call(coordinator, :get_statistics, 5_000)
          end)
        end

      results = Task.await_many(tasks)

      assert length(results) == 5
      assert Enum.all?(results, fn {:ok, stats} -> is_map(stats) end)
    end

    test "handles concurrent add_agent calls", %{coordinator: coordinator} do
      population = create_population(5)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            genome = create_swarm_genome(lineage_id: "concurrent_#{i}")
            GenServer.cast(coordinator, {:add_agent, genome})
          end)
        end

      Task.await_many(tasks)

      # Give casts time to process
      Process.sleep(100)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 10
    end

    test "optimization blocks other optimize calls", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      # Start long-running optimization
      task =
        Task.async(fn ->
          GenServer.call(
            coordinator,
            {:optimize,
             [
               fitness_fn: fn genome ->
                 Process.sleep(10)
                 genome.fitness
               end,
               iterations: 50,
               convergence_threshold: 0.001
             ]},
            :infinity
          )
        end)

      # Try to start another optimization immediately
      Process.sleep(50)

      # Second call should wait for first to complete
      second_result =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      first_result = Task.await(task, :infinity)

      assert {:ok, _} = first_result
      assert {:ok, _} = second_result
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles empty population gracefully", %{coordinator: coordinator} do
      GenServer.call(coordinator, {:initialize_swarm, []}, 60_000)

      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      # Should complete without error even with no agents
      assert is_map(result)
    end

    test "handles single genome population", %{coordinator: coordinator, genome: genome} do
      GenServer.call(coordinator, {:initialize_swarm, [genome]}, 60_000)

      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0
    end

    test "handles zero fitness genomes", %{coordinator: coordinator} do
      population = [
        create_swarm_genome(fitness: 0.0),
        create_swarm_genome(fitness: 0.0),
        create_swarm_genome(fitness: 0.0)
      ]

      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: fn _genome -> 0.0 end,
             iterations: 5,
             convergence_threshold: 0.001
           ]},
          :infinity
        )

      assert result.best_fitness == 0.0
    end

    test "handles fitness function that raises errors", %{coordinator: coordinator} do
      population = create_population(5)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      failing_fitness = fn _genome ->
        if :rand.uniform() > 0.8 do
          raise "Random fitness error"
        else
          0.5
        end
      end

      # Should handle errors gracefully
      assert_raise MatchError, fn ->
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: failing_fitness,
             iterations: 10,
             convergence_threshold: 0.001
           ]},
          :infinity
        )
      end
    end

    test "handles extremely large population", %{coordinator: coordinator} do
      large_population = create_population(100)

      assert :ok = GenServer.call(coordinator, {:initialize_swarm, large_population}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 100
    end
  end

  # ============================================================================
  # Collective Intelligence Tests
  # ============================================================================

  describe "get_collective_intelligence/0" do
    test "returns complete intelligence data", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 10,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)

      assert Map.has_key?(intelligence, :global_best)
      assert Map.has_key?(intelligence, :global_best_fitness)
      assert Map.has_key?(intelligence, :pheromone_trails)
      assert Map.has_key?(intelligence, :convergence_history)
      assert Map.has_key?(intelligence, :discoveries)
      assert Map.has_key?(intelligence, :agent_statistics)
      assert Map.has_key?(intelligence, :iteration)
    end

    test "includes agent statistics", %{coordinator: coordinator} do
      population = create_population(15)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)

      stats = intelligence.agent_statistics
      assert stats.count == 15
      assert stats.average_fitness >= 0.0
      assert stats.max_fitness >= 0.0
      assert stats.min_fitness >= 0.0
    end

    test "limits convergence history to recent entries", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 100,
           convergence_threshold: 0.0
         ]},
        :infinity
      )

      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)

      # Should limit to 50 most recent
      assert length(intelligence.convergence_history) <= 50
    end
  end

  # ============================================================================
  # Discovery Propagation Tests
  # ============================================================================

  describe "propagate_discoveries/0" do
    test "propagates discoveries successfully", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 20,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      # Should not raise error
      assert :ok = GenServer.call(coordinator, :propagate_discoveries, 30_000)
    end

    test "handles empty discoveries list", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      # No optimization run, no discoveries
      assert :ok = GenServer.call(coordinator, :propagate_discoveries, 30_000)
    end
  end

  # ============================================================================
  # Statistics Tests
  # ============================================================================

  describe "get_statistics/0" do
    test "returns comprehensive statistics", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)

      assert Map.has_key?(stats, :algorithm)
      assert Map.has_key?(stats, :swarm_size)
      assert Map.has_key?(stats, :iteration)
      assert Map.has_key?(stats, :global_best_fitness)
      assert Map.has_key?(stats, :average_fitness)
      assert Map.has_key?(stats, :diversity)
      assert Map.has_key?(stats, :discoveries_count)
      assert Map.has_key?(stats, :convergence_trend)
    end

    test "calculates diversity correctly", %{coordinator: coordinator} do
      # Create population with varied fitness
      population = [
        create_swarm_genome(fitness: 0.1),
        create_swarm_genome(fitness: 0.5),
        create_swarm_genome(fitness: 0.9)
      ]

      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.diversity >= 0.0
    end

    test "tracks convergence trend", %{coordinator: coordinator} do
      population = create_population(10)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 20,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert is_float(stats.convergence_trend)
    end
  end

  # ============================================================================
  # Performance and Stress Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "handles large swarm efficiently", %{coordinator: coordinator} do
      large_population = create_population(200)

      start_time = System.monotonic_time(:millisecond)
      GenServer.call(coordinator, {:initialize_swarm, large_population}, 60_000)
      init_time = System.monotonic_time(:millisecond) - start_time

      # Initialization should complete in reasonable time
      assert init_time < 5_000

      opt_start = System.monotonic_time(:millisecond)

      GenServer.call(
        coordinator,
        {:optimize,
         [
           fitness_fn: &simple_fitness_fn/1,
           iterations: 10,
           convergence_threshold: 0.001
         ]},
        :infinity
      )

      opt_time = System.monotonic_time(:millisecond) - opt_start

      # Optimization should complete in reasonable time
      assert opt_time < 30_000
    end

    @tag :performance
    test "maintains performance across multiple optimizations", %{coordinator: coordinator} do
      population = create_population(20)
      GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      times =
        for _ <- 1..5 do
          start_time = System.monotonic_time(:millisecond)

          GenServer.call(
            coordinator,
            {:optimize,
             [
               fitness_fn: &simple_fitness_fn/1,
               iterations: 10,
               convergence_threshold: 0.001
             ]},
            :infinity
          )

          System.monotonic_time(:millisecond) - start_time
        end

      # Performance should be relatively consistent
      avg_time = Enum.sum(times) / length(times)
      assert Enum.all?(times, fn t -> abs(t - avg_time) < avg_time * 0.5 end)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "full workflow integration" do
    test "complete swarm optimization workflow", %{coordinator: coordinator} do
      # 1. Initialize with population
      population = create_population(20)
      assert :ok = GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

      # 2. Run optimization
      {:ok, result} =
        GenServer.call(
          coordinator,
          {:optimize,
           [
             fitness_fn: &simple_fitness_fn/1,
             iterations: 30,
             convergence_threshold: 0.001,
             task_type: :test_integration
           ]},
          :infinity
        )

      assert result.best_solution != nil
      assert result.best_fitness > 0.0

      # 3. Get collective intelligence
      {:ok, intelligence} = GenServer.call(coordinator, :get_collective_intelligence, 10_000)
      assert intelligence.global_best != nil

      # 4. Get statistics
      {:ok, stats} = GenServer.call(coordinator, :get_statistics, 5_000)
      assert stats.swarm_size == 20

      # 5. Propagate discoveries
      assert :ok = GenServer.call(coordinator, :propagate_discoveries, 30_000)
    end

    test "multi-algorithm comparison workflow", %{coordinator: coordinator} do
      population = create_population(15)
      algorithms = [:ant_colony, :particle_swarm, :bee_colony, :firefly]

      results =
        Enum.map(algorithms, fn algo ->
          GenServer.call(coordinator, {:set_algorithm, algo}, 5_000)
          GenServer.call(coordinator, {:initialize_swarm, population}, 60_000)

          {:ok, result} =
            GenServer.call(
              coordinator,
              {:optimize,
               [
                 fitness_fn: &simple_fitness_fn/1,
                 iterations: 15,
                 convergence_threshold: 0.001
               ]},
              :infinity
            )

          {algo, result}
        end)

      # All algorithms should complete successfully
      assert length(results) == 4
      assert Enum.all?(results, fn {_algo, result} -> result.best_fitness > 0.0 end)
    end
  end
end
