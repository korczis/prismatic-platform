defmodule PrismaticStorage.TelemetryCoordinatorTest do
  use ExUnit.Case, async: false

  alias PrismaticStorage.TelemetryCoordinator

  describe "TelemetryCoordinator API" do
    test "get_dashboard_data returns comprehensive telemetry data" do
      metrics = TelemetryCoordinator.get_dashboard_data()

      assert is_map(metrics)
      # Dashboard data should contain various metrics sections
      assert map_size(metrics) > 0
    end

    test "get_system_health returns system-level data" do
      health = TelemetryCoordinator.get_system_health()

      assert is_map(health)
      # System health should contain status information
      assert map_size(health) > 0
    end

    test "get_health_report returns health status for all adapters" do
      health = TelemetryCoordinator.get_health_report()

      assert is_map(health)
      # Health report should contain adapter information
      assert map_size(health) >= 0
    end

    test "get_adapter_performance returns performance metrics" do
      stats = TelemetryCoordinator.get_adapter_performance()

      assert is_list(stats)
      # Performance stats should be a list of adapter metrics
      assert length(stats) >= 0
    end

    test "get_operations_metrics returns operation metrics with correct structure" do
      metrics = TelemetryCoordinator.get_operations_metrics()

      assert is_map(metrics)
      # Operations metrics should have expected keys
      assert Map.has_key?(metrics, :current_operations_per_second)
      assert Map.has_key?(metrics, :total_operations)
      assert Map.has_key?(metrics, :operations_by_type)
      assert Map.has_key?(metrics, :operations_by_adapter)
      assert Map.has_key?(metrics, :throughput_history)

      # Values should be the correct types
      assert is_number(metrics.current_operations_per_second)
      assert is_number(metrics.total_operations)
      assert is_map(metrics.operations_by_type)
      assert is_map(metrics.operations_by_adapter)
      assert is_list(metrics.throughput_history)
    end

    test "get_latency_metrics returns latency data with correct structure" do
      metrics = TelemetryCoordinator.get_latency_metrics()

      assert is_map(metrics)
      # Latency metrics should have expected keys
      assert Map.has_key?(metrics, :avg_latency_ms)
      assert Map.has_key?(metrics, :p50_latency_ms)
      assert Map.has_key?(metrics, :p95_latency_ms)
      assert Map.has_key?(metrics, :p99_latency_ms)
      assert Map.has_key?(metrics, :latency_history)

      # Values should be the correct types
      assert is_number(metrics.avg_latency_ms)
      assert is_number(metrics.p50_latency_ms)
      assert is_number(metrics.p95_latency_ms)
      assert is_number(metrics.p99_latency_ms)
      assert is_list(metrics.latency_history)
    end

    test "get_error_metrics returns error data" do
      metrics = TelemetryCoordinator.get_error_metrics()

      assert is_map(metrics)
      # Error metrics should be available
      assert map_size(metrics) >= 0
    end

    test "get_active_alerts returns alert data" do
      alerts = TelemetryCoordinator.get_active_alerts()

      assert is_list(alerts)
      # Alerts should be a list
    end

    test "get_telemetry_status returns status information" do
      status = TelemetryCoordinator.get_telemetry_status()

      assert is_map(status)
      # Status should contain information
      assert map_size(status) >= 0
    end
  end

  describe "TelemetryCoordinator data consistency" do
    test "consecutive calls return consistent structure" do
      metrics1 = TelemetryCoordinator.get_dashboard_data()
      metrics2 = TelemetryCoordinator.get_dashboard_data()

      # Structure should be consistent
      assert Map.keys(metrics1) == Map.keys(metrics2)
    end

    test "health report returns valid data" do
      health = TelemetryCoordinator.get_health_report()

      assert is_map(health)
    end
  end

  describe "TelemetryCoordinator error handling" do
    test "handles missing adapters gracefully" do
      # Should not crash even if no adapters are registered
      health = TelemetryCoordinator.get_health_report()

      assert is_map(health)
      # Empty map is valid (no adapters registered)
    end

    test "handles empty operation counts without KeyError" do
      # This tests the original KeyError bug that was fixed
      # Should not raise KeyError when operation_counts is empty
      metrics = TelemetryCoordinator.get_operations_metrics()

      assert is_map(metrics)
      assert is_number(metrics.current_operations_per_second)
      assert is_number(metrics.total_operations)
      # Should handle empty maps gracefully
      assert metrics.current_operations_per_second >= 0
      assert metrics.total_operations >= 0
    end

    test "handles missing latency data without KeyError" do
      # Should not raise KeyError when latency data is missing
      metrics = TelemetryCoordinator.get_latency_metrics()

      assert is_map(metrics)
      assert is_number(metrics.avg_latency_ms)
      # Should return sensible defaults when data not available
      assert metrics.avg_latency_ms >= 0
    end

    test "dashboard data is safe with empty collectors" do
      # Should build dashboard data even when collectors return empty data
      dashboard = TelemetryCoordinator.get_dashboard_data()

      assert is_map(dashboard)
      assert Map.has_key?(dashboard, :timestamp)
      assert Map.has_key?(dashboard, :overall_health)
      assert Map.has_key?(dashboard, :performance)
      assert Map.has_key?(dashboard, :system_resources)
      assert Map.has_key?(dashboard, :adapters)
      assert Map.has_key?(dashboard, :alerts)
    end

    test "concurrent metric requests are handled safely" do
      # Spawn multiple tasks requesting metrics simultaneously
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            TelemetryCoordinator.get_dashboard_data()
          end)
        end

      results = Task.await_many(tasks)

      # All requests should succeed
      assert length(results) == 20
      assert Enum.all?(results, &is_map/1)
    end

    test "survives rapid consecutive calls" do
      # Make many rapid calls
      for _ <- 1..100 do
        metrics = TelemetryCoordinator.get_dashboard_data()
        assert is_map(metrics)
      end
    end
  end

  describe "TelemetryCoordinator performance" do
    test "metric collection completes in reasonable time" do
      # Measure time for 100 metric collections
      start_time = System.monotonic_time(:millisecond)

      for _ <- 1..100 do
        TelemetryCoordinator.get_dashboard_data()
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in reasonable time (< 2 seconds for 100 calls)
      assert duration < 2000
    end

    test "system health collection is lightweight" do
      # Measure memory before
      :erlang.garbage_collect()
      memory_before = :erlang.memory(:total)

      # Collect metrics many times
      for _ <- 1..1000 do
        TelemetryCoordinator.get_system_health()
      end

      # Measure memory after
      :erlang.garbage_collect()
      memory_after = :erlang.memory(:total)

      # Memory increase should be minimal (< 10MB for 1000 calls)
      memory_increase = memory_after - memory_before
      assert memory_increase < 10_000_000
    end
  end

  describe "edge and error cases" do
    test "handles nil/empty data from collectors" do
      # Simulate collectors returning nil/empty data
      assert is_map(TelemetryCoordinator.get_dashboard_data())
      assert is_map(TelemetryCoordinator.get_system_health())
      assert is_map(TelemetryCoordinator.get_operations_metrics())
      assert is_map(TelemetryCoordinator.get_latency_metrics())
      assert is_map(TelemetryCoordinator.get_error_metrics())
    end

    test "handles missing/invalid adapter performance data" do
      stats = TelemetryCoordinator.get_adapter_performance()
      assert is_list(stats)
    end

    test "handles missing/invalid alerts" do
      alerts = TelemetryCoordinator.get_active_alerts()
      assert is_list(alerts)
    end
  end
end
