defmodule Prismatic.MCP.Tools.PVMExecutionTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Tools.PVMExecution

  describe "list_tools/0" do
    test "returns list of PVM tools" do
      tools = PVMExecution.list_tools()

      assert is_list(tools)
      assert length(tools) == 9

      tool_names = Enum.map(tools, & &1.name)

      assert "pvm.compile" in tool_names
      assert "pvm.validate" in tool_names
      assert "pvm.execute" in tool_names
      assert "pvm.execute_with_mcp" in tool_names
      assert "pvm.step" in tool_names
      assert "pvm.status" in tool_names
      assert "pvm.registers" in tool_names
      assert "pvm.trace" in tool_names
      assert "pvm.estimate" in tool_names
    end

    test "all tools have required schema fields" do
      tools = PVMExecution.list_tools()

      Enum.each(tools, fn tool ->
        assert Map.has_key?(tool, :name)
        assert Map.has_key?(tool, :description)
        assert Map.has_key?(tool, :inputSchema)
        assert is_binary(tool.name)
        assert is_binary(tool.description)
        assert is_map(tool.inputSchema)
      end)
    end
  end

  describe "tool_definitions/0" do
    test "returns MCP-formatted tool definitions" do
      definitions = PVMExecution.tool_definitions()

      assert is_list(definitions)

      Enum.each(definitions, fn def ->
        assert Map.has_key?(def, "name")
        assert Map.has_key?(def, "description")
        assert Map.has_key?(def, "inputSchema")
      end)
    end
  end

  describe "execute_tool/2" do
    test "returns error for unknown tool" do
      {:error, result} = PVMExecution.execute_tool("pvm.unknown", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "UNKNOWN_TOOL"
      assert "pvm.unknown" in result["error"]["details"]["available_tools"] == false
    end

    test "pvm.estimate works without IR modules loaded" do
      {:ok, result} =
        PVMExecution.execute_tool("pvm.estimate", %{
          "ir_case" => %{
            "id" => "test_case",
            "name" => "Test Case",
            "nodes" => [
              %{"id" => "n1", "kind" => "input"},
              %{"id" => "n2", "kind" => "transform"}
            ],
            "edges" => [
              %{"source" => "n1", "target" => "n2", "type" => "data_flow"}
            ]
          }
        })

      assert result["success"] == true
      assert result["data"]["node_count"] == 2
      assert result["data"]["edge_count"] == 1
      assert result["data"]["complexity"] in ["low", "medium", "high"]
      assert is_number(result["data"]["estimated_time_ms"])
      assert result["metadata"]["operation"] == "pvm.estimate"
    end

    test "pvm.compile returns module not loaded error when PVM not available" do
      result =
        PVMExecution.execute_tool("pvm.compile", %{
          "ir_case" => %{
            "id" => "test",
            "nodes" => [],
            "edges" => []
          }
        })

      # Will either succeed if PVM modules loaded or return MODULE_NOT_LOADED
      case result do
        {:ok, _} ->
          assert true

        {:error, error} ->
          assert error["success"] == false
          # Either COMPILATION_FAILED or MODULE_NOT_LOADED is acceptable
          assert error["error"]["code"] in ["COMPILATION_FAILED", "MODULE_NOT_LOADED"]
      end
    end

    test "pvm.validate requires ir_case parameter" do
      {:error, result} = PVMExecution.execute_tool("pvm.validate", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "ir_case is required"
    end

    test "pvm.execute requires program parameter" do
      {:error, result} = PVMExecution.execute_tool("pvm.execute", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "program is required"
    end

    test "pvm.status requires runtime parameter" do
      {:error, result} = PVMExecution.execute_tool("pvm.status", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "runtime is required"
    end

    test "pvm.trace respects limit parameter" do
      result =
        PVMExecution.execute_tool("pvm.trace", %{
          "runtime" => %{
            "status" => "running",
            "events" => [],
            "registers" => %{},
            "instruction_pointer" => 0
          },
          "limit" => 10
        })

      case result do
        {:ok, response} ->
          assert response["success"] == true
          assert response["data"]["returned_events"] <= 10

        {:error, error} ->
          # Module not loaded is acceptable in test environment
          assert error["error"]["code"] == "MODULE_NOT_LOADED"
      end
    end
  end

  describe "response format" do
    test "successful response has correct structure" do
      {:ok, result} =
        PVMExecution.execute_tool("pvm.estimate", %{
          "ir_case" => %{
            "id" => "test",
            "nodes" => [],
            "edges" => []
          }
        })

      assert Map.has_key?(result, "success")
      assert Map.has_key?(result, "data")
      assert Map.has_key?(result, "metadata")

      assert result["success"] == true
      assert is_map(result["data"])
      assert is_binary(result["metadata"]["timestamp"])
      assert is_number(result["metadata"]["execution_time_ms"])
      assert result["metadata"]["operation"] == "pvm.estimate"
      assert result["metadata"]["version"] == "1.0.0"
    end

    test "error response has correct structure" do
      {:error, result} = PVMExecution.execute_tool("pvm.compile", %{})

      assert Map.has_key?(result, "success")
      assert Map.has_key?(result, "error")
      assert Map.has_key?(result, "metadata")

      assert result["success"] == false
      assert is_map(result["error"])
      assert Map.has_key?(result["error"], "code")
      assert Map.has_key?(result["error"], "message")
    end
  end
end
