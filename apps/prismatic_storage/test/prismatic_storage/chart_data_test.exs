defmodule PrismaticStorage.ChartDataTest do
  use ExUnit.Case, async: true
  alias PrismaticStorage.ChartData

  describe "get_realtime_data/0" do
    test "returns a map with expected keys" do
      data = ChartData.get_realtime_data()
      assert is_map(data)
      assert Map.has_key?(data, :system_health)
      assert Map.has_key?(data, :adapter_performance)
      assert Map.has_key?(data, :operations_analytics)
      assert Map.has_key?(data, :latency_analytics)
      assert Map.has_key?(data, :capacity_planning)
      assert Map.has_key?(data, :error_tracking)
      assert Map.has_key?(data, :migration_metrics)
      assert Map.has_key?(data, :timestamp)
    end
  end

  describe "get_system_health_data/1" do
    test "returns system health data for :all" do
      data = ChartData.get_system_health_data(:all)
      assert is_map(data)
      assert Map.has_key?(data, :cpu)
      assert Map.has_key?(data, :memory)
    end

    test "returns cpu data for :cpu" do
      data = ChartData.get_system_health_data(:cpu)
      assert is_map(data)
      assert Map.has_key?(data, :current_usage)
    end

    test "returns memory data for :memory" do
      data = ChartData.get_system_health_data(:memory)
      assert is_map(data)
      assert Map.has_key?(data, :total_mb)
    end

    test "returns storage data for :storage" do
      data = ChartData.get_system_health_data(:storage)
      assert is_map(data)
      assert Map.has_key?(data, :total_storage_mb)
    end
  end

  describe "get_adapter_performance_data/1" do
    test "returns performance data for all adapters" do
      data = ChartData.get_adapter_performance_data(:all)
      assert is_map(data)
      assert Map.has_key?(data, :adapters)
      assert is_list(data.adapters)
    end

    test "returns error for unknown adapter" do
      data = ChartData.get_adapter_performance_data(:unknown)
      assert is_map(data)
      assert Map.has_key?(data, :error)
    end
  end

  describe "get_operations_analytics_data/0" do
    test "returns operations analytics data" do
      data = ChartData.get_operations_analytics_data()
      assert is_map(data)
      assert Map.has_key?(data, :current_ops_per_second)
      assert Map.has_key?(data, :success_rate)
    end
  end

  describe "get_latency_analytics_data/0" do
    test "returns latency analytics data" do
      data = ChartData.get_latency_analytics_data()
      assert is_map(data)
      assert Map.has_key?(data, :current_latency)
      assert Map.has_key?(data, :average_latency)
    end
  end

  describe "get_historical_data/2" do
    test "returns historical data for known metric" do
      data = ChartData.get_historical_data(:operations, :last_hour)
      assert is_list(data)

      for point <- data do
        assert is_map(point)
        assert Map.has_key?(point, :timestamp)
        assert Map.has_key?(point, :value)
      end
    end
  end

  describe "get_migration_chart_data/0" do
    test "returns migration chart data" do
      data = ChartData.get_migration_chart_data()
      assert is_map(data)
      assert Map.has_key?(data, :active_migrations)
      assert Map.has_key?(data, :completed_today)
    end
  end

  describe "get_capacity_planning_data/0" do
    test "returns capacity planning data" do
      data = ChartData.get_capacity_planning_data()
      assert is_map(data)
      assert Map.has_key?(data, :memory)
      assert Map.has_key?(data, :storage)
      assert Map.has_key?(data, :cpu)
    end
  end
end
