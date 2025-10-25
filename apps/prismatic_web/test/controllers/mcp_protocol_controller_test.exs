defmodule PrismaticWeb.MCPProtocolControllerTest do
  use PrismaticWeb.ConnCase, async: true

  import Mox

  alias Prismatic.MCP.Audit
  alias Prismatic.MCP.Events
  alias Prismatic.MCP.Exec
  alias Prismatic.MCP.Manifest
  alias Prismatic.MCP.Server
  alias Prismatic.MCP.State
  alias Prismatic.MCP.Tools

  setup :verify_on_exit!

  # Setup mocks for all tests
  setup do
    # Enable MCP for tests
    Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

    on_exit(fn ->
      Application.delete_env(:prismatic, :mcp)
    end)

    {:ok, conn: build_conn()}
  end

  describe "describe/2" do
    test "returns system manifest successfully", %{conn: conn} do
      # Mock Manifest.generate/0
      expect(Manifest.MockManifest, :generate, fn ->
        %{
          system: %{version: "1.0.0", environment: "test"},
          agents: %{count: 180, categories: ["osint", "legal"]},
          storage: %{adapters: ["ets", "ecto", "meilisearch"]},
          osint: %{sources_count: 27_000}
        }
      end)

      conn = get(conn, ~p"/api/mcp/describe")

      response = json_response(conn, 200)
      assert response["ok"] == true
      assert is_map(response["data"])
      assert response["data"]["system"]["version"] == "1.0.0"
      assert response["data"]["agents"]["count"] == 180
      assert is_binary(response["generated_at"])
    end

    test "returns cache-control header for caching", %{conn: conn} do
      expect(Manifest.MockManifest, :generate, fn ->
        %{system: %{version: "1.0.0"}}
      end)

      conn = get(conn, ~p"/api/mcp/describe")

      assert get_resp_header(conn, "cache-control") == ["public, max-age=60"]
    end

    test "handles manifest generation errors gracefully", %{conn: conn} do
      expect(Manifest.MockManifest, :generate, fn ->
        raise "Manifest generation failed"
      end)

      conn = get(conn, ~p"/api/mcp/describe")

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert response["error"]["message"] == "Failed to generate system manifest"
    end

    test "emits telemetry events", %{conn: conn} do
      expect(Manifest.MockManifest, :generate, fn ->
        %{system: %{}}
      end)

      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-describe",
        [:prismatic, :mcp, :describe, :start],
        fn _event, _measurements, _metadata, _config ->
          send(test_pid, :telemetry_received)
        end,
        nil
      )

      get(conn, ~p"/api/mcp/describe")

      assert_receive :telemetry_received, 100

      :telemetry.detach("test-describe")
    end
  end

  describe "state/2" do
    test "returns runtime state with default parameters", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:scope] == :all
        assert opts[:detail] == :normal

        {:ok,
         %{
           system: %{cpu_usage: 25.5, memory_mb: 512},
           agents: %{active: 5, executing: 2},
           storage: %{ets: %{status: :healthy}},
           blackboard: %{frames: 6}
         }}
      end)

      conn = get(conn, ~p"/api/mcp/state")

      response = json_response(conn, 200)
      assert response["ok"] == true
      assert is_map(response["data"])
      assert response["data"]["system"]["cpu_usage"] == 25.5
      assert response["scope"] == "all"
      assert response["detail"] == "normal"
      assert is_binary(response["timestamp"])
    end

    test "accepts scope parameter to filter state", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:scope] == :system
        assert opts[:detail] == :normal

        {:ok, %{system: %{cpu_usage: 25.5}}}
      end)

      conn = get(conn, ~p"/api/mcp/state?scope=system")

      response = json_response(conn, 200)
      assert response["scope"] == "system"
    end

    test "accepts detail parameter to control verbosity", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:scope] == :all
        assert opts[:detail] == :detailed

        {:ok, %{system: %{detailed: true}}}
      end)

      conn = get(conn, ~p"/api/mcp/state?detail=detailed")

      response = json_response(conn, 200)
      assert response["detail"] == "detailed"
    end

    test "accepts both scope and detail parameters", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:scope] == :agents
        assert opts[:detail] == :minimal

        {:ok, %{agents: %{count: 5}}}
      end)

      conn = get(conn, ~p"/api/mcp/state?scope=agents&detail=minimal")

      response = json_response(conn, 200)
      assert response["scope"] == "agents"
      assert response["detail"] == "minimal"
    end

    test "returns no-cache header for fresh data", %{conn: conn} do
      expect(State.MockState, :snapshot, fn _opts ->
        {:ok, %{system: %{}}}
      end)

      conn = get(conn, ~p"/api/mcp/state")

      assert get_resp_header(conn, "cache-control") == ["no-cache"]
    end

    test "handles state snapshot errors", %{conn: conn} do
      expect(State.MockState, :snapshot, fn _opts ->
        {:error, :snapshot_failed}
      end)

      conn = get(conn, ~p"/api/mcp/state")

      response = json_response(conn, 500)
      assert response["error"]["type"] == "state_snapshot_failed"
      assert String.contains?(response["error"]["message"], "snapshot_failed")
    end

    test "handles invalid scope parameter gracefully", %{conn: conn} do
      # Invalid scope defaults to :all
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:scope] == :all
        {:ok, %{}}
      end)

      conn = get(conn, ~p"/api/mcp/state?scope=invalid")

      response = json_response(conn, 200)
      assert response["scope"] == "all"
    end

    test "handles invalid detail parameter gracefully", %{conn: conn} do
      # Invalid detail defaults to :normal
      expect(State.MockState, :snapshot, fn opts ->
        assert opts[:detail] == :normal
        {:ok, %{}}
      end)

      conn = get(conn, ~p"/api/mcp/state?detail=invalid")

      response = json_response(conn, 200)
      assert response["detail"] == "normal"
    end
  end

  describe "tools/2" do
    test "returns tools registry successfully", %{conn: conn} do
      expect(Tools.MockTools, :registry, fn ->
        [
          %{
            name: "system.health",
            description: "Check system health",
            category: "system",
            input_schema: %{},
            output_schema: %{}
          },
          %{
            name: "agent.invoke",
            description: "Invoke specialized agent",
            category: "agents",
            input_schema: %{},
            output_schema: %{}
          }
        ]
      end)

      conn = get(conn, ~p"/api/mcp/tools")

      response = json_response(conn, 200)
      assert response["ok"] == true
      assert is_map(response["data"])
      assert is_list(response["data"]["tools"])
      assert response["data"]["count"] == 2
      assert length(response["data"]["tools"]) == 2
      assert is_binary(response["generated_at"])
    end

    test "returns cache-control header for caching", %{conn: conn} do
      expect(Tools.MockTools, :registry, fn ->
        []
      end)

      conn = get(conn, ~p"/api/mcp/tools")

      assert get_resp_header(conn, "cache-control") == ["public, max-age=300"]
    end

    test "handles empty tools registry", %{conn: conn} do
      expect(Tools.MockTools, :registry, fn ->
        []
      end)

      conn = get(conn, ~p"/api/mcp/tools")

      response = json_response(conn, 200)
      assert response["data"]["count"] == 0
      assert response["data"]["tools"] == []
    end

    test "handles tools registry generation errors", %{conn: conn} do
      expect(Tools.MockTools, :registry, fn ->
        raise "Registry generation failed"
      end)

      conn = get(conn, ~p"/api/mcp/tools")

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert response["error"]["message"] == "Failed to generate tools registry"
    end
  end

  describe "exec/2" do
    test "executes tool successfully", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn tool, args, opts ->
        assert tool == "system.health"
        assert args == %{}
        assert opts[:dry_run] == false
        assert opts[:timeout] == 30_000
        assert is_binary(opts[:execution_id])

        {:ok, %{status: "healthy", uptime: 3600}}
      end)

      params = %{
        "tool" => "system.health",
        "args" => %{},
        "dry_run" => false
      }

      conn = post(conn, ~p"/api/mcp/exec", params)

      response = json_response(conn, 200)
      assert response["ok"] == true
      assert String.starts_with?(response["execution_id"], "exec_")
      assert response["dry_run"] == false
      assert response["tool"] == "system.health"
      assert response["result"]["status"] == "healthy"
      refute Map.has_key?(response, "plan")
    end

    test "executes tool in dry run mode", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, opts ->
        assert opts[:dry_run] == true

        {:ok,
         %{
           steps: ["Validate parameters", "Execute tool", "Return result"],
           estimated_duration: 1000
         }}
      end)

      params = %{
        "tool" => "system.health",
        "args" => %{},
        "dry_run" => true
      }

      conn = post(conn, ~p"/api/mcp/exec", params)

      response = json_response(conn, 200)
      assert response["dry_run"] == true
      assert is_map(response["plan"])
      assert is_list(response["plan"]["steps"])
      refute Map.has_key?(response, "result")
    end

    test "accepts custom timeout", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, opts ->
        assert opts[:timeout] == 60_000
        {:ok, %{}}
      end)

      params = %{
        "tool" => "system.health",
        "timeout_ms" => 60_000
      }

      conn = post(conn, ~p"/api/mcp/exec", params)

      assert conn.status == 200
    end

    test "generates unique execution IDs", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, 2, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, 2, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, 2, fn _tool, _args, _opts ->
        {:ok, %{}}
      end)

      params = %{"tool" => "system.health"}

      conn1 = post(build_conn(), ~p"/api/mcp/exec", params)
      conn2 = post(build_conn(), ~p"/api/mcp/exec", params)

      response1 = json_response(conn1, 200)
      response2 = json_response(conn2, 200)

      assert response1["execution_id"] != response2["execution_id"]
    end

    test "handles tool execution errors", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_error, fn _id, _reason -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, _opts ->
        {:error, :tool_not_found}
      end)

      params = %{"tool" => "invalid.tool"}

      conn = post(conn, ~p"/api/mcp/exec", params)

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert is_binary(response["error"]["execution_id"])
    end

    test "handles tool execution exceptions", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_exception, fn _id, _error -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, _opts ->
        raise "Execution failed"
      end)

      params = %{"tool" => "system.health"}

      conn = post(conn, ~p"/api/mcp/exec", params)

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert response["error"]["message"] == "Execution failed unexpectedly"
    end

    test "includes caller information in audit log", %{conn: conn} do
      test_pid = self()

      expect(Audit.MockAudit, :log_exec_request, fn _id, data ->
        send(test_pid, {:audit_data, data})
        :ok
      end)

      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, _opts ->
        {:ok, %{}}
      end)

      params = %{"tool" => "system.health"}

      post(conn, ~p"/api/mcp/exec", params)

      assert_receive {:audit_data, data}, 100
      assert is_map(data.caller)
      assert is_binary(data.caller.ip)
    end
  end

  describe "events/2" do
    test "starts SSE stream successfully", %{conn: conn} do
      expect(Events.MockEvents, :start_stream, fn conn, client_id, last_event_id, params ->
        assert is_binary(client_id)
        assert String.starts_with?(client_id, "client_")
        assert is_nil(last_event_id)
        assert is_map(params)

        # Return conn (SSE stream would be handled here)
        conn
      end)

      conn = get(conn, ~p"/api/mcp/events")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/event-stream; charset=utf-8"]
      assert get_resp_header(conn, "cache-control") == ["no-cache"]
      assert get_resp_header(conn, "connection") == ["keep-alive"]
      assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
    end

    test "accepts filter parameter", %{conn: conn} do
      expect(Events.MockEvents, :start_stream, fn _conn, _client_id, _last_event_id, params ->
        assert params["filter"] == "system.*"
        build_conn()
      end)

      get(conn, ~p"/api/mcp/events?filter=system.*")
    end

    test "supports reconnection with Last-Event-ID header", %{conn: conn} do
      expect(Events.MockEvents, :start_stream, fn _conn, _client_id, last_event_id, _params ->
        assert last_event_id == "event_123"
        build_conn()
      end)

      conn =
        conn
        |> put_req_header("last-event-id", "event_123")
        |> get(~p"/api/mcp/events")

      assert conn.status == 200
    end

    test "generates unique client IDs", %{conn: conn} do
      test_pid = self()

      expect(Events.MockEvents, :start_stream, 2, fn _conn, client_id, _last_event_id, _params ->
        send(test_pid, {:client_id, client_id})
        build_conn()
      end)

      get(build_conn(), ~p"/api/mcp/events")
      get(build_conn(), ~p"/api/mcp/events")

      assert_receive {:client_id, id1}, 100
      assert_receive {:client_id, id2}, 100

      assert id1 != id2
    end

    test "handles event stream errors gracefully", %{conn: conn} do
      expect(Events.MockEvents, :start_stream, fn _conn, _client_id, _last_event_id, _params ->
        raise "Stream failed to start"
      end)

      conn = get(conn, ~p"/api/mcp/events")

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert response["error"]["message"] == "Failed to start event stream"
    end
  end

  describe "jsonrpc/2" do
    test "handles valid JSON-RPC request successfully", %{conn: conn} do
      request_body = %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/list",
        "params" => %{}
      }

      response_json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 1,
          "result" => %{"tools" => []}
        })

      expect(Server.MockServer, :handle_request, fn json_string ->
        decoded = Jason.decode!(json_string)
        assert decoded["jsonrpc"] == "2.0"
        assert decoded["method"] == "tools/list"

        response_json
      end)

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]

      response = Jason.decode!(conn.resp_body)
      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert is_map(response["result"])
    end

    test "handles JSON-RPC with string ID", %{conn: conn} do
      request_body = %{
        "jsonrpc" => "2.0",
        "id" => "request-123",
        "method" => "ping",
        "params" => %{}
      }

      response_json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => "request-123",
          "result" => %{"pong" => true}
        })

      expect(Server.MockServer, :handle_request, fn _json ->
        response_json
      end)

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      response = Jason.decode!(conn.resp_body)
      assert response["id"] == "request-123"
    end

    test "handles JSON-RPC error responses", %{conn: conn} do
      request_body = %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "unknown_method",
        "params" => %{}
      }

      error_response =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 1,
          "error" => %{
            "code" => -32_601,
            "message" => "Method not found"
          }
        })

      expect(Server.MockServer, :handle_request, fn _json ->
        error_response
      end)

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      response = Jason.decode!(conn.resp_body)
      assert response["error"]["code"] == -32_601
      assert response["error"]["message"] == "Method not found"
    end

    test "handles JSON-RPC with null ID (notification)", %{conn: conn} do
      request_body = %{
        "jsonrpc" => "2.0",
        "method" => "notify",
        "params" => %{}
      }

      # Notifications don't expect response with ID
      response_json = Jason.encode!(%{"jsonrpc" => "2.0"})

      expect(Server.MockServer, :handle_request, fn json ->
        decoded = Jason.decode!(json)
        refute Map.has_key?(decoded, "id")

        response_json
      end)

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      assert conn.status == 200
    end

    test "handles server exceptions gracefully", %{conn: conn} do
      request_body = %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/list"
      }

      expect(Server.MockServer, :handle_request, fn _json ->
        raise "Server error"
      end)

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      response = json_response(conn, 500)
      assert response["error"]["type"] == "internal_error"
      assert response["error"]["message"] == "Internal server error"
    end
  end

  describe "Authentication" do
    test "returns 503 when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      conn = get(conn, ~p"/api/mcp/describe")

      response = json_response(conn, 503)
      assert response["error"]["type"] == "service_unavailable"
      assert response["error"]["message"] =~ "MCP"
    end

    test "returns 401 when authentication fails", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: true)

      # No authentication credentials provided
      conn = get(conn, ~p"/api/mcp/describe")

      response = json_response(conn, 401)
      assert response["error"]["type"] == "unauthorized"
    end
  end

  describe "Telemetry" do
    test "emits telemetry for describe endpoint", %{conn: conn} do
      test_pid = self()

      :telemetry.attach(
        "test-describe-telemetry",
        [:prismatic, :mcp, :describe, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, metadata})
        end,
        nil
      )

      expect(Manifest.MockManifest, :generate, fn -> %{} end)

      get(conn, ~p"/api/mcp/describe")

      assert_receive {:telemetry, metadata}, 100
      assert is_map(metadata.caller)

      :telemetry.detach("test-describe-telemetry")
    end

    test "emits telemetry for state endpoint", %{conn: conn} do
      test_pid = self()

      :telemetry.attach(
        "test-state-telemetry",
        [:prismatic, :mcp, :state, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, metadata})
        end,
        nil
      )

      expect(State.MockState, :snapshot, fn _opts -> {:ok, %{}} end)

      get(conn, ~p"/api/mcp/state")

      assert_receive {:telemetry, metadata}, 100
      assert is_map(metadata.caller)

      :telemetry.detach("test-state-telemetry")
    end

    test "emits telemetry for exec endpoint", %{conn: conn} do
      test_pid = self()

      :telemetry.attach(
        "test-exec-telemetry",
        [:prismatic, :mcp, :exec, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry, metadata})
        end,
        nil
      )

      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)
      expect(Exec.MockExec, :execute, fn _tool, _args, _opts -> {:ok, %{}} end)

      post(conn, ~p"/api/mcp/exec", %{"tool" => "test"})

      assert_receive {:telemetry, metadata}, 100
      assert metadata.tool == "test"
      assert is_binary(metadata.execution_id)

      :telemetry.detach("test-exec-telemetry")
    end
  end

  describe "Error Handling" do
    test "returns consistent error format for all endpoints", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      endpoints = [
        {~p"/api/mcp/describe", :get},
        {~p"/api/mcp/state", :get},
        {~p"/api/mcp/tools", :get},
        {~p"/api/mcp/events", :get}
      ]

      for {path, method} <- endpoints do
        conn =
          case method do
            :get -> get(build_conn(), path)
            :post -> post(build_conn(), path, %{})
          end

        response = json_response(conn, 503)
        assert is_map(response["error"])
        assert is_binary(response["error"]["type"])
        assert is_binary(response["error"]["message"])
      end
    end

    test "handles invalid scope values gracefully", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        # Invalid values default to safe defaults
        assert opts[:scope] == :all
        {:ok, %{}}
      end)

      conn = get(conn, ~p"/api/mcp/state?scope=invalid_scope_value")

      assert conn.status == 200
    end

    test "handles invalid detail values gracefully", %{conn: conn} do
      expect(State.MockState, :snapshot, fn opts ->
        # Invalid values default to safe defaults
        assert opts[:detail] == :normal
        {:ok, %{}}
      end)

      conn = get(conn, ~p"/api/mcp/state?detail=invalid_detail_value")

      assert conn.status == 200
    end
  end

  describe "Edge Cases" do
    test "handles missing tool parameter in exec", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_error, fn _id, _reason -> :ok end)

      expect(Exec.MockExec, :execute, fn tool, _args, _opts ->
        assert is_nil(tool)
        {:error, :missing_tool}
      end)

      conn = post(conn, ~p"/api/mcp/exec", %{})

      response = json_response(conn, 500)
      assert is_map(response["error"])
    end

    test "handles empty args in exec", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, args, _opts ->
        assert args == %{}
        {:ok, %{}}
      end)

      conn = post(conn, ~p"/api/mcp/exec", %{"tool" => "test"})

      assert conn.status == 200
    end

    test "handles malformed JSON-RPC requests", %{conn: conn} do
      error_response =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "error" => %{
            "code" => -32_700,
            "message" => "Parse error"
          }
        })

      expect(Server.MockServer, :handle_request, fn _json ->
        error_response
      end)

      request_body = %{"invalid" => "request"}

      conn = post(conn, ~p"/api/mcp/jsonrpc", request_body)

      response = Jason.decode!(conn.resp_body)
      assert response["error"]["code"] == -32_700
    end

    test "handles very long timeout values in exec", %{conn: conn} do
      expect(Audit.MockAudit, :log_exec_request, fn _id, _data -> :ok end)
      expect(Audit.MockAudit, :log_exec_success, fn _id, _result -> :ok end)

      expect(Exec.MockExec, :execute, fn _tool, _args, opts ->
        # Should accept large timeout value
        assert opts[:timeout] == 300_000
        {:ok, %{}}
      end)

      params = %{
        "tool" => "system.health",
        "timeout_ms" => 300_000
      }

      conn = post(conn, ~p"/api/mcp/exec", params)

      assert conn.status == 200
    end
  end
end
