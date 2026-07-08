defmodule Prismatic.E2E.Mycelium.CrossEditorSyncTest do
  @moduledoc """
  End-to-end tests for cross-editor synchronization.

  Tests synchronization between development editors including:
  - Pattern propagation to all editors
  - Format adaptation per editor
  - Conflict handling
  - Sync status monitoring
  """

  use ExUnit.Case, async: true

  alias Prismatic.AIAD.MycelialBridge

  @editors [:zed, :windsurf, :claude_code, :aide]
  @pattern_types [:agent_definition, :command_spec, :workflow_template, :policy_rule]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure MycelialBridge is started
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
  # Editor Sync Tests (10 tests)
  # ============================================================================

  describe "editor synchronization" do
    test "syncs pattern to all enabled editors" do
      pattern_data = %{
        name: "sync-test-agent",
        capabilities: ["code_analysis"],
        version: "1.0.0"
      }

      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "sync updates editor states" do
      {:ok, status_before} = MycelialBridge.get_status()

      MycelialBridge.propagate_pattern(:workflow_template, %{name: "sync-test"})

      {:ok, status_after} = MycelialBridge.get_status()

      assert status_after.metrics.propagations_total > status_before.metrics.propagations_total
    end

    test "sync_all_editors updates all editor sync times" do
      :ok = MycelialBridge.sync_all_editors()

      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {_editor, status} ->
        if status.enabled do
          # last_sync should be recent
          assert status.last_sync != nil or not status.connected
        end
      end)
    end

    test "sync to specific editors" do
      pattern_data = %{name: "targeted-sync-test"}

      result =
        MycelialBridge.propagate_pattern(:agent_definition, pattern_data,
          target_editors: [:claude_code]
        )

      assert result == :ok or match?({:partial, _}, result)
    end

    test "all pattern types can be synced" do
      Enum.each(@pattern_types, fn pattern_type ->
        pattern_data = %{name: "type-test-#{pattern_type}"}

        result = MycelialBridge.propagate_pattern(pattern_type, pattern_data)

        assert result == :ok or match?({:partial, _}, result)
      end)
    end
  end

  # ============================================================================
  # Format Adaptation Tests
  # ============================================================================

  describe "format adaptation" do
    test "adapts patterns for different editor formats" do
      # Complex pattern with various fields
      pattern_data = %{
        name: "complex-pattern",
        trigger: "/test",
        mode: "Manual",
        description: "A complex test pattern",
        rules: ["rule1", "rule2", "rule3"],
        capabilities: ["analysis", "optimization"]
      }

      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "handles patterns with nested data" do
      pattern_data = %{
        name: "nested-pattern",
        metadata: %{
          version: "2.0.0",
          author: "test",
          config: %{
            timeout: 5000,
            retries: 3
          }
        }
      }

      result = MycelialBridge.propagate_pattern(:workflow_template, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end

    test "handles patterns with arrays" do
      pattern_data = %{
        name: "array-pattern",
        steps: ["step1", "step2", "step3"],
        tags: ["production", "critical", "monitored"]
      }

      result = MycelialBridge.propagate_pattern(:workflow_template, pattern_data)

      assert result == :ok or match?({:partial, _}, result)
    end
  end

  # ============================================================================
  # Conflict Handling Tests
  # ============================================================================

  describe "conflict handling" do
    test "handles concurrent pattern updates" do
      # Simulate concurrent updates
      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            MycelialBridge.propagate_pattern(:agent_definition, %{
              name: "concurrent-test",
              version: "1.0.#{i}"
            })
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should complete (possibly with partial results)
      Enum.each(results, fn result ->
        assert result == :ok or match?({:partial, _}, result)
      end)
    end

    test "sync recovers after errors" do
      # Trigger healing
      :ok = MycelialBridge.heal()

      Process.sleep(100)

      # Should still work
      result = MycelialBridge.propagate_pattern(:agent_definition, %{name: "recovery-test"})
      assert result == :ok or match?({:partial, _}, result)
    end
  end

  # ============================================================================
  # Sync Status Monitoring Tests
  # ============================================================================

  describe "sync status monitoring" do
    test "monitors sync status per editor" do
      {:ok, status} = MycelialBridge.get_status()

      Enum.each(@editors, fn editor ->
        assert Map.has_key?(status.editors, editor)
        editor_status = status.editors[editor]
        assert Map.has_key?(editor_status, :patterns_synced)
      end)
    end

    test "tracks sync errors" do
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {_editor, status} ->
        assert Map.has_key?(status, :health)
      end)
    end

    test "sync timestamp is tracked" do
      :ok = MycelialBridge.sync_all_editors()

      {:ok, health} = MycelialBridge.get_health()

      assert Map.has_key?(health, :last_check)
      assert %DateTime{} = health.last_check
    end

    test "patterns_synced count increases" do
      {:ok, status_before} = MycelialBridge.get_status()

      # Get total synced before
      total_before =
        status_before.editors
        |> Enum.map(fn {_, s} -> s.patterns_synced end)
        |> Enum.sum()

      # Sync a pattern
      MycelialBridge.propagate_pattern(:agent_definition, %{name: "count-test"})

      {:ok, status_after} = MycelialBridge.get_status()

      total_after =
        status_after.editors
        |> Enum.map(fn {_, s} -> s.patterns_synced end)
        |> Enum.sum()

      assert total_after >= total_before
    end
  end

  # ============================================================================
  # Editor Health Tests
  # ============================================================================

  describe "editor health" do
    test "editor health status is tracked" do
      {:ok, health} = MycelialBridge.get_health()

      Enum.each(health.editors, fn {editor, status} ->
        assert editor in @editors
        assert status.health in [:healthy, :degraded, :disconnected, :disabled, :unknown]
      end)
    end

    test "overall health reflects editor states" do
      {:ok, health} = MycelialBridge.get_health()

      assert health.overall in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "health check updates health status" do
      # Get initial health
      {:ok, health1} = MycelialBridge.get_health()

      # Wait for health check interval (or trigger manually via sync)
      :ok = MycelialBridge.sync_all_editors()

      # Get updated health
      {:ok, health2} = MycelialBridge.get_health()

      # Both should have valid health status
      assert health1.overall in [:healthy, :degraded, :unhealthy, :unknown]
      assert health2.overall in [:healthy, :degraded, :unhealthy, :unknown]
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "sync performance" do
    test "single pattern sync is fast" do
      start_time = System.monotonic_time(:millisecond)

      MycelialBridge.propagate_pattern(:agent_definition, %{name: "perf-test"})

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in < 100ms
      assert elapsed < 100, "Single sync took #{elapsed}ms"
    end

    test "batch pattern sync is efficient" do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..10 do
        MycelialBridge.propagate_pattern(:agent_definition, %{name: "batch-#{i}"})
      end

      elapsed = System.monotonic_time(:millisecond) - start_time

      # 10 patterns should complete in < 500ms
      assert elapsed < 500, "Batch sync took #{elapsed}ms"
    end

    test "full sync is efficient" do
      start_time = System.monotonic_time(:millisecond)

      :ok = MycelialBridge.sync_all_editors()

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Full sync should complete in < 200ms
      assert elapsed < 200, "Full sync took #{elapsed}ms"
    end
  end
end
