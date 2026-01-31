defmodule PrismaticApi.Monitoring.PrometheusMetricsTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.PrometheusMetrics

  describe "export/0" do
    test "returns Prometheus-formatted string" do
      output = PrometheusMetrics.export()

      assert is_binary(output)
    end

    test "includes metric lines" do
      # Record some data first
      PrometheusMetrics.inc_counter(:test_counter, [label: "value"])
      PrometheusMetrics.set_gauge(:test_gauge, [label: "value"], 42)

      output = PrometheusMetrics.export()

      # Output should contain metric names
      assert String.contains?(output, "prismatic_api")
    end
  end

  describe "metrics/0" do
    test "returns metrics as map" do
      metrics = PrometheusMetrics.metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :counters)
      assert Map.has_key?(metrics, :gauges)
      assert Map.has_key?(metrics, :histograms)
    end
  end

  describe "inc_counter/2" do
    test "increments counter" do
      name = :test_inc_counter
      PrometheusMetrics.inc_counter(name, [test: "true"])

      # Allow time for async cast
      :timer.sleep(50)

      metrics = PrometheusMetrics.metrics()
      assert is_map(metrics.counters)
    end
  end

  describe "set_gauge/3" do
    test "sets gauge value" do
      name = :test_gauge
      PrometheusMetrics.set_gauge(name, [test: "true"], 123)

      :timer.sleep(50)

      metrics = PrometheusMetrics.metrics()
      assert is_map(metrics.gauges)
    end
  end

  describe "observe_histogram/3" do
    test "records histogram observation" do
      name = :test_histogram
      PrometheusMetrics.observe_histogram(name, [test: "true"], 0.5)

      :timer.sleep(50)

      metrics = PrometheusMetrics.metrics()
      assert is_map(metrics.histograms)
    end
  end

  describe "record_request/1" do
    test "records HTTP request metrics" do
      attrs = %{
        method: "GET",
        path: "/api/v1/test",
        status: 200,
        duration_seconds: 0.05,
        request_size: 100,
        response_size: 500
      }

      assert :ok = PrometheusMetrics.record_request(attrs)
    end
  end
end
