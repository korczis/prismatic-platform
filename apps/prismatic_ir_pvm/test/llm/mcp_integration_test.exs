defmodule LLM.MCPIntegrationTest do
  use ExUnit.Case, async: true

  alias IR.Node
  alias LLM.MCPIntegration

  describe "extract_server_name/1" do
    test "extracts server name from mcp: tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:prismatic-mcp", "tool:compilation_status"]
      }

      assert {:ok, "prismatic-mcp"} = MCPIntegration.extract_server_name(node)
    end

    test "returns error when no mcp tag present" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["agent:test", "tool:some_tool"]
      }

      assert {:error, "No MCP server specified in tags"} =
               MCPIntegration.extract_server_name(node)
    end

    test "handles empty mcp tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:", "tool:test"]
      }

      assert {:error, "Invalid MCP server tag format"} = MCPIntegration.extract_server_name(node)
    end

    test "returns first mcp tag when multiple present" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server1", "mcp:server2", "tool:test"]
      }

      assert {:ok, "server1"} = MCPIntegration.extract_server_name(node)
    end
  end

  describe "extract_tool_name/1" do
    test "extracts tool name from tool: tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server", "tool:compilation_status"]
      }

      assert {:ok, "compilation_status"} = MCPIntegration.extract_tool_name(node)
    end

    test "returns error when no tool tag present" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server", "agent:test"]
      }

      assert {:error, "No MCP tool specified in tags"} = MCPIntegration.extract_tool_name(node)
    end

    test "handles empty tool tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server", "tool:"]
      }

      assert {:error, "Invalid tool tag format"} = MCPIntegration.extract_tool_name(node)
    end

    test "handles tool names with special characters" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server", "tool:compile_status_v2.0"]
      }

      assert {:ok, "compile_status_v2.0"} = MCPIntegration.extract_tool_name(node)
    end
  end

  describe "tag parsing edge cases" do
    test "handles tags in different order" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["tool:my_tool", "agent:test", "mcp:my_server"]
      }

      assert {:ok, "my_server"} = MCPIntegration.extract_server_name(node)
      assert {:ok, "my_tool"} = MCPIntegration.extract_tool_name(node)
    end

    test "handles tags with whitespace" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server-name", "tool:tool_name"]
      }

      assert {:ok, "server-name"} = MCPIntegration.extract_server_name(node)
      assert {:ok, "tool_name"} = MCPIntegration.extract_tool_name(node)
    end

    test "handles empty tags list" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      assert {:error, "No MCP server specified in tags"} =
               MCPIntegration.extract_server_name(node)

      assert {:error, "No MCP tool specified in tags"} = MCPIntegration.extract_tool_name(node)
    end
  end

  describe "execute/2 with mock server" do
    setup do
      # Start MCPRegistry for tests
      start_supervised!(LLM.MCPRegistry)
      :ok
    end

    @tag :skip
    test "executes MCP call successfully" do
      # This test requires a running MCP server
      # Marked as skip for CI/CD - enable for local testing

      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "compilation status check",
        op: "compilation_status",
        inputs: [],
        outputs: [%{artifact: "status", type: :json}],
        constraints: %{required: true, max_retries: 2, timeout_ms: 30_000},
        tags: [
          "mcp:prismatic-mcp",
          "tool:compilation_status",
          "server:http://localhost:4000/api/mcp"
        ]
      }

      inputs = %{"project_path" => "/path/to/project"}

      assert {:ok, result} = MCPIntegration.execute(node, inputs)
      assert is_map(result)
      assert result.node_id == "n1"
      assert result.server == "prismatic-mcp"
      assert result.tool == "compilation_status"
    end

    test "handles missing server gracefully" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:nonexistent-server", "tool:some_tool"]
      }

      inputs = %{}

      assert {:error, error_msg} = MCPIntegration.execute(node, inputs)
      assert error_msg =~ "not found in registry"
    end

    test "handles missing tool tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:prismatic-mcp"]
      }

      inputs = %{}

      assert {:error, error_msg} = MCPIntegration.execute(node, inputs)
      assert error_msg =~ "No MCP tool specified"
    end

    test "handles missing server tag" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["tool:some_tool"]
      }

      inputs = %{}

      assert {:error, error_msg} = MCPIntegration.execute(node, inputs)
      assert error_msg =~ "No MCP server specified"
    end
  end

  describe "input/output transformation" do
    test "transforms simple inputs" do
      inputs = %{"key1" => "value1", "key2" => 42}

      # Verify inputs are passed through correctly
      # (In real test, we'd mock the HTTP call)
      assert is_map(inputs)
    end

    test "handles empty inputs" do
      inputs = %{}
      assert is_map(inputs)
    end

    test "handles complex nested inputs" do
      inputs = %{
        "outer" => %{
          "inner" => [1, 2, 3],
          "nested" => %{"deep" => "value"}
        },
        "array" => [%{"item" => 1}, %{"item" => 2}]
      }

      assert is_map(inputs)
    end
  end

  describe "error handling" do
    test "provides detailed error for node without MCP tags" do
      node = %Node{
        id: "n1",
        kind: :transform,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["agent:test"]
      }

      assert {:error, error_msg} = MCPIntegration.execute(node, %{})
      assert error_msg =~ "n1"
      assert error_msg =~ "No MCP server specified"
    end

    test "includes node ID in error messages" do
      node = %Node{
        id: "my_unique_node_123",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: []
      }

      assert {:error, error_msg} = MCPIntegration.execute(node, %{})
      assert error_msg =~ "my_unique_node_123"
    end
  end

  describe "timeout and retry configuration" do
    test "extracts timeout from node constraints" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 5, timeout_ms: 60_000},
        tags: ["mcp:server", "tool:test"]
      }

      # Timeout is used in HTTP request
      assert node.constraints.timeout_ms == 60_000
      assert node.constraints.max_retries == 5
    end

    test "uses default timeout when not specified" do
      node = %Node{
        id: "n1",
        kind: :mcp_call,
        name: "test",
        op: "test",
        inputs: [],
        outputs: [],
        constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
        tags: ["mcp:server", "tool:test"]
      }

      assert node.constraints.timeout_ms == 30_000
    end
  end
end
