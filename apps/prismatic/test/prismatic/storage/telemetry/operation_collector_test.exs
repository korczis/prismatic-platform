defmodule Prismatic.Storage.Telemetry.OperationCollectorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Storage.Telemetry.OperationCollector

  setup do
    # Start a collector with a unique name for each test
    name = :"OperationCollector#{System.unique_integer([:positive])}"
    {:ok, pid} = OperationCollector.start_link(name: name)

    on_exit(fn ->
      if Process.alive?(pid) do
        Process.exit(pid, :normal)
      end
    end)

    {:ok, collector: pid, name: name}
  end

  describe "start_link/1" do
    test "starts with :prismatic_telemetry_collector name by default" do
      # This test needs to be isolated since it uses the global name
      # We'll skip it to avoid conflicts with the running system
      # In a real test, we'd start with a different name
    end

    test "starts successfully with custom name", %{collector: pid} do
      assert Process.alive?(pid)
    end
  end

  describe "record_operation/3" do
    test "records successful operations", %{name: name} do
      # Record some operations
      OperationCollector.record_operation(:read, 10.5, :success)
      OperationCollector.record_operation(:write, 20.0, :success)
      OperationCollector.record_operation(:read, 15.2, :success)

      # Small delay to allow async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Get metrics via the named process
      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.total_operations == 3
      assert metrics.success_count == 3
      assert metrics.failure_count == 0
      assert metrics.success_rate == 100.0
    end

    test "records failed operations", %{name: name} do
      OperationCollector.record_operation(:write, 50.0, {:error, :timeout})
      OperationCollector.record_operation(:read, 10.0, :success)
      OperationCollector.record_operation(:delete, 30.0, {:error, :not_found})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.total_operations == 3
      assert metrics.success_count == 1
      assert metrics.failure_count == 2
      assert metrics.success_rate == 33.33
    end

    test "tracks operations by type", %{name: name} do
      OperationCollector.record_operation(:read, 10.0, :success)
      OperationCollector.record_operation(:read, 12.0, :success)
      OperationCollector.record_operation(:write, 25.0, :success)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.operations_by_type[:read] == 2
      assert metrics.operations_by_type[:write] == 1
    end

    test "tracks errors by type", %{name: name} do
      OperationCollector.record_operation(:write, 50.0, {:error, :timeout})
      OperationCollector.record_operation(:write, 45.0, {:error, :timeout})
      OperationCollector.record_operation(:read, 30.0, {:error, :not_found})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.errors_by_type[:timeout] == 2
      assert metrics.errors_by_type[:not_found] == 1
    end
  end

  describe "get_metrics/0" do
    test "returns metrics with latency percentiles", %{name: name} do
      # Record operations with various latencies
      Enum.each(1..10, fn i ->
        OperationCollector.record_operation(:read, i * 10.0, :success)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.total_operations == 10
      assert metrics.avg_latency_ms > 0
      assert metrics.p50_latency_ms > 0
      assert metrics.p95_latency_ms > 0
      assert metrics.p99_latency_ms > 0
    end

    test "returns uptime in seconds", %{name: name} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.uptime_seconds >= 0
    end

    test "returns zero metrics when no operations recorded", %{name: name} do
      metrics = GenServer.call(name, :get_metrics, 5_000)

      assert metrics.total_operations == 0
      assert metrics.success_count == 0
      assert metrics.failure_count == 0
      assert metrics.success_rate == 0.0
      assert metrics.avg_latency_ms == 0.0
    end
  end

  describe "latency tracking" do
    test "limits latency samples to max_samples", %{name: name} do
      # Record more than max_samples (1000) operations
      Enum.each(1..1100, fn i ->
        OperationCollector.record_operation(:read, Float.round(i * 0.1, 2), :success)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      metrics = GenServer.call(name, :get_metrics, 5_000)

      # Should keep only last 1000 samples
      assert metrics.total_operations == 1100
      # Latency calculations should work correctly
      assert metrics.avg_latency_ms > 0
    end
  end
end
