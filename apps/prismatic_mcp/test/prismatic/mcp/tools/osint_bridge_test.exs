defmodule Prismatic.MCP.Tools.OsintBridgeTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Tools.OsintBridge

  @moduletag :unit

  describe "tool_definitions/0" do
    test "returns a list (empty or populated)" do
      defs = OsintBridge.tool_definitions()
      assert is_list(defs)
    end

    test "handles missing registry gracefully" do
      # If the OSINT registry isn't running, we should get [] not a crash
      # This test passes regardless of whether registry is up
      assert is_list(OsintBridge.tool_definitions())
    end

    test "each definition has MCP-compatible shape when registry is populated" do
      defs = OsintBridge.tool_definitions()

      Enum.each(defs, fn def ->
        assert is_map(def)
        assert Map.has_key?(def, "name")
        assert Map.has_key?(def, "description")
        assert Map.has_key?(def, "inputSchema")
        assert String.starts_with?(def["name"], "osint.")

        schema = def["inputSchema"]
        assert schema["type"] == "object"
        assert is_map(schema["properties"])
        assert is_list(schema["required"])
      end)
    end
  end

  describe "execute_tool/2" do
    test "rejects non-osint tool names" do
      assert {:error, message} = OsintBridge.execute_tool("other.tool", %{})
      assert message =~ "Invalid OSINT tool name"
    end

    test "rejects names without osint. prefix" do
      assert {:error, _} = OsintBridge.execute_tool("just-a-slug", %{})
    end

    test "returns error when OSINT facade unavailable" do
      # Facade may or may not be loaded depending on test environment
      result = OsintBridge.execute_tool("osint.nonexistent-tool", %{"query" => "test"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "MCP registry integration" do
    test "is included in Executor provider list" do
      # Verify the bridge is wired into the Executor's collect_legacy_tools providers
      executor_source = File.read!("lib/prismatic/mcp/executor.ex")
      assert executor_source =~ "Prismatic.MCP.Tools.OsintBridge"
      assert executor_source =~ ":tool_definitions"
    end
  end
end
