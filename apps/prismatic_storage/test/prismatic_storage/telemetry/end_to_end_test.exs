defmodule PrismaticStorage.Telemetry.EndToEndTest do
  use ExUnit.Case, async: false

  # Exclude from standard test runs - end-to-end tests
  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.TelemetryCoordinator
  alias PrismaticStorage.Telemetry.SystemCollector
  alias PrismaticStorage.Telemetry.HealthCollector
  alias PrismaticStorage.Telemetry.OperationCollector
  alias PrismaticStorage.Telemetry.RealDataCollector
  alias PrismaticStorage.Telemetry.AdapterMonitor

  describe "End-to-end telemetry flow" do
    test "complete telemetry pipeline from collection to aggregation" do
      test_pid = self()

      # Attach to all telemetry events to track the flow
      events_to_track = [
        [:prismatic_storage, :system, :metrics],
        [:prismatic_storage, :health, :check],
        [:prismatic_storage, :operations, :summary],
        [:prismatic_storage, :real_data, :snapshot]
      ]

      Enum.each(events_to_track, fn event ->
        event_name = Enum.join(event, "_")

        :telemetry.attach(
          "e2e-#{event_name}",
          event,
          fn event, measurements, metadata, _ ->
            send(test_pid, {:telemetry_event, event, measurements, metadata})
          end,
          nil
        )
      end)

      # Start all collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_system_collector,
          interval: 100
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :e2e_health_collector,
          interval: 100
        )

      {:ok, operation_pid} =
        OperationCollector.start_link(
          name: :e2e_operation_collector,
          interval: 100
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :e2e_real_data_collector,
          interval: 100
        )

      {:ok, monitor_pid} =
        AdapterMonitor.start_link(
          name: :e2e_adapter_monitor,
          interval: 100
        )

      # Wait for all collectors to emit events
      assert_receive {:telemetry_event, [:prismatic_storage, :system, :metrics], _, _}, 500
      assert_receive {:telemetry_event, [:prismatic_storage, :health, :check], _, _}, 500
      assert_receive {:telemetry_event, [:prismatic_storage, :operations, :summary], _, _}, 500
      assert_receive {:telemetry_event, [:prismatic_storage, :real_data, :snapshot], _, _}, 500

      # Verify coordinator aggregates all data correctly
      dashboard_data = TelemetryCoordinator.get_dashboard_data()

      assert is_map(dashboard_data)
      assert map_size(dashboard_data) > 0

      # Verify individual data sources
      system_health = TelemetryCoordinator.get_system_health()
      assert is_map(system_health)

      adapter_health = TelemetryCoordinator.get_health_report()
      assert is_map(adapter_health)

      performance_stats = TelemetryCoordinator.get_adapter_performance()
      assert is_map(performance_stats)

      # Clean up
      Enum.each(events_to_track, fn event ->
        event_name = Enum.join(event, "_")
        :telemetry.detach("e2e-#{event_name}")
      end)

      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
      GenServer.stop(operation_pid)
      GenServer.stop(real_data_pid)
      GenServer.stop(monitor_pid)
    end

    test "telemetry events flow through entire system" do
      test_pid = self()
      received_events = []

      # Attach to storage operation events
      :telemetry.attach(
        "e2e-operation-flow",
        [:prismatic_storage, :operation, :stop],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:operation_complete, event, measurements, metadata})
        end,
        nil
      )

      # Start operation collector to listen for these events
      {:ok, operation_pid} =
        OperationCollector.start_link(
          name: :e2e_flow_operation_collector,
          interval: 100
        )

      # Emit some test operation events
      for i <- 1..5 do
        :telemetry.execute(
          [:prismatic_storage, :operation, :stop],
          %{duration: i * 100},
          %{adapter: :test_adapter, operation: :get, key: "test_key_#{i}"}
        )
      end

      # Wait a bit for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Verify operation collector received and tracked the events
      metrics = OperationCollector.get_metrics(operation_pid)
      assert is_map(metrics)

      # Clean up
      :telemetry.detach("e2e-operation-flow")
      GenServer.stop(operation_pid)
    end

    test "real-time data collection and aggregation pipeline" do
      # Start collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_realtime_system,
          interval: 50
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :e2e_realtime_real_data,
          interval: 50
        )

      # Wait for multiple collection cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Verify data is being collected regularly
      system_metrics = SystemCollector.get_metrics(system_pid)
      assert system_metrics.collection_count >= 3

      real_data_snapshot = RealDataCollector.get_snapshot(real_data_pid)
      assert is_map(real_data_snapshot)

      # Verify coordinator provides up-to-date aggregated view
      dashboard_data = TelemetryCoordinator.get_dashboard_data()
      assert is_map(dashboard_data)

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(real_data_pid)
    end

    test "health monitoring flows to coordinator and chart data" do
      # Start health collector
      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :e2e_health_flow,
          interval: 100
        )

      # Wait for collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Verify health data flows through entire system
      health_data = HealthCollector.get_health(health_pid)
      assert is_map(health_data)

      # Should be reflected in coordinator
      coordinator_health = TelemetryCoordinator.get_health_report()
      assert is_map(coordinator_health)

      # Clean up
      GenServer.stop(health_pid)
    end

    test "pause/resume functionality propagates through system" do
      # Start collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_pause_system,
          interval: 100
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :e2e_pause_health,
          interval: 100
        )

      # Wait for initial collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Get initial counts
      system_metrics1 = SystemCollector.get_metrics(system_pid)
      count1 = system_metrics1.collection_count

      # Pause both collectors
      SystemCollector.pause(system_pid)
      send(health_pid, :pause_collection)

      # Wait
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Verify no new collections happened
      system_metrics2 = SystemCollector.get_metrics(system_pid)
      count2 = system_metrics2.collection_count
      assert count2 == count1

      # Resume both collectors
      SystemCollector.resume(system_pid)
      send(health_pid, :resume_collection)

      # Wait for new collections
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Verify collections resumed
      system_metrics3 = SystemCollector.get_metrics(system_pid)
      count3 = system_metrics3.collection_count
      assert count3 > count2

      # Data should still be available through coordinator
      dashboard_data = TelemetryCoordinator.get_dashboard_data()
      assert is_map(dashboard_data)

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
    end

    test "error handling throughout telemetry pipeline" do
      test_pid = self()

      # Attach a handler that will crash
      :telemetry.attach(
        "e2e-crashing-handler",
        [:prismatic_storage, :system, :metrics],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :handler_called)
          raise "Intentional test crash"
        end,
        nil
      )

      # Start collector
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_error_handling,
          interval: 100
        )

      # Wait for event
      assert_receive :handler_called, 500

      # System should still be functional despite handler crash
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Collector should still be alive
      assert Process.alive?(system_pid)

      # Should still be able to get metrics
      metrics = SystemCollector.get_metrics(system_pid)
      assert is_map(metrics)

      # Coordinator should still work
      dashboard_data = TelemetryCoordinator.get_dashboard_data()
      assert is_map(dashboard_data)

      # Clean up
      :telemetry.detach("e2e-crashing-handler")
      GenServer.stop(system_pid)
    end

    test "high-load telemetry pipeline performance" do
      # Start all collectors with high frequency
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_highload_system,
          interval: 10
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :e2e_highload_health,
          interval: 10
        )

      {:ok, operation_pid} =
        OperationCollector.start_link(
          name: :e2e_highload_operation,
          interval: 10
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :e2e_highload_real_data,
          interval: 10
        )

      # Generate high load with concurrent metric requests
      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            for _ <- 1..10 do
              TelemetryCoordinator.get_dashboard_data()

              receive do
                {:cancel_operation} -> {:error, :operation_cancelled}
              after
                5 -> :ok
              end
            end
          end)
        end

      # Wait for all tasks
      Task.await_many(tasks, 10_000)

      # All collectors should still be alive
      assert Process.alive?(system_pid)
      assert Process.alive?(health_pid)
      assert Process.alive?(operation_pid)
      assert Process.alive?(real_data_pid)

      # System should still be responsive
      dashboard_data = TelemetryCoordinator.get_dashboard_data()
      assert is_map(dashboard_data)

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
      GenServer.stop(operation_pid)
      GenServer.stop(real_data_pid)
    end

    test "telemetry data consistency across multiple access points" do
      # Start collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :e2e_consistency_system,
          interval: 100
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :e2e_consistency_real_data,
          interval: 100
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Get data from different access points at the same time
      system_metrics = SystemCollector.get_metrics(system_pid)
      real_data_snapshot = RealDataCollector.get_snapshot(real_data_pid)
      coordinator_dashboard = TelemetryCoordinator.get_dashboard_data()

      # All should report similar system state
      assert is_map(system_metrics)
      assert is_map(real_data_snapshot)
      assert is_map(coordinator_dashboard)

      # Memory values should be in same ballpark
      assert abs(system_metrics.memory_total - real_data_snapshot.memory_total) /
               system_metrics.memory_total < 0.5

      # Process counts should be very close
      assert abs(system_metrics.process_count - real_data_snapshot.process_count) < 100

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(real_data_pid)
    end
  end

  describe "End-to-end telemetry lifecycle" do
    test "complete lifecycle from startup to shutdown" do
      # Start all collectors
      collectors = [
        {:system, SystemCollector, :e2e_lifecycle_system},
        {:health, HealthCollector, :e2e_lifecycle_health},
        {:operation, OperationCollector, :e2e_lifecycle_operation},
        {:real_data, RealDataCollector, :e2e_lifecycle_real_data},
        {:monitor, AdapterMonitor, :e2e_lifecycle_monitor}
      ]

      pids =
        Enum.map(collectors, fn {_type, module, name} ->
          {:ok, pid} = module.start_link(name: name, interval: 100)
          {name, pid}
        end)

      # Verify startup - all collectors alive
      Enum.each(pids, fn {_name, pid} ->
        assert Process.alive?(pid)
      end)

      # Wait for normal operation
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Verify data collection during operation
      dashboard_data = TelemetryCoordinator.get_dashboard_data()
      assert is_map(dashboard_data)

      # Graceful shutdown
      Enum.each(pids, fn {_name, pid} ->
        GenServer.stop(pid)
        refute Process.alive?(pid)
      end)

      # Coordinator should still be functional (handling missing collectors gracefully)
      final_dashboard = TelemetryCoordinator.get_dashboard_data()
      assert is_map(final_dashboard)
    end
  end
end
