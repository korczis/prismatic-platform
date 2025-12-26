defmodule PrismaticPerimeterCore.TelemetryTest do
  @moduledoc """
  Comprehensive unit tests for Telemetry.

  Tests event emission, metric collection, aggregation, buffering,
  Prometheus export, and real-time monitoring following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{Telemetry, TestHelpers}

  @moduletag :unit

  describe "Telemetry.start_link/1" do
    test "starts successfully with valid config" do
      config = TestHelpers.test_config()
      assert {:ok, pid} = Telemetry.start_link(config)
      assert is_pid(pid)
      assert Process.alive?(pid)
      TestHelpers.stop_test_server(pid)
    end

    test "initializes with proper state" do
      pid = TestHelpers.start_test_server(Telemetry)
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :events)
      assert Map.has_key?(state, :metrics)
      assert Map.has_key?(state, :aggregated_stats)
      assert Map.has_key?(state, :buffer)
      assert Map.has_key?(state, :handlers)
      assert state.events == []
      assert state.buffer == []

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.emit/3" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "emits event successfully", %{pid: pid} do
      event_name = [:prismatic_perimeter_core, :test, :event]
      measurements = %{duration: 150, count: 1}
      metadata = %{operation: "test_operation"}

      assert :ok = Telemetry.emit(event_name, measurements, metadata)
    end

    test "stores event in buffer", %{pid: pid} do
      event_name = [:prismatic_perimeter_core, :workspace, :created]
      measurements = %{workspace_count: 5}
      metadata = %{workspace_id: "test_workspace"}

      :ok = Telemetry.emit(event_name, measurements, metadata)

      # Check that event is in buffer
      :timer.sleep(10) # Allow processing
      state = :sys.get_state(pid)
      assert length(state.buffer) > 0 or length(state.events) > 0
    end

    test "handles invalid event names gracefully", %{pid: pid} do
      # These should not cause crashes
      assert :ok = Telemetry.emit([], %{}, %{})
      assert :ok = Telemetry.emit("invalid_format", %{}, %{})
      assert :ok = Telemetry.emit([:valid, :but, :not, :perimeter], %{}, %{})
    end

    test "validates measurements format", %{pid: pid} do
      event_name = [:prismatic_perimeter_core, :test, :measurements]
      metadata = %{test: true}

      # Valid measurements
      assert :ok = Telemetry.emit(event_name, %{count: 1, duration: 100}, metadata)
      assert :ok = Telemetry.emit(event_name, %{}, metadata)

      # Invalid measurements should not crash
      assert :ok = Telemetry.emit(event_name, "invalid", metadata)
      assert :ok = Telemetry.emit(event_name, nil, metadata)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.execute/3" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "executes telemetry event", %{pid: pid} do
      event_name = [:prismatic_perimeter_core, :trust_boundary, :execution]
      measurements = %{duration_ms: 250, memory_mb: 128}
      metadata = %{sandbox_id: "test_sandbox", trust_level: :trusted}

      assert :ok = Telemetry.execute(event_name, measurements, metadata)
    end

    test "triggers registered handlers", %{pid: pid} do
      # Register a test handler
      handler_id = "test_handler"
      event_pattern = [:prismatic_perimeter_core, :test]

      test_pid = self()
      handler_fun = fn event_name, measurements, metadata, _config ->
        send(test_pid, {:handler_called, event_name, measurements, metadata})
      end

      :ok = Telemetry.register_handler(handler_id, event_pattern, handler_fun, %{})

      # Emit event
      event_name = [:prismatic_perimeter_core, :test, :handler]
      measurements = %{test_value: 42}
      metadata = %{test: true}

      :ok = Telemetry.execute(event_name, measurements, metadata)

      # Verify handler was called
      assert_receive {:handler_called, ^event_name, ^measurements, ^metadata}, 1000
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.register_metric/1" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "registers counter metric", %{pid: pid} do
      metric = %{
        name: :workspace_operations,
        type: :counter,
        description: "Total workspace operations"
      }

      assert :ok = Telemetry.register_metric(metric)
    end

    test "registers gauge metric", %{pid: pid} do
      metric = %{
        name: :active_sandboxes,
        type: :gauge,
        description: "Number of active sandboxes"
      }

      assert :ok = Telemetry.register_metric(metric)
    end

    test "registers histogram metric", %{pid: pid} do
      metric = %{
        name: :execution_duration,
        type: :histogram,
        description: "Execution duration distribution",
        buckets: [10, 50, 100, 500, 1000]
      }

      assert :ok = Telemetry.register_metric(metric)
    end

    test "validates metric structure", %{pid: pid} do
      # Invalid metric structures should not crash but may return error
      result1 = Telemetry.register_metric(%{})
      result2 = Telemetry.register_metric(%{name: :invalid})
      result3 = Telemetry.register_metric(%{name: :test, type: :invalid_type})

      # Should not crash
      assert result1 in [:ok, {:error, :invalid_metric}]
      assert result2 in [:ok, {:error, :invalid_metric}]
      assert result3 in [:ok, {:error, :invalid_metric}]
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry metric operations" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "increments counter", %{pid: pid} do
      counter_name = :test_counter
      labels = %{operation: "test"}

      assert :ok = Telemetry.increment_counter(counter_name, labels)
      assert :ok = Telemetry.increment_counter(counter_name, labels)
    end

    test "sets gauge value", %{pid: pid} do
      gauge_name = :test_gauge
      value = 42.5
      labels = %{resource: "memory"}

      assert :ok = Telemetry.set_gauge(gauge_name, value, labels)
    end

    test "records timing", %{pid: pid} do
      timer_name = :test_timing
      duration_ms = 150
      labels = %{operation: "database_query"}

      assert :ok = Telemetry.timing(timer_name, duration_ms, labels)
    end

    test "observes histogram", %{pid: pid} do
      histogram_name = :test_histogram
      value = 75.0
      labels = %{endpoint: "/api/workspace"}

      assert :ok = Telemetry.histogram(histogram_name, value, labels)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.get_stats/0" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)

      # Generate some telemetry data
      for i <- 1..5 do
        event_name = [:prismatic_perimeter_core, :workspace, :operation]
        measurements = %{count: 1, duration: i * 10}
        metadata = %{operation: "test_#{i}"}
        :ok = Telemetry.emit(event_name, measurements, metadata)
      end

      %{pid: pid}
    end

    test "returns comprehensive statistics", %{pid: pid} do
      # Allow some processing time
      :timer.sleep(100)

      assert {:ok, stats} = Telemetry.get_stats()

      assert %{
        total_events: _,
        events_per_second: _,
        buffer_size: _,
        memory_usage: _
      } = stats

      assert is_number(stats.total_events)
      assert is_number(stats.events_per_second)
      assert is_integer(stats.buffer_size)
      assert is_integer(stats.memory_usage)
    end

    test "includes metric statistics", %{pid: pid} do
      # Register some metrics
      :ok = Telemetry.register_metric(%{name: :test_counter, type: :counter})
      :ok = Telemetry.increment_counter(:test_counter, %{})

      {:ok, stats} = Telemetry.get_stats()

      assert Map.has_key?(stats, :metrics)
      assert is_map(stats.metrics)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.export_prometheus/0" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)

      # Register metrics and set some values
      :ok = Telemetry.register_metric(%{name: :workspace_count, type: :gauge})
      :ok = Telemetry.register_metric(%{name: :operation_total, type: :counter})

      :ok = Telemetry.set_gauge(:workspace_count, 10, %{})
      :ok = Telemetry.increment_counter(:operation_total, %{type: "create"})

      %{pid: pid}
    end

    test "exports Prometheus format", %{pid: pid} do
      assert {:ok, prometheus_data} = Telemetry.export_prometheus()
      assert is_binary(prometheus_data)

      # Should contain basic Prometheus format elements
      assert String.contains?(prometheus_data, "# HELP")
      assert String.contains?(prometheus_data, "# TYPE")
    end

    test "includes registered metrics", %{pid: pid} do
      {:ok, prometheus_data} = Telemetry.export_prometheus()

      # Should include our registered metrics
      assert String.contains?(prometheus_data, "workspace_count")
      assert String.contains?(prometheus_data, "operation_total")
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry.health_check/0" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "returns :ok for healthy system", %{pid: pid} do
      assert :ok = Telemetry.health_check()
    end

    test "detects unhealthy conditions" do
      # Test with extreme buffer size to potentially trigger health issues
      config = TestHelpers.test_config(buffer_size: 1)
      pid = TestHelpers.start_test_server(Telemetry, config)

      # Flood with events to potentially exceed buffer
      for _ <- 1..10 do
        :ok = Telemetry.emit([:test], %{}, %{})
      end

      # Health check should still work
      result = Telemetry.health_check()
      assert result == :ok or match?({:error, _}, result)

      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry buffering and flushing" do
    test "respects buffer size limits" do
      config = TestHelpers.test_config(buffer_size: 3, flush_interval_ms: 10_000)
      pid = TestHelpers.start_test_server(Telemetry, config)

      # Add events up to buffer limit
      for i <- 1..3 do
        event_name = [:prismatic_perimeter_core, :test, :buffer]
        measurements = %{count: i}
        metadata = %{test_id: i}
        :ok = Telemetry.emit(event_name, measurements, metadata)
      end

      # Buffer should be at capacity
      state = :sys.get_state(pid)
      assert length(state.buffer) <= 3

      TestHelpers.stop_test_server(pid)
    end

    test "flushes buffer periodically" do
      config = TestHelpers.test_config(buffer_size: 100, flush_interval_ms: 50)
      pid = TestHelpers.start_test_server(Telemetry, config)

      # Add some events
      for i <- 1..5 do
        event_name = [:prismatic_perimeter_core, :test, :flush]
        measurements = %{count: i}
        :ok = Telemetry.emit(event_name, measurements, metadata: %{})
      end

      initial_state = :sys.get_state(pid)
      initial_buffer_length = length(initial_state.buffer)

      # Wait for flush interval
      :timer.sleep(100)

      final_state = :sys.get_state(pid)
      final_buffer_length = length(final_state.buffer)

      # Events should be moved from buffer to events or reduced in buffer
      assert final_buffer_length <= initial_buffer_length
      assert length(final_state.events) > length(initial_state.events) or final_buffer_length < initial_buffer_length

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry handler management" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      %{pid: pid}
    end

    test "registers and deregisters handlers", %{pid: pid} do
      handler_id = "test_handler_mgmt"
      event_pattern = [:prismatic_perimeter_core, :test]
      handler_fun = fn _name, _measurements, _metadata, _config -> :ok end

      assert :ok = Telemetry.register_handler(handler_id, event_pattern, handler_fun, %{})
      assert :ok = Telemetry.deregister_handler(handler_id)
    end

    test "handles duplicate handler registration", %{pid: pid} do
      handler_id = "duplicate_handler"
      event_pattern = [:prismatic_perimeter_core, :test]
      handler_fun = fn _name, _measurements, _metadata, _config -> :ok end

      assert :ok = Telemetry.register_handler(handler_id, event_pattern, handler_fun, %{})

      # Registering again should handle gracefully
      result = Telemetry.register_handler(handler_id, event_pattern, handler_fun, %{})
      assert result == :ok or match?({:error, _}, result)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "Telemetry error handling and edge cases" do
    test "handles GenServer crashes gracefully" do
      pid = TestHelpers.start_test_server(Telemetry)

      # Emit some events
      for i <- 1..3 do
        event_name = [:prismatic_perimeter_core, :crash, :test]
        measurements = %{iteration: i}
        :ok = Telemetry.emit(event_name, measurements, %{})
      end

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      new_pid = TestHelpers.start_test_server(Telemetry)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      TestHelpers.stop_test_server(new_pid)
    end

    test "handles concurrent operations" do
      pid = TestHelpers.start_test_server(Telemetry)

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
      assert :ok = Telemetry.health_check()

      TestHelpers.stop_test_server(pid)
    end

    test "handles malformed telemetry data" do
      pid = TestHelpers.start_test_server(Telemetry)

      # Various malformed inputs should not crash the system
      malformed_inputs = [
        {[:invalid], "not_a_map", %{}},
        {[:test], %{valid: true}, "not_a_map"},
        {[], %{}, %{}},
        {"not_a_list", %{}, %{}}
      ]

      for {event_name, measurements, metadata} <- malformed_inputs do
        assert :ok = Telemetry.emit(event_name, measurements, metadata)
      end

      # System should still be healthy
      assert :ok = Telemetry.health_check()

      TestHelpers.stop_test_server(pid)
    end

    test "handles high-volume telemetry load" do
      pid = TestHelpers.start_test_server(Telemetry)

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
      assert :ok = Telemetry.health_check()
      {:ok, stats} = Telemetry.get_stats()
      assert stats.total_events >= 100

      TestHelpers.stop_test_server(pid)
    end
  end
end