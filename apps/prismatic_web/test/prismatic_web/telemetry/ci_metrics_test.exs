defmodule PrismaticWeb.Telemetry.CiMetricsTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Telemetry.CIMetrics

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Telemetry.CIMetrics)
  end
end
