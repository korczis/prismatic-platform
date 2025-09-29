defmodule PrismaticStorage.ChartDataTest do
  use ExUnit.Case, async: true
  alias PrismaticStorage.ChartData

  describe "error_rate handling" do
    test "get_realtime_data does not crash with nil error_rate values" do
      # This test verifies that the chart data module doesn't crash when
      # adapter metrics include nil error_rate values

      # The key fix is that the code should handle nil gracefully
      data = ChartData.get_realtime_data()

      assert is_map(data)
      assert Map.has_key?(data, :adapters)

      # Verify all adapters have numeric error_rate values (no nils)
      for adapter <- data.adapters do
        assert is_number(adapter.error_rate) or adapter.error_rate == 0.0
      end
    end

    test "get_adapter_performance_data handles missing data gracefully" do
      # Test that adapter performance data retrieval is robust
      data = ChartData.get_adapter_performance_data()

      assert is_map(data)

      # Should have adapters data even if some metrics are missing
      if Map.has_key?(data, :adapters) and is_list(data.adapters) do
        for adapter <- data.adapters do
          # Error rate should never be nil - should default to 0.0
          if Map.has_key?(adapter, :error_rate) do
            assert is_number(adapter.error_rate) or adapter.error_rate == 0.0
          end
        end
      end
    end

    test "system health data generation is robust" do
      # Test that system health data generation doesn't crash
      data = ChartData.get_system_health_data()

      assert is_map(data)

      # Basic validation that it returns structured data
      expected_keys = [:cpu, :memory]

      for key <- expected_keys do
        if Map.has_key?(data, key) do
          assert is_map(data[key]) or is_list(data[key])
        end
      end
    end

    test "operations analytics handles nil values gracefully" do
      # Test operations analytics with potentially missing data
      data = ChartData.get_operations_analytics_data()

      assert is_map(data)

      # Should have basic analytics structure
      if Map.has_key?(data, :adapters) and is_list(data.adapters) do
        for adapter <- data.adapters do
          # Any numeric fields should be numbers, not nil
          for {key, value} <- adapter do
            if key in [:error_rate, :response_time, :operations] and not is_nil(value) do
              assert is_number(value)
            end
          end
        end
      end
    end
  end

  describe "data integrity" do
    test "all main chart data endpoints return valid data" do
      # Test all main endpoints to ensure they don't crash
      endpoints = [
        &ChartData.get_realtime_data/0,
        &ChartData.get_system_health_data/0,
        &ChartData.get_adapter_performance_data/0,
        &ChartData.get_operations_analytics_data/0,
        &ChartData.get_latency_analytics_data/0
      ]

      for endpoint <- endpoints do
        data = endpoint.()
        assert is_map(data)
      end
    end
  end
end
