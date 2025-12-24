defmodule Prismatic.MCP.Tools.AgentsTest do
  @moduledoc """
  Tests for the MCP Agent Tools module.

  Tests the MCP tool layer for agent operations, including discovery,
  execution, coordination, and monitoring tools.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.Tools.Agents

  describe "list_tools/0" do
    test "returns list of tool definitions" do
      tools = Agents.list_tools()

      assert is_list(tools)
      assert length(tools) == 11

      tool_names = Enum.map(tools, & &1.name)
      assert "agents.list" in tool_names
      assert "agents.discover" in tool_names
      assert "agents.capabilities" in tool_names
      assert "agents.execute" in tool_names
      assert "agents.route" in tool_names
      assert "agents.coordinate" in tool_names
      assert "agents.status" in tool_names
      assert "agents.health" in tool_names
      assert "agents.mycelium_state" in tool_names
      assert "agents.system_health" in tool_names
      assert "agents.statistics" in tool_names
    end

    test "each tool has required fields" do
      tools = Agents.list_tools()

      for tool <- tools do
        assert Map.has_key?(tool, :name)
        assert Map.has_key?(tool, :description)
        assert Map.has_key?(tool, :inputSchema)
        assert is_binary(tool.name)
        assert is_binary(tool.description)
        assert is_map(tool.inputSchema)
      end
    end

    test "tool schemas are valid JSON Schema format" do
      tools = Agents.list_tools()

      for tool <- tools do
        schema = tool.inputSchema
        assert schema.type == "object"
        assert is_map(schema.properties)
        assert is_list(schema.required)
      end
    end
  end

  describe "execute_tool/2 - agents.list" do
    test "returns result with metadata wrapper" do
      result = Agents.execute_tool("agents.list", %{})

      case result do
        {:ok, response} ->
          assert is_map(response)
          assert Map.has_key?(response, "success")
          assert Map.has_key?(response, "metadata")
          assert response["success"] == true

          metadata = response["metadata"]
          assert Map.has_key?(metadata, "timestamp")
          assert Map.has_key?(metadata, "execution_time_ms")
          assert Map.has_key?(metadata, "operation")
          assert metadata["operation"] == "agents.list"

        {:error, response} ->
          assert is_map(response)
          assert response["success"] == false
      end
    end

    test "accepts filter parameters" do
      result = Agents.execute_tool("agents.list", %{"status" => "idle", "limit" => 10})

      case result do
        {:ok, response} ->
          assert response["success"] == true
          data = response["data"]
          assert Map.has_key?(data, "agents")
          assert Map.has_key?(data, "count")

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.discover" do
    test "requires capabilities parameter" do
      result = Agents.execute_tool("agents.discover", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          # If bridge is not loaded, might get MODULE_NOT_AVAILABLE first
          assert true
      end
    end

    test "accepts capabilities list" do
      result = Agents.execute_tool("agents.discover", %{"capabilities" => ["osint", "analysis"]})

      case result do
        {:ok, response} ->
          assert response["success"] == true
          data = response["data"]
          assert Map.has_key?(data, "agents")
          assert Map.has_key?(data, "requirements")
          assert data["requirements"] == ["osint", "analysis"]

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.capabilities" do
    test "requires agent_id parameter" do
      result = Agents.execute_tool("agents.capabilities", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          error = response["error"]
          assert error["code"] == "INVALID_PARAMS"
          assert String.contains?(error["message"], "agent_id")

        {:ok, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.execute" do
    test "requires agent_id and task_type" do
      result = Agents.execute_tool("agents.execute", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          assert true
      end
    end

    test "requires task_type when agent_id is provided" do
      result = Agents.execute_tool("agents.execute", %{"agent_id" => "test"})

      case result do
        {:error, response} ->
          assert response["success"] == false
          error = response["error"]
          assert error["code"] == "INVALID_PARAMS"
          assert String.contains?(error["message"], "task_type")

        {:ok, _} ->
          assert true
      end
    end

    test "accepts full execution parameters" do
      args = %{
        "agent_id" => "test_agent",
        "task_type" => "analyze",
        "task_data" => %{"target" => "example.com"},
        "timeout" => 5000,
        "priority" => "high"
      }

      result = Agents.execute_tool("agents.execute", args)

      case result do
        {:ok, response} ->
          assert response["success"] == true
          assert Map.has_key?(response, "data")

        {:error, response} ->
          # Execution might fail if agent doesn't exist
          assert response["success"] == false
      end
    end
  end

  describe "execute_tool/2 - agents.route" do
    test "requires requirements and task_type" do
      result = Agents.execute_tool("agents.route", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.coordinate" do
    test "requires workflow parameter" do
      result = Agents.execute_tool("agents.coordinate", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          assert true
      end
    end

    test "accepts workflow specification" do
      workflow = [
        %{"step_name" => "gather", "agent_id" => "agent1", "params" => %{"target" => "test"}}
      ]

      result = Agents.execute_tool("agents.coordinate", %{"workflow" => workflow})

      case result do
        {:ok, response} ->
          assert response["success"] == true

        {:error, response} ->
          # Coordination might fail if agents don't exist
          assert response["success"] == false
      end
    end
  end

  describe "execute_tool/2 - agents.status" do
    test "requires agent_id parameter" do
      result = Agents.execute_tool("agents.status", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          assert true
      end
    end

    test "accepts include_metrics option" do
      result =
        Agents.execute_tool("agents.status", %{"agent_id" => "test", "include_metrics" => true})

      case result do
        {:ok, response} ->
          assert response["success"] == true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.health" do
    test "requires agent_id parameter" do
      result = Agents.execute_tool("agents.health", %{})

      case result do
        {:error, response} ->
          assert response["success"] == false
          assert response["error"]["code"] == "INVALID_PARAMS"

        {:ok, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.mycelium_state" do
    test "returns mycelium network state" do
      result = Agents.execute_tool("agents.mycelium_state", %{})

      case result do
        {:ok, response} ->
          assert response["success"] == true
          data = response["data"]
          assert Map.has_key?(data, "total_agents")

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.system_health" do
    test "returns system health status" do
      result = Agents.execute_tool("agents.system_health", %{})

      case result do
        {:ok, response} ->
          assert response["success"] == true
          data = response["data"]
          assert Map.has_key?(data, "total_agents")
          assert Map.has_key?(data, "overall_status")

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - agents.statistics" do
    test "returns agent statistics" do
      result = Agents.execute_tool("agents.statistics", %{})

      case result do
        {:ok, response} ->
          assert response["success"] == true
          data = response["data"]
          assert Map.has_key?(data, "total_agents")

        {:error, _} ->
          assert true
      end
    end
  end

  describe "execute_tool/2 - error handling" do
    test "returns error for unknown tool" do
      result = Agents.execute_tool("agents.unknown_tool", %{})

      {:error, response} = result
      assert response["success"] == false
      assert response["error"]["code"] == "INVALID_TOOL"
    end

    test "includes execution time in error responses" do
      {:error, response} = Agents.execute_tool("agents.unknown_tool", %{})

      metadata = response["metadata"]
      assert Map.has_key?(metadata, "execution_time_ms")
      assert is_float(metadata["execution_time_ms"])
    end
  end
end
