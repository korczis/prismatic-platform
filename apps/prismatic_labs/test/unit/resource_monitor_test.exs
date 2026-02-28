defmodule PrismaticLabs.ResourceMonitorTest do
  use ExUnit.Case, async: false

  alias PrismaticLabs.ResourceMonitor
  alias PrismaticLabs.TestHelpers

  setup do
    # Ensure ResourceMonitor is running (may already be started in umbrella)
    case Process.whereis(ResourceMonitor) do
      nil -> start_supervised!(ResourceMonitor)
      _pid -> :already_running
    end

    :ok
  end

  describe "process monitoring" do
    test "tracks process resource usage" do
      # Spawn a test process
      test_pid =
        spawn(fn ->
          receive do
            :terminate -> :ok
          end
        end)

      limits = %{
        max_memory_mb: 100,
        max_cpu_percent: 50,
        max_execution_time_ms: 5000
      }

      ResourceMonitor.set_limits(test_pid, limits)

      # Get usage
      usage = ResourceMonitor.get_process_usage(test_pid)

      assert Map.has_key?(usage, :memory_bytes)
      assert Map.has_key?(usage, :heap_size)
      assert Map.has_key?(usage, :alive)
      assert usage.alive == true

      # Cleanup
      send(test_pid, :terminate)
    end

    test "returns zero usage for dead process" do
      # Create and kill a process
      dead_pid = spawn(fn -> :ok end)
      # Let it die
      Process.sleep(10)

      usage = ResourceMonitor.get_process_usage(dead_pid)

      assert usage.memory_bytes == 0
      assert usage.alive == false
    end
  end

  describe "limit enforcement" do
    test "tracks process within limits" do
      test_pid =
        spawn(fn ->
          receive do
            :terminate -> :ok
          end
        end)

      limits = %{
        # Very high limit
        max_memory_mb: 1000,
        # Very high limit
        max_cpu_percent: 90,
        # 10 seconds
        max_execution_time_ms: 10_000
      }

      ResourceMonitor.set_limits(test_pid, limits)

      # Process should stay alive
      Process.sleep(100)
      assert Process.alive?(test_pid)

      # Cleanup
      ResourceMonitor.unmonitor(test_pid)
      send(test_pid, :terminate)
    end

    test "terminates process exceeding execution time" do
      # Start process monitoring
      test_pid =
        spawn(fn ->
          receive do
            :terminate -> :ok
          after
            # Won't reach this due to time limit
            10_000 -> :ok
          end
        end)

      limits = %{
        max_memory_mb: 1000,
        max_cpu_percent: 90,
        # Very short time limit
        max_execution_time_ms: 100
      }

      ResourceMonitor.set_limits(test_pid, limits)

      # Wait for termination
      TestHelpers.wait_until(fn -> !Process.alive?(test_pid) end, 2000)

      refute Process.alive?(test_pid)
    end
  end

  describe "usage statistics" do
    test "provides usage for all monitored processes" do
      # Create multiple test processes
      pids =
        for _i <- 1..3 do
          spawn(fn ->
            receive do
              :terminate -> :ok
            end
          end)
        end

      # Set limits for each
      Enum.each(pids, fn pid ->
        ResourceMonitor.set_limits(pid, %{
          max_memory_mb: 100,
          max_cpu_percent: 50,
          max_execution_time_ms: 5000
        })
      end)

      # Get all usage
      all_usage = ResourceMonitor.get_all_usage()

      assert is_map(all_usage)
      assert map_size(all_usage) == 3

      # Check that all pids are present
      Enum.each(pids, fn pid ->
        assert Map.has_key?(all_usage, pid)
      end)

      # Cleanup
      Enum.each(pids, fn pid ->
        ResourceMonitor.unmonitor(pid)
        send(pid, :terminate)
      end)
    end
  end

  describe "telemetry integration" do
    test "emits resource warning events" do
      {_result, events} =
        TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
          # This is a simulation - in practice, warnings are emitted during monitoring cycles
          PrismaticLabs.Telemetry.emit(
            :resource_warning,
            %{
              usage_percentage: 0.85
            },
            %{
              pid: self(),
              limit_type: :memory
            }
          )
        end)

      warning_events =
        Enum.filter(events, fn event ->
          event.name == [:prismatic_labs, :resource_warning]
        end)

      assert length(warning_events) == 1

      warning_event = hd(warning_events)
      assert warning_event.measurements.usage_percentage == 0.85
      assert warning_event.metadata.limit_type == :memory
    end
  end

  describe "process cleanup" do
    test "removes dead processes from monitoring" do
      # Create process and add to monitoring
      test_pid = spawn(fn -> :ok end)

      ResourceMonitor.set_limits(test_pid, %{
        max_memory_mb: 100,
        max_cpu_percent: 50,
        max_execution_time_ms: 5000
      })

      # Wait for process to die
      Process.sleep(10)

      # Wait for monitoring cycle to clean up
      # Slightly longer than monitoring interval
      Process.sleep(1100)

      # Should not appear in all usage
      all_usage = ResourceMonitor.get_all_usage()
      refute Map.has_key?(all_usage, test_pid)
    end

    test "unmonitor removes process from tracking" do
      test_pid =
        spawn(fn ->
          receive do
            :terminate -> :ok
          end
        end)

      ResourceMonitor.set_limits(test_pid, %{
        max_memory_mb: 100,
        max_cpu_percent: 50,
        max_execution_time_ms: 5000
      })

      # Process should be monitored
      all_usage = ResourceMonitor.get_all_usage()
      assert Map.has_key?(all_usage, test_pid)

      # Unmonitor
      ResourceMonitor.unmonitor(test_pid)

      # Should not be in usage anymore
      all_usage = ResourceMonitor.get_all_usage()
      refute Map.has_key?(all_usage, test_pid)

      # Cleanup
      send(test_pid, :terminate)
    end
  end
end
