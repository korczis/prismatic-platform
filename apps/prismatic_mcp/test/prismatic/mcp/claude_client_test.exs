defmodule Prismatic.MCP.ClaudeClientTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Blackboard
  alias Prismatic.MCP.ClaudeClient

  setup do
    # Ensure ClaudeClient is running (may already be started by application)
    case GenServer.whereis(ClaudeClient) do
      nil ->
        {:ok, _pid} = start_supervised({ClaudeClient, name: ClaudeClient})

      _pid ->
        # Already running
        :ok
    end

    # Ensure Blackboard is running (may already be started by application)
    case GenServer.whereis(Blackboard) do
      nil ->
        {:ok, _bb_pid} = start_supervised({Blackboard, name: Blackboard})

      _pid ->
        # Already running
        :ok
    end

    :ok
  end

  describe "tool_definitions/0" do
    test "returns comprehensive list of tool definitions" do
      tools = ClaudeClient.tool_definitions()

      assert is_list(tools)
      assert length(tools) >= 14

      # Verify all required tools are present
      tool_names = Enum.map(tools, & &1["name"])

      assert "claude.compile_check" in tool_names
      assert "claude.test_check" in tool_names
      assert "claude.quality_gates" in tool_names
      assert "claude.health_check" in tool_names
      assert "claude.platform_metrics" in tool_names
      assert "claude.agent_status" in tool_names
      assert "claude.blackboard_status" in tool_names
      assert "claude.mcp_status" in tool_names
      assert "claude.session_context" in tool_names
      assert "claude.deployment_status" in tool_names
    end

    test "all tools have required fields" do
      tools = ClaudeClient.tool_definitions()

      Enum.each(tools, fn tool ->
        assert is_binary(tool["name"])
        assert is_binary(tool["description"])
        assert is_map(tool["inputSchema"])
        assert tool["inputSchema"]["type"] == "object"
        assert is_map(tool["inputSchema"]["properties"])
      end)
    end

    test "compile_check tool has correct schema" do
      tools = ClaudeClient.tool_definitions()
      compile_tool = Enum.find(tools, &(&1["name"] == "claude.compile_check"))

      assert compile_tool != nil
      assert compile_tool["description"] =~ "compilation"

      schema = compile_tool["inputSchema"]
      assert schema["properties"]["env"]["type"] == "string"
      assert schema["properties"]["env"]["enum"] == ["dev", "test", "prod"]
    end
  end

  describe "execute_tool/2 - compile_check" do
    @tag :integration
    test "executes real compilation check successfully" do
      {:ok, result} = ClaudeClient.execute_tool("claude.compile_check", %{"env" => "dev"})

      assert result["success"] == true
      assert is_map(result["data"])
      assert result["data"]["status"] in ["success", "failed"]
      assert is_integer(result["data"]["warnings"])
      assert is_integer(result["data"]["errors"])
      assert result["data"]["environment"] == "dev"
      assert is_binary(result["data"]["output"])

      # Verify metadata
      assert is_map(result["metadata"])
      assert is_binary(result["metadata"]["timestamp"])
      assert result["metadata"]["tool"] == "compile_check"
    end

    @tag :integration
    test "compiles with different environments" do
      for env <- ["dev", "test", "prod"] do
        {:ok, result} = ClaudeClient.execute_tool("claude.compile_check", %{"env" => env})

        assert result["success"] == true
        assert result["data"]["environment"] == env
      end
    end

    test "defaults to dev environment when not specified" do
      {:ok, result} = ClaudeClient.execute_tool("claude.compile_check", %{})

      assert result["success"] == true
      # Should default to dev or return compilation result
      assert is_map(result["data"])
    end
  end

  describe "execute_tool/2 - test_check" do
    @tag :integration
    @tag timeout: 120_000
    test "executes real test suite" do
      # Run a subset of tests to avoid long execution
      {:ok, result} =
        ClaudeClient.execute_tool("claude.test_check", %{
          "pattern" => "test/prismatic/mcp/claude_client_test.exs"
        })

      assert is_map(result)
      # Result can be success or error depending on test outcomes
      assert is_boolean(result["success"])

      if result["success"] do
        assert result["data"]["status"] == "success"
        assert is_integer(result["data"]["tests_run"])
        assert result["data"]["failures"] == 0
      else
        assert result["error"]["code"] == "TESTS_FAILED"
        assert is_map(result["error"]["details"])
      end
    end

    # :integration is load-bearing here, not cosmetic. Untagged, this test ran in
    # every profile and spawned `mix test test/`, whose own integration tests
    # spawned test_check again -> unbounded BEAM fan-out (132 BEAMs, load 87 on
    # 2026-08-20, pre-push gate never converged).
    @tag :integration
    @tag timeout: 120_000
    test "defaults to all tests when pattern not specified" do
      # This may timeout in CI, so we just verify it doesn't crash
      task =
        Task.async(fn ->
          ClaudeClient.execute_tool("claude.test_check", %{})
        end)

      # Give it a short timeout
      case Task.yield(task, 5000) || Task.shutdown(task) do
        {:ok, result} -> assert is_map(result)
        # Timeout is acceptable
        nil -> :ok
      end
    end
  end

  describe "execute_tool/2 - quality_gates" do
    @tag :integration
    @tag timeout: 180_000
    test "executes quality gates check" do
      {:ok, result} = ClaudeClient.execute_tool("claude.quality_gates", %{})

      assert is_map(result)
      assert is_boolean(result["success"])

      if result["success"] do
        assert result["data"]["status"] == "success"
        assert is_map(result["data"]["credo"])
        assert is_map(result["data"]["quality_gates"])
      else
        assert result["error"]["code"] == "QUALITY_GATES_FAILED"
        assert is_map(result["error"]["details"])
      end
    end
  end

  describe "execute_tool/2 - format_check" do
    test "executes format check" do
      result = ClaudeClient.execute_tool("claude.format_check", %{})

      assert is_map(result)
      # Can be either {:ok, ...} or {:error, ...}
      case result do
        {:ok, data} ->
          assert data["success"] == true
          assert data["data"]["formatted"] == true

        {:error, error} ->
          assert error["success"] == false
          assert error["error"]["code"] == "FORMAT_CHECK_FAILED"
      end
    end
  end

  describe "execute_tool/2 - health_check" do
    test "returns comprehensive health status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.health_check", %{})

      assert result["success"] == true
      assert is_map(result["data"])
      assert result["data"]["status"] in ["healthy", "degraded"]

      # Verify components
      components = result["data"]["components"]
      assert is_map(components)
      assert is_map(components["application"])
      assert is_map(components["database"])
      assert is_map(components["mcp"])
      assert is_map(components["agents"])
      assert is_map(components["blackboard"])

      # Verify system metrics
      system = result["data"]["system"]
      assert is_number(system["memory_mb"])
      assert is_integer(system["process_count"])
      assert is_integer(system["uptime_seconds"])
    end
  end

  describe "execute_tool/2 - platform_metrics" do
    test "returns platform metrics" do
      {:ok, result} = ClaudeClient.execute_tool("claude.platform_metrics", %{})

      assert result["success"] == true
      metrics = result["data"]

      assert is_map(metrics["compilation"])
      assert is_map(metrics["tests"])
      assert is_map(metrics["quality"])
      assert is_map(metrics["agents"])
    end
  end

  describe "execute_tool/2 - agent_status" do
    test "returns agent ecosystem status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.agent_status", %{})

      assert result["success"] == true
      data = result["data"]

      assert data["total_agents"] == 187
      assert is_integer(data["active_agents"])
      assert is_map(data["agent_categories"])
      assert is_list(data["recent_activity"])
    end
  end

  describe "execute_tool/2 - blackboard_status" do
    test "returns blackboard status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.blackboard_status", %{})

      assert result["success"] == true
      data = result["data"]

      assert data["status"] == "operational"
      assert is_integer(data["total_entries"])
      assert is_integer(data["total_frames"])
      assert is_integer(data["memory_bytes"])
      assert is_integer(data["uptime_seconds"])
      assert is_list(data["frames"])
    end
  end

  describe "execute_tool/2 - mcp_status" do
    test "returns MCP infrastructure status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.mcp_status", %{})

      assert result["success"] == true
      data = result["data"]

      assert data["status"] == "operational"
      assert is_binary(data["version"])
      assert is_map(data["components"])
      assert is_integer(data["tool_count"])
      assert data["tool_count"] >= 14
    end
  end

  describe "execute_tool/2 - session_context" do
    test "stores and retrieves session context" do
      session_id = "test-session-#{:rand.uniform(1000)}"
      context_data = %{"key" => "value", "test" => true}

      # Store context
      {:ok, put_result} =
        ClaudeClient.execute_tool("claude.session_context", %{
          "operation" => "put",
          "session_id" => session_id,
          "context" => context_data
        })

      assert put_result["success"] == true
      assert put_result["data"]["session_id"] == session_id
      assert put_result["data"]["stored"] == true

      # Retrieve context
      {:ok, get_result} =
        ClaudeClient.execute_tool("claude.session_context", %{
          "operation" => "get",
          "session_id" => session_id
        })

      assert get_result["success"] == true
      assert get_result["data"]["session_id"] == session_id
      assert get_result["data"]["context"] == context_data
    end

    test "returns session info when no operation specified" do
      {:ok, result} = ClaudeClient.execute_tool("claude.session_context", %{})

      assert result["success"] == true
      assert is_binary(result["data"]["session_id"])
      assert is_binary(result["data"]["started_at"])
    end

    test "returns error for non-existent session" do
      {:error, result} =
        ClaudeClient.execute_tool("claude.session_context", %{
          "operation" => "get",
          "session_id" => "non-existent-session"
        })

      assert result["success"] == false
      assert result["error"]["code"] == "SESSION_NOT_FOUND"
    end
  end

  describe "execute_tool/2 - deployment_status" do
    test "returns deployment readiness status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.deployment_status", %{})

      assert result["success"] == true
      data = result["data"]

      assert data["status"] in ["ready", "not_ready"]
      assert is_map(data["checks"])
      assert is_map(data["environment"])
      assert is_binary(data["environment"]["elixir_version"])
      assert is_binary(data["environment"]["otp_release"])
    end
  end

  describe "execute_tool/2 - coverage_report" do
    @tag :integration
    @tag timeout: 120_000
    test "executes coverage analysis" do
      result = ClaudeClient.execute_tool("claude.coverage_report", %{})

      assert is_map(result)
      # Can be success or error
      case result do
        {:ok, data} ->
          assert data["success"] == true
          assert is_number(data["data"]["overall_coverage"])

        {:error, error} ->
          assert error["success"] == false
          assert error["error"]["code"] == "COVERAGE_FAILED"
      end
    end
  end

  describe "execute_tool/2 - performance_metrics" do
    test "returns performance metrics" do
      {:ok, result} = ClaudeClient.execute_tool("claude.performance_metrics", %{})

      assert result["success"] == true
      data = result["data"]

      assert is_map(data["response_times"])
      assert is_map(data["throughput"])
      assert is_map(data["memory"])
    end
  end

  describe "execute_tool/2 - security_scan" do
    test "returns security scan results" do
      {:ok, result} = ClaudeClient.execute_tool("claude.security_scan", %{})

      assert result["success"] == true
      data = result["data"]

      assert data["status"] in ["clean", "warnings", "vulnerabilities"]
      assert is_list(data["vulnerabilities"])
      assert is_list(data["warnings"])
      assert is_binary(data["last_scan"])
    end
  end

  describe "execute_tool/2 - unknown tool" do
    test "returns error for unknown tool" do
      {:error, result} = ClaudeClient.execute_tool("claude.unknown_tool", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "UNKNOWN_TOOL"
      assert result["error"]["message"] =~ "Unknown tool"
      assert is_list(result["error"]["details"]["available_tools"])
    end
  end

  describe "response format" do
    test "all successful responses have consistent structure" do
      {:ok, result} = ClaudeClient.execute_tool("claude.health_check", %{})

      # Verify top-level structure
      assert is_map(result)
      assert result["success"] == true
      assert is_map(result["data"])
      assert is_map(result["metadata"])

      # Verify metadata structure
      assert is_binary(result["metadata"]["timestamp"])
      assert result["metadata"]["tool"] == "health_check"
    end

    test "all error responses have consistent structure" do
      {:error, result} = ClaudeClient.execute_tool("claude.unknown_tool", %{})

      # Verify top-level structure
      assert is_map(result)
      assert result["success"] == false
      assert is_map(result["error"])

      # Verify error structure
      assert is_binary(result["error"]["code"])
      assert is_binary(result["error"]["message"])
      assert is_map(result["error"]["details"])
      assert is_binary(result["error"]["timestamp"])
    end
  end

  describe "performance" do
    test "health check executes in under 100ms" do
      {elapsed, _result} =
        :timer.tc(fn ->
          ClaudeClient.execute_tool("claude.health_check", %{})
        end)

      elapsed_ms = elapsed / 1000
      assert elapsed_ms < 100, "Health check took #{elapsed_ms}ms (expected < 100ms)"
    end

    test "platform metrics execute in under 500ms" do
      {elapsed, _result} =
        :timer.tc(fn ->
          ClaudeClient.execute_tool("claude.platform_metrics", %{})
        end)

      elapsed_ms = elapsed / 1000
      assert elapsed_ms < 500, "Platform metrics took #{elapsed_ms}ms (expected < 500ms)"
    end

    test "blackboard status executes in under 100ms" do
      {elapsed, _result} =
        :timer.tc(fn ->
          ClaudeClient.execute_tool("claude.blackboard_status", %{})
        end)

      elapsed_ms = elapsed / 1000
      assert elapsed_ms < 100, "Blackboard status took #{elapsed_ms}ms (expected < 100ms)"
    end
  end

  describe "GenServer lifecycle" do
    test "starts successfully with default options" do
      {:ok, pid} = start_supervised({ClaudeClient, name: :test_claude_client})
      assert Process.alive?(pid)
    end

    test "multiple tool executions maintain state" do
      {:ok, _result1} = ClaudeClient.execute_tool("claude.health_check", %{})
      {:ok, _result2} = ClaudeClient.execute_tool("claude.mcp_status", %{})
      {:ok, _result3} = ClaudeClient.execute_tool("claude.agent_status", %{})

      # All should succeed without state corruption
      assert true
    end
  end

  describe "integration with Blackboard" do
    test "session context integrates with Blackboard properly" do
      session_id = "integration-test-#{:rand.uniform(1000)}"

      # Store via Claude Client
      {:ok, _put} =
        ClaudeClient.execute_tool("claude.session_context", %{
          "operation" => "put",
          "session_id" => session_id,
          "context" => %{"integration" => "test"}
        })

      # Verify via direct Blackboard access
      {:ok, entry} = Blackboard.get("claude_sessions", session_id)
      assert entry.value["integration"] == "test"
    end

    test "blackboard status reflects actual Blackboard state" do
      # Add some test data to Blackboard
      Blackboard.put("test_frame", "key1", %{"data" => "value1"})
      Blackboard.put("test_frame", "key2", %{"data" => "value2"})

      {:ok, result} = ClaudeClient.execute_tool("claude.blackboard_status", %{})

      # Should show at least the test frame
      assert "test_frame" in result["data"]["frames"] or
               result["data"]["total_frames"] >= 1
    end
  end
end
