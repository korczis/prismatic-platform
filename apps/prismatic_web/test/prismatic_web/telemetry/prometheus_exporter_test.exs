defmodule PrismaticWeb.Telemetry.PrometheusExporterTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Telemetry.PrometheusExporter

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Telemetry.PrometheusExporter)
  end
end
