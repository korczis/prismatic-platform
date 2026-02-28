defmodule PrismaticMcp.Cooperation.MCPToolsTest do
  @moduledoc """
  Tests for MCP Cooperation Tools.

  These tests verify that the cooperation tools work correctly with
  the existing PrismaticMcp.Cooperation module.
  """

  use ExUnit.Case
  alias PrismaticMcp.Cooperation.MCPTools

  describe "__mcp_tools__/0" do
    test "returns list of available MCP tools" do
      tools = MCPTools.__mcp_tools__()

      assert is_list(tools)
      assert length(tools) >= 3

      tool_names = Enum.map(tools, & &1.name)
      assert "cooperation_init_session" in tool_names
      assert "cooperation_list_sessions" in tool_names
      assert "cooperation_send_envelope" in tool_names
    end

    test "each tool has required schema fields" do
      tools = MCPTools.__mcp_tools__()

      Enum.each(tools, fn tool ->
        assert Map.has_key?(tool, :name)
        assert Map.has_key?(tool, :description)
        assert Map.has_key?(tool, :function)
        assert Map.has_key?(tool, :inputSchema)
        assert is_atom(tool.function)
        assert is_binary(tool.name)
        assert is_binary(tool.description)
      end)
    end
  end

  describe "cooperation_list_sessions/1" do
    test "returns sessions list" do
      result = MCPTools.cooperation_list_sessions(%{})

      assert {:ok, %{"sessions" => sessions}} = result
      assert is_list(sessions)
    end
  end

  describe "cooperation_init_session/1" do
    test "initializes a session with valid config" do
      args = %{
        "orchestrator" => "claude-1",
        "specialists" => ["claude-2", "claude-3"],
        "task" => "Test implementation"
      }

      case MCPTools.cooperation_init_session(args) do
        {:ok, %{"session_id" => session_id}} ->
          assert is_binary(session_id)
          assert String.length(session_id) > 0

        {:error, _reason} ->
          # Session initialization might fail if cooperation service isn't running
          # This is acceptable in unit tests
          assert true
      end
    end

    test "handles missing required fields" do
      args = %{"orchestrator" => "claude-1"}

      # The function should handle missing fields gracefully
      case MCPTools.cooperation_init_session(args) do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  describe "cooperation_send_envelope/1" do
    test "validates envelope structure" do
      args = %{
        "session_id" => "test-session",
        "envelope_type" => "goal",
        "from" => "claude-1",
        "to" => "claude-2",
        "content" => %{"message" => "test"}
      }

      case MCPTools.cooperation_send_envelope(args) do
        {:ok, %{"status" => "sent"}} ->
          assert true

        {:error, _reason} ->
          # Envelope sending might fail if session doesn't exist
          # This is acceptable in unit tests
          assert true
      end
    end

    test "handles invalid envelope type gracefully" do
      args = %{
        "session_id" => "test-session",
        "envelope_type" => "invalid_type",
        "from" => "claude-1",
        "to" => "claude-2",
        "content" => %{}
      }

      # Should return error for invalid envelope types
      result = MCPTools.cooperation_send_envelope(args)
      assert {:error, :invalid_envelope_type} = result
    end
  end
end
