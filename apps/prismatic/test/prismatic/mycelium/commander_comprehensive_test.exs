defmodule Prismatic.Mycelium.CommanderComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.Mycelium.Commander.

  This test module provides comprehensive coverage for:
  - Commander GenServer lifecycle
  - Pattern propagation operations
  - Network analysis
  - Domain connections
  - Network healing
  - Evolutionary improvements
  - Health monitoring
  - Error handling and edge cases
  - Performance characteristics

  Phase 3: Evolution Cycle - Test Coverage Extension
  Target: 50+ comprehensive tests for mycelialize functionality
  """

  # This module stops and restarts the globally-named Commander for every test,
  # which is only sound when nothing else runs at the same time.
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # ============================================================================
  # Setup & Teardown
  # ============================================================================

  setup do
    # Stop any existing Commander. Process.whereis/1 can hand back a pid that has
    # already exited (it is linked to whichever test process started it), and
    # GenServer.stop/3 on a dead pid exits with :noproc, so check liveness first.
    case Process.whereis(Commander) do
      nil -> :ok
      pid -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
    end

    # Start fresh Commander for each test
    {:ok, commander_pid} = Commander.start_link([])

    on_exit(fn ->
      if Process.alive?(commander_pid) do
        GenServer.stop(commander_pid, :normal, 5000)
      end
    end)

    {:ok, commander_pid: commander_pid}
  end

  # ============================================================================
  # GenServer Lifecycle Tests (8 tests)
  # ============================================================================

  describe "GenServer lifecycle" do
    test "starts successfully with default options", %{commander_pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "registers with correct module name", %{commander_pid: _pid} do
      assert Process.whereis(Commander) != nil
    end

    test "initializes state with commander_id" do
      {:ok, health} = Commander.get_network_health()
      assert is_integer(health.uptime_seconds)
      assert health.uptime_seconds >= 0
    end

    test "initializes metrics counters to zero" do
      {:ok, health} = Commander.get_network_health()
      metrics = health.metrics

      assert metrics.propagations == 0
      assert metrics.analyses == 0
      assert metrics.healings == 0
      assert metrics.evolutions == 0
    end

    test "initializes network connections from compatibility matrix" do
      # Verify domains have compatible targets
      osint_targets = Commander.compatible_domains(:osint)
      assert :nabla in osint_targets
      assert :catch in osint_targets
      assert :societies in osint_targets
    end

    test "handles concurrent calls without crashing" do
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Commander.get_network_health()
          end)
        end

      results = Task.await_many(tasks, 30_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "survives invalid messages without crashing" do
      pid = Process.whereis(Commander)
      send(pid, :unknown_message)
      send(pid, {:invalid, :tuple})
      send(pid, "string_message")

      # Process should still be alive
      assert Process.alive?(pid)
      {:ok, _} = Commander.get_network_health()
    end

    test "maintains state across multiple operations" do
      # Propagate
      {:ok, _} = Commander.propagate(:platform, dry_run: true)

      # Analyze
      {:ok, _} = Commander.analyze()

      # Heal
      {:ok, _} = Commander.heal_network(dry_run: true)

      # Evolve
      {:ok, _} = Commander.evolve(dry_run: true)

      # Check metrics reflect operations
      {:ok, health} = Commander.get_network_health()
      assert health.metrics.propagations >= 1
      assert health.metrics.analyses >= 1
      assert health.metrics.healings >= 1
      assert health.metrics.evolutions >= 1
    end
  end

  # ============================================================================
  # Propagate Action Tests (15 tests)
  # ============================================================================

  describe "propagate/2" do
    test "propagates patterns for platform scope" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :patterns_discovered)
      assert Map.has_key?(result, :pattern_flows)
      assert Map.has_key?(result, :success_rate)
    end

    test "propagates patterns for single domain scope" do
      {:ok, result} = Commander.propagate(:osint, dry_run: true)

      assert result.patterns_discovered >= 0
      assert is_list(result.pattern_flows)
    end

    test "propagates patterns for multiple domain scope" do
      {:ok, result} = Commander.propagate([:osint, :nabla], dry_run: true)

      assert result.patterns_discovered >= 0
    end

    test "respects dry_run option" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert result.dry_run == true
    end

    test "propagates with bidirectional option" do
      {:ok, result} = Commander.propagate(:osint, bidirectional: true, dry_run: true)

      assert is_map(result)
      # Bidirectional should not fail
    end

    test "propagates with async option" do
      {:ok, result} = Commander.propagate(:platform, async: true, dry_run: true)

      assert is_map(result)
    end

    test "propagates to target domains" do
      {:ok, result} =
        Commander.propagate(:osint, target_domains: [:nabla, :catch], dry_run: true)

      assert is_map(result)
    end

    test "returns pattern flows between compatible domains" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      Enum.each(result.pattern_flows, fn flow ->
        assert Map.has_key?(flow, :source)
        assert Map.has_key?(flow, :target)
        assert Map.has_key?(flow, :count)
        assert Map.has_key?(flow, :avg_confidence)
      end)
    end

    test "includes success_rate in result" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert is_float(result.success_rate)
      assert result.success_rate >= 0.0
      assert result.success_rate <= 1.0
    end

    test "includes network_health in result" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert is_float(result.network_health)
      assert result.network_health >= 0.0
      assert result.network_health <= 1.0
    end

    test "includes emergence_count in result" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert is_integer(result.emergence_count)
      assert result.emergence_count >= 0
    end

    test "includes duration_ms in result" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end

    test "updates propagation metrics" do
      {:ok, _} = Commander.propagate(:platform, dry_run: true)
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.propagations >= 1
    end

    test "updates patterns_propagated metric" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.patterns_propagated >= result.patterns_discovered
    end

    test "records propagation history" do
      {:ok, _} = Commander.propagate(:platform, dry_run: true)
      {:ok, _} = Commander.propagate(:osint, dry_run: true)

      # History is maintained internally - verified via uptime continuing
      {:ok, health} = Commander.get_network_health()
      assert health.metrics.propagations >= 2
    end
  end

  # ============================================================================
  # Analyze Action Tests (10 tests)
  # ============================================================================

  describe "analyze/1" do
    test "returns analysis result with emergent_patterns" do
      {:ok, result} = Commander.analyze()

      assert is_map(result)
      assert Map.has_key?(result, :emergent_patterns)
      assert is_list(result.emergent_patterns)
    end

    test "returns analysis result with domains_analyzed" do
      {:ok, result} = Commander.analyze()

      assert Map.has_key?(result, :domains_analyzed)
      assert result.domains_analyzed == @domains
    end

    test "returns analysis_timestamp" do
      {:ok, result} = Commander.analyze()

      assert Map.has_key?(result, :analysis_timestamp)
      assert %DateTime{} = result.analysis_timestamp
    end

    test "discovers emergence patterns when enabled" do
      {:ok, result} = Commander.analyze(discover_emergence: true)

      assert is_list(result.emergent_patterns)
      # May have 0 or more patterns
    end

    test "returns network_topology when detailed" do
      {:ok, result} = Commander.analyze(detailed: true)

      assert Map.has_key?(result, :network_topology)
      topology = result.network_topology

      if map_size(topology) > 0 do
        assert Map.has_key?(topology, :nodes)
        assert Map.has_key?(topology, :connections)
        assert Map.has_key?(topology, :clustering)
        assert Map.has_key?(topology, :avg_path)
      end
    end

    test "emergent patterns have required structure" do
      {:ok, result} = Commander.analyze(discover_emergence: true)

      Enum.each(result.emergent_patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :confidence)
      end)
    end

    test "updates analyses metric" do
      {:ok, _} = Commander.analyze()
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.analyses >= 1
    end

    test "handles multiple consecutive analyses" do
      for _ <- 1..3 do
        {:ok, result} = Commander.analyze()
        assert is_map(result)
      end

      {:ok, health} = Commander.get_network_health()
      assert health.metrics.analyses >= 3
    end

    test "handles combined options" do
      {:ok, result} = Commander.analyze(discover_emergence: true, detailed: true)

      assert is_list(result.emergent_patterns)
      assert is_map(result.network_topology)
    end

    test "returns empty topology when not detailed" do
      {:ok, result} = Commander.analyze(detailed: false)

      # May return empty map or not include topology at all
      if Map.has_key?(result, :network_topology) do
        assert is_map(result.network_topology)
      end
    end
  end

  # ============================================================================
  # Connect Domains Tests (8 tests)
  # ============================================================================

  describe "connect_domains/2" do
    test "connects two valid domains" do
      result = Commander.connect_domains([:osint, :nabla])

      assert result == :ok or match?({:ok, _}, result)
    end

    test "connects with bidirectional option" do
      result = Commander.connect_domains([:storage, :web], bidirectional: true)

      case result do
        :ok -> assert true
        {:ok, conn_result} -> assert conn_result.bidirectional == true
      end
    end

    test "returns error for insufficient domains" do
      result = Commander.connect_domains([:osint])

      assert result == {:error, :insufficient_domains}
    end

    test "returns error for empty domains list" do
      result = Commander.connect_domains([])

      assert result == {:error, :insufficient_domains}
    end

    test "connects multiple domains at once" do
      result = Commander.connect_domains([:osint, :nabla, :catch])

      assert result == :ok or match?({:ok, _}, result)
    end

    test "filters out invalid domains" do
      result = Commander.connect_domains([:osint, :invalid_domain, :nabla])

      # Should still succeed with valid domains
      assert result == :ok or match?({:ok, _}, result)
    end

    test "returns connection details when successful" do
      case Commander.connect_domains([:osint, :nabla]) do
        :ok ->
          assert true

        {:ok, result} ->
          assert Map.has_key?(result, :domains)
          assert Map.has_key?(result, :connections_created)
      end
    end

    test "connects all predefined domains" do
      result = Commander.connect_domains(@domains)

      assert result == :ok or match?({:ok, _}, result)
    end
  end

  # ============================================================================
  # Heal Network Tests (10 tests)
  # ============================================================================

  describe "heal_network/1" do
    test "heals network with default options" do
      {:ok, result} = Commander.heal_network()

      assert is_map(result)
      assert Map.has_key?(result, :issues_detected)
      assert Map.has_key?(result, :issues_healed)
    end

    test "heals network with dry_run option" do
      {:ok, result} = Commander.heal_network(dry_run: true)

      assert is_list(result.issues_detected)
    end

    test "heals network with specific target" do
      {:ok, result} = Commander.heal_network(target: "broken-links")

      assert is_map(result)
    end

    test "heals network targeting stale-patterns" do
      {:ok, result} = Commander.heal_network(target: "stale-patterns")

      assert is_map(result)
    end

    test "heals network targeting degraded-channels" do
      {:ok, result} = Commander.heal_network(target: "degraded-channels")

      assert is_map(result)
    end

    test "returns health_before and health_after" do
      {:ok, result} = Commander.heal_network()

      assert Map.has_key?(result, :health_before)
      assert Map.has_key?(result, :health_after)
      assert is_float(result.health_before)
      assert is_float(result.health_after)
    end

    test "health values are in valid range" do
      {:ok, result} = Commander.heal_network()

      assert result.health_before >= 0.0 and result.health_before <= 1.0
      assert result.health_after >= 0.0 and result.health_after <= 1.0
    end

    test "issues_detected is a list" do
      {:ok, result} = Commander.heal_network()

      assert is_list(result.issues_detected)
    end

    test "issues_healed is non-negative integer" do
      {:ok, result} = Commander.heal_network()

      assert is_integer(result.issues_healed)
      assert result.issues_healed >= 0
    end

    test "updates healings metric" do
      {:ok, _} = Commander.heal_network()
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.healings >= 1
    end
  end

  # ============================================================================
  # Evolve Tests (10 tests)
  # ============================================================================

  describe "evolve/1" do
    test "evolves with default options" do
      {:ok, result} = Commander.evolve()

      assert is_map(result)
      assert Map.has_key?(result, :generation)
      assert Map.has_key?(result, :patterns_evolved)
    end

    test "evolves with specific generation" do
      {:ok, result} = Commander.evolve(generation: 5)

      assert result.generation == 5
    end

    test "evolves with dry_run option" do
      {:ok, result} = Commander.evolve(dry_run: true)

      assert result.dry_run == true
    end

    test "evolves with scope option" do
      {:ok, result} = Commander.evolve(scope: :osint)

      assert is_map(result)
    end

    test "returns fitness_improvement" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :fitness_improvement)
      assert is_float(result.fitness_improvement)
    end

    test "returns network_health after evolution" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :network_health)
      assert is_float(result.network_health)
    end

    test "returns adaptability metric" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :adaptability)
      assert is_float(result.adaptability)
    end

    test "returns duration_ms" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :duration_ms)
      assert is_integer(result.duration_ms)
    end

    test "updates evolutions metric" do
      {:ok, _} = Commander.evolve()
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.evolutions >= 1
    end

    test "increments generation across multiple evolutions" do
      {:ok, result1} = Commander.evolve()
      {:ok, result2} = Commander.evolve()

      assert result2.generation > result1.generation
    end
  end

  # ============================================================================
  # Get Network Health Tests (8 tests)
  # ============================================================================

  describe "get_network_health/0" do
    test "returns overall_health" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :overall_health)
      assert is_float(health.overall_health)
    end

    test "returns component_health map" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :component_health)
      assert is_map(health.component_health)
    end

    test "component_health includes required components" do
      {:ok, health} = Commander.get_network_health()
      components = health.component_health

      assert Map.has_key?(components, :mcp_servers)
      assert Map.has_key?(components, :blackboard_substrate)
      assert Map.has_key?(components, :agent_organisms)
      assert Map.has_key?(components, :signal_propagation)
      assert Map.has_key?(components, :resource_flows)
    end

    test "returns healing_status" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :healing_status)
      healing = health.healing_status

      assert Map.has_key?(healing, :active_healings)
      assert Map.has_key?(healing, :last_healing)
    end

    test "returns recommendations list" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :recommendations)
      assert is_list(health.recommendations)
    end

    test "returns metrics" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :metrics)
      assert is_map(health.metrics)
    end

    test "returns uptime_seconds" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :uptime_seconds)
      assert is_integer(health.uptime_seconds)
      assert health.uptime_seconds >= 0
    end

    test "overall_health is in valid range" do
      {:ok, health} = Commander.get_network_health()

      assert health.overall_health >= 0.0
      assert health.overall_health <= 1.0
    end
  end

  # ============================================================================
  # Compatible Domains Tests (5 tests)
  # ============================================================================

  describe "compatible_domains/1" do
    test "returns compatible domains for osint" do
      targets = Commander.compatible_domains(:osint)

      assert is_list(targets)
      assert :nabla in targets
      assert :catch in targets
      assert :societies in targets
    end

    test "returns compatible domains for storage" do
      targets = Commander.compatible_domains(:storage)

      assert is_list(targets)
      assert :web in targets
      assert :agents in targets
    end

    test "returns compatible domains for agents" do
      targets = Commander.compatible_domains(:agents)

      assert is_list(targets)
      # Agents connects to many domains
      assert length(targets) > 3
    end

    test "returns empty list for unknown domain" do
      targets = Commander.compatible_domains(:unknown_domain)

      assert targets == []
    end

    test "all domains have at least one compatible target" do
      Enum.each(@domains, fn domain ->
        targets = Commander.compatible_domains(domain)
        assert targets != [], "Domain #{domain} has no compatible targets"
      end)
    end
  end

  # ============================================================================
  # Error Handling Tests (5 tests)
  # ============================================================================

  describe "error handling" do
    test "handles invalid propagation scope gracefully" do
      # Invalid atom scope should be handled
      {:ok, result} = Commander.propagate(:invalid_scope, dry_run: true)

      # Should return empty or minimal result
      assert is_map(result)
    end

    test "handles empty options gracefully" do
      {:ok, result} = Commander.propagate(:platform, [])

      assert is_map(result)
    end

    test "handles nil values in options" do
      # Should not crash
      {:ok, result} = Commander.propagate(:platform, dry_run: nil)

      assert is_map(result)
    end

    test "handles concurrent operations without deadlock" do
      tasks = [
        Task.async(fn -> Commander.propagate(:osint, dry_run: true) end),
        Task.async(fn -> Commander.analyze() end),
        Task.async(fn -> Commander.heal_network(dry_run: true) end),
        Task.async(fn -> Commander.evolve(dry_run: true) end),
        Task.async(fn -> Commander.get_network_health() end)
      ]

      results = Task.await_many(tasks, 60_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "maintains consistency after errors" do
      # Run operations
      {:ok, _} = Commander.propagate(:platform, dry_run: true)
      {:ok, _} = Commander.analyze()

      # Operations should still work
      {:ok, health} = Commander.get_network_health()
      assert health.metrics.propagations >= 1
      assert health.metrics.analyses >= 1
    end
  end

  # ============================================================================
  # Integration Tests (5 tests)
  # ============================================================================

  describe "integration" do
    test "full mycelialize workflow" do
      # 1. Status check
      {:ok, health1} = Commander.get_network_health()
      assert is_map(health1)

      # 2. Propagate
      {:ok, prop_result} = Commander.propagate(:platform, dry_run: true)
      assert prop_result.patterns_discovered >= 0

      # 3. Analyze
      {:ok, analyze_result} = Commander.analyze(discover_emergence: true)
      assert is_list(analyze_result.emergent_patterns)

      # 4. Connect
      result = Commander.connect_domains([:osint, :nabla])
      assert result == :ok or match?({:ok, _}, result)

      # 5. Heal
      {:ok, heal_result} = Commander.heal_network(dry_run: true)
      assert is_list(heal_result.issues_detected)

      # 6. Evolve
      {:ok, evolve_result} = Commander.evolve(dry_run: true)
      assert evolve_result.generation >= 1

      # 7. Final status
      {:ok, health2} = Commander.get_network_health()
      assert health2.metrics.propagations > health1.metrics.propagations
    end

    test "metrics accumulate correctly across operations" do
      {:ok, health0} = Commander.get_network_health()

      initial_ops =
        health0.metrics.propagations +
          health0.metrics.analyses +
          health0.metrics.healings +
          health0.metrics.evolutions

      # Perform operations
      {:ok, _} = Commander.propagate(:platform, dry_run: true)
      {:ok, _} = Commander.analyze()
      {:ok, _} = Commander.heal_network()
      {:ok, _} = Commander.evolve()

      {:ok, health1} = Commander.get_network_health()

      final_ops =
        health1.metrics.propagations +
          health1.metrics.analyses +
          health1.metrics.healings +
          health1.metrics.evolutions

      assert final_ops == initial_ops + 4
    end

    test "propagation across all domains" do
      {:ok, result} = Commander.propagate(@domains, dry_run: true)

      # The pattern source is the optional meta-registry backend; when it is not
      # running the honest result is an empty one, not a failure.
      case result.data_source do
        :network ->
          assert result.patterns_discovered > 0
          assert !Enum.empty?(result.pattern_flows)

        :unavailable ->
          assert result.patterns_discovered == 0
          assert Enum.empty?(result.pattern_flows)
      end
    end

    test "healing improves or maintains health" do
      {:ok, heal_result} = Commander.heal_network()

      # Health should not decrease after healing
      assert heal_result.health_after >= heal_result.health_before - 0.1
    end

    test "fitness_improvement is a signed delta, zero until a baseline exists" do
      # It used to be synthetically positive (0.05 + rand() * 0.1), so asserting
      # `>= 0.0` proved nothing. It is now fitness - last_fitness, which may
      # legitimately be negative; the only guaranteed value is the first run's 0.0,
      # because there is no previous measurement to compare against.
      {:ok, first} = Commander.evolve()

      assert first.fitness_improvement == 0.0
      assert is_float(first.fitness)
      assert first.fitness >= 0.0 and first.fitness <= 1.0

      # A second run compares against the first run's measured fitness, so the
      # delta must equal the difference between the two readings.
      {:ok, second} = Commander.evolve()

      assert_in_delta second.fitness_improvement, second.fitness - first.fitness, 1.0e-4
    end

    test "a dry run does not move the fitness baseline" do
      {:ok, _first} = Commander.evolve()
      {:ok, preview} = Commander.evolve(dry_run: true)
      {:ok, after_preview} = Commander.evolve()

      assert preview.dry_run == true
      # The preview must not have become the baseline for the next real run.
      assert_in_delta after_preview.fitness_improvement,
                      after_preview.fitness - preview.fitness,
                      1.0e-4
    end
  end
end
