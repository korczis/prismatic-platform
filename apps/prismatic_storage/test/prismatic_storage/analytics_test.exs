defmodule PrismaticStorage.AnalyticsTest do
  use ExUnit.Case, async: false

  alias PrismaticStorage.Analytics

  setup do
    # Ensure Analytics GenServer is running
    case Process.whereis(Analytics) do
      nil -> {:ok, _pid} = start_supervised({Analytics, []})
      _pid -> :ok
    end

    :ok
  end

  describe "get_current_metrics/0" do
    test "returns a map with expected keys" do
      metrics = Analytics.get_current_metrics()
      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations_per_second)
      assert Map.has_key?(metrics, :average_latency_ms)
      assert Map.has_key?(metrics, :error_rate_percent)
      assert Map.has_key?(metrics, :adapters)
    end
  end

  describe "get_timeseries/2" do
    test "returns timeseries data for known metric" do
      data = Analytics.get_timeseries(:operations_per_second, :last_hour)
      assert is_list(data)

      for point <- data do
        assert is_map(point)
        assert Map.has_key?(point, :timestamp)
        assert Map.has_key?(point, :value)
      end
    end
  end

  describe "get_aggregates/1" do
    test "returns aggregates for a time period" do
      aggs = Analytics.get_aggregates(:last_hour)
      assert is_map(aggs)
      assert Map.has_key?(aggs, :operations)
      assert Map.has_key?(aggs, :latency)
      assert Map.has_key?(aggs, :errors)
      assert Map.has_key?(aggs, :resource_usage)
    end
  end

  describe "get_latency_histogram/2" do
    test "returns histogram structure" do
      hist = Analytics.get_latency_histogram(:all, :last_hour)
      assert is_map(hist)
      assert Map.has_key?(hist, :buckets)
      assert Map.has_key?(hist, :counts)
      assert Map.has_key?(hist, :percentiles)
    end
  end

  describe "get_operations_data/1" do
    test "returns operations data structure" do
      ops = Analytics.get_operations_data(:last_hour)
      assert is_map(ops)
      assert Map.has_key?(ops, :current_ops)
      assert Map.has_key?(ops, :timeseries)
      assert Map.has_key?(ops, :peak_ops)
      assert Map.has_key?(ops, :avg_ops)
      assert Map.has_key?(ops, :total_operations_estimated)
    end
  end

  describe "get_error_analytics/1" do
    test "returns error analytics structure" do
      errors = Analytics.get_error_analytics(:last_hour)
      assert is_map(errors)
      assert Map.has_key?(errors, :current_error_rate)
      assert Map.has_key?(errors, :avg_error_rate)
      assert Map.has_key?(errors, :peak_error_rate)
      assert Map.has_key?(errors, :timeseries)
      assert Map.has_key?(errors, :total_errors_estimated)
    end
  end

  describe "get_resource_metrics/0" do
    test "returns VM resource metrics" do
      res = Analytics.get_resource_metrics()
      assert is_map(res)
      assert Map.has_key?(res, :memory)
      assert Map.has_key?(res, :memory_total)
      assert Map.has_key?(res, :cpu_utilization)
    end
  end

  describe "record_operation/4" do
    test "does not crash when recording operation" do
      assert :ok = Analytics.record_operation(:test_adapter, :get, 1000, true)
    end
  end

  describe "collect_metrics/0" do
    test "does not crash when collecting metrics" do
      assert :ok = Analytics.collect_metrics()
    end
  end

  describe "private helpers" do
    # NOTE: calculate_average is a private function and cannot be tested directly
    # It's tested indirectly through the analytics functions that use it
    #
    # test "calculate_average returns 0.0 for empty list" do
    #   assert 0.0 == :erlang.apply(Analytics, :calculate_average, [[]])
    # end
    #
    # test "calculate_average returns correct average" do
    #   data = [%{value: 2}, %{value: 4}, %{value: 6}]
    #   assert 4.0 == :erlang.apply(Analytics, :calculate_average, [data])
    # end
  end
end
