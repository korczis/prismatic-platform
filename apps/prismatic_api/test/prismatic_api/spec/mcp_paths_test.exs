defmodule PrismaticApi.Spec.McpPathsTest do
  @moduledoc """
  Verifies that `PrismaticApi.Spec.McpPaths` produces the expected set
  of OpenAPI paths and component schemas. These are merged into the
  global `ApiSpec` at boot.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Spec.McpPaths

  describe "paths/0" do
    test "returns all 8 MCP HTTP paths as a map" do
      paths = McpPaths.paths()
      assert is_map(paths)

      expected = [
        "/api/mcp/describe",
        "/api/mcp/health",
        "/api/mcp/tools",
        "/api/mcp/exec",
        "/api/mcp/jsonrpc",
        "/api/mcp/events",
        "/.well-known/mcp",
        "/mcp.json"
      ]

      for path <- expected do
        assert Map.has_key?(paths, path), "expected path #{path} missing"
      end
    end
  end

  describe "schemas/0" do
    test "returns 9 MCP component schemas as a map" do
      schemas = McpPaths.schemas()
      assert is_map(schemas)

      expected = [
        "McpDescribeResponse",
        "McpExecRequest",
        "McpExecResponse",
        "McpJsonRpcRequest",
        "McpJsonRpcResponse",
        "McpHealthResponse",
        "McpToolsResponse",
        "McpWellKnown",
        "McpClientConfig"
      ]

      for name <- expected do
        assert Map.has_key?(schemas, name), "expected schema #{name} missing"
      end
    end
  end
end
