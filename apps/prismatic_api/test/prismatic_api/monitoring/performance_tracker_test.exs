defmodule PrismaticApi.Monitoring.PerformanceTrackerTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.PerformanceTracker

  describe "record_request/1" do
    test "records request data" do
      attrs = %{
        app_name: "test_app",
        action_name: "test_action",
        latency_ms: 50,
        status: :ok
      }

      assert :ok = PerformanceTracker.record_request(attrs)
    end
  end

  describe "summary/1" do
    test "returns performance summary" do
      # Record some test data
      for _ <- 1..10 do
        PerformanceTracker.record_request(%{
          app_name: "test",
          action_name: "action",
          latency_ms: :rand.uniform(100),
          status: :ok
        })
      end

      summary = PerformanceTracker.summary(60)

      assert is_map(summary)
      assert Map.has_key?(summary, :requests_total)
      assert Map.has_key?(summary, :requests_per_second)
      assert Map.has_key?(summary, :latency_p50_ms)
      assert Map.has_key?(summary, :latency_p95_ms)
      assert Map.has_key?(summary, :latency_p99_ms)
      assert Map.has_key?(summary, :error_rate)
    end
  end

  describe "throughput/0" do
    test "returns requests per second" do
      throughput = PerformanceTracker.throughput()
      assert is_float(throughput)
      assert throughput >= 0
    end
  end

  describe "latency_percentiles/0" do
    test "returns latency percentiles map" do
      percentiles = PerformanceTracker.latency_percentiles()

      assert is_map(percentiles)
      assert Map.has_key?(percentiles, :p50)
      assert Map.has_key?(percentiles, :p95)
      assert Map.has_key?(percentiles, :p99)
    end
  end

  describe "by_endpoint/1" do
    test "returns per-endpoint breakdown" do
      # Record some test data
      PerformanceTracker.record_request(%{
        app_name: "endpoint_test",
        action_name: "action",
        latency_ms: 50,
        status: :ok
      })

      by_endpoint = PerformanceTracker.by_endpoint(60)

      assert is_map(by_endpoint)
    end
  end

  describe "slowest_endpoints/1" do
    test "returns list of slowest endpoints" do
      slowest = PerformanceTracker.slowest_endpoints(5)

      assert is_list(slowest)
    end
  end
end
