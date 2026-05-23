defmodule Prismatic.MCP.ToolTaxonomyIntegrationTest do
  use ExUnit.Case

  alias Prismatic.MCP.{
    ObserveTools,
    SearchTools,
    MemoryTools,
    ActTools,
    VerifyTools,
    OperateTools,
    ReasonTools
  }

  describe "tool taxonomy integration" do
    test "all tool categories have consistent interface" do
      categories = [
        {ObserveTools, 5, :observe},
        {SearchTools, 5, :search},
        {MemoryTools, 4, :memory},
        {ActTools, 4, :act},
        {VerifyTools, 4, :verify},
        {OperateTools, 3, :operate},
        {ReasonTools, 4, :reason}
      ]

      for {module, expected_count, category} <- categories do
        # Check module exists and exports tool_specs/0
        assert function_exported?(module, :tool_specs, 0)

        # Check tool count
        specs = module.tool_specs()
        assert map_size(specs) == expected_count,
               "#{module} should have #{expected_count} tools, got #{map_size(specs)}"

        # Check all tools have proper taxonomy category
        for {_name, spec} <- specs do
          assert spec.taxonomy_category == category,
                 "Tool #{spec.name} should have taxonomy_category #{category}"
        end
      end
    end

    test "tool naming conventions" do
      all_tools = get_all_tools()

      for {name, spec} <- all_tools do
        # Check naming convention: category.action
        assert String.contains?(name, "."),
               "Tool #{name} should follow category.action naming"

        # Check name matches spec
        assert spec.name == name,
               "Tool name mismatch: #{name} vs #{spec.name}"

        # Check category prefix matches
        category_prefix = name |> String.split(".") |> List.first()
        assert category_prefix in ["observe", "search", "memory", "act", "verify", "operate", "reason"],
               "Tool #{name} has invalid category prefix: #{category_prefix}"
      end
    end

    test "security levels are properly assigned" do
      all_tools = get_all_tools()

      # Read-only tools
      read_only_categories = [:observe, :search, :verify, :reason]
      # Mutating tools
      mutating_categories = [:memory, :act, :operate]

      for {name, spec} <- all_tools do
        category = spec.taxonomy_category

        if category in read_only_categories do
          assert spec.read_only? == true,
                 "Tool #{name} in category #{category} should be read-only"
          assert spec.auth_scope in ["mcp:read"],
                 "Tool #{name} should require mcp:read, got #{spec.auth_scope}"
        end

        if category in mutating_categories do
          # Memory tools can be read-only for retrieval
          if String.contains?(name, "retrieve") or String.contains?(name, "context") or String.contains?(name, "knowledge") do
            assert spec.read_only? == true
          else
            assert spec.read_only? == false,
                   "Tool #{name} in category #{category} should be mutating"
            assert spec.auth_scope in ["mcp:exec", "mcp:admin"],
                   "Tool #{name} should require mcp:exec or mcp:admin, got #{spec.auth_scope}"
          end
        end
      end
    end

    test "dangerous tools are properly marked" do
      dangerous_tool_patterns = [
        "act.execute",
        "act.delete",
        "operate.start",
        "operate.stop",
        "operate.restart"
      ]

      all_tools = get_all_tools()

      for pattern <- dangerous_tool_patterns do
        assert Map.has_key?(all_tools, pattern),
               "Expected dangerous tool #{pattern} not found"

        spec = all_tools[pattern]
        assert spec.dangerous? == true,
               "Tool #{pattern} should be marked as dangerous"
        assert spec.auth_scope == "mcp:admin",
               "Tool #{pattern} should require mcp:admin scope"
      end
    end

    test "tool timeouts are reasonable" do
      all_tools = get_all_tools()

      for {name, spec} <- all_tools do
        # Check timeout is within reasonable bounds
        assert spec.timeout_ms >= 5_000,
               "Tool #{name} timeout too low: #{spec.timeout_ms}ms"
        assert spec.timeout_ms <= 600_000,
               "Tool #{name} timeout too high: #{spec.timeout_ms}ms"

        # Performance tools can have longer timeouts
        if String.contains?(name, "performance") or String.contains?(name, "benchmark") do
          assert spec.timeout_ms >= 30_000,
                 "Performance tool #{name} should have longer timeout"
        end

        # Dangerous tools should have reasonable timeouts
        if spec.dangerous? do
          assert spec.timeout_ms <= 180_000,
                 "Dangerous tool #{name} should have limited timeout"
        end
      end
    end

    test "input schemas are valid JSON Schema" do
      all_tools = get_all_tools()

      for {name, spec} <- all_tools do
        schema = spec.input_schema

        # Check basic structure
        assert is_map(schema), "Tool #{name} should have map input_schema"
        assert schema["type"] == "object", "Tool #{name} should have object type schema"

        # Check properties exist if not empty schema
        if map_size(schema) > 1 do
          assert Map.has_key?(schema, "properties"),
                 "Tool #{name} should have properties in schema"
        end

        # Validate required fields if present
        if Map.has_key?(schema, "required") do
          required = schema["required"]
          assert is_list(required), "Tool #{name} required should be a list"

          properties = schema["properties"] || %{}
          for field <- required do
            assert Map.has_key?(properties, field),
                   "Tool #{name} required field #{field} not in properties"
          end
        end
      end
    end

    test "tool categories have balanced distribution" do
      all_tools = get_all_tools()

      # Count tools per category
      category_counts =
        all_tools
        |> Enum.group_by(fn {_name, spec} -> spec.taxonomy_category end)
        |> Enum.map(fn {category, tools} -> {category, length(tools)} end)
        |> Enum.into(%{})

      # Check expected distribution (based on implementation)
      expected_counts = %{
        observe: 5,
        search: 5,
        memory: 4,
        act: 4,
        verify: 4,
        operate: 3,
        reason: 4
      }

      for {category, expected} <- expected_counts do
        actual = Map.get(category_counts, category, 0)
        assert actual == expected,
               "Category #{category} should have #{expected} tools, got #{actual}"
      end

      # Total should be ~29 tools (excluding Foundation 17)
      total = Enum.sum(Map.values(category_counts))
      assert total == 29, "Total taxonomy tools should be 29, got #{total}"
    end

    test "mock implementations return valid responses" do
      # Test a few representative tools from each category
      test_cases = [
        {ObserveTools, :observe_metrics, %{"include_memory" => true}},
        {SearchTools, :search_files, %{"pattern" => "*.ex"}},
        {MemoryTools, :memory_retrieve, %{"pattern" => "test:*"}},
        {ActTools, :act_create, %{"resource_type" => "file", "path" => "/tmp/test"}},
        {VerifyTools, :verify_test, %{"scope" => "unit"}},
        {OperateTools, :operate_start, %{"service" => "test_service"}},
        {ReasonTools, :reason_analyze, %{"analysis_type" => "code_quality"}}
      ]

      for {module, function, params} <- test_cases do
        {:ok, result} = apply(module, function, [params])

        # Check result structure
        assert is_map(result), "#{module}.#{function} should return a map"
        assert Map.has_key?(result, "timestamp"), "Result should have timestamp"

        # Check timestamp format
        timestamp = result["timestamp"]
        assert String.match?(timestamp, ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z/),
               "Timestamp should be ISO8601 format"
      end
    end
  end

  defp get_all_tools do
    [
      ObserveTools.tool_specs(),
      SearchTools.tool_specs(),
      MemoryTools.tool_specs(),
      ActTools.tool_specs(),
      VerifyTools.tool_specs(),
      OperateTools.tool_specs(),
      ReasonTools.tool_specs()
    ]
    |> Enum.reduce(%{}, &Map.merge/2)
  end
end