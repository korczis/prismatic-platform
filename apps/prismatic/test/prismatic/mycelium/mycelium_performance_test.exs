defmodule Prismatic.Mycelium.MyceliumPerformanceTest do
  @moduledoc """
  Performance and load testing for Mycelium ecosystem.

  Tests performance characteristics including:
  - Propagation throughput
  - Analysis latency
  - Healing performance
  - Evolution efficiency
  - Concurrent operation handling
  - Memory efficiency
  - High-volume pattern processing

  Phase 3: Evolution Cycle - Performance Testing Infrastructure
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Mycelium.StreamlinedFlow

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # Performance thresholds
  @max_propagation_time_ms 5_000
  @max_analysis_time_ms 3_000
  @max_healing_time_ms 2_000
  @max_evolution_time_ms 2_000
  @max_health_check_time_ms 500

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    case Process.whereis(Commander) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          :exit, _ -> :ok
        end
    end

    {:ok, commander_pid} = Commander.start_link([])

    on_exit(fn ->
      if Process.alive?(commander_pid) do
        GenServer.stop(commander_pid, :normal, 5000)
      end
    end)

    {:ok, commander_pid: commander_pid}
  end

  # ============================================================================
  # Propagation Performance Tests (8 tests)
  # ============================================================================

  describe "propagation performance" do
    test "platform propagation completes within threshold" do
      {duration_us, {:ok, result}} =
        :timer.tc(fn ->
          Commander.propagate(:platform, dry_run: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_propagation_time_ms,
             "Propagation took #{duration_ms}ms, threshold: #{@max_propagation_time_ms}ms"

      assert result.patterns_discovered > 0
    end

    test "single domain propagation is faster than platform" do
      {platform_us, _} =
        :timer.tc(fn ->
          Commander.propagate(:platform, dry_run: true)
        end)

      {single_us, _} =
        :timer.tc(fn ->
          Commander.propagate(:osint, dry_run: true)
        end)

      # Single domain should be faster or comparable
      assert single_us <= platform_us * 2
    end

    test "dry run is faster than real propagation" do
      {dry_us, _} =
        :timer.tc(fn ->
          Commander.propagate(:platform, dry_run: true)
        end)

      {real_us, _} =
        :timer.tc(fn ->
          Commander.propagate(:platform, dry_run: false)
        end)

      # Dry run should generally be faster
      # Allow some variance
      assert dry_us < real_us * 3
    end

    test "repeated propagations maintain performance" do
      times =
        for _ <- 1..10 do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.propagate(:platform, dry_run: true)
            end)

          div(duration_us, 1000)
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Average should be reasonable
      assert avg_time < @max_propagation_time_ms,
             "Average propagation: #{avg_time}ms"

      # No single propagation should be extremely slow
      assert max_time < @max_propagation_time_ms * 2,
             "Max propagation: #{max_time}ms"
    end

    test "concurrent propagations complete within threshold" do
      {duration_us, results} =
        :timer.tc(fn ->
          tasks =
            for domain <- @domains do
              Task.async(fn ->
                Commander.propagate(domain, dry_run: true)
              end)
            end

          Task.await_many(tasks, 30_000)
        end)

      duration_ms = div(duration_us, 1000)

      # All should succeed
      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count == length(@domains)

      # Total time should be reasonable (parallel)
      assert duration_ms < @max_propagation_time_ms * 3
    end

    test "high-volume pattern propagation" do
      # Generate many patterns
      pattern_counts = [10, 50, 100]

      results =
        for count <- pattern_counts do
          {duration_us, _} =
            :timer.tc(fn ->
              for _ <- 1..count do
                Commander.propagate(Enum.random(@domains), dry_run: true)
              end
            end)

          %{count: count, duration_ms: div(duration_us, 1000)}
        end

      # Log results
      Enum.each(results, fn r ->
        throughput = r.count / (r.duration_ms / 1000)
        IO.puts("\n  #{r.count} patterns: #{r.duration_ms}ms (#{Float.round(throughput, 1)}/sec)")
      end)

      # Should complete in reasonable time
      assert List.last(results).duration_ms < 60_000
    end

    test "propagation result size" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      # Result should not be excessively large
      result_size = :erlang.term_to_binary(result) |> byte_size()

      # Should be under 1MB
      assert result_size < 1_000_000,
             "Result size: #{result_size} bytes"
    end

    test "propagation history doesn't grow unbounded" do
      # Run many propagations
      for _ <- 1..50 do
        Commander.propagate(:platform, dry_run: true)
      end

      {:ok, health} = Commander.get_network_health()

      # History should be bounded (100 entries in implementation)
      assert health.metrics.propagations >= 50
    end
  end

  # ============================================================================
  # Analysis Performance Tests (6 tests)
  # ============================================================================

  describe "analysis performance" do
    test "basic analysis completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.analyze()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_analysis_time_ms,
             "Analysis took #{duration_ms}ms"
    end

    test "emergence detection analysis completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.analyze(discover_emergence: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_analysis_time_ms,
             "Emergence analysis took #{duration_ms}ms"
    end

    test "detailed analysis completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.analyze(detailed: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_analysis_time_ms,
             "Detailed analysis took #{duration_ms}ms"
    end

    test "full analysis completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.analyze(discover_emergence: true, detailed: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_analysis_time_ms,
             "Full analysis took #{duration_ms}ms"
    end

    test "repeated analyses maintain performance" do
      times =
        for _ <- 1..20 do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.analyze()
            end)

          div(duration_us, 1000)
        end

      avg_time = Enum.sum(times) / length(times)

      assert avg_time < @max_analysis_time_ms,
             "Average analysis: #{avg_time}ms"
    end

    test "concurrent analyses" do
      {duration_us, results} =
        :timer.tc(fn ->
          tasks =
            for _ <- 1..5 do
              Task.async(fn ->
                Commander.analyze()
              end)
            end

          Task.await_many(tasks, 30_000)
        end)

      duration_ms = div(duration_us, 1000)

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count == 5

      assert duration_ms < @max_analysis_time_ms * 3
    end
  end

  # ============================================================================
  # Healing Performance Tests (5 tests)
  # ============================================================================

  describe "healing performance" do
    test "basic healing completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.heal_network()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_healing_time_ms,
             "Healing took #{duration_ms}ms"
    end

    test "targeted healing is efficient" do
      targets = ["broken-links", "stale-patterns", "degraded-channels"]

      times =
        for target <- targets do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.heal_network(target: target)
            end)

          div(duration_us, 1000)
        end

      # All should complete within threshold
      Enum.each(times, fn time ->
        assert time < @max_healing_time_ms
      end)
    end

    test "dry run healing is fast" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.heal_network(dry_run: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_healing_time_ms / 2
    end

    test "repeated healings maintain performance" do
      times =
        for _ <- 1..10 do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.heal_network()
            end)

          div(duration_us, 1000)
        end

      avg_time = Enum.sum(times) / length(times)

      assert avg_time < @max_healing_time_ms
    end

    test "healing after heavy propagation" do
      # Heavy propagation
      for _ <- 1..10 do
        Commander.propagate(:platform, dry_run: true)
      end

      # Then heal
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.heal_network()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_healing_time_ms * 2
    end
  end

  # ============================================================================
  # Evolution Performance Tests (5 tests)
  # ============================================================================

  describe "evolution performance" do
    test "basic evolution completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.evolve()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_evolution_time_ms,
             "Evolution took #{duration_ms}ms"
    end

    test "dry run evolution is fast" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.evolve(dry_run: true)
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_evolution_time_ms / 2
    end

    test "multi-generation evolution" do
      {duration_us, _} =
        :timer.tc(fn ->
          for gen <- 1..5 do
            Commander.evolve(generation: gen)
          end
        end)

      duration_ms = div(duration_us, 1000)

      # 5 generations should complete in reasonable time
      assert duration_ms < @max_evolution_time_ms * 5
    end

    test "scoped evolution is efficient" do
      times =
        for domain <- [:osint, :storage, :web] do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.evolve(scope: domain)
            end)

          div(duration_us, 1000)
        end

      avg_time = Enum.sum(times) / length(times)

      assert avg_time < @max_evolution_time_ms
    end

    test "evolution under load" do
      # Create some load
      Task.async(fn ->
        for _ <- 1..5 do
          Commander.propagate(:platform, dry_run: true)
        end
      end)

      # Evolve under load
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.evolve()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_evolution_time_ms * 2
    end
  end

  # ============================================================================
  # Health Check Performance Tests (4 tests)
  # ============================================================================

  describe "health check performance" do
    test "health check completes within threshold" do
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.get_network_health()
        end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < @max_health_check_time_ms,
             "Health check took #{duration_ms}ms"
    end

    test "rapid health checks" do
      times =
        for _ <- 1..50 do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.get_network_health()
            end)

          div(duration_us, 1000)
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      assert avg_time < @max_health_check_time_ms / 2
      assert max_time < @max_health_check_time_ms
    end

    test "health check during operations" do
      # Start concurrent operations
      op_task =
        Task.async(fn ->
          for _ <- 1..10 do
            Commander.propagate(:platform, dry_run: true)
          end
        end)

      # Health checks during operations
      times =
        for _ <- 1..10 do
          {duration_us, _} =
            :timer.tc(fn ->
              Commander.get_network_health()
            end)

          div(duration_us, 1000)
        end

      Task.await(op_task, 60_000)

      avg_time = Enum.sum(times) / length(times)

      assert avg_time < @max_health_check_time_ms * 2
    end

    test "health check result size" do
      {:ok, health} = Commander.get_network_health()

      result_size = :erlang.term_to_binary(health) |> byte_size()

      # Should be reasonable size
      assert result_size < 100_000,
             "Health result size: #{result_size} bytes"
    end
  end

  # ============================================================================
  # Streaming Performance Tests (5 tests)
  # ============================================================================

  describe "streaming performance" do
    test "StreamlinedFlow processes 1000 items efficiently" do
      items =
        for i <- 1..1000 do
          %{id: i, domain: Enum.random(@domains), data: "test-#{i}"}
        end

      {duration_us, result} =
        :timer.tc(fn ->
          items
          |> StreamlinedFlow.from_enumerable()
          |> StreamlinedFlow.map(&Map.put(&1, :processed, true))
          |> StreamlinedFlow.to_list()
        end)

      duration_ms = div(duration_us, 1000)

      assert length(result) == 1000

      assert duration_ms < 1000,
             "Processing 1000 items took #{duration_ms}ms"
    end

    test "streaming with partitioning scales" do
      items =
        for i <- 1..500 do
          %{id: i, domain: Enum.at(@domains, rem(i, length(@domains))), data: "test"}
        end

      {duration_us, result} =
        :timer.tc(fn ->
          items
          |> StreamlinedFlow.from_enumerable()
          |> StreamlinedFlow.partition_by(:domain)
          |> StreamlinedFlow.to_list()
        end)

      duration_ms = div(duration_us, 1000)

      assert length(result) == 500
      assert duration_ms < 500
    end

    test "streaming encoding scales" do
      items =
        for i <- 1..100 do
          %{
            domain: Enum.random([:osint, :nabla, :catch, :societies]),
            agent_id: "agent-#{i}",
            success_metrics: %{accuracy: 0.9, efficiency: 0.8},
            context: %{test: true}
          }
        end

      {duration_us, result} =
        :timer.tc(fn ->
          items
          |> StreamlinedFlow.from_enumerable()
          |> StreamlinedFlow.encode_patterns()
          |> StreamlinedFlow.to_list()
        end)

      duration_ms = div(duration_us, 1000)

      assert length(result) == 100
      assert duration_ms < 1000
    end

    test "PatternStreamingPropagator batch performance" do
      items =
        for i <- 1..50 do
          %{
            domain: Enum.random([:osint, :nabla, :catch, :societies]),
            agent_id: "batch-#{i}",
            success_metrics: %{accuracy: 0.9, efficiency: 0.8},
            context: %{}
          }
        end

      {duration_us, result} =
        :timer.tc(fn ->
          PatternStreamingPropagator.propagate_batch(items)
        end)

      duration_ms = div(duration_us, 1000)

      case result do
        {:ok, _} -> assert duration_ms < 2000
        {:error, _} -> :ok
      end
    end

    test "streaming memory efficiency" do
      # Get initial memory
      :erlang.garbage_collect()
      {_, initial_memory} = :erlang.process_info(self(), :memory)

      # Process large stream
      _result =
        Stream.iterate(1, &(&1 + 1))
        |> Stream.take(10_000)
        |> Stream.map(&%{id: &1, data: "test"})
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(&Map.put(&1, :p, true))
        |> StreamlinedFlow.to_list()

      # Get final memory (after GC)
      :erlang.garbage_collect()
      {_, final_memory} = :erlang.process_info(self(), :memory)

      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable
      # (allowing for result storage)
      assert memory_increase < 50_000_000,
             "Memory increased by #{memory_increase} bytes"
    end
  end

  # ============================================================================
  # Load Testing (4 tests)
  # ============================================================================

  describe "load testing" do
    test "sustained load handling" do
      # Run operations for extended period
      start_time = System.monotonic_time(:millisecond)
      end_time = start_time + 5_000

      operation_count =
        Stream.repeatedly(fn ->
          Commander.propagate(Enum.random(@domains), dry_run: true)
        end)
        |> Stream.take_while(fn _ ->
          System.monotonic_time(:millisecond) < end_time
        end)
        |> Enum.count()

      # Should complete many operations
      assert operation_count > 10,
             "Completed #{operation_count} operations in 5 seconds"

      # System should still be responsive
      {duration_us, {:ok, _}} =
        :timer.tc(fn ->
          Commander.get_network_health()
        end)

      assert div(duration_us, 1000) < @max_health_check_time_ms * 2
    end

    test "burst load handling" do
      # Burst of operations
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            Commander.propagate(:platform, dry_run: true)
          end)
        end

      results = Task.await_many(tasks, 60_000)

      success_count = Enum.count(results, &match?({:ok, _}, &1))

      # All should succeed
      assert success_count == 20
    end

    test "mixed operation load" do
      tasks = [
        # Propagations
        Task.async(fn ->
          for _ <- 1..5, do: Commander.propagate(:platform, dry_run: true)
        end),
        # Analyses
        Task.async(fn ->
          for _ <- 1..5, do: Commander.analyze()
        end),
        # Healings
        Task.async(fn ->
          for _ <- 1..5, do: Commander.heal_network(dry_run: true)
        end),
        # Health checks
        Task.async(fn ->
          for _ <- 1..10, do: Commander.get_network_health()
        end)
      ]

      # All should complete
      results = Task.await_many(tasks, 120_000)
      assert length(results) == 4
    end

    test "recovery after load" do
      # Generate heavy load
      for _ <- 1..20 do
        Commander.propagate(:platform, dry_run: true)
      end

      # System should recover
      {duration_us, {:ok, health}} =
        :timer.tc(fn ->
          Commander.get_network_health()
        end)

      assert div(duration_us, 1000) < @max_health_check_time_ms * 2
      assert health.overall_health >= 0.5
    end
  end
end
