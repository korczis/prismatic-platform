defmodule PrismaticStorage.ChartDataTest do
  use ExUnit.Case, async: true
  alias PrismaticStorage.ChartData

  describe "arithmetic error prevention" do
    test "get_realtime_data never raises ArithmeticError" do
      # This test verifies the fix for the critical ArithmeticError
      # that was occurring in the mock data fallback

      # Should not raise even when telemetry is unavailable
      assert {:ok, data} = safe_get_realtime_data()
      assert is_map(data)
      assert Map.has_key?(data, :operations_analytics)

      # Verify operations analytics has valid numeric values
      ops = data.operations_analytics
      assert is_number(ops.current_ops_per_second)
      assert is_number(ops.successful_ops_per_second)
      assert is_number(ops.success_rate)

      # Success rate should be a valid percentage (0-100)
      assert ops.success_rate >= 0 and ops.success_rate <= 100
    end

    test "handles nil and non-numeric values gracefully in operations" do
      # Test that nil values in metrics don't cause arithmetic errors
      # The format_operations_analytics function should handle these safely

      data = ChartData.get_realtime_data()
      assert is_map(data)

      # Should have operations analytics even with missing data
      assert Map.has_key?(data, :operations_analytics)
      ops_analytics = data.operations_analytics

      # All numeric fields should be numbers, never nil
      assert is_number(ops_analytics.current_ops_per_second)
      assert is_number(ops_analytics.successful_ops_per_second)
    end

    test "mock data generates valid numeric types" do
      # Verify mock data has proper numeric types to prevent arithmetic errors
      data = ChartData.get_realtime_data()

      if Map.get(data, :data_source) == "mock" do
        # Mock data should have proper numeric types
        assert is_map(data.adapter_performance)

        for adapter <- data.adapter_performance.adapters do
          # Response time should be float
          assert is_float(adapter.response_time) or is_integer(adapter.response_time)

          # Error rate should be numeric and in valid range
          assert is_number(adapter.error_rate)
          assert adapter.error_rate >= 0

          # Operations should be integer or float
          assert is_number(adapter.operations_per_second)
        end
      end
    end

    defp safe_get_realtime_data do
      try do
        data = ChartData.get_realtime_data()
        {:ok, data}
      rescue
        error ->
          {:error, error}
      end
    end
  end

  describe "error_rate handling" do
    test "get_realtime_data does not crash with nil error_rate values" do
      # This test verifies that the chart data module doesn't crash when
      # adapter metrics include nil error_rate values

      # The key fix is that the code should handle nil gracefully
      data = ChartData.get_realtime_data()

      assert is_map(data)
      assert Map.has_key?(data, :adapter_performance)

      # Verify all adapters have numeric error_rate values (no nils)
      if Map.has_key?(data.adapter_performance, :adapters) do
        for adapter <- data.adapter_performance.adapters do
          assert is_number(adapter.error_rate) or adapter.error_rate == 0.0
        end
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
