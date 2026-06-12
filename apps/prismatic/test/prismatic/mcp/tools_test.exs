defmodule Prismatic.MCP.ToolsTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.MCP.Tools
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.MCP.Tools

  describe "registry/0" do
    test "returns list of tool definitions" do
      tools = Tools.registry()

      assert is_list(tools)
      assert tools != []
    end

    test "all tools have required fields" do
      tools = Tools.registry()

      for tool <- tools do
        assert is_binary(tool.name)
        assert is_binary(tool.description)
        assert is_binary(tool.category)
        assert is_boolean(tool.requires_auth)
        assert is_boolean(tool.requires_exec_permission)
        assert is_map(tool.input_schema)
        assert is_map(tool.output_schema)
      end
    end

    test "tool names are unique" do
      tools = Tools.registry()
      names = Enum.map(tools, & &1.name)

      assert length(names) == length(Enum.uniq(names))
    end

    test "all tools have valid JSON schemas" do
      tools = Tools.registry()

      for tool <- tools do
        # Input schema validation
        assert tool.input_schema.type == "object"
        assert Map.has_key?(tool.input_schema, :properties)

        # Output schema validation
        assert tool.output_schema.type == "object"
        assert Map.has_key?(tool.output_schema, :properties)
      end
    end

    test "includes expected tool categories" do
      tools = Tools.registry()
      categories = Enum.map(tools, & &1.category) |> Enum.uniq()

      assert "blackboard" in categories
      assert "agent" in categories
      assert "system" in categories
    end
  end

  describe "get_tool/1" do
    test "returns tool definition for valid tool name" do
      assert {:ok, tool} = Tools.get_tool("blackboard.list")
      assert tool.name == "blackboard.list"
      assert tool.category == "blackboard"
    end

    test "returns error for invalid tool name" do
      assert {:error, :not_found} = Tools.get_tool("invalid.tool")
    end

    test "tool definition includes all required fields" do
      {:ok, tool} = Tools.get_tool("blackboard.list")

      assert is_binary(tool.name)
      assert is_binary(tool.description)
      assert is_binary(tool.category)
      assert is_map(tool.input_schema)
      assert is_map(tool.output_schema)
    end
  end

  describe "get_by_category/1" do
    test "returns tools for blackboard category" do
      tools = Tools.get_by_category("blackboard")

      assert is_list(tools)
      assert tools != []
      assert Enum.all?(tools, fn t -> t.category == "blackboard" end)
    end

    test "returns tools for agent category" do
      tools = Tools.get_by_category("agent")

      assert is_list(tools)
      assert tools != []
      assert Enum.all?(tools, fn t -> t.category == "agent" end)
    end

    test "returns tools for system category" do
      tools = Tools.get_by_category("system")

      assert is_list(tools)
      assert tools != []
      assert Enum.all?(tools, fn t -> t.category == "system" end)
    end

    test "returns empty list for non-existent category" do
      tools = Tools.get_by_category("non_existent")

      assert tools == []
    end
  end

  describe "validate_input/2" do
    test "validates correct input for blackboard.list" do
      input = %{"topic" => "agents", "limit" => 50}
      assert :ok = Tools.validate_input("blackboard.list", input)
    end

    test "validates input with missing optional fields" do
      input = %{}
      assert :ok = Tools.validate_input("blackboard.list", input)
    end

    test "returns error for non-existent tool" do
      input = %{}
      assert {:error, :not_found} = Tools.validate_input("invalid.tool", input)
    end

    # Note: Full JSON Schema validation would require ExJsonSchema library
    # For now, simplified validation always returns :ok
  end

  describe "blackboard tools" do
    test "blackboard.list tool exists" do
      {:ok, tool} = Tools.get_tool("blackboard.list")

      assert tool.name == "blackboard.list"
      assert tool.category == "blackboard"
      assert tool.requires_auth == false
    end

    test "blackboard.get tool exists" do
      {:ok, tool} = Tools.get_tool("blackboard.get")

      assert tool.name == "blackboard.get"
      assert tool.category == "blackboard"
      assert tool.input_schema.required == ["topic"]
    end

    test "blackboard.post tool requires auth and exec permission" do
      {:ok, tool} = Tools.get_tool("blackboard.post")

      assert tool.name == "blackboard.post"
      assert tool.requires_auth == true
      assert tool.requires_exec_permission == true
    end
  end

  describe "agent tools" do
    test "agent.list tool exists" do
      {:ok, tool} = Tools.get_tool("agent.list")

      assert tool.name == "agent.list"
      assert tool.category == "agent"
    end

    test "agent.ping tool has timeout parameter" do
      {:ok, tool} = Tools.get_tool("agent.ping")

      assert tool.name == "agent.ping"
      assert Map.has_key?(tool.input_schema.properties, :timeout_ms)
    end

    test "agent.status tool has include_metrics option" do
      {:ok, tool} = Tools.get_tool("agent.status")

      assert tool.name == "agent.status"
      assert Map.has_key?(tool.input_schema.properties, :include_metrics)
    end
  end

  describe "system tools" do
    test "system.health tool exists" do
      {:ok, tool} = Tools.get_tool("system.health")

      assert tool.name == "system.health"
      assert tool.category == "system"
    end

    test "system.metrics tool has period parameter" do
      {:ok, tool} = Tools.get_tool("system.metrics")

      assert tool.name == "system.metrics"
      assert Map.has_key?(tool.input_schema.properties, :period)
    end

    test "system.info tool has no required parameters" do
      {:ok, tool} = Tools.get_tool("system.info")

      assert tool.name == "system.info"
      assert Map.get(tool.input_schema, :required, []) == []
    end
  end

  describe "exec tools" do
    test "exec.run tool requires auth and exec permission" do
      {:ok, tool} = Tools.get_tool("exec.run")

      assert tool.name == "exec.run"
      assert tool.category == "exec"
      assert tool.requires_auth == true
      assert tool.requires_exec_permission == true
    end

    test "exec.run supports dry_run parameter" do
      {:ok, tool} = Tools.get_tool("exec.run")

      assert Map.has_key?(tool.input_schema.properties, :dry_run)
    end
  end

  describe "storage tools" do
    test "storage.adapters tool exists" do
      {:ok, tool} = Tools.get_tool("storage.adapters")

      assert tool.name == "storage.adapters"
      assert tool.category == "storage"
    end

    test "storage.query tool requires auth" do
      {:ok, tool} = Tools.get_tool("storage.query")

      assert tool.name == "storage.query"
      assert tool.requires_auth == true
    end
  end
end
