defmodule Prismatic.MCP.ToolsPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.MCP.Tools

  @moduledoc """
  Property-based tests for MCP Tools service using StreamData.

  Tests invariants and properties that should hold for all tools,
  tool lookups, category filtering, and validation.
  """

  @valid_tool_names [
    "blackboard.list",
    "blackboard.get",
    "blackboard.post",
    "agent.list",
    "agent.ping",
    "agent.status",
    "system.health",
    "system.metrics",
    "system.info",
    "exec.run",
    "storage.adapters",
    "storage.query"
  ]

  @valid_categories ["blackboard", "agent", "system", "exec", "storage"]

  describe "registry/0 properties" do
    property "always returns exactly 12 tools" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()
        assert length(registry) == 12
      end
    end

    property "all tools have required fields" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          # Required fields
          assert Map.has_key?(tool, :name)
          assert Map.has_key?(tool, :description)
          assert Map.has_key?(tool, :category)
          assert Map.has_key?(tool, :requires_auth)
          assert Map.has_key?(tool, :requires_exec_permission)
          assert Map.has_key?(tool, :input_schema)
          assert Map.has_key?(tool, :output_schema)

          # Field types
          assert is_binary(tool.name)
          assert is_binary(tool.description)
          assert is_binary(tool.category)
          assert is_boolean(tool.requires_auth)
          assert is_boolean(tool.requires_exec_permission)
          assert is_map(tool.input_schema)
          assert is_map(tool.output_schema)

          # Name format (category.operation)
          assert String.contains?(tool.name, ".")
        end)
      end
    end

    property "all tool names are unique" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()
        names = Enum.map(registry, & &1.name)

        assert length(names) == length(Enum.uniq(names))
      end
    end

    property "all tools have valid categories" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          assert tool.category in @valid_categories
        end)
      end
    end

    property "tool names match their category" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          # Tool name should start with category
          assert String.starts_with?(tool.name, tool.category)
        end)
      end
    end

    property "all input schemas are valid JSON Schema objects" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          schema = tool.input_schema

          # Should have type: "object"
          assert Map.get(schema, :type) == "object"

          # Should have properties map
          assert Map.has_key?(schema, :properties)
          assert is_map(schema.properties)
        end)
      end
    end

    property "all output schemas are valid JSON Schema objects" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          schema = tool.output_schema

          # Should have type: "object"
          assert Map.get(schema, :type) == "object"

          # Should have properties map
          assert Map.has_key?(schema, :properties)
          assert is_map(schema.properties)

          # Should have required fields list
          assert Map.has_key?(schema, :required)
          assert is_list(schema.required)
        end)
      end
    end
  end

  describe "get_tool/1 properties" do
    property "returns ok tuple for all valid tool names" do
      check all(
              tool_name <- member_of(@valid_tool_names),
              max_runs: 50
            ) do
        assert {:ok, tool} = Tools.get_tool(tool_name)
        assert tool.name == tool_name
      end
    end

    property "returns error for invalid tool names" do
      check all(
              invalid_name <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 30
            ) do
        # Skip if by chance we generate a valid name
        if invalid_name not in @valid_tool_names do
          assert {:error, :not_found} = Tools.get_tool(invalid_name)
        end
      end
    end

    property "returned tool has all required fields" do
      check all(
              tool_name <- member_of(@valid_tool_names),
              max_runs: 30
            ) do
        {:ok, tool} = Tools.get_tool(tool_name)

        # Required fields
        assert Map.has_key?(tool, :name)
        assert Map.has_key?(tool, :description)
        assert Map.has_key?(tool, :category)
        assert Map.has_key?(tool, :requires_auth)
        assert Map.has_key?(tool, :requires_exec_permission)
        assert Map.has_key?(tool, :input_schema)
        assert Map.has_key?(tool, :output_schema)
      end
    end

    property "get_tool is idempotent" do
      check all(
              tool_name <- member_of(@valid_tool_names),
              max_runs: 30
            ) do
        result1 = Tools.get_tool(tool_name)
        result2 = Tools.get_tool(tool_name)

        assert result1 == result2
      end
    end
  end

  describe "get_by_category/1 properties" do
    property "returns tools for valid categories" do
      check all(
              category <- member_of(@valid_categories),
              max_runs: 30
            ) do
        tools = Tools.get_by_category(category)

        # Should return at least one tool
        assert length(tools) > 0

        # All tools should have the correct category
        Enum.each(tools, fn tool ->
          assert tool.category == category
        end)
      end
    end

    property "returns empty list for invalid categories" do
      check all(
              invalid_category <- string(:alphanumeric, min_length: 5, max_length: 15),
              max_runs: 20
            ) do
        # Skip if by chance we generate a valid category
        if invalid_category not in @valid_categories do
          tools = Tools.get_by_category(invalid_category)
          assert tools == []
        end
      end
    end

    property "all categories have at least one tool" do
      check all(category <- member_of(@valid_categories), max_runs: 20) do
        tools = Tools.get_by_category(category)
        assert length(tools) >= 1
      end
    end

    property "sum of all category tools equals registry size" do
      check all(_ <- constant(:ok), max_runs: 10) do
        total_tools =
          @valid_categories
          |> Enum.map(&Tools.get_by_category/1)
          |> Enum.map(&length/1)
          |> Enum.sum()

        assert total_tools == length(Tools.registry())
      end
    end

    property "get_by_category is idempotent" do
      check all(
              category <- member_of(@valid_categories),
              max_runs: 20
            ) do
        result1 = Tools.get_by_category(category)
        result2 = Tools.get_by_category(category)

        assert result1 == result2
      end
    end
  end

  describe "validate_input/2 properties" do
    property "validates input for all valid tools" do
      check all(
              tool_name <- member_of(@valid_tool_names),
              max_runs: 30
            ) do
        # Empty map should validate (simplified validation returns :ok)
        result = Tools.validate_input(tool_name, %{})

        # Should return :ok or validation error, not crash
        assert result == :ok or match?({:error, _}, result)
      end
    end

    property "returns error for invalid tool names" do
      check all(
              invalid_name <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        if invalid_name not in @valid_tool_names do
          assert {:error, :not_found} = Tools.validate_input(invalid_name, %{})
        end
      end
    end
  end

  describe "tool structure properties" do
    property "blackboard tools have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        blackboard_tools = Tools.get_by_category("blackboard")

        assert length(blackboard_tools) == 3

        Enum.each(blackboard_tools, fn tool ->
          assert String.starts_with?(tool.name, "blackboard.")
          assert tool.category == "blackboard"
        end)
      end
    end

    property "agent tools have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        agent_tools = Tools.get_by_category("agent")

        assert length(agent_tools) == 3

        Enum.each(agent_tools, fn tool ->
          assert String.starts_with?(tool.name, "agent.")
          assert tool.category == "agent"
        end)
      end
    end

    property "system tools have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        system_tools = Tools.get_by_category("system")

        assert length(system_tools) == 3

        Enum.each(system_tools, fn tool ->
          assert String.starts_with?(tool.name, "system.")
          assert tool.category == "system"
        end)
      end
    end

    property "storage tools have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        storage_tools = Tools.get_by_category("storage")

        assert length(storage_tools) == 2

        Enum.each(storage_tools, fn tool ->
          assert String.starts_with?(tool.name, "storage.")
          assert tool.category == "storage"
        end)
      end
    end

    property "exec tools have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        exec_tools = Tools.get_by_category("exec")

        assert length(exec_tools) == 1

        Enum.each(exec_tools, fn tool ->
          assert String.starts_with?(tool.name, "exec.")
          assert tool.category == "exec"
          # Exec tools should require exec permission
          assert tool.requires_exec_permission == true
        end)
      end
    end
  end

  describe "schema invariants" do
    property "all tools have non-empty descriptions" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          assert String.length(tool.description) > 0
          assert String.length(tool.description) < 200
        end)
      end
    end

    property "input schemas have consistent structure" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          schema = tool.input_schema

          # All input schemas are objects
          assert schema.type == "object"

          # All have properties
          assert is_map(schema.properties)

          # additionalProperties is present and boolean
          if Map.has_key?(schema, :additionalProperties) do
            assert is_boolean(schema.additionalProperties)
          end
        end)
      end
    end

    property "output schemas have required fields" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = Tools.registry()

        Enum.each(registry, fn tool ->
          schema = tool.output_schema

          # All output schemas have required fields
          assert Map.has_key?(schema, :required)
          assert is_list(schema.required)

          # Required fields are non-empty for most tools
          if tool.category != "exec" do
            assert length(schema.required) > 0
          end
        end)
      end
    end
  end

  describe "permission properties" do
    property "exec tools require exec permission" do
      check all(_ <- constant(:ok), max_runs: 10) do
        exec_tools = Tools.get_by_category("exec")

        Enum.each(exec_tools, fn tool ->
          assert tool.requires_exec_permission == true
        end)
      end
    end

    property "non-exec tools have consistent permissions" do
      check all(
              category <- member_of(["blackboard", "agent", "system", "storage"]),
              max_runs: 20
            ) do
        tools = Tools.get_by_category(category)

        Enum.each(tools, fn tool ->
          # Non-exec tools should not require exec permission
          assert tool.requires_exec_permission == false
        end)
      end
    end
  end
end
