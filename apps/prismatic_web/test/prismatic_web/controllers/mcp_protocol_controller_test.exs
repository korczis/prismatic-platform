defmodule PrismaticWeb.MCPProtocolControllerTest do
  @moduledoc """
  Tests for PrismaticWeb.MCPProtocolController - core MCP protocol endpoints.

  Uses /api/mcp/* routes which go through the secure_sse_protected_api pipeline.
  MCP is disabled by default in test config (enabled: false), so we test the
  disabled behavior and module structure.
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /api/mcp/describe (MCP disabled)" do
    test "returns 404 when MCP is disabled", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/describe")

      assert %{"error" => %{"type" => "not_found", "message" => message}} =
               json_response(conn, 404)

      assert message =~ "MCP"
    end
  end

  describe "GET /api/mcp/state (MCP disabled)" do
    test "returns 404 when MCP is disabled", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/state")

      assert %{"error" => %{"type" => "not_found"}} = json_response(conn, 404)
    end
  end

  describe "module structure" do
    test "MCPProtocolController defines expected actions" do
      assert function_exported?(PrismaticWeb.MCPProtocolController, :describe, 2)
      assert function_exported?(PrismaticWeb.MCPProtocolController, :state, 2)
      assert function_exported?(PrismaticWeb.MCPProtocolController, :tools, 2)
      assert function_exported?(PrismaticWeb.MCPProtocolController, :exec, 2)
    end
  end
end
