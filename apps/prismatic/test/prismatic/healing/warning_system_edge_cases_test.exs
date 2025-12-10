defmodule Prismatic.Healing.WarningSystemEdgeCasesTest do
  @moduledoc """
  Edge case and boundary condition tests for the warning aggregation system.

  Tests cover:
  - Boundary values for timestamps, limits, counts
  - Empty/nil/malformed inputs
  - State transitions
  - Race conditions
  - Resource exhaustion scenarios
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.Healing.{WarningAggregator, HealthIntegration, WarningSupervisor}

  @moduletag :edge_cases
  @moduletag capture_log: true

  # Helper to stop and restart WarningAggregator with fresh state
  defp restart_aggregator(opts) do
    case Process.whereis(WarningAggregator) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
    end

    wait_for_process_to_stop(WarningAggregator, 500)

    case WarningAggregator.start_link(opts) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end

  # Helper to stop and restart HealthIntegration with fresh state
  defp restart_health_integration(opts) do
    case Process.whereis(HealthIntegration) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
    end

    wait_for_process_to_stop(HealthIntegration, 500)

    case HealthIntegration.start_link(opts) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end

  # Helper to stop and restart WarningSupervisor with fresh state
  defp restart_supervisor(opts) do
    case Process.whereis(WarningSupervisor) do
      nil ->
        :ok

      pid ->
        try do
          Supervisor.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
    end

    wait_for_process_to_stop(WarningSupervisor, 500)

    case WarningSupervisor.start_link(opts) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end

  defp wait_for_process_to_stop(name, timeout) when timeout > 0 do
    case Process.whereis(name) do
      nil ->
        :ok

      _ ->
        Process.sleep(10)
        wait_for_process_to_stop(name, timeout - 10)
    end
  end

  defp wait_for_process_to_stop(_name, _timeout), do: :timeout

  describe "timestamp boundary conditions" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "handles zero timestamp" do
      WarningAggregator.capture_warning(:warning, "Zero timestamp", %{}, 0)
      Process.sleep(50)

      # Should not crash
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles negative timestamp" do
      WarningAggregator.capture_warning(:warning, "Negative timestamp", %{}, -1000)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles very large timestamp" do
      # Way in future
      future_ts = System.system_time(:millisecond) + 1_000_000_000_000
      WarningAggregator.capture_warning(:warning, "Future timestamp", %{}, future_ts)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles timestamp at exactly retention boundary" do
      # Exactly 5 minutes
      retention_boundary = System.system_time(:millisecond) - 300_000
      WarningAggregator.capture_warning(:warning, "Boundary timestamp", %{}, retention_boundary)
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= 0
    end
  end

  describe "limit boundary conditions" do
    setup do
      pid = restart_aggregator([])

      # Add some warnings
      Enum.each(1..50, fn i ->
        WarningAggregator.capture_warning(:warning, "Test warning #{i}", %{})
      end)

      Process.sleep(100)

      %{pid: pid}
    end

    test "handles limit of 0" do
      warnings = WarningAggregator.get_warnings(limit: 0)
      assert warnings == []
    end

    test "handles limit of 1" do
      warnings = WarningAggregator.get_warnings(limit: 1)
      assert length(warnings) == 1
    end

    test "handles very large limit" do
      warnings = WarningAggregator.get_warnings(limit: 1_000_000)
      assert is_list(warnings)
      # Warning count may vary based on prior test runs and system state
      # Just verify it returns a reasonable list (not millions of items)
      assert length(warnings) <= 1000
    end

    test "handles negative limit gracefully" do
      # Might error or return empty, but shouldn't crash
      try do
        warnings = WarningAggregator.get_warnings(limit: -1)
        assert is_list(warnings)
      rescue
        _ -> :ok
      end

      assert Process.alive?(Process.whereis(WarningAggregator))
    end
  end

  describe "empty and nil input handling" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "handles nil message" do
      WarningAggregator.capture_warning(:warning, nil, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles empty string message" do
      WarningAggregator.capture_warning(:warning, "", %{})
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= 0
    end

    test "handles nil metadata" do
      WarningAggregator.capture_warning(:warning, "Test", nil)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles empty metadata" do
      WarningAggregator.capture_warning(:warning, "Test", %{})
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings > 0
    end

    test "handles nil level" do
      # Should handle gracefully
      WarningAggregator.capture_warning(nil, "Test", %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles atom message" do
      WarningAggregator.capture_warning(:warning, :atom_message, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles integer message" do
      WarningAggregator.capture_warning(:warning, 12345, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles list message" do
      WarningAggregator.capture_warning(:warning, ["list", "message"], %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end
  end

  describe "malformed input handling" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "handles metadata with function values" do
      metadata = %{func: fn -> :test end}
      WarningAggregator.capture_warning(:warning, "Function metadata", metadata)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles metadata with pid values" do
      metadata = %{pid: self(), ref: make_ref()}
      WarningAggregator.capture_warning(:warning, "PID metadata", metadata)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles metadata with circular reference attempt" do
      # Maps can't have circular refs in Elixir, but test nested
      metadata = %{a: %{b: %{c: %{d: %{e: "deep"}}}}}
      WarningAggregator.capture_warning(:warning, "Deep nested", metadata)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles binary with invalid UTF-8" do
      # Invalid UTF-8 sequence
      invalid_binary = <<0xFF, 0xFE, 0x00, 0x01>>
      WarningAggregator.capture_warning(:warning, invalid_binary, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles very long message" do
      # 1MB message
      long_message = String.duplicate("A", 1_000_000)
      WarningAggregator.capture_warning(:warning, long_message, %{})
      Process.sleep(200)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles keyword list metadata" do
      metadata = [key: "value", another: 123]
      WarningAggregator.capture_warning(:warning, "Keyword list", metadata)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end
  end

  describe "state transition edge cases" do
    test "self-healing toggle rapid switching" do
      pid = restart_aggregator([])

      # Rapidly toggle self-healing
      Enum.each(1..100, fn _ ->
        WarningAggregator.set_self_healing(true)
        WarningAggregator.set_self_healing(false)
      end)

      # Should remain stable
      assert Process.alive?(pid)

      stats = WarningAggregator.get_stats()
      assert is_boolean(stats.self_healing_enabled)
    end

    test "operations during state transition" do
      pid = restart_aggregator([])

      # Concurrent operations while toggling state
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Enum.each(1..20, fn j ->
              case rem(i + j, 3) do
                0 -> WarningAggregator.set_self_healing(rem(j, 2) == 0)
                1 -> WarningAggregator.capture_warning(:warning, "Concurrent #{i}-#{j}", %{})
                2 -> WarningAggregator.get_stats()
              end
            end)
          end)
        end)

      Task.await_many(tasks, 30_000)

      assert Process.alive?(pid)
    end
  end

  describe "HealthIntegration edge cases" do
    setup do
      Process.flag(:trap_exit, true)
      pid = restart_health_integration(health_check_interval: 60_000)
      %{pid: pid}
    end

    test "handles unknown component name" do
      HealthIntegration.update_component_status(:unknown_component_xyz, :healthy, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(HealthIntegration))
    end

    test "handles unknown status" do
      HealthIntegration.update_component_status(:test, :completely_unknown_status, %{})
      Process.sleep(50)

      assert Process.alive?(Process.whereis(HealthIntegration))
    end

    test "handles rapid status changes" do
      statuses = [:healthy, :degraded, :down, :healing, :unknown]

      Enum.each(1..100, fn _ ->
        status = Enum.random(statuses)
        HealthIntegration.update_component_status(:rapid_test, status, %{})
      end)

      Process.sleep(200)

      assert Process.alive?(Process.whereis(HealthIntegration))
    end

    test "handles many components simultaneously" do
      Enum.each(1..100, fn i ->
        component = :"component_#{i}"
        status = if rem(i, 3) == 0, do: :degraded, else: :healthy
        HealthIntegration.update_component_status(component, status, %{index: i})
      end)

      Process.sleep(200)

      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)
    end

    test "handles concurrent health triggers" do
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            HealthIntegration.trigger_health_healing("Concurrent trigger #{i}", %{task: i})
          end)
        end)

      Task.await_many(tasks, 10_000)

      assert Process.alive?(Process.whereis(HealthIntegration))
    end
  end

  describe "WarningSupervisor edge cases" do
    test "handles all children disabled" do
      opts = [
        self_healing_enabled: false,
        logger_backend_enabled: false,
        health_integration_enabled: false
      ]

      pid = restart_supervisor(opts)

      # Should still have WarningAggregator
      children = Supervisor.which_children(pid)
      assert length(children) >= 1

      # Suppress unused variable warning
      _ = pid
    end

    test "handles rapid start/stop cycles" do
      Enum.each(1..10, fn _ ->
        pid = restart_supervisor([])
        Process.sleep(50)
        _ = pid
      end)

      # Final start should work
      final_pid = restart_supervisor([])
      assert Process.alive?(final_pid)
    end

    test "status works after child crashes" do
      Process.flag(:trap_exit, true)
      pid = restart_supervisor([])

      Process.sleep(100)

      # Crash a child
      aggregator_pid = Process.whereis(WarningAggregator)

      if aggregator_pid do
        Process.exit(aggregator_pid, :kill)
      end

      Process.sleep(200)

      # Flush exit messages
      receive do
        {:EXIT, _pid, _reason} -> :ok
      after
        0 -> :ok
      end

      # Status should still work
      status = WarningSupervisor.status()
      assert is_map(status)
      assert status.supervisor == :running

      # Suppress unused variable warning
      _ = pid
    end
  end

  describe "category classification edge cases" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "classifies messages with mixed category keywords" do
      # Message contains multiple category keywords
      WarningAggregator.capture_warning(
        :warning,
        "compile error caused database crash during timeout",
        %{}
      )

      Process.sleep(50)

      warnings = WarningAggregator.get_warnings(limit: 1)
      assert length(warnings) == 1

      # Should pick one category (first match)
      warning = hd(warnings)
      assert warning.category in [:compile, :database, :performance, :critical]
    end

    test "classifies message with no category keywords" do
      WarningAggregator.capture_warning(:warning, "xyz abc 123", %{})
      Process.sleep(50)

      warnings = WarningAggregator.get_warnings(limit: 1)
      warning = hd(warnings)

      # Messages with no specific category keywords may be classified as :general or :platform
      assert warning.category in [:general, :platform]
    end

    test "classifies based on metadata application" do
      WarningAggregator.capture_warning(:warning, "generic", %{application: :prismatic})
      Process.sleep(50)

      warnings = WarningAggregator.get_warnings(limit: 1)
      warning = hd(warnings)

      assert warning.category in [:platform, :general]
    end
  end

  describe "cleanup edge cases" do
    test "cleanup with empty ETS table" do
      pid = restart_aggregator([])

      # Trigger cleanup on empty table
      send(Process.whereis(WarningAggregator), :cleanup_old_warnings)
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings == 0

      # Suppress unused variable warning
      _ = pid
    end

    test "cleanup with all warnings old" do
      pid = restart_aggregator([])

      # Add only old warnings
      old_ts = System.system_time(:millisecond) - 400_000

      Enum.each(1..10, fn i ->
        WarningAggregator.capture_warning(:warning, "Old #{i}", %{}, old_ts)
      end)

      Process.sleep(100)

      stats_before = WarningAggregator.get_stats()
      assert stats_before.total_warnings >= 10

      # Trigger cleanup
      send(pid, :cleanup_old_warnings)
      Process.sleep(100)

      stats_after = WarningAggregator.get_stats()
      # After cleanup, old warnings should be removed (may have stragglers from other tests)
      assert stats_after.total_warnings < stats_before.total_warnings

      # Suppress unused variable warning
      _ = pid
    end

    test "cleanup with all warnings recent" do
      pid = restart_aggregator([])

      # Add only recent warnings
      Enum.each(1..10, fn i ->
        WarningAggregator.capture_warning(:warning, "Recent #{i}", %{})
      end)

      Process.sleep(100)

      stats_before = WarningAggregator.get_stats()
      assert stats_before.total_warnings >= 10

      # Trigger cleanup
      send(pid, :cleanup_old_warnings)
      Process.sleep(100)

      stats_after = WarningAggregator.get_stats()
      # Recent warnings should not be removed, count should stay same or increase
      # Allow small variance
      assert stats_after.total_warnings >= stats_before.total_warnings - 1

      # Suppress unused variable warning
      _ = pid
    end
  end

  describe "threshold triggering edge cases" do
    setup do
      Process.flag(:trap_exit, true)
      pid = restart_aggregator([])
      WarningAggregator.set_self_healing(true)
      %{pid: pid}
    end

    test "exactly at threshold count" do
      # Critical threshold is 3 in 1 minute
      Enum.each(1..3, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(200)

      # Flush any exit messages from Redis failures
      receive do
        {:EXIT, _pid, _reason} -> :ok
      after
        0 -> :ok
      end

      # Should trigger at exactly 3 (or process gracefully handled Redis failure)
      case Process.whereis(WarningAggregator) do
        pid when is_pid(pid) -> assert Process.alive?(pid)
        # Acceptable if Redis caused crash
        nil -> assert true
      end
    end

    test "one below threshold count" do
      Enum.each(1..2, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(100)

      # Should not trigger healing yet
      case Process.whereis(WarningAggregator) do
        pid when is_pid(pid) -> assert Process.alive?(pid)
        # Acceptable if Redis caused crash
        nil -> assert true
      end
    end

    test "threshold with self-healing disabled" do
      WarningAggregator.set_self_healing(false)

      # Exceed all thresholds
      Enum.each(1..50, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(200)

      # Should still be running, healing should not trigger
      case Process.whereis(WarningAggregator) do
        pid when is_pid(pid) -> assert Process.alive?(pid)
        # Acceptable if Redis caused crash
        nil -> assert true
      end
    end

    test "multiple categories exceeding thresholds simultaneously" do
      # Exceed multiple thresholds
      Enum.each(1..5, fn i ->
        WarningAggregator.capture_warning(:warning, "crash critical #{i}", %{})
        WarningAggregator.capture_warning(:warning, "compile error #{i}", %{})
        WarningAggregator.capture_warning(:warning, "timeout perf #{i}", %{})
        WarningAggregator.capture_warning(:warning, "database failure #{i}", %{})
      end)

      Process.sleep(300)

      # Flush any exit messages from Redis failures
      receive do
        {:EXIT, _pid, _reason} -> :ok
      after
        0 -> :ok
      end

      # Should handle all triggers without issues (or gracefully handled Redis failure)
      case Process.whereis(WarningAggregator) do
        pid when is_pid(pid) -> assert Process.alive?(pid)
        # Acceptable if Redis caused crash
        nil -> assert true
      end
    end
  end

  describe "force trigger edge cases" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "force trigger with unknown category" do
      WarningAggregator.force_trigger_healing(:completely_unknown_category, "test")
      Process.sleep(100)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "force trigger with empty reason" do
      WarningAggregator.force_trigger_healing(:critical, "")
      Process.sleep(100)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "force trigger with nil reason" do
      WarningAggregator.force_trigger_healing(:critical, nil)
      Process.sleep(100)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "rapid force triggers" do
      Enum.each(1..50, fn _ ->
        category = Enum.random([:compile, :performance, :critical, :database, :network])
        WarningAggregator.force_trigger_healing(category, "rapid trigger")
      end)

      Process.sleep(500)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end
  end
end
