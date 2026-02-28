defmodule Prismatic.AIAD.SelfEvolutionCoordinatorBench do
  @moduledoc """
  Benchee performance benchmarks for AIAD Self-Evolution Coordinator v2.0.0.

  Benchmarks all critical paths:
  - Status retrieval operations
  - Evolution cycle execution
  - Pattern propagation
  - Enhanced feature operations
  - Analytics compilation

  Run with: mix run test/prismatic/aiad/self_evolution_coordinator_bench.exs
  """

  alias Prismatic.AIAD.SelfEvolutionCoordinator

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("AIAD Self-Evolution Coordinator v2.0.0 - Performance Benchmarks")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Ensure coordinator is running
    ensure_coordinator_running()

    # Run benchmarks
    run_status_benchmarks()
    run_enhanced_feature_benchmarks()
    run_evolution_benchmarks()
    run_pattern_benchmarks()
    run_concurrent_benchmarks()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("Benchmarks Complete")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end

  defp ensure_coordinator_running do
    case Process.whereis(SelfEvolutionCoordinator) do
      nil ->
        {:ok, _pid} = SelfEvolutionCoordinator.start_link([])
        IO.puts("Started SelfEvolutionCoordinator for benchmarks")

      _pid ->
        IO.puts("SelfEvolutionCoordinator already running")
    end
  end

  defp run_status_benchmarks do
    IO.puts("\n--- Status Retrieval Benchmarks ---\n")

    Benchee.run(
      %{
        "get_status" => fn -> SelfEvolutionCoordinator.get_status() end,
        "get_trigger_status" => fn -> SelfEvolutionCoordinator.get_trigger_status() end,
        "get_mycelial_visualization" => fn ->
          SelfEvolutionCoordinator.get_mycelial_network_visualization()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      reduction_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  defp run_enhanced_feature_benchmarks do
    IO.puts("\n--- Enhanced Feature Benchmarks ---\n")

    Benchee.run(
      %{
        "get_adaptive_mutation_status" => fn ->
          SelfEvolutionCoordinator.get_adaptive_mutation_status()
        end,
        "get_species_analysis" => fn ->
          SelfEvolutionCoordinator.get_species_analysis()
        end,
        "get_island_model_status" => fn ->
          SelfEvolutionCoordinator.get_island_model_status()
        end,
        "get_symbiotic_analysis" => fn ->
          SelfEvolutionCoordinator.get_symbiotic_analysis()
        end,
        "get_evolution_learning_status" => fn ->
          SelfEvolutionCoordinator.get_evolution_learning_status()
        end,
        "get_enhanced_analytics" => fn ->
          SelfEvolutionCoordinator.get_enhanced_analytics()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      reduction_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  defp run_evolution_benchmarks do
    IO.puts("\n--- Evolution Operation Benchmarks ---\n")

    Benchee.run(
      %{
        "evolve_ecosystem_quick" => fn ->
          SelfEvolutionCoordinator.evolve_ecosystem(force: true, generations: 1)
        end,
        "evolve_agents" => fn ->
          SelfEvolutionCoordinator.evolve_agents(force: true)
        end,
        "trigger_island_migration" => fn ->
          SelfEvolutionCoordinator.trigger_island_migration()
        end,
        "train_evolution_model" => fn ->
          SelfEvolutionCoordinator.train_evolution_model()
        end,
        "sync_registries" => fn ->
          SelfEvolutionCoordinator.sync_registries()
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  defp run_pattern_benchmarks do
    IO.puts("\n--- Pattern Operation Benchmarks ---\n")

    small_patterns = [
      %{type: :capability_pattern, fitness: 0.8}
    ]

    medium_patterns =
      for i <- 1..5 do
        %{type: :capability_pattern, fitness: 0.7 + i * 0.02}
      end

    large_patterns =
      for i <- 1..20 do
        %{type: :capability_pattern, fitness: 0.5 + i * 0.02}
      end

    Benchee.run(
      %{
        "inject_1_pattern" => fn ->
          SelfEvolutionCoordinator.inject_patterns(small_patterns)
        end,
        "inject_5_patterns" => fn ->
          SelfEvolutionCoordinator.inject_patterns(medium_patterns)
        end,
        "inject_20_patterns" => fn ->
          SelfEvolutionCoordinator.inject_patterns(large_patterns)
        end,
        "propagate_patterns" => fn ->
          SelfEvolutionCoordinator.propagate_patterns(threshold: 0.7)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  defp run_concurrent_benchmarks do
    IO.puts("\n--- Concurrent Access Benchmarks ---\n")

    Benchee.run(
      %{
        "10_concurrent_status_calls" => fn ->
          tasks =
            for _ <- 1..10 do
              Task.async(fn -> SelfEvolutionCoordinator.get_status() end)
            end

          Task.await_many(tasks, 5000)
        end,
        "10_concurrent_mixed_calls" => fn ->
          tasks = [
            Task.async(fn -> SelfEvolutionCoordinator.get_status() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_trigger_status() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_adaptive_mutation_status() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_species_analysis() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_island_model_status() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_symbiotic_analysis() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_evolution_learning_status() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_enhanced_analytics() end),
            Task.async(fn -> SelfEvolutionCoordinator.get_mycelial_network_visualization() end),
            Task.async(fn -> SelfEvolutionCoordinator.sync_registries() end)
          ]

          Task.await_many(tasks, 5000)
        end,
        "sequential_full_cycle" => fn ->
          SelfEvolutionCoordinator.get_status()
          SelfEvolutionCoordinator.get_adaptive_mutation_status()
          SelfEvolutionCoordinator.get_species_analysis()
          SelfEvolutionCoordinator.get_island_model_status()
          SelfEvolutionCoordinator.get_symbiotic_analysis()
          SelfEvolutionCoordinator.get_evolution_learning_status()
          SelfEvolutionCoordinator.get_enhanced_analytics()
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end
end

# Run benchmarks if called directly
Prismatic.AIAD.SelfEvolutionCoordinatorBench.run()
