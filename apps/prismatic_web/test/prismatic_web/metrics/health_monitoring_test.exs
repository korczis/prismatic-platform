defmodule PrismaticWeb.Metrics.HealthMonitoringTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Metrics.HealthMonitoring)
  end
end
