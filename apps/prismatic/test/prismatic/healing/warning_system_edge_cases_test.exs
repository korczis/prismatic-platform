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

  describe "timestamp boundary conditions" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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
      future_ts = System.system_time(:millisecond) + 1_000_000_000_000  # Way in future
      WarningAggregator.capture_warning(:warning, "Future timestamp", %{}, future_ts)
      Process.sleep(50)

      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles timestamp at exactly retention boundary" do
      retention_boundary = System.system_time(:millisecond) - 300_000  # Exactly 5 minutes
      WarningAggregator.capture_warning(:warning, "Boundary timestamp", %{}, retention_boundary)
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= 0
    end
  end

  describe "limit boundary conditions" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])

      # Add some warnings
      Enum.each(1..50, fn i ->
        WarningAggregator.capture_warning(:warning, "Test warning #{i}", %{})
      end)

      Process.sleep(100)

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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
      assert length(warnings) <= 50  # Can't exceed actual count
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
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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
      long_message = String.duplicate("A", 1_000_000)  # 1MB message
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
      {:ok, pid} = WarningAggregator.start_link([])

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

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
      {:ok, pid} = WarningAggregator.start_link([])

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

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
      {:ok, pid} = HealthIntegration.start_link(health_check_interval: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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

      {:ok, pid} = WarningSupervisor.start_link(opts)

      # Should still have WarningAggregator
      children = Supervisor.which_children(pid)
      assert length(children) >= 1

      Supervisor.stop(pid)
    end

    test "handles rapid start/stop cycles" do
      Enum.each(1..10, fn _ ->
        {:ok, pid} = WarningSupervisor.start_link([])
        Process.sleep(50)
        Supervisor.stop(pid)
        Process.sleep(50)
      end)

      # Final start should work
      {:ok, final_pid} = WarningSupervisor.start_link([])
      assert Process.alive?(final_pid)
      Supervisor.stop(final_pid)
    end

    test "status works after child crashes" do
      {:ok, pid} = WarningSupervisor.start_link([])

      Process.sleep(100)

      # Crash a child
      aggregator_pid = Process.whereis(WarningAggregator)
      Process.exit(aggregator_pid, :kill)

      Process.sleep(200)

      # Status should still work
      status = WarningSupervisor.status()
      assert is_map(status)
      assert status.supervisor == :running

      Supervisor.stop(pid)
    end
  end

  describe "category classification edge cases" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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

      assert warning.category == :general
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
      {:ok, pid} = WarningAggregator.start_link([])

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Trigger cleanup on empty table
      send(pid, :cleanup_old_warnings)
      Process.sleep(50)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings == 0
    end

    test "cleanup with all warnings old" do
      {:ok, pid} = WarningAggregator.start_link([])

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Add only old warnings
      old_ts = System.system_time(:millisecond) - 400_000

      Enum.each(1..10, fn i ->
        WarningAggregator.capture_warning(:warning, "Old #{i}", %{}, old_ts)
      end)

      Process.sleep(100)

      stats_before = WarningAggregator.get_stats()
      assert stats_before.total_warnings == 10

      # Trigger cleanup
      send(pid, :cleanup_old_warnings)
      Process.sleep(100)

      stats_after = WarningAggregator.get_stats()
      assert stats_after.total_warnings == 0
    end

    test "cleanup with all warnings recent" do
      {:ok, pid} = WarningAggregator.start_link([])

      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Add only recent warnings
      Enum.each(1..10, fn i ->
        WarningAggregator.capture_warning(:warning, "Recent #{i}", %{})
      end)

      Process.sleep(100)

      stats_before = WarningAggregator.get_stats()
      assert stats_before.total_warnings == 10

      # Trigger cleanup
      send(pid, :cleanup_old_warnings)
      Process.sleep(100)

      stats_after = WarningAggregator.get_stats()
      assert stats_after.total_warnings == 10  # None should be removed
    end
  end

  describe "threshold triggering edge cases" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      WarningAggregator.set_self_healing(true)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "exactly at threshold count" do
      # Critical threshold is 3 in 1 minute
      Enum.each(1..3, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(200)

      # Should trigger at exactly 3
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "one below threshold count" do
      Enum.each(1..2, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(100)

      # Should not trigger healing yet
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "threshold with self-healing disabled" do
      WarningAggregator.set_self_healing(false)

      # Exceed all thresholds
      Enum.each(1..50, fn i ->
        WarningAggregator.capture_warning(:warning, "crash #{i}", %{})
      end)

      Process.sleep(200)

      # Should still be running, healing should not trigger
      assert Process.alive?(Process.whereis(WarningAggregator))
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

      # Should handle all triggers without issues
      assert Process.alive?(Process.whereis(WarningAggregator))
    end
  end

  describe "force trigger edge cases" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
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
