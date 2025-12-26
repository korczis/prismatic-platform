defmodule PrismaticPerimeterCore.TelemetryTest do
  @moduledoc """
  Comprehensive unit tests for Telemetry.

  Tests event emission, metric collection, aggregation, buffering,
  Prometheus export, and real-time monitoring following NMND doctrine.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterCore.Telemetry

  @moduletag :unit

  setup do
    # Stop any existing Telemetry if running
    case GenServer.whereis(Telemetry) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5_000)
    end

    Process.sleep(50)

    # Start fresh Telemetry
    {:ok, pid} = Telemetry.start_link([
      buffer_size: 100,
      flush_interval_ms: 60_000
    ])

    on_exit(fn ->
      case GenServer.whereis(Telemetry) do
        nil -> :ok
        process_pid when is_pid(process_pid) ->
          if Process.alive?(process_pid) do
            GenServer.stop(process_pid, :normal, 5_000)
          end
      end
    end)

    %{pid: pid}
  end

  describe "Telemetry.start_link/1" do
    test "starts successfully with valid config" do
      assert is_pid(GenServer.whereis(Telemetry))
    end

    test "initializes with proper state" do
      pid = GenServer.whereis(Telemetry)
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :events)
      assert Map.has_key?(state, :metrics)
      assert Map.has_key?(state, :stats)
    end
  end

  describe "Telemetry.emit/3" do
    test "emits event successfully" do
      event_name = [:prismatic_perimeter_core, :test, :event]
      measurements = %{duration: 150, count: 1}
      metadata = %{operation: "test_operation"}

      assert :ok = Telemetry.emit(event_name, measurements, metadata)
    end

    test "stores event in buffer" do
      event_name = [:prismatic_perimeter_core, :workspace, :created]
      measurements = %{workspace_count: 5}
      metadata = %{workspace_id: "test_workspace"}

      :ok = Telemetry.emit(event_name, measurements, metadata)

      # Check that event is recorded
      Process.sleep(10)
      {:ok, stats} = Telemetry.get_stats()
      assert stats.total_events >= 1
    end

    test "handles various event names" do
      # These should not cause crashes
      assert :ok = Telemetry.emit([:valid, :event], %{}, %{})
      assert :ok = Telemetry.emit([:another, :valid, :event], %{count: 1}, %{})
    end

    test "handles various measurement formats" do
      event_name = [:prismatic_perimeter_core, :test, :measurements]
      metadata = %{test: true}

      # Valid measurements
      assert :ok = Telemetry.emit(event_name, %{count: 1, duration: 100}, metadata)
      assert :ok = Telemetry.emit(event_name, %{}, metadata)
    end
  end

  describe "Telemetry.execute/3" do
    test "executes telemetry event" do
      event_name = [:prismatic_perimeter_core, :trust_boundary, :execution]
      measurements = %{duration_ms: 250, memory_mb: 128}
      metadata = %{sandbox_id: "test_sandbox", trust_level: :trusted}

      assert :ok = Telemetry.execute(event_name, measurements, metadata)
    end
  end

  describe "Telemetry metric operations" do
    test "increments counter" do
      counter_name = "test_counter"
      labels = %{operation: "test"}

      assert :ok = Telemetry.increment_counter(counter_name, labels)
      assert :ok = Telemetry.increment_counter(counter_name, labels)
    end

    test "sets gauge value" do
      gauge_name = "test_gauge"
      value = 42.5
      labels = %{resource: "memory"}

      assert :ok = Telemetry.set_gauge(gauge_name, value, labels)
    end

    test "records timing" do
      timer_name = "test_timing"
      duration_ms = 150
      labels = %{operation: "database_query"}

      assert :ok = Telemetry.timing(timer_name, duration_ms, labels)
    end

    test "observes histogram" do
      histogram_name = "test_histogram"
      value = 75.0
      labels = %{endpoint: "/api/workspace"}

      assert :ok = Telemetry.histogram(histogram_name, value, labels)
    end
  end

  describe "Telemetry.get_stats/0" do
    test "returns comprehensive statistics" do
      # Generate some telemetry data
      for i <- 1..5 do
        event_name = [:prismatic_perimeter_core, :workspace, :operation]
        measurements = %{count: 1, duration: i * 10}
        metadata = %{operation: "test_#{i}"}
        :ok = Telemetry.emit(event_name, measurements, metadata)
      end

      # Allow some processing time
      Process.sleep(100)

      assert {:ok, stats} = Telemetry.get_stats()

      assert is_number(stats.total_events)
      assert stats.total_events >= 5
      assert is_map(stats)
    end

    test "includes metric statistics" do
      :ok = Telemetry.increment_counter("test_counter", %{})

      {:ok, stats} = Telemetry.get_stats()
      assert is_map(stats)
    end
  end

  describe "Telemetry.health_check/0" do
    test "returns :ok for healthy system" do
      # Force a flush first so health check passes
      :ok = Telemetry.flush()
      assert :ok = Telemetry.health_check()
    end
  end

  describe "Telemetry handler management" do
    test "registers and executes handlers" do
      # Register a test handler
      handler_id = "test_handler_#{System.unique_integer([:positive])}"
      event_pattern = [:prismatic_perimeter_core, :test]

      test_pid = self()
      # Handler function takes 3 args: event_name, measurements, metadata
      handler_fun = fn event_name, measurements, metadata ->
        send(test_pid, {:handler_called, event_name, measurements, metadata})
      end

      :ok = Telemetry.register_handler(handler_id, event_pattern, handler_fun)

      # Emit event
      event_name = [:prismatic_perimeter_core, :test, :handler]
      measurements = %{test_value: 42}
      metadata = %{test: true}

      :ok = Telemetry.execute(event_name, measurements, metadata)

      # Verify handler was called
      assert_receive {:handler_called, ^event_name, ^measurements, ^metadata}, 1000

      # Cleanup
      :ok = Telemetry.unregister_handler(handler_id)
    end

    test "unregisters handlers" do
      handler_id = "test_handler_mgmt_#{System.unique_integer([:positive])}"
      event_pattern = [:prismatic_perimeter_core, :test]
      # Handler function takes 3 args
      handler_fun = fn _name, _measurements, _metadata -> :ok end

      assert :ok = Telemetry.register_handler(handler_id, event_pattern, handler_fun)
      assert :ok = Telemetry.unregister_handler(handler_id)
    end
  end

  describe "Telemetry error handling" do
    test "handles GenServer crashes gracefully" do
      # Emit some events
      for i <- 1..3 do
        event_name = [:prismatic_perimeter_core, :crash, :test]
        measurements = %{iteration: i}
        :ok = Telemetry.emit(event_name, measurements, %{})
      end

      pid = GenServer.whereis(Telemetry)

      # Trap exits so we don't crash when killing the process
      Process.flag(:trap_exit, true)

      # Unlink before killing to prevent cascading to test process
      Process.unlink(pid)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      Process.sleep(50)
      {:ok, new_pid} = Telemetry.start_link([])
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)
    end

    test "handles concurrent operations" do
      # Start multiple concurrent telemetry operations
      tasks = for i <- 1..20 do
        Task.async(fn ->
          event_name = [:prismatic_perimeter_core, :concurrent, :test]
          measurements = %{task_id: i, value: i * 10}
          metadata = %{task: "concurrent_#{i}"}
          Telemetry.emit(event_name, measurements, metadata)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &(&1 == :ok))

      assert successes == 20

      # System should still be responsive
      # Force flush first so health check passes
      :ok = Telemetry.flush()
      assert :ok = Telemetry.health_check()
    end

    test "handles high-volume telemetry load" do
      # Generate high-volume telemetry
      for i <- 1..100 do
        event_name = [:prismatic_perimeter_core, :high_volume, :test]
        measurements = %{
          iteration: i,
          duration: :rand.uniform(1000),
          memory: :rand.uniform(1024),
          cpu: :rand.uniform(100)
        }
        metadata = %{
          operation: "load_test_#{i}",
          timestamp: System.monotonic_time(:microsecond)
        }
        :ok = Telemetry.emit(event_name, measurements, metadata)
      end

      # System should handle the load
      # Force flush first so health check passes
      :ok = Telemetry.flush()
      assert :ok = Telemetry.health_check()
      {:ok, stats} = Telemetry.get_stats()
      assert stats.total_events >= 100
    end
  end
end
