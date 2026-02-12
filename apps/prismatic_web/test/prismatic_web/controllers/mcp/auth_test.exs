defmodule PrismaticWeb.Controllers.Mcp.AuthTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.MCP.Auth

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.MCP.Auth)
  end
end
