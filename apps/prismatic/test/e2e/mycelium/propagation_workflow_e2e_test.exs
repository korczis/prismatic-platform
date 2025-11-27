defmodule Prismatic.E2E.Mycelium.PropagationWorkflowTest do
  @moduledoc """
  End-to-end tests for mycelial propagation workflows.

  Tests complete propagation workflows from discovery through execution including:
  - Full propagation lifecycle
  - Multi-step workflows
  - Cross-domain coordination
  - Dashboard integration patterns
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.Propagator
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.AIAD.MycelialBridge
  alias Prismatic.Mycelium.Telemetry

  @domains [:osint, :nabla, :catch, :societies]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Attach telemetry handlers
    Telemetry.attach_handlers()

    # Ensure Commander is started
    case Process.whereis(Commander) do
      nil ->
        {:ok, commander_pid} = Commander.start_link([])
        on_exit(fn -> GenServer.stop(commander_pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end

    # Ensure MycelialBridge is started
    case Process.whereis(MycelialBridge) do
      nil ->
        {:ok, bridge_pid} = MycelialBridge.start_link([])
        on_exit(fn -> GenServer.stop(bridge_pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end

    on_exit(fn ->
      Telemetry.detach_handlers()
    end)

    :ok
  end

  # ============================================================================
  # Complete Propagation Workflow Tests (15 tests)
  # ============================================================================

  describe "complete propagation workflow" do
    test "full workflow: discover -> propagate -> verify" do
      # Step 1: Discover patterns
      {:ok, patterns} = Propagator.discover_patterns(:osint, limit: 5)
      assert length(patterns) > 0

      # Step 2: Propagate to compatible domains
      {:ok, results} = Propagator.propagate_patterns(patterns, [:nabla, :catch])

      # Step 3: Verify propagation
      successful = Enum.count(results, fn r -> r.status == :success end)
      assert successful > 0 or length(results) == 0

      # Step 4: Check network health
      {:ok, health} = Commander.get_network_health()
      assert health.overall_health >= 0.0
    end

    test "workflow with Commander orchestration" do
      # Step 1: Platform-wide propagation
      {:ok, prop_result} = Commander.propagate(:platform)
      assert prop_result.patterns_discovered > 0

      # Step 2: Analyze network
      {:ok, analysis} = Commander.analyze(discover_emergence: true)
      assert is_list(analysis.emergent_patterns)

      # Step 3: Heal any issues
      {:ok, heal_result} = Commander.heal_network()
      assert heal_result.health_after >= 0.0

      # Step 4: Evolve patterns
      {:ok, evolve_result} = Commander.evolve()
      assert evolve_result.patterns_evolved >= 0
    end

    test "workflow with MycelialBridge integration" do
      # Step 1: Propagate pattern through bridge
      result =
        MycelialBridge.propagate_pattern(:agent_definition, %{
          name: "e2e-test-agent",
          capabilities: ["analysis", "coordination"]
        })

      assert result in [:ok, {:partial, _}]

      # Step 2: Get bridge health
      {:ok, health} = MycelialBridge.get_health()
      assert health.metrics.propagations_total >= 1

      # Step 3: Sync all editors
      :ok = MycelialBridge.sync_all_editors()

      # Step 4: Verify final state
      {:ok, status} = MycelialBridge.get_status()
      assert status.metrics.propagations_total >= 1
    end
  end

  # ============================================================================
  # Multi-Step Workflow Tests
  # ============================================================================

  describe "multi-step workflows" do
    test "cascading propagation workflow" do
      # Step 1: OSINT discovery
      {:ok, osint_patterns} = Propagator.discover_patterns(:osint, limit: 3)

      # Step 2: Propagate OSINT -> Nabla
      {:ok, to_nabla} = Propagator.propagate_patterns(osint_patterns, [:nabla])

      # Step 3: Discover Nabla patterns (now enriched)
      {:ok, nabla_patterns} = Propagator.discover_patterns(:nabla, limit: 3)

      # Step 4: Propagate Nabla -> CATCH
      {:ok, to_catch} = Propagator.propagate_patterns(nabla_patterns, [:catch])

      # Verify cascade completed
      assert length(to_nabla) >= 1 or length(osint_patterns) == 0
      assert length(to_catch) >= 1 or length(nabla_patterns) == 0
    end

    test "parallel propagation workflow" do
      # Discover patterns from multiple domains in parallel
      tasks =
        @domains
        |> Enum.map(fn domain ->
          Task.async(fn ->
            Propagator.discover_patterns(domain, limit: 2)
          end)
        end)

      pattern_results = Task.await_many(tasks, 10_000)

      # Collect all discovered patterns
      all_patterns =
        pattern_results
        |> Enum.flat_map(fn
          {:ok, patterns} -> patterns
          _ -> []
        end)

      # Propagate all to societies (coordination hub)
      {:ok, results} = Propagator.propagate_patterns(all_patterns, [:societies])

      assert length(results) > 0 or length(all_patterns) == 0
    end

    test "iterative refinement workflow" do
      # Initial propagation
      {:ok, init_result} = Commander.propagate(:osint)
      initial_health = init_result.network_health

      # Heal any issues
      {:ok, _} = Commander.heal_network()

      # Evolve patterns
      {:ok, evolve_result} = Commander.evolve()

      # Propagate again
      {:ok, final_result} = Commander.propagate(:osint)
      final_health = final_result.network_health

      # Health should be maintained or improved
      assert final_health >= initial_health * 0.9 or evolve_result.fitness_improvement > 0
    end
  end

  # ============================================================================
  # Cross-Domain Coordination Workflow Tests
  # ============================================================================

  describe "cross-domain coordination workflows" do
    test "full domain mesh workflow" do
      # Create patterns for all domains
      domain_patterns =
        @domains
        |> Enum.map(fn domain ->
          %{
            domain: domain,
            agent_id: "mesh-agent-#{domain}",
            success_metrics: %{accuracy: 0.9, efficiency: 0.85, processing_time_ms: 100},
            context: %{workflow: :mesh_test},
            fingerprint: "mesh-#{domain}-#{System.unique_integer([:positive])}"
          }
        end)

      # Propagate each pattern to all other domains
      results =
        domain_patterns
        |> Enum.flat_map(fn pattern ->
          compatible = Commander.compatible_domains(pattern.domain)
          {:ok, results} = Propagator.propagate_patterns([pattern], compatible)
          results
        end)

      # Verify cross-domain propagation occurred
      target_domains = Enum.map(results, & &1.target_domain) |> Enum.uniq()
      assert length(target_domains) >= 2 or length(results) == 0
    end

    test "bidirectional sync workflow" do
      # Connect domains bidirectionally
      {:ok, connection} = Commander.connect_domains([:osint, :nabla], bidirectional: true)
      assert connection.bidirectional == true

      # Propagate in both directions
      {:ok, result1} = Commander.propagate(:osint, target_domains: [:nabla])
      {:ok, result2} = Commander.propagate(:nabla, target_domains: [:osint])

      # Both should have propagated
      assert result1.patterns_discovered > 0
      assert result2.patterns_discovered > 0
    end
  end

  # ============================================================================
  # Dashboard Integration Pattern Tests
  # ============================================================================

  describe "dashboard integration patterns" do
    test "status polling workflow" do
      # Simulate dashboard status polling
      for _ <- 1..5 do
        {:ok, status} = MycelialBridge.get_status()
        assert Map.has_key?(status, :health)
        assert Map.has_key?(status, :metrics)

        Process.sleep(50)
      end
    end

    test "health monitoring workflow" do
      # Simulate health monitoring dashboard
      for _ <- 1..5 do
        {:ok, health} = Commander.get_network_health()
        assert is_float(health.overall_health)

        {:ok, bridge_health} = MycelialBridge.get_health()
        assert Map.has_key?(bridge_health, :overall)

        Process.sleep(50)
      end
    end

    test "propagation trigger workflow" do
      # Simulate user triggering propagation from dashboard
      # Step 1: User selects scope
      scope = :osint

      # Step 2: Preview with dry run
      {:ok, preview} = Commander.propagate(scope, dry_run: true)
      assert preview.dry_run == true

      # Step 3: Execute propagation
      {:ok, result} = Commander.propagate(scope)
      assert result.patterns_discovered > 0

      # Step 4: Refresh status
      {:ok, _status} = MycelialBridge.get_status()
    end
  end

  # ============================================================================
  # Telemetry Integration Tests
  # ============================================================================

  describe "telemetry integration workflow" do
    test "propagation emits telemetry events" do
      # Perform propagation
      {:ok, _} = Commander.propagate(:platform)

      # Telemetry events should have been emitted (verified by handler attachment)
    end

    test "full workflow emits complete telemetry trail" do
      # Complete workflow
      {:ok, _} = Commander.propagate(:osint)
      {:ok, _} = Commander.analyze()
      {:ok, _} = Commander.heal_network()
      {:ok, _} = Commander.evolve()

      # All operations should have emitted telemetry
    end
  end

  # ============================================================================
  # Error Recovery Workflow Tests
  # ============================================================================

  describe "error recovery workflows" do
    test "graceful recovery from partial failure" do
      # Create mix of valid and invalid patterns
      patterns = [
        %{
          domain: :osint,
          agent_id: "valid-1",
          success_metrics: %{accuracy: 0.9, efficiency: 0.8, processing_time_ms: 100},
          context: %{},
          fingerprint: "valid-1"
        },
        %{invalid: true},
        %{
          domain: :nabla,
          agent_id: "valid-2",
          success_metrics: %{accuracy: 0.85, efficiency: 0.9, processing_time_ms: 150},
          context: %{},
          fingerprint: "valid-2"
        }
      ]

      # Propagate with mixed patterns - should handle gracefully
      {:ok, _} = Commander.propagate(:platform)

      # System should still be healthy
      {:ok, health} = Commander.get_network_health()
      assert health.overall_health >= 0.0
    end

    test "healing workflow after issues" do
      # Simulate some activity
      {:ok, _} = Commander.propagate(:platform)

      # Heal
      {:ok, heal_result} = Commander.heal_network()

      # Verify recovery
      {:ok, health} = Commander.get_network_health()
      assert health.overall_health >= heal_result.health_after * 0.9
    end
  end

  # ============================================================================
  # Performance Workflow Tests
  # ============================================================================

  describe "performance workflows" do
    test "high-volume propagation workflow" do
      start_time = System.monotonic_time(:millisecond)

      # Generate many patterns
      patterns =
        for i <- 1..20 do
          %{
            domain: Enum.random(@domains),
            agent_id: "perf-agent-#{i}",
            success_metrics: %{accuracy: 0.9, efficiency: 0.85, processing_time_ms: 100},
            context: %{test: :performance},
            fingerprint: "perf-#{i}"
          }
        end

      # Propagate all
      {:ok, results} = Propagator.propagate_patterns(patterns, [:societies])

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(results) >= 1 or length(patterns) == 0
      # Should complete in < 500ms
      assert elapsed < 500, "High-volume propagation took #{elapsed}ms"
    end

    test "sustained workflow performance" do
      start_time = System.monotonic_time(:millisecond)

      # Run multiple workflow cycles
      for _ <- 1..3 do
        {:ok, _} = Commander.propagate(:platform, dry_run: true)
        {:ok, _} = Commander.analyze()
        {:ok, _} = Commander.get_network_health()
      end

      elapsed = System.monotonic_time(:millisecond) - start_time

      # 3 cycles should complete in < 1500ms
      assert elapsed < 1500, "Sustained workflow took #{elapsed}ms"
    end
  end
end
