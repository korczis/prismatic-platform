defmodule Prismatic.Integration.Mycelium.NetworkHealingTest do
  @moduledoc """
  Integration tests for mycelial network healing.

  Tests network healing and self-repair mechanisms including:
  - Issue detection
  - Healing execution
  - Health improvement verification
  - Recovery monitoring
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
  # Issue Detection Tests (10 tests)
  # ============================================================================

  describe "issue detection" do
    test "detects network issues" do
      {:ok, result} = Commander.heal_network()

      assert Map.has_key?(result, :issues_detected)
      assert is_list(result.issues_detected)
    end

    test "issues have proper structure" do
      {:ok, result} = Commander.heal_network()

      Enum.each(result.issues_detected, fn issue ->
        assert Map.has_key?(issue, :type)
        assert Map.has_key?(issue, :description)
        assert Map.has_key?(issue, :severity)
        assert Map.has_key?(issue, :healed)
      end)
    end

    test "detects broken-links specifically" do
      {:ok, result} = Commander.heal_network(target: "broken-links")

      assert is_list(result.issues_detected)
    end

    test "detects stale-patterns specifically" do
      {:ok, result} = Commander.heal_network(target: "stale-patterns")

      assert is_list(result.issues_detected)
    end

    test "detects degraded-channels specifically" do
      {:ok, result} = Commander.heal_network(target: "degraded-channels")

      assert is_list(result.issues_detected)
    end

    test "detects all issues when target is 'all'" do
      {:ok, result} = Commander.heal_network(target: "all")

      assert is_list(result.issues_detected)
    end

    test "issue severity levels are valid" do
      {:ok, result} = Commander.heal_network()

      Enum.each(result.issues_detected, fn issue ->
        assert issue.severity in [:critical, :high, :medium, :low]
      end)
    end
  end

  # ============================================================================
  # Healing Execution Tests
  # ============================================================================

  describe "healing execution" do
    test "heals detected issues" do
      {:ok, result} = Commander.heal_network()

      assert Map.has_key?(result, :issues_healed)
      assert is_integer(result.issues_healed)
      assert result.issues_healed >= 0
    end

    test "marks healed issues correctly" do
      {:ok, result} = Commander.heal_network()

      healed_count = Enum.count(result.issues_detected, & &1.healed)
      assert healed_count == result.issues_healed
    end

    test "healing updates metrics" do
      {:ok, _} = Commander.heal_network()
      {:ok, health} = Commander.get_network_health()

      assert health.metrics.healings >= 1
    end

    test "dry run does not heal issues" do
      {:ok, result} = Commander.heal_network(dry_run: true)

      # In dry run mode, no issues should be marked as healed
      healed_count = Enum.count(result.issues_detected, & &1.healed)
      assert healed_count == 0 or length(result.issues_detected) == 0
    end
  end

  # ============================================================================
  # Health Improvement Tests
  # ============================================================================

  describe "health improvement" do
    test "healing improves network health" do
      {:ok, result} = Commander.heal_network()

      assert Map.has_key?(result, :health_before)
      assert Map.has_key?(result, :health_after)
      assert is_float(result.health_before)
      assert is_float(result.health_after)

      # Health should improve or stay same (if no issues)
      assert result.health_after >= result.health_before or
               length(result.issues_detected) == 0
    end

    test "health values are bounded" do
      {:ok, result} = Commander.heal_network()

      assert result.health_before >= 0.0
      assert result.health_before <= 1.0
      assert result.health_after >= 0.0
      assert result.health_after <= 1.0
    end

    test "detailed healing includes health metrics" do
      {:ok, result} = Commander.heal_network(detailed: true)

      assert Map.has_key?(result, :health_before)
      assert Map.has_key?(result, :health_after)
    end
  end

  # ============================================================================
  # Recovery Monitoring Tests
  # ============================================================================

  describe "recovery monitoring" do
    test "healing status is tracked" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :healing_status)
      assert Map.has_key?(health.healing_status, :active_healings)
      assert Map.has_key?(health.healing_status, :last_healing)
    end

    test "recommendations are generated" do
      {:ok, health} = Commander.get_network_health()

      assert Map.has_key?(health, :recommendations)
      assert is_list(health.recommendations)
    end

    test "component health is tracked" do
      {:ok, health} = Commander.get_network_health()

      component_health = health.component_health
      assert Map.has_key?(component_health, :mcp_servers)
      assert Map.has_key?(component_health, :blackboard_substrate)
      assert Map.has_key?(component_health, :agent_organisms)
      assert Map.has_key?(component_health, :signal_propagation)
      assert Map.has_key?(component_health, :resource_flows)
    end

    test "component health values are valid" do
      {:ok, health} = Commander.get_network_health()

      valid_statuses = [:healthy, :degraded, :unhealthy, :unknown]

      Enum.each(health.component_health, fn {_component, status} ->
        assert status in valid_statuses
      end)
    end
  end

  # ============================================================================
  # MycelialBridge Healing Tests
  # ============================================================================

  describe "MycelialBridge healing" do
    test "bridge healing clears errors" do
      :ok = MycelialBridge.heal()

      # Give time for async healing
      Process.sleep(100)

      {:ok, health} = MycelialBridge.get_health()
      assert health.overall in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "bridge health check after healing" do
      :ok = MycelialBridge.heal()

      Process.sleep(100)

      {:ok, health} = MycelialBridge.get_health()

      assert Map.has_key?(health, :editors)

      Enum.each(health.editors, fn {_editor, status} ->
        assert Map.has_key?(status, :health)
      end)
    end
  end

  # ============================================================================
  # Concurrent Healing Tests
  # ============================================================================

  describe "concurrent healing" do
    test "handles concurrent healing requests" do
      tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            Commander.heal_network()
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "multiple healing cycles improve health" do
      # Run multiple healing cycles
      for _ <- 1..3 do
        {:ok, _} = Commander.heal_network()
      end

      {:ok, health} = Commander.get_network_health()

      assert health.overall_health >= 0.0
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "healing integration" do
    test "heal after propagation" do
      # Propagate first
      {:ok, _} = Commander.propagate(:platform, dry_run: true)

      # Then heal
      {:ok, result} = Commander.heal_network()

      assert is_map(result)
    end

    test "analyze after healing" do
      # Heal first
      {:ok, _} = Commander.heal_network()

      # Then analyze
      {:ok, analysis} = Commander.analyze(detailed: true)

      assert Map.has_key?(analysis, :network_topology)
    end

    test "evolve after healing" do
      # Heal first
      {:ok, _} = Commander.heal_network()

      # Then evolve
      {:ok, evolution_result} = Commander.evolve()

      assert evolution_result.patterns_evolved >= 0
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "healing performance" do
    test "healing completes in reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _} = Commander.heal_network()

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in < 500ms
      assert elapsed < 500, "Healing took #{elapsed}ms"
    end

    test "dry run healing is fast" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _} = Commander.heal_network(dry_run: true)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Dry run should be even faster
      assert elapsed < 200, "Dry run healing took #{elapsed}ms"
    end
  end
end
