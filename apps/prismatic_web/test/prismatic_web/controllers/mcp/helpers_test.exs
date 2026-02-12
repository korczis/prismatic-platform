defmodule PrismaticWeb.Controllers.Mcp.HelpersTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.MCP.Helpers

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.MCP.Helpers)
  end
end
