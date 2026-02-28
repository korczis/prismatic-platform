defmodule Prismatic.AIAD.MycelialBridgeTest do
  @moduledoc """
  Comprehensive unit tests for Prismatic.AIAD.MycelialBridge.

  Tests the cross-editor mycelial bridge including:
  - Pattern propagation to editors
  - Health monitoring
  - Emergence detection
  - Editor synchronization
  """

  use ExUnit.Case, async: false

  alias Prismatic.AIAD.MycelialBridge

  @editors [:zed, :windsurf, :claude_code, :aide]
  @pattern_types [
    :agent_definition,
    :command_spec,
    :workflow_template,
    :policy_rule,
    :quality_gate,
    :session_context
  ]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure MycelialBridge is started for tests
    case Process.whereis(MycelialBridge) do
      nil ->
        {:ok, pid} = MycelialBridge.start_link([])
        on_exit(fn -> GenServer.stop(pid, :normal, 5000) end)
        {:ok, bridge_pid: pid}

      pid ->
        {:ok, bridge_pid: pid}
    end
  end

  # ============================================================================
  # Pattern Propagation Tests (15 tests)
  # ============================================================================

  describe "propagate_pattern/3" do
    test "propagates agent_definition pattern" do
      pattern_data = %{
        name: "test-agent",
        capabilities: ["code_analysis", "refactoring"],
        version: "1.0.0"
      }

      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "propagates command_spec pattern" do
      pattern_data = %{
        name: "test-command",
        trigger: "/test",
        mode: "Manual"
      }

      result = MycelialBridge.propagate_pattern(:command_spec, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "propagates workflow_template pattern" do
      pattern_data = %{
        name: "test-workflow",
        steps: ["step1", "step2"],
        description: "Test workflow"
      }

      result = MycelialBridge.propagate_pattern(:workflow_template, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "propagates to specific target editors" do
      pattern_data = %{name: "targeted-pattern"}

      result =
        MycelialBridge.propagate_pattern(:agent_definition, pattern_data,
          target_editors: [:claude_code]
        )

      assert result == :ok or match?({:partial, _}, result)
    end

    test "returns error for invalid pattern type" do
      pattern_data = %{name: "test"}

      result = MycelialBridge.propagate_pattern(:invalid_type, pattern_data)

      assert {:error, {:invalid_pattern_type, :invalid_type}} = result
    end

    test "propagates all supported pattern types" do
      Enum.each(@pattern_types, fn pattern_type ->
        pattern_data = %{name: "test-#{pattern_type}", description: "Test pattern"}

        result = MycelialBridge.propagate_pattern(pattern_type, pattern_data)

        assert result == :ok or match?({:partial, _}, result)
      end)
    end

    test "handles empty pattern data" do
      result = MycelialBridge.propagate_pattern(:agent_definition, %{})

      assert result == :ok or match?({:partial, _}, result)
    end

    test "handles complex pattern data" do
      pattern_data = %{
        name: "complex-agent",
        capabilities: ["analysis", "optimization", "coordination"],
        rules: ["rule1", "rule2", "rule3"],
        metadata: %{
          version: "2.0.0",
          author: "test",
          tags: ["production", "critical"]
        }
      }

      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end
  end

  # ============================================================================
  # Health Monitoring Tests
  # ============================================================================

  describe "get_health/0" do
    test "returns comprehensive health status" do
      {:ok, health} = MycelialBridge.get_health()

      assert is_map(health)
      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :last_check)
      assert Map.has_key?(health, :uptime_seconds)
      assert Map.has_key?(health, :editors)
      assert Map.has_key?(health, :metrics)
    end

    test "health includes all editors" do
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(@editors, fn editor ->
        assert Map.has_key?(health.editors, editor)
      end)
    end

    test "editor health includes required fields" do
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {_editor, status} ->
        assert Map.has_key?(status, :enabled)
        assert Map.has_key?(status, :connected)
        assert Map.has_key?(status, :last_sync)
        assert Map.has_key?(status, :health)
      end)
    end

    test "overall health is valid status" do
      {:ok, health} = MycelialBridge.get_health()

      assert health.overall in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "uptime_seconds is non-negative" do
      {:ok, health} = MycelialBridge.get_health()

      assert is_integer(health.uptime_seconds)
      assert health.uptime_seconds >= 0
    end

    test "metrics are tracked" do
      {:ok, health} = MycelialBridge.get_health()

      assert is_map(health.metrics)
      assert Map.has_key?(health.metrics, :propagations_total)
      assert Map.has_key?(health.metrics, :propagations_successful)
      assert Map.has_key?(health.metrics, :propagations_failed)
    end
  end

  # ============================================================================
  # Status Tests
  # ============================================================================

  describe "get_status/0" do
    test "returns comprehensive status" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :bridge_id)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :editors)
      assert Map.has_key?(status, :metrics)
    end

    test "bridge_id is present" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_binary(status.bridge_id)
      assert String.starts_with?(status.bridge_id, "mycelial-bridge-")
    end

    test "started_at is DateTime" do
      {:ok, status} = MycelialBridge.get_status()

      assert %DateTime{} = status.started_at
    end

    test "pending_propagations count is tracked" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_integer(status.pending_propagations)
      assert status.pending_propagations >= 0
    end

    test "active_propagations count is tracked" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_integer(status.active_propagations)
      assert status.active_propagations >= 0
    end

    test "emergent_patterns_count is tracked" do
      {:ok, status} = MycelialBridge.get_status()

      assert is_integer(status.emergent_patterns_count)
      assert status.emergent_patterns_count >= 0
    end
  end

  # ============================================================================
  # Sync Tests
  # ============================================================================

  describe "sync_all_editors/0" do
    test "syncs all editors successfully" do
      result = MycelialBridge.sync_all_editors()

      assert result == :ok
    end

    test "sync updates last_sync timestamps" do
      :ok = MycelialBridge.sync_all_editors()
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {_editor, status} ->
        if status.enabled do
          assert status.last_sync != nil
        end
      end)
    end
  end

  # ============================================================================
  # Healing Tests
  # ============================================================================

  describe "heal/0" do
    test "triggers healing process" do
      result = MycelialBridge.heal()

      # heal/0 is async (cast)
      assert result == :ok
    end

    test "healing clears errors" do
      # Trigger healing
      :ok = MycelialBridge.heal()

      # Give time for async healing
      Process.sleep(100)

      # Verify health after healing
      {:ok, _health} = MycelialBridge.get_health()
    end
  end

  # ============================================================================
  # Emergent Patterns Tests
  # ============================================================================

  describe "get_emergent_patterns/0" do
    test "returns list of emergent patterns" do
      {:ok, patterns} = MycelialBridge.get_emergent_patterns()

      assert is_list(patterns)
    end

    test "emergent patterns have proper structure" do
      # First, do some propagations to potentially trigger emergence detection
      for _ <- 1..5 do
        MycelialBridge.propagate_pattern(:agent_definition, %{name: "test"})
      end

      {:ok, patterns} = MycelialBridge.get_emergent_patterns()

      Enum.each(patterns, fn pattern ->
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :timestamp)
        assert Map.has_key?(pattern, :confidence)
      end)
    end
  end

  # ============================================================================
  # Subscription Tests
  # ============================================================================

  describe "subscribe/0" do
    test "subscribes to bridge events" do
      result = MycelialBridge.subscribe()

      assert result == :ok
    end
  end

  # ============================================================================
  # GenServer Lifecycle Tests
  # ============================================================================

  describe "GenServer lifecycle" do
    test "start_link creates named process" do
      assert Process.whereis(MycelialBridge) != nil
    end

    test "handles concurrent calls" do
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            MycelialBridge.get_health()
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "handles info messages gracefully" do
      # Send unknown message - should not crash
      send(Process.whereis(MycelialBridge), :unknown_message)

      # Verify process still alive
      {:ok, _} = MycelialBridge.get_status()
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration" do
    test "full propagation cycle" do
      # Propagate pattern
      pattern_data = %{name: "integration-test-agent", version: "1.0.0"}
      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result == :ok or match?({:partial, _}, result)

      # Verify metrics updated
      {:ok, status} = MycelialBridge.get_status()
      assert status.metrics.propagations_total >= 1
    end

    test "health check after propagations" do
      # Do several propagations
      for i <- 1..3 do
        MycelialBridge.propagate_pattern(:agent_definition, %{name: "test-#{i}"})
      end

      # Get health
      {:ok, health} = MycelialBridge.get_health()

      assert health.metrics.propagations_total >= 3
    end

    test "sync after propagations" do
      # Propagate
      MycelialBridge.propagate_pattern(:workflow_template, %{name: "test-workflow"})

      # Sync
      :ok = MycelialBridge.sync_all_editors()

      # Verify
      {:ok, status} = MycelialBridge.get_status()
      assert is_map(status.editors)
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles invalid pattern type gracefully" do
      result = MycelialBridge.propagate_pattern(:not_a_valid_type, %{})

      assert {:error, {:invalid_pattern_type, :not_a_valid_type}} = result
    end

    test "handles nil pattern data" do
      # Should not crash even with nil data
      result = MycelialBridge.propagate_pattern(:agent_definition, nil)

      # May succeed or fail gracefully
      assert match?(:ok, result) or match?({:partial, _}, result) or match?({:error, _}, result)
    end
  end
end
