defmodule PrismaticOsintMonitoring.Telemetry.MetricsRegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintMonitoring.Telemetry.MetricsRegistry

  describe "metrics/0" do
    test "returns list of metric definitions" do
      {:ok, _pid} = start_supervised(MetricsRegistry)

      metrics = MetricsRegistry.metrics()

      assert is_list(metrics)
      assert length(metrics) >= 40
    end

    test "includes investigation metrics" do
      {:ok, _pid} = start_supervised(MetricsRegistry)

      metrics = MetricsRegistry.metrics()
      metric_names = Enum.map(metrics, & &1.name)

      assert [:prismatic, :osint, :investigation, :start, :count] in metric_names
      assert [:prismatic, :osint, :investigation, :complete, :count] in metric_names
      assert [:prismatic, :osint, :investigation, :duration] in metric_names
    end

    test "includes adapter health metrics" do
      {:ok, _pid} = start_supervised(MetricsRegistry)

      metrics = MetricsRegistry.metrics()
      metric_names = Enum.map(metrics, & &1.name)

      assert [:prismatic, :osint, :adapter, :healthy, :count] in metric_names
      assert [:prismatic, :osint, :adapter, :degraded, :count] in metric_names
      assert [:prismatic, :osint, :adapter, :unhealthy, :count] in metric_names
    end

    test "includes rate limiting metrics" do
      {:ok, _pid} = start_supervised(MetricsRegistry)

      metrics = MetricsRegistry.metrics()
      metric_names = Enum.map(metrics, & &1.name)

      assert [:prismatic, :osint, :rate_limit, :hit, :count] in metric_names
      assert [:prismatic, :osint, :rate_limit, :utilization] in metric_names
    end

    test "includes VM metrics" do
      {:ok, _pid} = start_supervised(MetricsRegistry)

      metrics = MetricsRegistry.metrics()
      metric_names = Enum.map(metrics, & &1.name)

      assert [:vm, :memory, :total] in metric_names
      assert [:vm, :process_count] in metric_names
      assert [:vm, :scheduler_utilization] in metric_names
    end
  end
end
