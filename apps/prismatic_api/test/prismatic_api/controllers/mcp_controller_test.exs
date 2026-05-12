defmodule PrismaticApi.Controllers.McpControllerTest do
  @moduledoc """
  Router + controller tests for the MCP HTTP surface served by
  `PrismaticApi.Controllers.McpController`.

  Covers every route:
    GET  /api/mcp/describe
    GET  /api/mcp/health
    GET  /api/mcp/tools
    POST /api/mcp/exec
    POST /api/mcp/jsonrpc
    GET  /api/mcp/events
    GET  /.well-known/mcp
    GET  /mcp.json

  Plus OpenAPI compliance: every MCP path must be present in the generated spec.
  """

  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Spec.ApiSpec

  describe "GET /api/mcp/describe" do
    test "returns server description with protocol_version and endpoint catalog", %{conn: conn} do
      conn = get(conn, "/api/mcp/describe")
      body = json_response(conn, 200)

      assert body["ok"] == true
      assert body["data"]["protocol_version"] == "2024-11-05"
      assert body["data"]["server"]["name"] == "prismatic-mcp"
      assert is_map(body["data"]["capabilities"])
      assert body["data"]["endpoints"]["jsonrpc"] == "/api/mcp/jsonrpc"
      assert body["data"]["endpoints"]["openapi"] == "/api/openapi"
      assert is_map(body["data"]["auth"])
    end
  end

  describe "GET /api/mcp/health" do
    test "returns either healthy/degraded/unhealthy with daemon and mcp blocks", %{conn: conn} do
      conn = get(conn, "/api/mcp/health")
      status = conn.status
      assert status in [200, 206, 503]

      body = json_response(conn, status)
      assert body["data"]["status"] in ["healthy", "degraded", "unhealthy"]
      assert is_map(body["data"]["daemon"])
      assert is_map(body["data"]["mcp"])
      assert is_binary(body["data"]["timestamp"])
    end
  end

  describe "GET /api/mcp/tools" do
    test "returns tool catalog with count", %{conn: conn} do
      conn = get(conn, "/api/mcp/tools")
      body = json_response(conn, 200)

      assert body["ok"] == true
      assert is_integer(body["data"]["count"])
      assert is_list(body["data"]["tools"])
    end

    test "accepts read_only=true filter", %{conn: conn} do
      conn = get(conn, "/api/mcp/tools?read_only=true")
      body = json_response(conn, 200)

      assert body["ok"] == true
      assert is_list(body["data"]["tools"])
    end
  end

  describe "POST /api/mcp/exec" do
    test "rejects request without 'tool' field with HTTP 400", %{conn: conn} do
      conn = post(conn, "/api/mcp/exec", %{"arguments" => %{}})
      body = json_response(conn, 400)

      assert body["ok"] == false
      assert body["error"]["code"] == "MISSING_TOOL"
    end

    test "returns 404 envelope for unknown tool", %{conn: conn} do
      conn =
        post(conn, "/api/mcp/exec", %{
          "tool" => "nonexistent.tool.that.should.never.exist.zzz",
          "arguments" => %{}
        })

      assert conn.status in [404, 422]
      body = json_response(conn, conn.status)
      assert body["ok"] == false
    end
  end

  describe "POST /api/mcp/jsonrpc" do
    test "ping method returns pong", %{conn: conn} do
      conn =
        post(conn, "/api/mcp/jsonrpc", %{
          "jsonrpc" => "2.0",
          "id" => 1,
          "method" => "ping"
        })

      body = json_response(conn, 200)
      assert body["jsonrpc"] == "2.0"
      assert body["id"] == 1
      assert body["result"] == "pong"
    end

    test "tools/list method returns tool array", %{conn: conn} do
      conn =
        post(conn, "/api/mcp/jsonrpc", %{
          "jsonrpc" => "2.0",
          "id" => 2,
          "method" => "tools/list"
        })

      body = json_response(conn, 200)
      assert body["jsonrpc"] == "2.0"
      assert body["id"] == 2
      assert is_list(body["result"]["tools"])
    end

    test "unknown method returns JSON-RPC error -32601", %{conn: conn} do
      conn =
        post(conn, "/api/mcp/jsonrpc", %{
          "jsonrpc" => "2.0",
          "id" => 3,
          "method" => "nonexistent.method.zzz"
        })

      body = json_response(conn, 200)
      assert body["error"]["code"] == -32_601
    end
  end

  describe "GET /api/mcp/events" do
    test "returns 501 with canonical alternatives (SSE not yet wired)", %{conn: conn} do
      conn = get(conn, "/api/mcp/events")
      body = json_response(conn, 501)

      assert body["ok"] == false
      assert body["error"]["code"] == "EVENTS_NOT_IMPLEMENTED"
      assert is_list(body["error"]["canonical_alternatives"])
      assert "/api/mcp/jsonrpc" in body["error"]["canonical_alternatives"]
    end
  end

  describe "GET /.well-known/mcp" do
    test "returns endpoint manifest with absolute URLs", %{conn: conn} do
      conn = get(conn, "/.well-known/mcp")
      body = json_response(conn, 200)

      assert body["protocol_version"] == "2024-11-05"
      assert body["server"]["name"] == "prismatic-mcp"
      assert String.starts_with?(body["transport"]["http"]["jsonrpc"], "http://")
      assert String.ends_with?(body["transport"]["http"]["jsonrpc"], "/api/mcp/jsonrpc")
      assert body["transport"]["stdio"]["command"] == "mix"
      assert is_map(body["auth"])
    end
  end

  describe "GET /mcp.json" do
    test "returns mcpServers config entry for prismatic-mcp", %{conn: conn} do
      conn = get(conn, "/mcp.json")
      body = json_response(conn, 200)

      assert is_map(body["mcpServers"])
      entry = body["mcpServers"]["prismatic-mcp"]
      assert entry["transport"] == "http"
      assert String.starts_with?(entry["baseUrl"], "http://")
      assert entry["endpoints"]["jsonrpc"] == "/api/mcp/jsonrpc"
      assert entry["profile"] in ["read_only", "full_access"]
    end
  end

  describe "end-to-end: discover → list → run safe tool → assert audit" do
    @e2e_tool "platform.describe"

    test "fetch openapi → fetch well-known → list tools → run #{@e2e_tool} → audit logged",
         %{conn: conn} do
      # Step 1: fetch /api/openapi (must include MCP paths)
      spec = PrismaticApi.Spec.ApiSpec.spec()
      assert Map.has_key?(spec.paths, "/api/mcp/describe")
      assert Map.has_key?(spec.paths, "/api/mcp/exec")

      # Step 2: GET /.well-known/mcp
      manifest = conn |> get("/.well-known/mcp") |> json_response(200)
      assert manifest["protocol_version"] == "2024-11-05"
      assert String.ends_with?(manifest["transport"]["http"]["jsonrpc"], "/api/mcp/jsonrpc")

      # Step 3: GET /api/mcp/tools — chosen tool must be present
      tools_body = conn |> get("/api/mcp/tools") |> json_response(200)
      tool_names = Enum.map(tools_body["data"]["tools"], & &1["name"])

      assert @e2e_tool in tool_names,
             "expected #{@e2e_tool} in tool catalog (got #{length(tool_names)} tools)"

      # Step 4: capture audit-log baseline
      audit_before = safe_audit_recent(50)
      before_count = length(audit_before)

      # Step 5: POST /api/mcp/exec — run the chosen safe read-only tool
      exec_resp =
        conn
        |> post("/api/mcp/exec", %{"tool" => @e2e_tool, "arguments" => %{}})
        |> json_response(200)

      assert exec_resp["ok"] == true
      assert exec_resp["data"]["success"] == true
      assert exec_resp["data"]["tool"] == @e2e_tool
      assert is_binary(exec_resp["data"]["audit_id"])
      assert is_integer(exec_resp["data"]["duration_ms"])
      assert exec_resp["data"]["duration_ms"] >= 0
      audit_id = exec_resp["data"]["audit_id"]

      # Step 6: AuditLog.recent/1 must include a new entry for our exec call
      audit_after = safe_audit_recent(50)

      assert length(audit_after) > before_count,
             "audit log did not grow (before=#{before_count}, after=#{length(audit_after)})"

      matching_entry =
        Enum.find(audit_after, fn entry ->
          (Map.get(entry, :audit_id) || Map.get(entry, "audit_id")) == audit_id
        end)

      assert matching_entry, "no audit entry found with audit_id=#{audit_id}"

      tool = Map.get(matching_entry, :tool) || Map.get(matching_entry, "tool")
      success = Map.get(matching_entry, :success) || Map.get(matching_entry, "success")
      source = Map.get(matching_entry, :source) || Map.get(matching_entry, "source")

      assert tool == @e2e_tool
      assert success == true
      assert source == :http or source == "http"
    end

    test "/api/mcp/jsonrpc tools/call also routes through the executor + audit",
         %{conn: conn} do
      audit_before_count = length(safe_audit_recent(50))

      body =
        conn
        |> post("/api/mcp/jsonrpc", %{
          "jsonrpc" => "2.0",
          "id" => 99,
          "method" => "tools/call",
          "params" => %{"name" => @e2e_tool, "arguments" => %{}}
        })
        |> json_response(200)

      assert body["jsonrpc"] == "2.0"
      assert body["id"] == 99
      refute Map.has_key?(body, "error"), "JSON-RPC returned an error: #{inspect(body["error"])}"
      assert is_map(body["result"]) or is_list(body["result"])

      # Audit log must have grown by at least one entry — the executor records
      # both stdio and http sources identically.
      audit_after_count = length(safe_audit_recent(50))
      assert audit_after_count > audit_before_count
    end

    defp safe_audit_recent(n) do
      try do
        Prismatic.MCP.AuditLog.recent(n)
      rescue
        _ -> []
      catch
        :exit, _ -> []
      end
    end
  end

  describe "OpenAPI compliance" do
    test "all MCP HTTP routes are present in /api/openapi spec" do
      spec = ApiSpec.spec()

      for path <- [
            "/api/mcp/describe",
            "/api/mcp/health",
            "/api/mcp/tools",
            "/api/mcp/exec",
            "/api/mcp/jsonrpc",
            "/api/mcp/events",
            "/.well-known/mcp",
            "/mcp.json"
          ] do
        assert Map.has_key?(spec.paths, path), "OpenAPI spec missing path: #{path}"
      end
    end

    test "MCP-specific component schemas exist" do
      spec = ApiSpec.spec()

      for schema_name <- [
            "McpDescribeResponse",
            "McpExecRequest",
            "McpExecResponse",
            "McpJsonRpcRequest",
            "McpJsonRpcResponse",
            "McpHealthResponse",
            "McpToolsResponse",
            "McpWellKnown",
            "McpClientConfig"
          ] do
        assert Map.has_key?(spec.components.schemas, schema_name),
               "OpenAPI spec missing component schema: #{schema_name}"
      end
    end

    test "MCP operations carry the 'mcp' tag" do
      spec = ApiSpec.spec()

      describe_op = spec.paths["/api/mcp/describe"].get
      assert "mcp" in describe_op.tags

      exec_op = spec.paths["/api/mcp/exec"].post
      assert "mcp" in exec_op.tags
    end
  end
end
