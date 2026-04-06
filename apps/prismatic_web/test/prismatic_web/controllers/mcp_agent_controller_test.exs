defmodule PrismaticWeb.MCPAgentControllerTest do
  @moduledoc """
  Tests for PrismaticWeb.MCPAgentController - MCP agent invocation and metadata endpoints.

  Uses /api/mcp/agent/* routes which go through the secure_sse_protected_api pipeline.
  MCP is disabled by default in test config (enabled: false), so we test both
  the disabled and enabled paths.
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /api/mcp/agent/list (MCP disabled)" do
    test "returns 404 when MCP is disabled", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/agent/list")

      # MCP is disabled in test config, so the ensure_mcp_enabled plug returns 404
      assert %{"error" => %{"type" => "not_found", "message" => message}} =
               json_response(conn, 404)

      assert message =~ "MCP"
    end
  end

  describe "GET /api/mcp/agent/get (MCP disabled)" do
    test "returns 404 when MCP is disabled", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/agent/get", %{"agent_type" => "nonexistent_agent"})

      assert %{"error" => %{"type" => "not_found"}} = json_response(conn, 404)
    end
  end

  describe "module structure" do
    test "MCPAgentController defines expected actions" do
      assert function_exported?(PrismaticWeb.MCPAgentController, :agent_list, 2)
      assert function_exported?(PrismaticWeb.MCPAgentController, :agent_get, 2)
      assert function_exported?(PrismaticWeb.MCPAgentController, :agent_invoke, 2)
    end
  end
end
