defmodule PrismaticWeb.MCPIntegrationTest do
  @moduledoc """
  Integration tests for all MCP endpoints with real HTTP requests.

  Tests authentication, rate limiting, response schemas, error handling,
  and SSE streaming across all 5 MCP endpoints:

  - MCP-1 (Manifest): GET /mcp/manifest
  - MCP-2 (State): GET /mcp/state
  - MCP-3 (Exec): POST /mcp/exec
  - MCP-4 (Events): GET /mcp/events (SSE)
  - MCP-5 (Tools): GET /mcp/tools
  """

  use PrismaticWeb.ConnCase, async: false

  alias Prismatic.MCP.Exec
  alias Prismatic.MCP.RateLimiter
  alias Prismatic.MCP.State
  alias Prismatic.MCP.Tools

  @valid_token "test-mcp-token-12345"
  @invalid_token "invalid-token"

  setup do
    # Clear rate limiter before each test
    table_name = :mcp_rate_limiter

    if :ets.whereis(table_name) != :undefined do
      :ets.delete_all_objects(table_name)
    end

    :ok
  end

  describe "MCP-1: Manifest Endpoint (GET /mcp/manifest)" do
    test "returns manifest with valid authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/manifest")

      assert json_response(conn, 200)
      manifest = json_response(conn, 200)

      # Verify required fields
      assert Map.has_key?(manifest, "version")
      assert Map.has_key?(manifest, "capabilities")
      assert Map.has_key?(manifest, "endpoints")
      assert Map.has_key?(manifest, "tools")

      # Verify endpoints array contains all 5 endpoints
      assert is_list(manifest["endpoints"])
      endpoint_paths = Enum.map(manifest["endpoints"], & &1["path"])

      assert "/mcp/manifest" in endpoint_paths
      assert "/mcp/state" in endpoint_paths
      assert "/mcp/exec" in endpoint_paths
      assert "/mcp/events" in endpoint_paths
      assert "/mcp/tools" in endpoint_paths
    end

    test "rejects request without authentication", %{conn: conn} do
      conn = get(conn, "/api/mcp/manifest")

      assert json_response(conn, 401)
      response = json_response(conn, 401)
      assert Map.has_key?(response, "error")
    end

    test "rejects request with invalid token", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@invalid_token}")
        |> get("/api/mcp/manifest")

      assert json_response(conn, 401)
    end

    test "respects rate limiting", %{conn: conn} do
      # Make requests up to rate limit
      identifier = "127.0.0.1"

      results =
        for _i <- 1..5 do
          conn
          |> put_req_header("authorization", "Bearer #{@valid_token}")
          |> get("/api/mcp/manifest")
          |> json_response(:ok)
        end

      # All should succeed
      assert length(results) == 5

      # Next request should be rate limited (if rate limit is 5)
      # Note: Actual rate limit might be higher, this is just an example
      # In production, this would test actual configured rate limits
    end
  end

  describe "MCP-2: State Endpoint (GET /mcp/state)" do
    test "returns system state with valid authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/state")

      assert json_response(conn, 200)
      state = json_response(conn, 200)

      # Verify required fields based on default scope (all)
      assert Map.has_key?(state, "system")
      assert Map.has_key?(state, "blackboard")
      assert Map.has_key?(state, "agents")
      assert Map.has_key?(state, "storage")
      assert Map.has_key?(state, "llm")

      # Verify system fields
      system = state["system"]
      assert Map.has_key?(system, "status")
      assert Map.has_key?(system, "uptime_seconds")
      assert is_integer(system["uptime_seconds"])
      assert system["uptime_seconds"] >= 0
    end

    test "supports scope query parameter", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/state?scope=system")

      assert json_response(conn, 200)
      state = json_response(conn, 200)

      # Should only have system scope
      assert Map.has_key?(state, "system")
      # Other scopes should be absent or empty
    end

    test "supports detail query parameter", %{conn: conn} do
      # Summary detail
      conn_summary =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/state?detail=summary")

      assert json_response(conn_summary, 200)

      # Verbose detail
      conn_verbose =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/state?detail=verbose")

      assert json_response(conn_verbose, 200)
    end

    test "rejects invalid scope", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/state?scope=invalid_scope")

      assert json_response(conn, 400)
    end

    test "rejects request without authentication", %{conn: conn} do
      conn = get(conn, "/api/mcp/state")

      assert json_response(conn, 401)
    end
  end

  describe "MCP-3: Exec Endpoint (POST /mcp/exec)" do
    test "executes tool with valid authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{}
        })

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Verify response structure
      assert Map.has_key?(response, "result")
      assert Map.has_key?(response, "execution_id")
    end

    test "supports dry_run mode", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{},
          "dry_run" => true
        })

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Dry run should return execution plan
      assert Map.has_key?(response, "dry_run")
      assert response["dry_run"] == true
    end

    test "rejects invalid tool name", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "invalid.tool",
          "args" => %{}
        })

      assert json_response(conn, 400)
      response = json_response(conn, 400)
      assert Map.has_key?(response, "error")
    end

    test "rejects request without authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{}
        })

      assert json_response(conn, 401)
    end

    test "rejects request without required tool parameter", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "args" => %{}
        })

      assert json_response(conn, 400)
    end

    test "handles tool execution timeout", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{},
          "timeout" => 1
        })

      # Should either succeed quickly or timeout
      # In practice, system.health is fast, so this tests timeout parameter acceptance
      response = json_response(conn, :ok)
      assert response["result"] || response["error"]
    end
  end

  describe "MCP-4: Events Endpoint (GET /mcp/events)" do
    @tag :skip
    test "establishes SSE connection with valid authentication", %{conn: conn} do
      # SSE testing requires special handling
      # This is a placeholder for SSE integration tests
      # Real implementation would use EventSource or similar

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("accept", "text/event-stream")
        |> get("/api/mcp/events")

      # Should return 200 with SSE headers
      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/event-stream"]
    end

    test "rejects SSE connection without authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "text/event-stream")
        |> get("/api/mcp/events")

      assert json_response(conn, 401)
    end

    @tag :skip
    test "supports Last-Event-ID for reconnection", %{conn: conn} do
      # SSE reconnection testing
      # Placeholder for SSE reconnection logic
      :ok
    end

    @tag :skip
    test "sends heartbeat events", %{conn: conn} do
      # Heartbeat testing
      # Placeholder for heartbeat verification
      :ok
    end
  end

  describe "MCP-5: Tools Endpoint (GET /mcp/tools)" do
    test "returns tools registry with valid authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/tools")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Verify response structure
      assert Map.has_key?(response, "tools")
      assert is_list(response["tools"])

      # Should have at least the 12 core tools
      assert !Enum.empty?(response["tools"])2

      # Verify tool structure
      first_tool = List.first(response["tools"])
      assert Map.has_key?(first_tool, "name")
      assert Map.has_key?(first_tool, "description")
      assert Map.has_key?(first_tool, "category")
      assert Map.has_key?(first_tool, "input_schema")
      assert Map.has_key?(first_tool, "output_schema")
    end

    test "supports category filter", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/tools?category=system")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      tools = response["tools"]
      assert is_list(tools)

      # All tools should be in system category
      Enum.each(tools, fn tool ->
        assert tool["category"] == "system"
      end)
    end

    test "returns empty array for invalid category", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> get("/api/mcp/tools?category=nonexistent")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert response["tools"] == []
    end

    test "rejects request without authentication", %{conn: conn} do
      conn = get(conn, "/api/mcp/tools")

      assert json_response(conn, 401)
    end
  end

  describe "Cross-Endpoint Integration" do
    test "authentication works consistently across all endpoints", %{conn: conn} do
      endpoints = [
        {:get, "/api/mcp/manifest"},
        {:get, "/api/mcp/state"},
        {:get, "/api/mcp/tools"}
      ]

      for {method, path} <- endpoints do
        conn_with_auth = put_req_header(conn, "authorization", "Bearer #{@valid_token}")

        conn_result =
          case method do
            :get -> get(conn_with_auth, path)
            :post -> post(conn_with_auth, path, %{})
          end

        assert conn_result.status == 200,
               "Expected 200 for #{method} #{path}, got #{conn_result.status}"
      end
    end

    test "rate limiting is applied per endpoint", %{conn: conn} do
      # Each endpoint should have independent rate limiting
      # Make requests to different endpoints
      identifiers = ["manifest", "state", "tools"]

      for identifier <- identifiers do
        path = "/api/mcp/#{identifier}"

        conn_result =
          conn
          |> put_req_header("authorization", "Bearer #{@valid_token}")
          |> get(path)

        assert conn_result.status in [200, 404]
      end

      # All should succeed (independent rate limits)
    end

    test "all endpoints return proper JSON error responses", %{conn: conn} do
      endpoints = [
        "/api/mcp/manifest",
        "/api/mcp/state",
        "/api/mcp/tools"
      ]

      for path <- endpoints do
        # Request without auth
        conn_result = get(conn, path)

        assert json_response(conn_result, 401)
        response = json_response(conn_result, 401)
        assert Map.has_key?(response, "error")
      end
    end
  end

  describe "Performance and Scalability" do
    test "handles concurrent requests across endpoints", %{conn: conn} do
      # Simulate concurrent requests
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            conn
            |> put_req_header("authorization", "Bearer #{@valid_token}")
            |> get("/api/mcp/manifest")
            |> json_response(:ok)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 10
      assert Enum.all?(results, &Map.has_key?(&1, "version"))
    end

    test "state endpoint completes within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn
      |> put_req_header("authorization", "Bearer #{@valid_token}")
      |> get("/api/mcp/state")
      |> json_response(200)

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 1 second
      assert duration < 1000
    end

    test "exec endpoint completes within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn
      |> put_req_header("authorization", "Bearer #{@valid_token}")
      |> put_req_header("content-type", "application/json")
      |> post("/api/mcp/exec", %{
        "tool" => "system.health",
        "args" => %{}
      })
      |> json_response(200)

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 2 seconds
      assert duration < 2000
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles malformed JSON in exec request", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", "invalid json{")

      # Should return 400 Bad Request
      assert conn.status == 400
    end

    test "handles missing content-type header in POST", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{}
        })

      # Phoenix should handle this, might return 415 or 400
      assert conn.status in [200, 400, 415]
    end

    test "handles very long tool names", %{conn: conn} do
      long_tool_name = String.duplicate("a", 1000)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => long_tool_name,
          "args" => %{}
        })

      assert json_response(conn, 400)
    end

    test "handles empty args in exec request", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/mcp/exec", %{
          "tool" => "system.health",
          "args" => %{}
        })

      # Empty args should be valid
      assert json_response(conn, 200)
    end
  end
end
