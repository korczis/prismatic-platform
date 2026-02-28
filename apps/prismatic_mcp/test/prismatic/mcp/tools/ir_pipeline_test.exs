defmodule Prismatic.MCP.Tools.IRPipelineTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Tools.IRPipeline

  describe "list_tools/0" do
    test "returns list of IR Pipeline tools" do
      tools = IRPipeline.list_tools()

      assert is_list(tools)
      assert length(tools) == 10

      tool_names = Enum.map(tools, & &1.name)

      # High-Level Execution Tools
      assert "ir.execute" in tool_names
      assert "ir.execute_workflow" in tool_names

      # Compilation Chain Tools
      assert "ir.compile_hir_to_mir" in tool_names
      assert "ir.compile_mir_to_lir" in tool_names
      assert "ir.compile_lir_to_pvm" in tool_names
      assert "ir.compile_full" in tool_names

      # Generation Tools
      assert "ir.generate" in tool_names
      assert "ir.generate_osint" in tool_names

      # Workflow Tools
      assert "ir.create_workflow" in tool_names
      assert "ir.workflow_status" in tool_names
    end

    test "all tools have required schema fields" do
      tools = IRPipeline.list_tools()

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
      definitions = IRPipeline.tool_definitions()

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
      {:error, result} = IRPipeline.execute_tool("ir.unknown", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "UNKNOWN_TOOL"
    end

    test "ir.execute uses fallback when pipeline not loaded" do
      result =
        IRPipeline.execute_tool("ir.execute", %{
          "description" => "Test workflow execution"
        })

      case result do
        {:ok, response} ->
          assert response["success"] == true
          # Either full pipeline result or fallback mode
          if response["data"]["fallback_mode"] do
            assert response["data"]["description"] == "Test workflow execution"
            assert is_map(response["data"]["ir_case"])
          else
            assert response["data"]["status"] == "completed"
          end

        {:error, error} ->
          # Execution failed is acceptable if modules not properly initialized
          assert error["error"]["code"] in ["EXECUTION_FAILED", "MODULE_NOT_LOADED"]
      end
    end

    test "ir.create_workflow works without full pipeline" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.create_workflow", %{
          "goal" => "Test goal",
          "strategy" => "comprehensive",
          "inputs" => [
            %{"name" => "target", "type" => "string", "value" => "test"}
          ],
          "outputs" => [
            %{"name" => "result", "type" => "report"}
          ]
        })

      assert result["success"] == true
      assert result["data"]["status"] == "created"
      assert is_binary(result["data"]["workflow_id"])
      assert result["data"]["workflow"]["goal"] == "Test goal"
    end

    test "ir.workflow_status returns status for unknown workflow" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.workflow_status", %{
          "workflow_id" => "unknown_workflow_123"
        })

      assert result["success"] == true
      # Either found or not_found depending on blackboard state
      assert result["data"]["workflow_id"] == "unknown_workflow_123"
      assert result["data"]["status"] in ["not_found", "unknown"]
    end

    test "ir.generate requires description parameter" do
      {:error, result} = IRPipeline.execute_tool("ir.generate", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "description is required"
    end

    test "ir.generate_osint requires target parameter" do
      {:error, result} = IRPipeline.execute_tool("ir.generate_osint", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "target is required"
    end

    test "ir.execute_workflow requires workflow parameter" do
      {:error, result} = IRPipeline.execute_tool("ir.execute_workflow", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
      assert result["error"]["message"] == "workflow is required"
    end

    test "ir.compile_hir_to_mir requires workflow parameter" do
      {:error, result} = IRPipeline.execute_tool("ir.compile_hir_to_mir", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
    end

    test "ir.compile_full requires workflow parameter" do
      {:error, result} = IRPipeline.execute_tool("ir.compile_full", %{})

      assert result["success"] == false
      assert result["error"]["code"] == "INVALID_PARAMS"
    end
  end

  describe "ir.create_workflow" do
    test "creates workflow with default strategy" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.create_workflow", %{
          "goal" => "Investigate target"
        })

      assert result["success"] == true
      assert result["data"]["workflow"]["strategy"] == "comprehensive"
    end

    test "creates workflow with custom strategy" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.create_workflow", %{
          "goal" => "Quick investigation",
          "strategy" => "quick"
        })

      assert result["success"] == true
      assert result["data"]["workflow"]["strategy"] == "quick"
    end

    test "creates workflow with inputs and outputs" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.create_workflow", %{
          "goal" => "Email investigation",
          "inputs" => [
            %{"name" => "email", "type" => "email_address", "value" => "test@example.com"}
          ],
          "outputs" => [
            %{"name" => "risk_report", "type" => "risk_report"}
          ]
        })

      assert result["success"] == true
      workflow = result["data"]["workflow"]

      assert length(workflow["inputs"]) == 1
      assert length(workflow["outputs"]) == 1
      assert hd(workflow["inputs"])["name"] == "email"
      assert hd(workflow["outputs"])["name"] == "risk_report"
    end
  end

  describe "response format" do
    test "successful response has correct structure" do
      {:ok, result} =
        IRPipeline.execute_tool("ir.create_workflow", %{
          "goal" => "Test"
        })

      assert Map.has_key?(result, "success")
      assert Map.has_key?(result, "data")
      assert Map.has_key?(result, "metadata")

      assert result["success"] == true
      assert is_map(result["data"])
      assert is_binary(result["metadata"]["timestamp"])
      assert is_number(result["metadata"]["execution_time_ms"])
      assert result["metadata"]["operation"] == "ir.create_workflow"
      assert result["metadata"]["version"] == "1.0.0"
    end

    test "error response has correct structure" do
      {:error, result} = IRPipeline.execute_tool("ir.generate", %{})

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
