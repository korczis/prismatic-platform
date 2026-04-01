defmodule PrismaticWeb.Metrics.PerformanceMonitorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Metrics.PerformanceMonitor)
  end
end
