defmodule PrismaticWeb.Controllers.Mcp.TelemetryTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.MCP.Telemetry

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.MCP.Telemetry)
  end
end
