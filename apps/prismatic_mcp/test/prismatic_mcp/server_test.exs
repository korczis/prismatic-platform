defmodule PrismaticMcp.ServerTest do
  use ExUnit.Case, async: true
  doctest Prismatic.MCP.Server

  alias Prismatic.MCP.Server

  describe "child_spec/1" do
    test "returns valid child spec with correct id" do
      spec = Server.child_spec([])
      assert spec.id == Prismatic.MCP.Server
      assert spec.type == :worker
      assert spec.restart == :permanent
    end
  end

  describe "handle_request/1" do
    test "handles ping request" do
      request = %{"jsonrpc" => "2.0", "method" => "ping", "id" => 1}
      result = Server.handle_request(request)
      assert result["jsonrpc"] == "2.0"
      assert result["result"] == "pong"
      assert result["id"] == 1
    end

    test "handles initialize request" do
      request = %{"jsonrpc" => "2.0", "method" => "initialize", "id" => 2}
      result = Server.handle_request(request)
      assert result["jsonrpc"] == "2.0"
      assert result["result"]["protocolVersion"] == "2024-11-05"
      assert result["result"]["serverInfo"]["name"] == "prismatic-mcp-server"
    end

    test "returns error for unknown method" do
      request = %{"jsonrpc" => "2.0", "method" => "nonexistent", "id" => 3}
      result = Server.handle_request(request)
      assert result["error"]["code"] == -32_601
      assert result["error"]["message"] == "Method not found"
    end

    test "handles notification (no id) per JSON-RPC 2.0 spec" do
      # Notifications are valid JSON-RPC 2.0 requests without an id
      # They should return nil (no response sent)
      request = %{"jsonrpc" => "2.0", "method" => "notifications/initialized"}
      result = Server.handle_request(request)
      assert result == nil
    end

    test "returns parse error for non-map input" do
      result = Server.handle_request("not a map")
      assert result["error"]["code"] == -32_700
      assert result["error"]["message"] == "Parse error"
    end

    test "returns error for invalid jsonrpc version" do
      request = %{"jsonrpc" => "1.0", "method" => "ping", "id" => 4}
      result = Server.handle_request(request)
      assert result["error"]["code"] == -32_600
    end
  end
end
