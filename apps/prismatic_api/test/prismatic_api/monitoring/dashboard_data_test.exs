defmodule PrismaticApi.Monitoring.DashboardDataTest do
  @moduledoc """
  Comprehensive tests for Dashboard Data.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.DashboardData

  setup do
    case GenServer.whereis(DashboardData) do
      nil -> start_supervised!(DashboardData)
      _pid -> :ok
    end

    :ok
  end

  describe "get_all/0" do
    test "returns complete dashboard data" do
      result = DashboardData.get_all()
      assert is_map(result)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :requests)
      assert Map.has_key?(result, :errors)
      assert Map.has_key?(result, :health)
    end
  end

  describe "request_metrics/0" do
    test "returns request metrics" do
      result = DashboardData.request_metrics()
      assert is_map(result)
    end
  end

  describe "request_metrics/1" do
    test "returns request metrics for time range" do
      result = DashboardData.request_metrics(:last_hour)
      assert is_map(result)
      assert Map.has_key?(result, :time_range)
    end
  end

  describe "error_metrics/0" do
    test "returns error metrics" do
      result = DashboardData.error_metrics()
      assert is_map(result)
    end
  end

  describe "error_metrics/1" do
    test "returns error metrics for time range" do
      result = DashboardData.error_metrics(:last_day)
      assert is_map(result)
    end
  end

  describe "health_status/0" do
    test "returns health status" do
      result = DashboardData.health_status()
      assert is_map(result)
      assert Map.has_key?(result, :status)
    end
  end

  describe "top_endpoints/0" do
    test "returns top endpoints" do
      result = DashboardData.top_endpoints()
      assert is_list(result)
    end
  end

  describe "top_endpoints/1" do
    test "returns limited number of endpoints" do
      result = DashboardData.top_endpoints(5)
      assert is_list(result)
      assert length(result) <= 5
    end
  end

  describe "endpoint_metrics/2" do
    test "returns metrics for specific endpoint" do
      result = DashboardData.endpoint_metrics("test_app", "test_action")
      assert is_map(result)
    end
  end

  describe "record_request/4" do
    test "records a request metric" do
      result = DashboardData.record_request("test_app", "test_action", 1000, :ok)
      assert result == :ok
    end
  end

  describe "record_error/3" do
    test "records an error metric" do
      result = DashboardData.record_error("test_error", "test_app", 500)
      assert result == :ok
    end
  end
end
