defmodule Prismatic.MCP.StdioTransportTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Prismatic.MCP.StdioTransport

  @moduledoc """
  Tests for MCP stdio transport.

  Validates JSON-RPC 2.0 protocol compliance, line-delimited JSON handling,
  and proper stdin/stdout I/O behavior.
  """

  describe "run/1 configuration" do
    test "exports run/0 and run/1" do
      assert function_exported?(StdioTransport, :run, 0)
      assert function_exported?(StdioTransport, :run, 1)
    end

    test "module is loadable" do
      assert Code.ensure_loaded?(Prismatic.MCP.StdioTransport)
    end
  end

  describe "stdio transport end-to-end via run/1" do
    test "processes a single JSON-RPC request from stdin and writes response to stdout" do
      request = Jason.encode!(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})

      output =
        capture_io([input: request <> "\n", capture_prompt: false], fn ->
          StdioTransport.run(
            handler: fn req ->
              %{"jsonrpc" => "2.0", "result" => "pong", "id" => req["id"]}
            end
          )
        end)

      response = Jason.decode!(String.trim(output))
      assert response["jsonrpc"] == "2.0"
      assert response["result"] == "pong"
      assert response["id"] == 1
    end

    test "handles multiple lines of input sequentially" do
      req1 = Jason.encode!(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})
      req2 = Jason.encode!(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 2})
      input = req1 <> "\n" <> req2 <> "\n"

      output =
        capture_io([input: input, capture_prompt: false], fn ->
          StdioTransport.run(
            handler: fn req ->
              %{"jsonrpc" => "2.0", "result" => "ok", "id" => req["id"]}
            end
          )
        end)

      lines = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
      assert length(lines) == 2

      resp1 = Jason.decode!(Enum.at(lines, 0))
      resp2 = Jason.decode!(Enum.at(lines, 1))
      assert resp1["id"] == 1
      assert resp2["id"] == 2
    end

    test "skips empty lines without producing output" do
      req = Jason.encode!(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})
      input = "\n\n" <> req <> "\n\n"

      output =
        capture_io([input: input, capture_prompt: false], fn ->
          StdioTransport.run(
            handler: fn req_map ->
              %{"jsonrpc" => "2.0", "result" => "ok", "id" => req_map["id"]}
            end
          )
        end)

      lines = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
      assert length(lines) == 1
    end

    test "returns parse error for invalid JSON input" do
      output =
        capture_io([input: "not valid json\n", capture_prompt: false], fn ->
          StdioTransport.run(
            handler: fn _req -> %{"jsonrpc" => "2.0", "result" => "ok", "id" => 1} end
          )
        end)

      response = Jason.decode!(String.trim(output))
      assert response["error"]["code"] == -32_700
      assert response["error"]["message"] == "Parse error"
      assert response["id"] == nil
    end

    test "handles batch requests (JSON array)" do
      batch =
        Jason.encode!([
          %{"jsonrpc" => "2.0", "method" => "ping", "id" => 1},
          %{"jsonrpc" => "2.0", "method" => "ping", "id" => 2}
        ])

      output =
        capture_io([input: batch <> "\n", capture_prompt: false], fn ->
          StdioTransport.run(
            handler: fn req ->
              %{"jsonrpc" => "2.0", "result" => "batch_ok", "id" => req["id"]}
            end
          )
        end)

      lines = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
      assert length(lines) == 2

      responses = Enum.map(lines, &Jason.decode!/1)
      ids = Enum.map(responses, & &1["id"]) |> Enum.sort()
      assert ids == [1, 2]
      assert Enum.all?(responses, &(&1["result"] == "batch_ok"))
    end

    test "nil response from handler does not produce output" do
      req = Jason.encode!(%{"jsonrpc" => "2.0", "method" => "notification", "id" => 1})

      output =
        capture_io([input: req <> "\n", capture_prompt: false], fn ->
          StdioTransport.run(handler: fn _req -> nil end)
        end)

      lines = output |> String.trim() |> String.split("\n") |> Enum.reject(&(&1 == ""))
      assert lines == []
    end

    test "returns :ok when stdin closes (EOF)" do
      result =
        capture_io([input: "", capture_prompt: false], fn ->
          assert StdioTransport.run(handler: fn _req -> nil end) == :ok
        end)

      assert result == ""
    end
  end

  describe "JSON-RPC protocol compliance via Server" do
    test "responds to valid ping request" do
      request = %{"jsonrpc" => "2.0", "method" => "ping", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert response["result"] == "pong"
    end

    test "responds to initialize request with protocol version and server info" do
      request = %{"jsonrpc" => "2.0", "method" => "initialize", "id" => 42}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 42
      assert response["result"]["protocolVersion"] == "2024-11-05"
      assert response["result"]["serverInfo"]["name"] == "prismatic-mcp-server"
      assert response["result"]["serverInfo"]["version"] == "0.1.0"
      assert is_map(response["result"]["capabilities"])
    end

    test "returns parse error for non-map input" do
      response = Prismatic.MCP.Server.handle_request("not a map")
      assert response["error"]["code"] == -32_700
      assert response["error"]["message"] == "Parse error"
    end

    test "handles notification (no id) without error per JSON-RPC 2.0" do
      # JSON-RPC 2.0 notifications are valid requests without id, no response sent
      request = %{"jsonrpc" => "2.0", "method" => "notifications/initialized"}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response == nil
    end

    test "returns method not found for unknown method" do
      request = %{"jsonrpc" => "2.0", "method" => "nonexistent_method", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["error"]["code"] == -32_601
      assert response["error"]["message"] == "Method not found"
    end

    test "returns invalid request for missing jsonrpc version" do
      request = %{"method" => "ping", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["error"]["code"] == -32_600
    end

    test "accepts string id" do
      request = %{"jsonrpc" => "2.0", "method" => "ping", "id" => "abc-123"}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["result"] == "pong"
      assert response["id"] == "abc-123"
    end

    test "accepts numeric id" do
      request = %{"jsonrpc" => "2.0", "method" => "ping", "id" => 999}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["result"] == "pong"
      assert response["id"] == 999
    end

    test "tools/list returns list of tools" do
      request = %{"jsonrpc" => "2.0", "method" => "tools/list", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert is_list(response["result"]["tools"])
      assert not Enum.empty?(response["result"]["tools"])
    end

    test "resources/list returns resource list" do
      request = %{"jsonrpc" => "2.0", "method" => "resources/list", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert is_list(response["result"]["resources"])
    end

    test "prompts/list returns prompt list" do
      request = %{"jsonrpc" => "2.0", "method" => "prompts/list", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      assert is_list(response["result"]["prompts"])
    end
  end
end
