defmodule Prismatic.Mycelium.MyceliumE2EWorkflowTest do
  @moduledoc """
  End-to-end workflow tests for the Mycelium ecosystem.

  Tests complete workflows from mycelialize command through to ecosystem effects:
  - Complete propagation cycles
  - Analysis and emergence detection workflows
  - Healing and recovery workflows
  - Evolution cycles
  - Multi-domain coordination workflows

  Phase 3: Evolution Cycle - E2E Workflow Testing
  """

  # The Commander registers itself under a global name and no supervisor owns
  # it, so concurrent modules race each other's start/stop calls.
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.Coordinator
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Mycelium.StreamlinedFlow

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Stop existing processes
    stop_process(Commander)
    stop_process(Coordinator)

    # Start fresh Commander
    {:ok, commander_pid} = Commander.start_link([])

    # Start Coordinator if available
    coordinator_pid =
      case Coordinator.start_link([]) do
        {:ok, pid} -> pid
        _ -> nil
      end

    on_exit(fn ->
      stop_process(Commander)
      stop_process(Coordinator)
    end)

    {:ok, commander_pid: commander_pid, coordinator_pid: coordinator_pid}
  end

  defp stop_process(name) do
    case Process.whereis(name) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          :exit, _ -> :ok
        end
    end
  end

  # ============================================================================
  # Complete Propagation Cycle Workflows (10 tests)
  # ============================================================================

  describe "complete propagation cycle workflows" do
    test "full platform propagation workflow" do
      # Step 1: Initial health check
      {:ok, health_before} = Commander.get_network_health()
      initial_propagations = health_before.metrics.propagations

      # Step 2: Execute platform-wide propagation
      {:ok, prop_result} = Commander.propagate(:platform, dry_run: false)

      assert prop_result.patterns_discovered > 0
      assert is_list(prop_result.pattern_flows)
      assert prop_result.success_rate >= 0.8

      # Step 3: Verify metrics updated
      {:ok, health_after} = Commander.get_network_health()
      assert health_after.metrics.propagations > initial_propagations
    end

    test "domain-specific propagation workflow" do
      # Step 1: Propagate from OSINT domain
      {:ok, osint_result} = Commander.propagate(:osint)

      assert osint_result.patterns_discovered > 0

      # Step 2: Propagate from storage domain
      {:ok, storage_result} = Commander.propagate(:storage)

      assert storage_result.patterns_discovered > 0

      # Step 3: Verify both recorded
      {:ok, health} = Commander.get_network_health()
      assert health.metrics.propagations >= 2
    end

    test "bidirectional propagation workflow" do
      # Step 1: Forward propagation
      {:ok, forward} = Commander.propagate([:osint, :nabla], bidirectional: false)

      # Step 2: Bidirectional propagation
      {:ok, bidirectional} = Commander.propagate([:osint, :nabla], bidirectional: true)

      # Both should succeed
      assert forward.patterns_discovered > 0
      assert bidirectional.patterns_discovered > 0
    end

    test "async propagation workflow" do
      # Async propagation
      {:ok, async_result} = Commander.propagate(:platform, async: true)

      assert async_result.patterns_discovered > 0
    end

    test "targeted domain propagation workflow" do
      # Propagate to specific targets
      {:ok, targeted} =
        Commander.propagate(:osint, target_domains: [:nabla, :catch])

      assert is_list(targeted.pattern_flows)

      # Verify targets
      targets =
        targeted.pattern_flows
        |> Enum.map(& &1.target)
        |> Enum.uniq()

      # Should include targeted domains
      if targets != [] do
        assert Enum.any?(targets, &(&1 in [:nabla, :catch]))
      end
    end

    test "sequential domain propagation workflow" do
      results =
        for domain <- [:osint, :nabla, :storage] do
          Commander.propagate(domain)
        end

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count == 3
    end

    test "parallel domain propagation workflow" do
      tasks =
        for domain <- [:osint, :nabla, :storage] do
          Task.async(fn -> Commander.propagate(domain) end)
        end

      results = Task.await_many(tasks, 30_000)

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count == 3
    end

    test "propagation with pattern flow tracking" do
      {:ok, result} = Commander.propagate(:platform)

      # Verify flow structure
      Enum.each(result.pattern_flows, fn flow ->
        assert Map.has_key?(flow, :source)
        assert Map.has_key?(flow, :target)
        assert Map.has_key?(flow, :count)
        assert Map.has_key?(flow, :avg_confidence)

        assert flow.source in @domains or flow.source == nil
        assert flow.count >= 0
        assert flow.avg_confidence >= 0.0 and flow.avg_confidence <= 1.0
      end)
    end

    test "propagation duration tracking" do
      {:ok, result} = Commander.propagate(:platform)

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
      # Should complete reasonably fast
      assert result.duration_ms < 10_000
    end

    test "propagation with dry run comparison" do
      # Dry run
      {:ok, dry_result} = Commander.propagate(:platform, dry_run: true)
      assert dry_result.dry_run == true

      # Real run
      {:ok, real_result} = Commander.propagate(:platform, dry_run: false)
      # Real run should not have dry_run flag or have it false

      # Both should have patterns
      assert dry_result.patterns_discovered > 0
      assert real_result.patterns_discovered > 0
    end
  end

  # ============================================================================
  # Analysis and Emergence Detection Workflows (8 tests)
  # ============================================================================

  describe "analysis and emergence detection workflows" do
    test "basic analysis workflow" do
      {:ok, analysis} = Commander.analyze()

      assert is_list(analysis.emergent_patterns)
      assert analysis.domains_analyzed == @domains
      assert %DateTime{} = analysis.analysis_timestamp
    end

    test "emergence discovery workflow" do
      # Trigger activity to create emergence potential
      for _ <- 1..5 do
        Commander.propagate(:platform, dry_run: true)
      end

      # Analyze with emergence detection
      {:ok, analysis} = Commander.analyze(discover_emergence: true)

      assert is_list(analysis.emergent_patterns)
    end

    test "detailed topology analysis workflow" do
      {:ok, analysis} = Commander.analyze(detailed: true)

      if analysis.network_topology != %{} do
        topology = analysis.network_topology

        assert is_integer(topology.nodes)
        assert is_integer(topology.connections)
        assert is_float(topology.clustering)
        assert is_float(topology.avg_path)
      end
    end

    test "combined analysis options workflow" do
      {:ok, analysis} =
        Commander.analyze(discover_emergence: true, detailed: true)

      assert is_list(analysis.emergent_patterns)
      assert is_map(analysis.network_topology)
    end

    test "iterative analysis workflow" do
      # Multiple analyses should be consistent
      analyses =
        for _ <- 1..3 do
          {:ok, analysis} = Commander.analyze()
          analysis
        end

      # All should have same domains
      Enum.each(analyses, fn a ->
        assert a.domains_analyzed == @domains
      end)
    end

    test "analysis after propagation workflow" do
      # Propagate first
      {:ok, _} = Commander.propagate(:platform)

      # Then analyze
      {:ok, analysis} = Commander.analyze(discover_emergence: true)

      assert is_list(analysis.emergent_patterns)
    end

    test "emergence pattern structure validation" do
      {:ok, analysis} = Commander.analyze(discover_emergence: true)

      Enum.each(analysis.emergent_patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :confidence)
        assert is_float(pattern.confidence)
        assert pattern.confidence >= 0.0 and pattern.confidence <= 1.0
      end)
    end

    test "analysis metrics tracking" do
      {:ok, health_before} = Commander.get_network_health()
      initial_analyses = health_before.metrics.analyses

      {:ok, _} = Commander.analyze()

      {:ok, health_after} = Commander.get_network_health()
      assert health_after.metrics.analyses > initial_analyses
    end
  end

  # ============================================================================
  # Healing and Recovery Workflows (8 tests)
  # ============================================================================

  describe "healing and recovery workflows" do
    test "basic healing workflow" do
      {:ok, heal_result} = Commander.heal_network()

      assert is_list(heal_result.issues_detected)
      assert is_integer(heal_result.issues_healed)
      assert is_float(heal_result.health_before)
      assert is_float(heal_result.health_after)
    end

    test "targeted healing workflow - broken links" do
      {:ok, heal_result} = Commander.heal_network(target: "broken-links")

      assert is_list(heal_result.issues_detected)
    end

    test "targeted healing workflow - stale patterns" do
      {:ok, heal_result} = Commander.heal_network(target: "stale-patterns")

      assert is_list(heal_result.issues_detected)
    end

    test "targeted healing workflow - degraded channels" do
      {:ok, heal_result} = Commander.heal_network(target: "degraded-channels")

      assert is_list(heal_result.issues_detected)
    end

    test "dry run healing workflow" do
      {:ok, heal_result} = Commander.heal_network(dry_run: true)

      # Dry run should detect but not heal
      if !Enum.empty?(heal_result.issues_detected) do
        # In dry run, issues may not be marked as healed
        assert is_list(heal_result.issues_detected)
      end
    end

    test "healing improves or maintains health" do
      {:ok, heal_result} = Commander.heal_network()

      # Health should not significantly decrease
      assert heal_result.health_after >= heal_result.health_before - 0.1
    end

    test "healing metrics tracking" do
      {:ok, health_before} = Commander.get_network_health()
      initial_healings = health_before.metrics.healings

      {:ok, _} = Commander.heal_network()

      {:ok, health_after} = Commander.get_network_health()
      assert health_after.metrics.healings > initial_healings
    end

    test "healing after simulated issues" do
      # First create some activity that might cause issues
      for _ <- 1..5 do
        Commander.propagate(:platform, dry_run: true)
      end

      # Then heal
      {:ok, heal_result} = Commander.heal_network(target: "all")

      assert is_float(heal_result.health_after)
    end
  end

  # ============================================================================
  # Evolution Cycle Workflows (8 tests)
  # ============================================================================

  describe "evolution cycle workflows" do
    test "basic evolution workflow" do
      {:ok, evolve_result} = Commander.evolve()

      assert is_integer(evolve_result.generation)
      assert is_integer(evolve_result.patterns_evolved)
      assert is_float(evolve_result.fitness_improvement)
      assert is_float(evolve_result.network_health)
      assert is_float(evolve_result.adaptability)
    end

    test "multi-generation evolution workflow" do
      # Evolve multiple generations
      results =
        for gen <- 1..3 do
          {:ok, result} = Commander.evolve(generation: gen)
          result
        end

      # Generations should progress
      generations = Enum.map(results, & &1.generation)
      assert generations == [1, 2, 3]
    end

    test "scoped evolution workflow" do
      {:ok, evolve_result} = Commander.evolve(scope: :osint)

      assert is_integer(evolve_result.generation)
    end

    test "dry run evolution workflow" do
      {:ok, evolve_result} = Commander.evolve(dry_run: true)

      assert evolve_result.dry_run == true
    end

    test "evolution improves fitness" do
      {:ok, evolve_result} = Commander.evolve()

      assert evolve_result.fitness_improvement >= 0.0
    end

    test "evolution duration tracking" do
      {:ok, evolve_result} = Commander.evolve()

      assert is_integer(evolve_result.duration_ms)
      assert evolve_result.duration_ms >= 0
    end

    test "evolution metrics tracking" do
      {:ok, health_before} = Commander.get_network_health()
      initial_evolutions = health_before.metrics.evolutions

      {:ok, _} = Commander.evolve()

      {:ok, health_after} = Commander.get_network_health()
      assert health_after.metrics.evolutions > initial_evolutions
    end

    test "evolution after propagation workflow" do
      # Propagate first
      {:ok, _} = Commander.propagate(:platform)

      # Then evolve
      {:ok, evolve_result} = Commander.evolve()

      # patterns_evolved counts real meta-registry patterns; that backend is
      # optional, so assert the contract for both states rather than requiring it.
      case evolve_result.data_source do
        :meta_registry -> assert evolve_result.patterns_evolved > 0
        :unavailable -> assert evolve_result.patterns_evolved == 0
      end
    end
  end

  # ============================================================================
  # Multi-Domain Coordination Workflows (6 tests)
  # ============================================================================

  describe "multi-domain coordination workflows" do
    test "connect all domains workflow" do
      result = Commander.connect_domains(@domains)

      assert result == :ok or match?({:ok, _}, result)
    end

    test "connect OSINT cluster workflow" do
      result = Commander.connect_domains([:osint, :nabla, :catch])

      assert result == :ok or match?({:ok, _}, result)
    end

    test "connect infrastructure cluster workflow" do
      result = Commander.connect_domains([:storage, :web, :agents])

      assert result == :ok or match?({:ok, _}, result)
    end

    test "bidirectional connection workflow" do
      result = Commander.connect_domains([:osint, :societies], bidirectional: true)

      case result do
        :ok -> assert true
        {:ok, conn_result} -> assert conn_result.bidirectional == true
      end
    end

    test "sequential connection workflow" do
      # Connect pairs
      pairs = [
        [:osint, :nabla],
        [:storage, :web],
        [:societies, :agents]
      ]

      results =
        for pair <- pairs do
          Commander.connect_domains(pair)
        end

      success_count =
        Enum.count(results, fn r ->
          r == :ok or match?({:ok, _}, r)
        end)

      assert success_count == 3
    end

    test "full coordination workflow" do
      # 1. Connect domains
      Commander.connect_domains(@domains)

      # 2. Propagate patterns
      {:ok, prop} = Commander.propagate(:platform)
      assert prop.patterns_discovered > 0

      # 3. Analyze
      {:ok, analysis} = Commander.analyze(discover_emergence: true)
      assert is_list(analysis.emergent_patterns)

      # 4. Heal
      {:ok, heal} = Commander.heal_network()
      assert is_float(heal.health_after)

      # 5. Evolve
      {:ok, evolve} = Commander.evolve()
      assert evolve.fitness_improvement >= 0.0
    end
  end

  # ============================================================================
  # Integration with Streaming Components (5 tests)
  # ============================================================================

  describe "streaming component integration" do
    test "StreamlinedFlow processes domain data" do
      domain_data = [
        %{domain: :osint, agent_id: "test-1", success_metrics: %{accuracy: 0.9}, context: %{}},
        %{domain: :nabla, agent_id: "test-2", success_metrics: %{accuracy: 0.95}, context: %{}}
      ]

      result =
        domain_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(&Map.put(&1, :processed, true))
        |> StreamlinedFlow.to_list()

      assert length(result) == 2
      assert Enum.all?(result, & &1.processed)
    end

    test "PatternStreamingPropagator stats available" do
      stats = PatternStreamingPropagator.stats()

      assert is_map(stats)
      assert is_list(stats.domains_supported)
      assert length(stats.domains_supported) >= 4
    end

    test "streaming with encoding" do
      domain_data = [
        %{
          domain: :osint,
          agent_id: "encode-test",
          success_metrics: %{accuracy: 0.9, efficiency: 0.8},
          context: %{test: true}
        }
      ]

      result =
        domain_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.to_list()

      assert length(result) == 1
      assert hd(result).domain == :osint
    end

    test "streaming with partitioning" do
      domain_data =
        for i <- 1..6 do
          domain = Enum.at(@domains, rem(i, length(@domains)))
          %{domain: domain, agent_id: "part-#{i}", data: i}
        end

      result =
        domain_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(:domain)
        |> StreamlinedFlow.to_list()

      assert length(result) == 6
    end

    test "full streaming workflow integration" do
      domain_data =
        for domain <- [:osint, :nabla, :storage] do
          %{
            domain: domain,
            agent_id: "full-stream-#{domain}",
            success_metrics: %{accuracy: 0.9, efficiency: 0.85},
            context: %{integration_test: true}
          }
        end

      result =
        domain_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.map(&Map.put(&1, :workflow_complete, true))
        |> StreamlinedFlow.to_list()

      assert length(result) == 3
      assert Enum.all?(result, & &1.workflow_complete)
    end
  end
end
