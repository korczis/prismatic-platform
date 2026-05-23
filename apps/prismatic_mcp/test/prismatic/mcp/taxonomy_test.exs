defmodule Prismatic.MCP.TaxonomyTest do
  @moduledoc """
  Tests for the MCP Taxonomy framework.
  """

  use ExUnit.Case, async: true
  alias Prismatic.MCP.Taxonomy

  describe "categories/0" do
    test "returns all 7 taxonomy categories" do
      categories = Taxonomy.categories()

      assert map_size(categories) == 7
      assert Map.has_key?(categories, :observe)
      assert Map.has_key?(categories, :search)
      assert Map.has_key?(categories, :memory)
      assert Map.has_key?(categories, :act)
      assert Map.has_key?(categories, :verify)
      assert Map.has_key?(categories, :operate)
      assert Map.has_key?(categories, :reason)
    end

    test "each category has required metadata" do
      categories = Taxonomy.categories()

      for {_name, info} <- categories do
        assert Map.has_key?(info, :description)
        assert Map.has_key?(info, :auth_scope)
        assert Map.has_key?(info, :foundation_tools)
        assert Map.has_key?(info, :characteristics)
        assert is_binary(info.description)
        assert is_binary(info.auth_scope)
        assert is_list(info.foundation_tools)
        assert is_map(info.characteristics)
      end
    end
  end

  describe "get_category/1" do
    test "returns category information for valid categories" do
      assert {:ok, info} = Taxonomy.get_category(:observe)
      assert info.description =~ "Data gathering"
      assert info.auth_scope == "mcp:observe"
    end

    test "returns error for invalid categories" do
      assert {:error, :not_found} = Taxonomy.get_category(:invalid)
      assert {:error, :not_found} = Taxonomy.get_category(:unknown)
    end
  end

  describe "foundation_tool_category/1" do
    test "maps Foundation tools to correct taxonomy categories" do
      # Observe category tools
      assert {:ok, :observe} = Taxonomy.foundation_tool_category("platform.describe")
      assert {:ok, :observe} = Taxonomy.foundation_tool_category("runtime.health")
      assert {:ok, :observe} = Taxonomy.foundation_tool_category("session_context.get")

      # Search category tools
      assert {:ok, :search} = Taxonomy.foundation_tool_category("search.glob")
      assert {:ok, :search} = Taxonomy.foundation_tool_category("search.grep")
      assert {:ok, :search} = Taxonomy.foundation_tool_category("agent.discover")

      # Memory category tools
      assert {:ok, :memory} = Taxonomy.foundation_tool_category("blackboard.read")
      assert {:ok, :memory} = Taxonomy.foundation_tool_category("blackboard.write")

      # Act category tools
      assert {:ok, :act} = Taxonomy.foundation_tool_category("file.write")
      assert {:ok, :act} = Taxonomy.foundation_tool_category("file.edit")
      assert {:ok, :act} = Taxonomy.foundation_tool_category("compile.check")
      assert {:ok, :act} = Taxonomy.foundation_tool_category("test.run")

      # Verify category tools
      assert {:ok, :verify} = Taxonomy.foundation_tool_category("credo.check")

      # Operate category tools
      assert {:ok, :operate} = Taxonomy.foundation_tool_category("agent.route")

      # Reason category tools
      assert {:ok, :reason} = Taxonomy.foundation_tool_category("dependency.trace")
      assert {:ok, :reason} = Taxonomy.foundation_tool_category("app.list")
      assert {:ok, :reason} = Taxonomy.foundation_tool_category("file.read")
    end

    test "returns error for unknown tools" do
      assert {:error, :not_found} = Taxonomy.foundation_tool_category("unknown.tool")
      assert {:error, :not_found} = Taxonomy.foundation_tool_category("invalid")
    end
  end

  describe "foundation_tools_by_category/0" do
    test "organizes Foundation tools by taxonomy category" do
      tools_by_category = Taxonomy.foundation_tools_by_category()

      # Check observe category
      observe_tools = tools_by_category[:observe]
      assert "platform.describe" in observe_tools
      assert "runtime.health" in observe_tools
      assert "session_context.get" in observe_tools

      # Check memory category
      memory_tools = tools_by_category[:memory]
      assert "blackboard.read" in memory_tools
      assert "blackboard.write" in memory_tools

      # Verify total count matches Foundation 17
      total_tools =
        tools_by_category
        |> Map.values()
        |> List.flatten()
        |> Enum.count()

      assert total_tools == 17
    end
  end

  describe "validate_tool_name/1" do
    test "accepts valid taxonomy tool names" do
      assert :ok = Taxonomy.validate_tool_name("observe.logs")
      assert :ok = Taxonomy.validate_tool_name("search.code")
      assert :ok = Taxonomy.validate_tool_name("memory.context")
      assert :ok = Taxonomy.validate_tool_name("act.deploy")
      assert :ok = Taxonomy.validate_tool_name("verify.security")
      assert :ok = Taxonomy.validate_tool_name("operate.agents")
      assert :ok = Taxonomy.validate_tool_name("reason.analyze")
    end

    test "accepts Foundation tool names" do
      assert :ok = Taxonomy.validate_tool_name("platform.describe")
      assert :ok = Taxonomy.validate_tool_name("runtime.health")
      assert :ok = Taxonomy.validate_tool_name("file.read")
      assert :ok = Taxonomy.validate_tool_name("blackboard.write")
    end

    test "rejects invalid tool names" do
      assert {:error, message} = Taxonomy.validate_tool_name("invalid_tool")
      assert message =~ "Invalid tool name format"

      assert {:error, message} = Taxonomy.validate_tool_name("unknown.category.tool")
      assert message =~ "Invalid tool name format"
    end

    test "rejects unknown categories" do
      assert {:error, message} = Taxonomy.validate_tool_name("unknown.tool")
      assert message =~ "Unknown category"
    end
  end

  describe "category_characteristics/1" do
    test "returns characteristics for valid categories" do
      observe_chars = Taxonomy.category_characteristics(:observe)
      assert observe_chars.read_only == true
      assert observe_chars.mutating == false
      assert observe_chars.dangerous == false

      memory_chars = Taxonomy.category_characteristics(:memory)
      assert memory_chars.read_only == false
      assert memory_chars.mutating == true
    end

    test "returns nil for invalid categories" do
      assert Taxonomy.category_characteristics(:invalid) == nil
    end
  end

  describe "tool_spec_defaults/1" do
    test "returns appropriate defaults for each category" do
      observe_defaults = Taxonomy.tool_spec_defaults(:observe)
      assert observe_defaults.read_only? == true
      assert observe_defaults.auth_scope == "mcp:observe"
      assert observe_defaults.timeout_ms == 5_000

      act_defaults = Taxonomy.tool_spec_defaults(:act)
      assert act_defaults.read_only? == false
      assert act_defaults.auth_scope == "mcp:exec"
      assert act_defaults.timeout_ms == 120_000
      assert act_defaults.audit_class == :persist
    end

    test "returns fallback defaults for unknown categories" do
      defaults = Taxonomy.tool_spec_defaults(:unknown)
      assert defaults.read_only? == true
      assert defaults.auth_scope == "mcp:read"
      assert defaults.audit_class == :log
    end
  end

  describe "taxonomy_summary/0" do
    test "returns comprehensive taxonomy information" do
      summary = Taxonomy.taxonomy_summary()

      assert summary.version == "1.0.0"
      assert summary.categories == 7
      assert length(summary.category_names) == 7
      assert summary.foundation_tools_count == 17
      assert summary.expansion_ready == true

      # Check coverage counts
      coverage = summary.total_foundation_coverage
      assert coverage.observe >= 3
      assert coverage.search >= 2
      assert coverage.memory >= 2
      assert coverage.act >= 4
      assert coverage.verify >= 1
      assert coverage.operate >= 1
      assert coverage.reason >= 3
    end
  end
end
