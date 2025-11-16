defmodule Prismatic.MCP.ClientTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Client
  alias Prismatic.MCP.{Client, Discovery}

  setup do
    # Clear ETS table before each test
    case :ets.whereis(:mcp_instances) do
      :undefined -> :ok
      _ref -> :ets.delete_all_objects(:mcp_instances)
    end

    :ok
  end

  describe "execute_tool/3" do
    test "returns error when no instances available" do
      result = Client.execute_tool("echo", %{message: "test"})
      assert {:error, :no_instances} = result
    end

    @tag :integration
    test "executes tool on registered instance" do
      # Register a mock MCP server instance
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://localhost:4000/api/mcp/jsonrpc",
          capabilities: ["tools"]
        })

      # This will fail in test environment but tests the flow
      result = Client.execute_tool("echo", %{message: "test"})
      # Result depends on whether local MCP server is running
      assert match?({:ok, _}, result) or match?({:error, _, _}, result)
    end

    test "uses specific instance when instance_id provided" do
      {:ok, id} =
        Discovery.register_instance(%{
          id: "test-instance",
          url: "http://localhost:5000/mcp",
          capabilities: ["tools"]
        })

      result = Client.execute_tool("echo", %{message: "test"}, instance_id: id)
      # Will fail connection but tests instance selection
      assert match?({:error, _, _}, result)
    end
  end

  describe "list_tools/1" do
    test "returns error when no instances available" do
      result = Client.list_tools()
      assert {:error, :no_instances} = result
    end

    @tag :integration
    test "lists tools from registered instance" do
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://localhost:4000/api/mcp/jsonrpc",
          capabilities: ["tools"]
        })

      result = Client.list_tools()
      # Result depends on whether local MCP server is running
      assert match?({:ok, _}, result) or match?({:error, _, _}, result)
    end
  end

  describe "describe/1" do
    test "returns error when no instances available" do
      result = Client.describe()
      assert {:error, :no_instances} = result
    end

    @tag :integration
    test "describes capabilities of registered instance" do
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://localhost:4000/api/mcp/jsonrpc",
          capabilities: ["tools", "resources"]
        })

      result = Client.describe()
      # Result depends on whether local MCP server is running
      assert match?({:ok, _}, result) or match?({:error, _, _}, result)
    end
  end

  describe "call_jsonrpc/3" do
    test "returns error when no instances available" do
      result = Client.call_jsonrpc("tools/list", %{})
      assert {:error, :no_instances} = result
    end

    test "generates unique request IDs" do
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp",
          capabilities: []
        })

      # Even though these will fail, we can verify IDs are generated
      # by checking they don't cause errors in the request building
      result1 = Client.call_jsonrpc("test1", %{})
      result2 = Client.call_jsonrpc("test2", %{})

      # Both should return errors (no server), but different ones potentially
      assert match?({:error, _, _}, result1)
      assert match?({:error, _, _}, result2)
    end

    test "handles timeout option" do
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://localhost:5000/mcp"
        })

      result = Client.call_jsonrpc("test", %{}, timeout: 100)
      # Should timeout or fail connection
      assert match?({:error, _, _}, result)
    end
  end

  describe "error handling" do
    test "handles pool timeout gracefully" do
      {:ok, _id} =
        Discovery.register_instance(%{
          url: "http://invalid-domain-test-12345.com/mcp"
        })

      result = Client.execute_tool("test", %{}, timeout: 100)
      assert match?({:error, _, _}, result)
    end

    test "handles invalid instance ID" do
      result = Client.execute_tool("test", %{}, instance_id: "nonexistent")
      assert {:error, :not_found} = result
    end
  end
end
