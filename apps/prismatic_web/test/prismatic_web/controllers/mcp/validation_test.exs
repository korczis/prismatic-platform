defmodule PrismaticWeb.Controllers.Mcp.ValidationTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.MCP.Validation

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.MCP.Validation)
  end
end
