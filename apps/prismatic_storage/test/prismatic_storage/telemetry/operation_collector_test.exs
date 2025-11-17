defmodule PrismaticStorage.Telemetry.OperationCollectorTest do
  use ExUnit.Case, async: false
  doctest PrismaticStorage.Telemetry.OperationCollector
  use PropCheck

  @moduletag :slow
  @moduletag :integration

  alias PrismaticStorage.Telemetry.OperationCollector

  describe "OperationCollector GenServer" do
    test "starts successfully with default options" do
      {:ok, pid} = OperationCollector.start_link(name: :test_operation_collector)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts successfully with custom interval" do
      {:ok, pid} =
        OperationCollector.start_link(name: :test_operation_collector_custom, interval: 10_000)

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "collects operation metrics successfully" do
      {:ok, pid} =
        OperationCollector.start_link(name: :test_operation_collector_metrics, interval: 100)

      Process.sleep(150)
      metrics = OperationCollector.get_metrics(pid)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operation_counts)
      assert Map.has_key?(metrics, :collection_count)

      GenServer.stop(pid)
    end

    test "pause and resume collection" do
      {:ok, pid} =
        OperationCollector.start_link(name: :test_operation_collector_pause, interval: 100)

      # Get initial metrics
      Process.sleep(150)
      metrics1 = OperationCollector.get_metrics(pid)
      collection_count1 = metrics1.collection_count

      # Pause collection
      send(pid, :pause_collection)
      Process.sleep(300)

      metrics2 = OperationCollector.get_metrics(pid)
      collection_count2 = metrics2.collection_count

      # Should not have collected during pause
      assert collection_count2 == collection_count1

      # Resume collection
      send(pid, :resume_collection)
      Process.sleep(300)

      metrics3 = OperationCollector.get_metrics(pid)
      collection_count3 = metrics3.collection_count

      # Should have collected after resume
      assert collection_count3 > collection_count2

      GenServer.stop(pid)
    end
  end

  describe "OperationCollector metrics structure" do
    property "collected metrics always have required fields" do
      forall interval <- pos_integer() do
        constrained_interval = max(100, min(interval, 10_000))

        {:ok, pid} =
          OperationCollector.start_link(
            name: :"test_operation_collector_#{:erlang.unique_integer()}",
            interval: constrained_interval
          )

        Process.sleep(constrained_interval + 100)
        metrics = OperationCollector.get_metrics(pid)

        result =
          is_map(metrics) and
            Map.has_key?(metrics, :operation_counts) and
            Map.has_key?(metrics, :collection_count)

        GenServer.stop(pid)
        result
      end
    end

    property "operation counts is always a map" do
      forall _ <- integer() do
        {:ok, pid} =
          OperationCollector.start_link(
            name: :"test_operation_collector_counts_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        metrics = OperationCollector.get_metrics(pid)

        operation_counts = Map.get(metrics, :operation_counts, %{})
        result = is_map(operation_counts)

        GenServer.stop(pid)
        result
      end
    end

    property "collection count is always a non-negative integer" do
      forall _ <- integer() do
        {:ok, pid} =
          OperationCollector.start_link(
            name: :"test_operation_collector_count_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        metrics = OperationCollector.get_metrics(pid)

        collection_count = Map.get(metrics, :collection_count, 0)

        result =
          is_integer(collection_count) and
            collection_count >= 0

        GenServer.stop(pid)
        result
      end
    end

    property "collection count increases monotonically" do
      forall _ <- integer() do
        {:ok, pid} =
          OperationCollector.start_link(
            name: :"test_operation_collector_monotonic_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(100)
        metrics1 = OperationCollector.get_metrics(pid)
        count1 = Map.get(metrics1, :collection_count, 0)

        Process.sleep(150)
        metrics2 = OperationCollector.get_metrics(pid)
        count2 = Map.get(metrics2, :collection_count, 0)

        Process.sleep(150)
        metrics3 = OperationCollector.get_metrics(pid)
        count3 = Map.get(metrics3, :collection_count, 0)

        result = count1 <= count2 and count2 <= count3

        GenServer.stop(pid)
        result
      end
    end

    property "operation counts contain only non-negative values" do
      forall _ <- integer() do
        {:ok, pid} =
          OperationCollector.start_link(
            name: :"test_operation_collector_values_#{:erlang.unique_integer()}",
            interval: 100
          )

        Process.sleep(200)
        metrics = OperationCollector.get_metrics(pid)

        operation_counts = Map.get(metrics, :operation_counts, %{})

        result =
          if map_size(operation_counts) > 0 do
            Enum.all?(operation_counts, fn {_key, value} ->
              is_integer(value) and value >= 0
            end)
          else
            # Empty operation counts map is valid
            true
          end

        GenServer.stop(pid)
        result
      end
    end
  end

  describe "OperationCollector telemetry events" do
    setup do
      test_pid = self()

      :telemetry.attach(
        "test-operation-collector",
        [:prismatic_storage, :operations, :summary],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-operation-collector")
      end)

      :ok
    end

    test "emits telemetry events with correct structure" do
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_telemetry,
          interval: 100
        )

      # Wait for at least one collection cycle
      assert_receive {:telemetry_event, event, measurements, metadata}, 500

      assert event == [:prismatic_storage, :operations, :summary]
      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.collector == OperationCollector

      # Verify measurements structure
      assert Map.has_key?(measurements, :total_operations)
      assert Map.has_key?(measurements, :collection_count)
      assert is_integer(measurements.total_operations)
      assert is_integer(measurements.collection_count)
      assert measurements.total_operations >= 0
      assert measurements.collection_count >= 0

      GenServer.stop(pid)
    end
  end

  describe "OperationCollector telemetry event handling" do
    test "handles operation start events" do
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_start,
          interval: 100
        )

      # Emit a test operation start event
      :telemetry.execute(
        [:prismatic_storage, :operation, :start],
        %{system_time: System.system_time()},
        %{adapter: :test_adapter, operation: :get, key: "test_key"}
      )

      # Collector should still be alive and functional
      assert Process.alive?(pid)
      metrics = OperationCollector.get_metrics(pid)
      assert is_map(metrics)

      GenServer.stop(pid)
    end

    test "handles operation stop events" do
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_stop,
          interval: 100
        )

      # Emit a test operation stop event
      :telemetry.execute(
        [:prismatic_storage, :operation, :stop],
        %{duration: 1000},
        %{adapter: :test_adapter, operation: :get, key: "test_key"}
      )

      # Collector should still be alive and functional
      assert Process.alive?(pid)
      metrics = OperationCollector.get_metrics(pid)
      assert is_map(metrics)

      GenServer.stop(pid)
    end

    test "handles operation exception events" do
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_exception,
          interval: 100
        )

      # Emit a test operation exception event
      :telemetry.execute(
        [:prismatic_storage, :operation, :exception],
        %{duration: 1000},
        %{
          adapter: :test_adapter,
          operation: :get,
          key: "test_key",
          kind: :error,
          reason: :test_error
        }
      )

      # Collector should still be alive and functional
      assert Process.alive?(pid)
      metrics = OperationCollector.get_metrics(pid)
      assert is_map(metrics)

      GenServer.stop(pid)
    end
  end

  describe "OperationCollector fault tolerance" do
    test "survives invalid configuration gracefully" do
      # Start with invalid interval
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_invalid,
          interval: -100
        )

      assert Process.alive?(pid)

      # Should still be able to get metrics
      metrics = OperationCollector.get_metrics(pid)
      assert is_map(metrics)

      GenServer.stop(pid)
    end

    test "handles pause/resume commands when not collecting" do
      {:ok, pid} =
        OperationCollector.start_link(
          name: :test_operation_collector_commands,
          interval: 100
        )

      # Multiple pause commands should not crash
      send(pid, :pause_collection)
      send(pid, :pause_collection)
      send(pid, :pause_collection)

      assert Process.alive?(pid)

      # Multiple resume commands should not crash
      send(pid, :resume_collection)
      send(pid, :resume_collection)
      send(pid, :resume_collection)

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end
end
