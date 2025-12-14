defmodule Prismatic.MCP.ClaudeClientUnitTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.ClaudeClient

  describe "tool_definitions/0" do
    test "returns list of tool definitions" do
      tools = ClaudeClient.tool_definitions()

      assert is_list(tools)
      assert length(tools) >= 14

      # Verify basic structure
      Enum.each(tools, fn tool ->
        assert is_binary(tool["name"])
        assert String.starts_with?(tool["name"], "claude.")
        assert is_binary(tool["description"])
        assert is_map(tool["inputSchema"])
      end)
    end

    test "includes required tools" do
      tools = ClaudeClient.tool_definitions()
      tool_names = Enum.map(tools, & &1["name"])

      assert "claude.compile_check" in tool_names
      assert "claude.test_check" in tool_names
      assert "claude.health_check" in tool_names
      assert "claude.platform_metrics" in tool_names
    end
  end

  describe "execute_tool/2 - basic functionality" do
    setup do
      # Ensure ClaudeClient is running
      case GenServer.whereis(ClaudeClient) do
        nil -> {:ok, _pid} = start_supervised({ClaudeClient, name: ClaudeClient})
        _pid -> :ok
      end

      :ok
    end

    test "health_check returns success" do
      {:ok, result} = ClaudeClient.execute_tool("claude.health_check", %{})

      assert result["success"] == true
      assert is_map(result["data"])
      assert result["data"]["status"] in ["healthy", "degraded"]
      assert is_map(result["metadata"])
    end

    test "mcp_status returns operational status" do
      {:ok, result} = ClaudeClient.execute_tool("claude.mcp_status", %{})

      assert result["success"] == true
      assert result["data"]["status"] == "operational"
      assert is_integer(result["data"]["tool_count"])
    end

    test "platform_metrics returns metrics" do
      {:ok, result} = ClaudeClient.execute_tool("claude.platform_metrics", %{})

      assert result["success"] == true
      assert is_map(result["data"]["compilation"])
      assert is_map(result["data"]["tests"])
      assert is_map(result["data"]["quality"])
    end

    test "agent_status returns agent data" do
      {:ok, result} = ClaudeClient.execute_tool("claude.agent_status", %{})

      assert result["success"] == true
      assert result["data"]["total_agents"] == 187
      assert is_integer(result["data"]["active_agents"])
    end

    test "unknown tool returns error" do
      {:error, result} = ClaudeClient.execute_tool("claude.unknown", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "UNKNOWN_TOOL"
    end
  end

  describe "response format validation" do
    setup do
      case GenServer.whereis(ClaudeClient) do
        nil -> {:ok, _pid} = start_supervised({ClaudeClient, name: ClaudeClient})
        _pid -> :ok
      end

      :ok
    end

    test "success responses have consistent structure" do
      {:ok, result} = ClaudeClient.execute_tool("claude.health_check", %{})

      # Top-level structure
      assert is_map(result)
      assert result["success"] == true
      assert is_map(result["data"])
      assert is_map(result["metadata"])

      # Metadata structure
      assert is_binary(result["metadata"]["timestamp"])
      assert result["metadata"]["tool"] == "health_check"
    end

    test "error responses have consistent structure" do
      {:error, result} = ClaudeClient.execute_tool("claude.unknown", %{})

      # Top-level structure
      assert is_map(result)
      assert result["success"] == false
      assert is_map(result["error"])

      # Error structure
      assert is_binary(result["error"]["code"])
      assert is_binary(result["error"]["message"])
      assert is_map(result["error"]["details"])
      assert is_binary(result["error"]["timestamp"])
    end
  end
end
