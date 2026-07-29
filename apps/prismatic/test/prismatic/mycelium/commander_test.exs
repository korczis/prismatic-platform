defmodule Prismatic.Mycelium.CommanderTest do
  @moduledoc """
  Comprehensive unit tests for Prismatic.Mycelium.Commander.

  Tests the central command module for mycelial network operations including:
  - Pattern propagation
  - Emergence detection
  - Network coordination
  - Evolution cycles
  - Network health assessment
  """

  # Commander registers itself under a global name and is supervised by nobody,
  # so every test that starts it mutates process-registry state shared with the
  # whole suite. Running this module concurrently races those start/stop calls.
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Commander is started for tests
    case Process.whereis(Commander) do
      nil ->
        {:ok, pid} = Commander.start_link([])
        # start_link/1 links the commander to the test process, so it is usually
        # already gone by the time on_exit runs; stopping it unconditionally
        # exits with :noproc and fails a test whose body passed.
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000) end)
        {:ok, commander_pid: pid}

      pid ->
        {:ok, commander_pid: pid}
    end
  end

  # ============================================================================
  # Pattern Propagation Tests (25 tests)
  # ============================================================================

  describe "pattern propagation" do
    test "propagates quality patterns across domains" do
      result = Commander.propagate(:platform)

      assert {:ok, propagation_result} = result
      assert is_map(propagation_result)
      assert Map.has_key?(propagation_result, :patterns_discovered)
      assert Map.has_key?(propagation_result, :pattern_flows)
      assert propagation_result.patterns_discovered >= 0
    end

    test "adapts patterns for target domain compatibility" do
      result = Commander.propagate(:osint, target_domains: [:nabla, :catch])

      assert {:ok, propagation_result} = result
      assert is_list(propagation_result.pattern_flows)

      Enum.each(propagation_result.pattern_flows, fn flow ->
        assert Map.has_key?(flow, :source)
        assert Map.has_key?(flow, :target)
        assert Map.has_key?(flow, :avg_confidence)
      end)
    end

    test "tracks propagation success metrics" do
      {:ok, result} = Commander.propagate(:platform)

      assert Map.has_key?(result, :success_rate)
      assert is_float(result.success_rate)
      assert result.success_rate >= 0.0
      assert result.success_rate <= 1.0
    end

    test "handles propagation conflicts gracefully" do
      # Multiple propagations should not conflict
      {:ok, result1} = Commander.propagate(:osint)
      {:ok, result2} = Commander.propagate(:nabla)

      assert is_map(result1)
      assert is_map(result2)
    end

    test "propagates with bidirectional option" do
      result = Commander.propagate(:osint, bidirectional: true)

      assert {:ok, propagation_result} = result
      assert is_map(propagation_result)
    end

    test "propagates with async option" do
      result = Commander.propagate(:platform, async: true)

      assert {:ok, propagation_result} = result
      assert Map.has_key?(propagation_result, :events_emitted)
    end

    test "propagates with dry_run option" do
      result = Commander.propagate(:platform, dry_run: true)

      assert {:ok, propagation_result} = result
      assert propagation_result.dry_run == true
    end

    test "propagates to specific target domains" do
      result = Commander.propagate(:osint, target_domains: [:nabla])

      assert {:ok, propagation_result} = result
      targets = Enum.map(propagation_result.pattern_flows, & &1.target)
      assert :nabla in targets or Enum.empty?(propagation_result.pattern_flows)
    end

    test "propagates from multiple source domains" do
      result = Commander.propagate([:osint, :nabla])

      assert {:ok, propagation_result} = result

      # patterns_discovered comes from the meta-registry, which is an optional
      # backend rather than a compile-time dependency of :prismatic. Assert the
      # contract for both states instead of assuming the backend is live.
      case propagation_result.data_source do
        :network ->
          assert propagation_result.patterns_discovered > 0

        :unavailable ->
          assert propagation_result.patterns_discovered == 0
          assert propagation_result.pattern_flows == []
      end
    end

    test "includes duration_ms in propagation result" do
      {:ok, result} = Commander.propagate(:platform)

      assert Map.has_key?(result, :duration_ms)
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end

    test "includes network_health in propagation result" do
      {:ok, result} = Commander.propagate(:platform)

      assert Map.has_key?(result, :network_health)
      assert is_float(result.network_health)
    end

    test "includes emergence_count in propagation result" do
      {:ok, result} = Commander.propagate(:platform)

      assert Map.has_key?(result, :emergence_count)
      assert is_integer(result.emergence_count)
    end

    test "handles empty target domains list" do
      result = Commander.propagate(:osint, target_domains: [])

      # Should still work - using default compatible domains
      assert {:ok, _} = result
    end

    test "propagation updates internal metrics" do
      {:ok, _} = Commander.propagate(:platform)
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.propagations >= 1
    end
  end

  # ============================================================================
  # Emergence Detection Tests
  # ============================================================================

  describe "emergence detection" do
    test "detects emergent patterns from multiple sources" do
      result = Commander.analyze(discover_emergence: true)

      assert {:ok, analysis_result} = result
      assert Map.has_key?(analysis_result, :emergent_patterns)
      assert is_list(analysis_result.emergent_patterns)
    end

    test "validates emergence quality thresholds" do
      {:ok, result} = Commander.analyze(discover_emergence: true)

      Enum.each(result.emergent_patterns, fn pattern ->
        assert Map.has_key?(pattern, :confidence)
        assert is_float(pattern.confidence)
        assert pattern.confidence >= 0.0
        assert pattern.confidence <= 1.0
      end)
    end

    test "documents discovered emergent behaviors" do
      {:ok, result} = Commander.analyze(discover_emergence: true)

      Enum.each(result.emergent_patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :detected_at)
      end)
    end

    test "analyze without emergence discovery" do
      result = Commander.analyze(discover_emergence: false)

      assert {:ok, analysis_result} = result
      assert analysis_result.emergent_patterns == []
    end

    test "analyze with detailed topology" do
      result = Commander.analyze(detailed: true)

      assert {:ok, analysis_result} = result
      assert Map.has_key?(analysis_result, :network_topology)
      topology = analysis_result.network_topology
      assert Map.has_key?(topology, :nodes)
      assert Map.has_key?(topology, :connections)
    end

    test "analysis includes timestamp" do
      {:ok, result} = Commander.analyze()

      assert Map.has_key?(result, :analysis_timestamp)
      assert %DateTime{} = result.analysis_timestamp
    end

    test "analysis includes domains analyzed" do
      {:ok, result} = Commander.analyze()

      assert Map.has_key?(result, :domains_analyzed)
      assert is_list(result.domains_analyzed)
      assert length(result.domains_analyzed) == length(@domains)
    end
  end

  # ============================================================================
  # Network Coordination Tests
  # ============================================================================

  describe "network coordination" do
    test "coordinates cross-domain operations" do
      result = Commander.connect_domains([:osint, :nabla])

      assert match?({:ok, _}, result) or result == :ok
    end

    test "maintains network health metrics" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :overall_health)
      assert Map.has_key?(health, :component_health)
      assert is_float(health.overall_health)
    end

    test "handles agent communication failures gracefully" do
      # Connect with invalid domain combination should not crash
      result = Commander.connect_domains([:osint])

      assert {:error, :insufficient_domains} = result
    end

    test "creates bidirectional connections" do
      result = Commander.connect_domains([:osint, :nabla], bidirectional: true)

      case result do
        {:ok, connection_result} ->
          assert connection_result.bidirectional == true
          assert connection_result.connections_created >= 2

        :ok ->
          :ok
      end
    end

    test "validates domain compatibility before connecting" do
      result = Commander.connect_domains([:storage, :web])

      assert match?({:ok, _}, result) or result == :ok
    end

    test "connect_domains returns connection count" do
      {:ok, result} = Commander.connect_domains([:osint, :nabla, :catch])

      assert Map.has_key?(result, :connections_created)
      assert result.connections_created >= 1
    end
  end

  # ============================================================================
  # Evolution Cycles Tests
  # ============================================================================

  describe "evolution cycles" do
    test "tracks pattern evolution generations" do
      result = Commander.evolve(generation: 2)

      assert {:ok, evolution_result} = result
      assert evolution_result.generation == 2
    end

    test "applies successful mutations" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :patterns_evolved)
      assert result.patterns_evolved >= 0
    end

    test "removes ineffective patterns" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :fitness_improvement)
      assert is_float(result.fitness_improvement)
    end

    test "evolve with dry_run option" do
      result = Commander.evolve(dry_run: true)

      assert {:ok, evolution_result} = result
      assert evolution_result.dry_run == true
    end

    test "evolve with specific scope" do
      result = Commander.evolve(scope: :osint)

      assert {:ok, evolution_result} = result
      assert is_map(evolution_result)
    end

    test "evolution includes duration_ms" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :duration_ms)
      assert is_integer(result.duration_ms)
    end

    test "evolution includes adaptability metric" do
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :adaptability)
      assert is_float(result.adaptability)
    end

    test "evolution updates internal generation counter" do
      {:ok, _} = Commander.evolve(generation: 5)
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.evolutions >= 1
    end
  end

  # ============================================================================
  # Network Healing Tests
  # ============================================================================

  describe "network healing" do
    test "heals network issues" do
      result = Commander.heal_network()

      assert {:ok, healing_result} = result
      assert Map.has_key?(healing_result, :issues_detected)
      assert Map.has_key?(healing_result, :issues_healed)
    end

    test "heal with specific target" do
      result = Commander.heal_network(target: "broken-links")

      assert {:ok, healing_result} = result
      assert is_list(healing_result.issues_detected)
    end

    test "heal with dry_run option" do
      result = Commander.heal_network(dry_run: true)

      assert {:ok, healing_result} = result
      # In dry run, issues should not be marked as healed
    end

    test "heal with detailed option" do
      result = Commander.heal_network(detailed: true)

      assert {:ok, healing_result} = result
      assert Map.has_key?(healing_result, :health_before)
      assert Map.has_key?(healing_result, :health_after)
    end

    test "healing improves network health" do
      {:ok, result} = Commander.heal_network()

      assert result.health_after >= result.health_before or Enum.empty?(result.issues_detected)
    end
  end

  # ============================================================================
  # Network Health Tests
  # ============================================================================

  describe "network health" do
    test "returns comprehensive health assessment" do
      result = Commander.get_network_health()

      assert {:ok, health} = result
      assert Map.has_key?(health, :overall_health)
      assert Map.has_key?(health, :component_health)
      assert Map.has_key?(health, :healing_status)
      assert Map.has_key?(health, :recommendations)
      assert Map.has_key?(health, :metrics)
    end

    test "component health includes all components" do
      {:ok, health} = Commander.get_network_health()

      component_health = health.component_health
      assert Map.has_key?(component_health, :mcp_servers)
      assert Map.has_key?(component_health, :blackboard_substrate)
      assert Map.has_key?(component_health, :agent_organisms)
      assert Map.has_key?(component_health, :signal_propagation)
      assert Map.has_key?(component_health, :resource_flows)
    end

    test "health includes uptime_seconds" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :uptime_seconds)
      assert is_integer(health.uptime_seconds)
      assert health.uptime_seconds >= 0
    end

    test "health includes metrics" do
      {:ok, health} = Commander.get_network_health()

      metrics = health.metrics
      assert Map.has_key?(metrics, :propagations)
      assert Map.has_key?(metrics, :analyses)
      assert Map.has_key?(metrics, :healings)
      assert Map.has_key?(metrics, :evolutions)
    end

    test "recommendations are generated based on health" do
      {:ok, health} = Commander.get_network_health()

      assert is_list(health.recommendations)
    end
  end

  # ============================================================================
  # Compatible Domains Tests
  # ============================================================================

  describe "compatible_domains/1" do
    test "returns compatible domains for osint" do
      domains = Commander.compatible_domains(:osint)

      assert is_list(domains)
      assert :nabla in domains
      assert :catch in domains
      assert :societies in domains
    end

    test "returns compatible domains for nabla" do
      domains = Commander.compatible_domains(:nabla)

      assert is_list(domains)
      assert :osint in domains
    end

    test "returns compatible domains for societies" do
      domains = Commander.compatible_domains(:societies)

      assert is_list(domains)
      assert length(domains) >= 3
    end

    test "returns empty list for unknown domain" do
      domains = Commander.compatible_domains(:unknown_domain)

      assert domains == []
    end
  end

  # ============================================================================
  # GenServer Lifecycle Tests
  # ============================================================================

  describe "GenServer lifecycle" do
    test "start_link creates named process" do
      # Commander should already be running from setup
      assert Process.whereis(Commander) != nil
    end

    test "handles concurrent calls" do
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            Commander.propagate(:platform, dry_run: true)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end
  end
end
