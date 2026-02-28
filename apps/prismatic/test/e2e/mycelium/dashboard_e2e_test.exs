defmodule Prismatic.E2E.Mycelium.DashboardTest do
  @moduledoc """
  End-to-end tests for mycelial dashboard functionality.

  Tests dashboard-level operations including:
  - Status monitoring
  - Health visualization data
  - User interactions
  - Real-time updates
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.AIAD.MycelialBridge

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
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

    :ok
  end

  # ============================================================================
  # Status Dashboard Tests (15 tests)
  # ============================================================================

  describe "status dashboard" do
    test "retrieves complete status for dashboard display" do
      {:ok, status} = MycelialBridge.get_status()

      # Dashboard requires these fields
      assert Map.has_key?(status, :bridge_id)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :editors)
      assert Map.has_key?(status, :metrics)
      assert Map.has_key?(status, :health)
    end

    test "status includes editor connection states" do
      {:ok, status} = MycelialBridge.get_status()

      editors = status.editors
      assert is_map(editors)

      Enum.each(editors, fn {editor, state} ->
        assert editor in [:zed, :windsurf, :claude_code, :aide]
        assert Map.has_key?(state, :enabled)
        assert Map.has_key?(state, :connected)
        assert Map.has_key?(state, :health)
      end)
    end

    test "status includes propagation metrics" do
      {:ok, status} = MycelialBridge.get_status()

      assert Map.has_key?(status.metrics, :propagations_total)
      assert Map.has_key?(status.metrics, :propagations_successful)
      assert Map.has_key?(status.metrics, :propagations_failed)
    end

    test "uptime is calculated correctly" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "pending propagations are tracked" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_integer(status.pending_propagations)
      assert status.pending_propagations >= 0
    end
  end

  # ============================================================================
  # Health Dashboard Tests
  # ============================================================================

  describe "health dashboard" do
    test "retrieves comprehensive health data" do
      {:ok, health} = MycelialBridge.get_health()

      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :last_check)
      assert Map.has_key?(health, :uptime_seconds)
      assert Map.has_key?(health, :editors)
      assert Map.has_key?(health, :metrics)
    end

    test "health includes Commander network health" do
      {:ok, network_health} = Commander.get_network_health()

      assert Map.has_key?(network_health, :overall_health)
      assert Map.has_key?(network_health, :component_health)
      assert Map.has_key?(network_health, :recommendations)
    end

    test "component health is visualizable" do
      {:ok, health} = Commander.get_network_health()

      component_health = health.component_health

      # All components should have health status
      required_components = [
        :mcp_servers,
        :blackboard_substrate,
        :agent_organisms,
        :signal_propagation,
        :resource_flows
      ]

      Enum.each(required_components, fn component ->
        assert Map.has_key?(component_health, component)
        assert component_health[component] in [:healthy, :degraded, :unhealthy, :unknown]
      end)
    end

    test "health recommendations are actionable" do
      {:ok, health} = Commander.get_network_health()

      assert is_list(health.recommendations)

      Enum.each(health.recommendations, fn rec ->
        assert is_binary(rec)
      end)
    end

    test "editor health is detailed" do
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {_editor, status} ->
        assert Map.has_key?(status, :enabled)
        assert Map.has_key?(status, :connected)
        assert Map.has_key?(status, :last_sync)
        assert Map.has_key?(status, :health)
      end)
    end
  end

  # ============================================================================
  # User Interaction Tests
  # ============================================================================

  describe "user interactions" do
    test "trigger propagation from dashboard" do
      # User clicks "Propagate" button
      {:ok, result} = Commander.propagate(:platform)

      assert Map.has_key?(result, :patterns_discovered)
      assert Map.has_key?(result, :pattern_flows)
      assert Map.has_key?(result, :duration_ms)
    end

    test "trigger sync from dashboard" do
      # User clicks "Sync All" button
      result = MycelialBridge.sync_all_editors()

      assert result == :ok
    end

    test "trigger healing from dashboard" do
      # User clicks "Heal Network" button
      {:ok, result} = Commander.heal_network()

      assert Map.has_key?(result, :issues_detected)
      assert Map.has_key?(result, :issues_healed)
      assert Map.has_key?(result, :health_before)
      assert Map.has_key?(result, :health_after)
    end

    test "trigger evolution from dashboard" do
      # User clicks "Evolve" button
      {:ok, result} = Commander.evolve()

      assert Map.has_key?(result, :generation)
      assert Map.has_key?(result, :patterns_evolved)
      assert Map.has_key?(result, :fitness_improvement)
    end

    test "preview propagation with dry run" do
      # User wants to preview before executing
      {:ok, preview} = Commander.propagate(:platform, dry_run: true)

      assert preview.dry_run == true
      assert Map.has_key?(preview, :patterns_discovered)
      assert Map.has_key?(preview, :pattern_flows)
    end
  end

  # ============================================================================
  # Real-Time Update Tests
  # ============================================================================

  describe "real-time updates" do
    test "status updates reflect propagation" do
      {:ok, status_before} = MycelialBridge.get_status()

      # Perform propagation
      MycelialBridge.propagate_pattern(:agent_definition, %{name: "realtime-test"})

      {:ok, status_after} = MycelialBridge.get_status()

      assert status_after.metrics.propagations_total >= status_before.metrics.propagations_total
    end

    test "health updates reflect healing" do
      {:ok, health_before} = Commander.get_network_health()

      # Perform healing
      {:ok, _} = Commander.heal_network()

      {:ok, health_after} = Commander.get_network_health()

      assert health_after.metrics.healings > health_before.metrics.healings
    end

    test "metrics update in real-time" do
      {:ok, status1} = MycelialBridge.get_status()
      initial_propagations = status1.metrics.propagations_total

      # Perform multiple operations
      for i <- 1..3 do
        MycelialBridge.propagate_pattern(:workflow_template, %{name: "metric-test-#{i}"})
      end

      {:ok, status2} = MycelialBridge.get_status()

      assert status2.metrics.propagations_total >= initial_propagations + 3
    end
  end

  # ============================================================================
  # Emergent Patterns Dashboard Tests
  # ============================================================================

  describe "emergent patterns dashboard" do
    test "retrieves emergent patterns for display" do
      {:ok, patterns} = MycelialBridge.get_emergent_patterns()

      assert is_list(patterns)
    end

    test "emergent patterns from Commander analysis" do
      {:ok, analysis} = Commander.analyze(discover_emergence: true)

      assert is_list(analysis.emergent_patterns)

      Enum.each(analysis.emergent_patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :confidence)
      end)
    end

    test "emergent pattern count is tracked" do
      {:ok, status} = MycelialBridge.get_status()

      assert Map.has_key?(status, :emergent_patterns_count)
      assert is_integer(status.emergent_patterns_count)
    end
  end

  # ============================================================================
  # Dashboard Refresh Tests
  # ============================================================================

  describe "dashboard refresh" do
    test "rapid status refresh" do
      # Simulate rapid dashboard refresh
      for _ <- 1..10 do
        {:ok, _} = MycelialBridge.get_status()
        Process.sleep(10)
      end
    end

    test "concurrent dashboard access" do
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            {:ok, status} = MycelialBridge.get_status()
            {:ok, health} = MycelialBridge.get_health()
            {status, health}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn {status, health} ->
        assert is_map(status)
        assert is_map(health)
      end)
    end

    test "dashboard data consistency" do
      # Get data from multiple sources
      {:ok, bridge_status} = MycelialBridge.get_status()
      {:ok, bridge_health} = MycelialBridge.get_health()
      {:ok, commander_health} = Commander.get_network_health()

      # Data should be consistent
      assert is_map(bridge_status.editors)
      assert is_map(bridge_health.editors)
      assert is_map(commander_health.component_health)
    end
  end

  # ============================================================================
  # Dashboard Performance Tests
  # ============================================================================

  describe "dashboard performance" do
    test "status retrieval is fast" do
      start_time = System.monotonic_time(:microsecond)

      {:ok, _} = MycelialBridge.get_status()

      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete in < 10ms
      assert elapsed < 10_000, "Status retrieval took #{elapsed}us"
    end

    test "health retrieval is fast" do
      start_time = System.monotonic_time(:microsecond)

      {:ok, _} = MycelialBridge.get_health()

      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete in < 10ms
      assert elapsed < 10_000, "Health retrieval took #{elapsed}us"
    end

    test "combined dashboard load is efficient" do
      start_time = System.monotonic_time(:millisecond)

      # Simulate full dashboard load
      {:ok, _} = MycelialBridge.get_status()
      {:ok, _} = MycelialBridge.get_health()
      {:ok, _} = Commander.get_network_health()
      {:ok, _} = Commander.analyze()

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Full dashboard should load in < 100ms
      assert elapsed < 100, "Dashboard load took #{elapsed}ms"
    end
  end
end
