defmodule Prismatic.Healing.WarningAggregatorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Healing.WarningAggregator

  @moduletag capture_log: true

  # Helper to ensure WarningAggregator is running and get its PID
  # Returns the PID whether started fresh or already running
  defp ensure_aggregator_started(opts \\ []) do
    case WarningAggregator.start_link(opts) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end

  # Helper to stop and restart with fresh state
  defp restart_aggregator(opts \\ []) do
    # Try to stop existing process
    case Process.whereis(WarningAggregator) do
      nil -> :ok
      pid ->
        try do
          GenServer.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
    end

    # Wait for process to terminate
    wait_for_process_to_stop(WarningAggregator, 500)

    # Start fresh
    {:ok, pid} = WarningAggregator.start_link(opts)
    pid
  end

  defp wait_for_process_to_stop(name, timeout) when timeout > 0 do
    case Process.whereis(name) do
      nil -> :ok
      _ ->
        Process.sleep(10)
        wait_for_process_to_stop(name, timeout - 10)
    end
  end
  defp wait_for_process_to_stop(_name, _timeout), do: :timeout

  describe "GenServer initialization" do
    test "starts with default configuration" do
      pid = restart_aggregator([])

      # Verify process is alive
      assert Process.alive?(pid)

      # Get initial state
      stats = WarningAggregator.get_stats()

      assert stats.total_warnings == 0
      assert is_map(stats.warning_counts)
      assert is_boolean(stats.self_healing_enabled)
    end

    test "starts with custom configuration" do
      pid = restart_aggregator(self_healing_enabled: false)

      stats = WarningAggregator.get_stats()
      refute stats.self_healing_enabled

      # Re-enable for other tests
      WarningAggregator.set_self_healing(true)
    end
  end

  describe "warning capture" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "captures and stores warnings" do
      timestamp = System.system_time(:millisecond)
      metadata = %{module: TestModule, function: "test/0", line: 42}

      WarningAggregator.capture_warning(:warning, "Test warning message", metadata, timestamp)

      # Allow async processing
      Process.sleep(50)

      warnings = WarningAggregator.get_warnings(limit: 10)

      assert length(warnings) == 1

      warning = List.first(warnings)
      assert warning.level == :warning
      assert warning.message == "Test warning message"
      assert warning.metadata == metadata
      assert warning.timestamp == timestamp
    end

    test "updates warning counts by category" do
      WarningAggregator.capture_warning(:warning, "Compile warning", %{category: :compile}, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:error, "Critical error", %{category: :critical}, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:warning, "Another compile warning", %{category: :compile}, System.system_time(:millisecond))

      # Allow async processing
      Process.sleep(50)

      stats = WarningAggregator.get_stats()

      assert stats.total_warnings == 3
      assert stats.warning_counts.compile == 2
      assert stats.warning_counts.critical == 1
    end

    test "filters warnings by category" do
      WarningAggregator.capture_warning(:warning, "Compile warning 1", %{category: :compile}, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:warning, "Performance warning", %{category: :performance}, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:warning, "Compile warning 2", %{category: :compile}, System.system_time(:millisecond))

      # Allow async processing
      Process.sleep(50)

      compile_warnings = WarningAggregator.get_warnings(category: :compile)

      assert length(compile_warnings) == 2
      assert Enum.all?(compile_warnings, fn w -> w.category == :compile end)
    end
  end

  describe "self-healing triggers" do
    setup do
      pid = restart_aggregator([])
      %{pid: pid}
    end

    test "manual trigger healing" do
      WarningAggregator.force_trigger_healing(:critical, "Manual test trigger")

      # Allow async processing
      Process.sleep(50)

      # Should not crash and should handle trigger request
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "enables and disables self-healing" do
      # Test enabling
      assert :ok = WarningAggregator.set_self_healing(true)
      stats = WarningAggregator.get_stats()
      assert stats.self_healing_enabled

      # Test disabling
      assert :ok = WarningAggregator.set_self_healing(false)
      stats = WarningAggregator.get_stats()
      refute stats.self_healing_enabled
    end
  end

  describe "warning cleanup" do
    setup do
      # Stop any existing process first
      if pid = Process.whereis(WarningAggregator) do
        GenServer.stop(pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "handles cleanup message" do
      # Send old warnings
      old_timestamp = System.system_time(:millisecond) - 400_000  # 6+ minutes ago
      WarningAggregator.capture_warning(:warning, "Old warning", %{}, old_timestamp)

      # Send recent warning
      recent_timestamp = System.system_time(:millisecond) - 60_000  # 1 minute ago
      WarningAggregator.capture_warning(:warning, "Recent warning", %{}, recent_timestamp)

      # Allow processing
      Process.sleep(50)

      # Trigger cleanup manually by sending message to GenServer
      send(Process.whereis(WarningAggregator), :cleanup_old_warnings)

      # Allow cleanup processing
      Process.sleep(50)

      warnings = WarningAggregator.get_warnings(limit: 10)

      # Should only have recent warning after cleanup
      assert length(warnings) <= 1
    end
  end

  describe "warning thresholds" do
    setup do
      # Stop any existing process first
      if pid = Process.whereis(WarningAggregator) do
        GenServer.stop(pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "categorizes warnings correctly" do
      compile_warning = %{module: SomeModule, function: "compile/1", file: "test.ex"}
      critical_warning = %{error_type: :critical_system_failure}
      perf_warning = %{category: :performance, metric: "latency"}

      WarningAggregator.capture_warning(:warning, "Compile issue", compile_warning, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:error, "Critical issue", critical_warning, System.system_time(:millisecond))
      WarningAggregator.capture_warning(:warning, "Slow operation", perf_warning, System.system_time(:millisecond))

      # Allow processing
      Process.sleep(50)

      stats = WarningAggregator.get_stats()

      # Should have different categories tracked
      assert is_map(stats.warning_counts)
      assert stats.total_warnings == 3
    end
  end

  # Property-based testing for warning handling
  describe "property-based warning tests" do
    @tag :property_based
    test "handles arbitrary warning data safely" do
      # Stop any existing process first
      if existing_pid = Process.whereis(WarningAggregator) do
        GenServer.stop(existing_pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Test with various data types
      test_cases = [
        {:warning, "String message", %{key: "value"}, System.system_time(:millisecond)},
        {:error, "", %{}, System.system_time(:millisecond)},
        {:info, "Info message", %{nested: %{data: [1, 2, 3]}}, System.system_time(:millisecond)},
        {:warning, nil, %{category: :test}, System.system_time(:millisecond)}
      ]

      Enum.each(test_cases, fn {level, message, metadata, timestamp} ->
        assert :ok = WarningAggregator.capture_warning(level, message, metadata, timestamp)
      end)

      # Allow processing
      Process.sleep(100)

      # Should not crash and should have processed all warnings
      assert Process.alive?(pid)

      stats = WarningAggregator.get_stats()
      assert stats.total_warnings >= length(test_cases)
    end
  end

  describe "edge cases and error handling" do
    test "handles process crash gracefully" do
      # Stop any existing process first
      if existing_pid = Process.whereis(WarningAggregator) do
        GenServer.stop(existing_pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])

      # Kill the process
      Process.exit(pid, :kill)

      # Allow restart
      Process.sleep(100)

      # Should be able to start a new one
      {:ok, new_pid} = WarningAggregator.start_link([])
      assert Process.alive?(new_pid)

      GenServer.stop(new_pid)
    end

    test "handles malformed input gracefully" do
      # Stop any existing process first
      if existing_pid = Process.whereis(WarningAggregator) do
        GenServer.stop(existing_pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Test malformed inputs don't crash the process
      WarningAggregator.capture_warning(:invalid_level, "test", %{}, "invalid_timestamp")
      WarningAggregator.capture_warning(:warning, "test", "invalid_metadata", System.system_time(:millisecond))

      # Allow processing
      Process.sleep(50)

      # Process should still be alive
      assert Process.alive?(pid)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "handles high volume of warnings efficiently" do
      # Stop any existing process first
      if existing_pid = Process.whereis(WarningAggregator) do
        GenServer.stop(existing_pid)
        Process.sleep(50)
      end

      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      start_time = System.monotonic_time(:millisecond)

      # Send 1000 warnings
      Enum.each(1..1000, fn i ->
        WarningAggregator.capture_warning(
          :warning,
          "Warning #{i}",
          %{index: i},
          System.system_time(:millisecond)
        )
      end)

      # Allow processing
      Process.sleep(500)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      stats = WarningAggregator.get_stats()

      # Should process 1000 warnings in reasonable time (< 2 seconds)
      assert duration < 2000
      assert stats.total_warnings >= 1000

      # Process should still be responsive
      assert is_map(WarningAggregator.get_stats())
    end
  end
end