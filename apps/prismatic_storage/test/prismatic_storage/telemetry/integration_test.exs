defmodule PrismaticStorage.Telemetry.IntegrationTest do
  use ExUnit.Case, async: false

  # Exclude from standard test runs - integration tests
  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.SystemCollector
  alias PrismaticStorage.Telemetry.HealthCollector
  alias PrismaticStorage.Telemetry.OperationCollector
  alias PrismaticStorage.Telemetry.RealDataCollector
  alias PrismaticStorage.Telemetry.AdapterMonitor

  describe "Cross-collector integration" do
    test "all collectors can run simultaneously" do
      # Start all collectors with unique names
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :integration_system_collector,
          interval: 200
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :integration_health_collector,
          interval: 200
        )

      {:ok, operation_pid} =
        OperationCollector.start_link(
          name: :integration_operation_collector,
          interval: 200
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :integration_real_data_collector,
          interval: 200
        )

      {:ok, monitor_pid} =
        AdapterMonitor.start_link(
          name: :integration_adapter_monitor,
          interval: 200
        )

      # Wait for all collectors to complete at least one cycle
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        400 -> :ok
      end

      # Verify all collectors are alive
      assert Process.alive?(system_pid)
      assert Process.alive?(health_pid)
      assert Process.alive?(operation_pid)
      assert Process.alive?(real_data_pid)
      assert Process.alive?(monitor_pid)

      # Verify all collectors can return data
      system_metrics = SystemCollector.get_metrics(system_pid)
      assert is_map(system_metrics)

      health_data = HealthCollector.get_health(health_pid)
      assert is_map(health_data)

      operation_metrics = OperationCollector.get_metrics(operation_pid)
      assert is_map(operation_metrics)

      real_data_snapshot = RealDataCollector.get_snapshot(real_data_pid)
      assert is_map(real_data_snapshot)

      alerts = AdapterMonitor.get_alerts(monitor_pid)
      assert is_list(alerts)

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
      GenServer.stop(operation_pid)
      GenServer.stop(real_data_pid)
      GenServer.stop(monitor_pid)
    end

    test "collectors can be paused and resumed independently" do
      # Start two collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :pause_test_system,
          interval: 100
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :pause_test_health,
          interval: 100
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Pause system collector
      SystemCollector.pause(system_pid)

      # Get collection counts
      system_metrics1 = SystemCollector.get_metrics(system_pid)
      system_count1 = system_metrics1.collection_count

      # Wait while health collector continues
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # System collector should not have collected
      system_metrics2 = SystemCollector.get_metrics(system_pid)
      system_count2 = system_metrics2.collection_count
      assert system_count2 == system_count1

      # Health collector should have data
      health_data = HealthCollector.get_health(health_pid)
      assert is_map(health_data)

      # Resume system collector
      SystemCollector.resume(system_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # System collector should have collected again
      system_metrics3 = SystemCollector.get_metrics(system_pid)
      system_count3 = system_metrics3.collection_count
      assert system_count3 > system_count2

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
    end

    test "telemetry events from multiple collectors are received correctly" do
      test_pid = self()

      # Attach to multiple telemetry events
      :telemetry.attach(
        "integration-test-system",
        [:prismatic_storage, :system, :metrics],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :system_event)
        end,
        nil
      )

      :telemetry.attach(
        "integration-test-health",
        [:prismatic_storage, :health, :check],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :health_event)
        end,
        nil
      )

      :telemetry.attach(
        "integration-test-operations",
        [:prismatic_storage, :operations, :summary],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :operations_event)
        end,
        nil
      )

      :telemetry.attach(
        "integration-test-real-data",
        [:prismatic_storage, :real_data, :snapshot],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :real_data_event)
        end,
        nil
      )

      # Start collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :telemetry_test_system,
          interval: 100
        )

      {:ok, health_pid} =
        HealthCollector.start_link(
          name: :telemetry_test_health,
          interval: 100
        )

      {:ok, operation_pid} =
        OperationCollector.start_link(
          name: :telemetry_test_operations,
          interval: 100
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :telemetry_test_real_data,
          interval: 100
        )

      # Wait for events
      assert_receive :system_event, 500
      assert_receive :health_event, 500
      assert_receive :operations_event, 500
      assert_receive :real_data_event, 500

      # Clean up
      :telemetry.detach("integration-test-system")
      :telemetry.detach("integration-test-health")
      :telemetry.detach("integration-test-operations")
      :telemetry.detach("integration-test-real-data")

      GenServer.stop(system_pid)
      GenServer.stop(health_pid)
      GenServer.stop(operation_pid)
      GenServer.stop(real_data_pid)
    end

    test "collectors handle high-frequency data collection" do
      # Start collectors with very short intervals
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :high_freq_system,
          interval: 10
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :high_freq_real_data,
          interval: 10
        )

      # Wait for multiple rapid cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Collectors should still be alive and functional
      assert Process.alive?(system_pid)
      assert Process.alive?(real_data_pid)

      system_metrics = SystemCollector.get_metrics(system_pid)
      assert system_metrics.collection_count > 10

      real_data_snapshot = RealDataCollector.get_snapshot(real_data_pid)
      assert is_map(real_data_snapshot)

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(real_data_pid)
    end

    test "data consistency across collectors" do
      # Start collectors
      {:ok, system_pid} =
        SystemCollector.start_link(
          name: :consistency_system,
          interval: 100
        )

      {:ok, real_data_pid} =
        RealDataCollector.start_link(
          name: :consistency_real_data,
          interval: 100
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Get metrics from both collectors
      system_metrics = SystemCollector.get_metrics(system_pid)
      real_data_snapshot = RealDataCollector.get_snapshot(real_data_pid)

      # Both should report similar memory and process data
      # (within reasonable bounds due to timing differences)
      system_memory = system_metrics.memory_total
      real_data_memory = real_data_snapshot.memory_total

      # Memory values should be in same order of magnitude
      assert abs(system_memory - real_data_memory) / system_memory < 0.5

      system_procs = system_metrics.process_count
      real_data_procs = real_data_snapshot.process_count

      # Process counts should be very close
      assert abs(system_procs - real_data_procs) < 100

      # Clean up
      GenServer.stop(system_pid)
      GenServer.stop(real_data_pid)
    end
  end

  describe "Collector stress testing" do
    test "collectors survive rapid start/stop cycles" do
      for _ <- 1..5 do
        {:ok, pid} =
          SystemCollector.start_link(
            name: :"stress_test_#{:erlang.unique_integer()}",
            interval: 100
          )

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end

        assert Process.alive?(pid)

        GenServer.stop(pid)
        refute Process.alive?(pid)
      end
    end

    test "collectors handle concurrent operations" do
      {:ok, pid} =
        SystemCollector.start_link(
          name: :concurrent_test,
          interval: 100
        )

      # Spawn multiple tasks accessing the collector concurrently
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            SystemCollector.get_metrics(pid)
          end)
        end

      results = Task.await_many(tasks)

      # All tasks should succeed
      assert length(results) == 20
      assert Enum.all?(results, &is_map/1)

      GenServer.stop(pid)
    end

    test "collectors maintain performance under load" do
      {:ok, pid} =
        SystemCollector.start_link(
          name: :load_test,
          interval: 50
        )

      # Measure time for 100 metric retrievals
      start_time = System.monotonic_time(:millisecond)

      for _ <- 1..100 do
        SystemCollector.get_metrics(pid)
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in reasonable time (< 1 second for 100 calls)
      assert duration < 1000

      GenServer.stop(pid)
    end
  end

  describe "Error recovery integration" do
    test "collectors recover from telemetry handler crashes" do
      test_pid = self()

      # Attach a handler that will crash
      :telemetry.attach(
        "crashing-handler",
        [:prismatic_storage, :system, :metrics],
        fn _event, _measurements, _metadata, _ ->
          send(test_pid, :handler_called)
          raise "Intentional crash"
        end,
        nil
      )

      {:ok, pid} =
        SystemCollector.start_link(
          name: :crash_recovery_test,
          interval: 100
        )

      # Wait for event
      assert_receive :handler_called, 500

      # Collector should still be alive despite handler crash
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      assert Process.alive?(pid)

      # Should still be able to get metrics
      metrics = SystemCollector.get_metrics(pid)
      assert is_map(metrics)

      :telemetry.detach("crashing-handler")
      GenServer.stop(pid)
    end
  end
end
