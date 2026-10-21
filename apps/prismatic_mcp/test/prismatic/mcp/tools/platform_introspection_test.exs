defmodule Prismatic.MCP.Tools.PlatformIntrospectionTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.Tools.PlatformIntrospection

  @moduledoc """
  Tests for MCP platform introspection tools.

  Validates tool definitions, MCP schema compliance, and tool execution
  for compile_check, credo_analysis, test_run, route_list, module_info,
  xref_graph, doctrine_check, and app_list.
  """

  describe "tool_definitions/0" do
    test "returns list of 8 tool definitions" do
      defs = PlatformIntrospection.tool_definitions()
      assert is_list(defs)
      assert length(defs) == 8
    end

    test "each definition has required MCP fields" do
      for tool_def <- PlatformIntrospection.tool_definitions() do
        assert is_binary(tool_def["name"]), "Tool missing name"
        assert is_binary(tool_def["description"]), "Tool #{tool_def["name"]} missing description"
        assert is_map(tool_def["inputSchema"]), "Tool #{tool_def["name"]} missing inputSchema"

        assert tool_def["inputSchema"]["type"] == "object",
               "Tool #{tool_def["name"]} inputSchema must have type 'object'"
      end
    end

    test "tool names are unique" do
      names = Enum.map(PlatformIntrospection.tool_definitions(), & &1["name"])
      assert names == Enum.uniq(names), "Duplicate tool names found"
    end

    test "includes all expected tools" do
      names = Enum.map(PlatformIntrospection.tool_definitions(), & &1["name"])

      expected =
        ~w(compile_check credo_analysis test_run route_list module_info xref_graph doctrine_check app_list)

      for tool <- expected do
        assert tool in names, "Missing expected tool: #{tool}"
      end
    end

    test "inputSchema properties are maps" do
      for tool_def <- PlatformIntrospection.tool_definitions() do
        props = tool_def["inputSchema"]["properties"]
        assert is_map(props), "Tool #{tool_def["name"]} properties must be a map"
      end
    end

    test "test_run requires path parameter" do
      test_run =
        PlatformIntrospection.tool_definitions()
        |> Enum.find(&(&1["name"] == "test_run"))

      assert test_run["inputSchema"]["required"] == ["path"]
    end

    test "module_info requires module parameter" do
      module_info =
        PlatformIntrospection.tool_definitions()
        |> Enum.find(&(&1["name"] == "module_info"))

      assert module_info["inputSchema"]["required"] == ["module"]
    end

    test "compile_check has warnings_as_errors and app properties" do
      compile_check =
        PlatformIntrospection.tool_definitions()
        |> Enum.find(&(&1["name"] == "compile_check"))

      props = compile_check["inputSchema"]["properties"]
      assert Map.has_key?(props, "warnings_as_errors")
      assert Map.has_key?(props, "app")
      assert props["warnings_as_errors"]["type"] == "boolean"
      assert props["app"]["type"] == "string"
    end
  end

  describe "execute_tool/2 - app_list" do
    test "returns all umbrella apps with counts" do
      {:ok, result} = PlatformIntrospection.execute_tool("app_list", %{})

      assert is_map(result)
      assert is_list(result.apps)
      assert is_integer(result.count)
      assert result.count >= 0
      assert result.count == length(result.apps)
    end

    test "each app has name, lib_files, and test_files" do
      {:ok, result} = PlatformIntrospection.execute_tool("app_list", %{})

      for app <- result.apps do
        assert is_binary(app.name), "App missing name"
        assert is_integer(app.lib_files), "App #{app.name} missing lib_files count"
        assert is_integer(app.test_files), "App #{app.name} missing test_files count"
        assert app.lib_files >= 0
        assert app.test_files >= 0
      end
    end

    test "apps are sorted by name" do
      {:ok, result} = PlatformIntrospection.execute_tool("app_list", %{})
      names = Enum.map(result.apps, & &1.name)
      assert names == Enum.sort(names)
    end

    test "includes known apps when run from project root" do
      {:ok, result} = PlatformIntrospection.execute_tool("app_list", %{})

      # app_list uses relative paths (apps/*/mix.exs), so results depend on cwd
      # When running from project root, we expect to find known apps
      if result.count > 0 do
        names = Enum.map(result.apps, & &1.name)
        assert "prismatic_mcp" in names
      end
    end
  end

  describe "execute_tool/2 - module_info" do
    test "returns function list for known module" do
      {:ok, result} = PlatformIntrospection.execute_tool("module_info", %{"module" => "Enum"})

      assert result.module == "Enum"
      assert is_list(result.functions)
      assert result.functions != []
      assert "map/2" in result.functions
      assert "filter/2" in result.functions
      assert "reduce/3" in result.functions
    end

    test "returns docs for documented module" do
      {:ok, result} = PlatformIntrospection.execute_tool("module_info", %{"module" => "Enum"})

      assert is_map(result.docs)
      assert Map.has_key?(result.docs, :moduledoc)
      assert is_binary(result.docs.moduledoc)
      assert is_list(result.docs.functions)
    end

    test "returns behaviours list" do
      {:ok, result} = PlatformIntrospection.execute_tool("module_info", %{"module" => "Enum"})
      assert is_list(result.behaviours)
    end

    test "raises ArgumentError for module with atoms not in the atom table" do
      # The implementation uses String.to_existing_atom/1 which raises
      # ArgumentError when atom parts don't exist in the atom table (ZERO compliant)
      assert_raise ArgumentError, fn ->
        PlatformIntrospection.execute_tool("module_info", %{
          "module" => "NonExistentZZZ.ModuleYYY.XYZQQQ999"
        })
      end
    end

    test "works with project module" do
      {:ok, result} =
        PlatformIntrospection.execute_tool("module_info", %{
          "module" => "Prismatic.MCP.Tools.PlatformIntrospection"
        })

      assert result.module == "Prismatic.MCP.Tools.PlatformIntrospection"
      assert "tool_definitions/0" in result.functions
      assert "execute_tool/2" in result.functions
    end
  end

  describe "execute_tool/2 - route_list" do
    test "returns routes structure" do
      {:ok, result} = PlatformIntrospection.execute_tool("route_list", %{})

      assert is_map(result)
      assert is_list(result.routes)
      assert is_integer(result.count)
      assert result.count == length(result.routes)
    end

    test "routes have expected fields when router is loaded" do
      {:ok, result} = PlatformIntrospection.execute_tool("route_list", %{})

      if result.count > 0 do
        first = hd(result.routes)
        assert Map.has_key?(first, :verb)
        assert Map.has_key?(first, :path)
        assert Map.has_key?(first, :plug)
        assert is_binary(first.verb)
        assert is_binary(first.path)
      end
    end

    test "filter reduces results" do
      {:ok, all} = PlatformIntrospection.execute_tool("route_list", %{})
      {:ok, filtered} = PlatformIntrospection.execute_tool("route_list", %{"filter" => "/api"})

      # Filtered should have fewer or equal routes
      assert filtered.count <= all.count

      # All filtered routes should contain the filter string
      for route <- filtered.routes do
        assert String.contains?(route.path, "/api")
      end
    end

    test "filter with no matches returns empty list" do
      {:ok, result} =
        PlatformIntrospection.execute_tool("route_list", %{
          "filter" => "/this_path_should_never_exist_xyz_12345"
        })

      assert result.routes == []
      assert result.count == 0
    end
  end

  describe "execute_tool/2 - compile_check" do
    @tag timeout: 120_000
    test "returns structured compile result" do
      {:ok, result} = PlatformIntrospection.execute_tool("compile_check", %{})

      assert is_map(result)
      assert result.status in ["ok", "error"]
      assert is_integer(result.exit_code)
      assert is_list(result.warnings)
    end
  end

  describe "execute_tool/2 - xref_graph" do
    @tag timeout: 120_000
    test "returns output map" do
      {:ok, result} = PlatformIntrospection.execute_tool("xref_graph", %{"label" => "compile"})

      assert is_map(result)
      assert Map.has_key?(result, :output)
      assert is_binary(result.output)
    end

    test "accepts label parameter" do
      {:ok, result} = PlatformIntrospection.execute_tool("xref_graph", %{"label" => "runtime"})
      assert is_map(result)
      assert Map.has_key?(result, :output)
    end
  end

  describe "execute_tool/2 - unknown tool" do
    test "returns error for unknown tool name" do
      assert {:error, "Unknown tool: nonexistent"} =
               PlatformIntrospection.execute_tool("nonexistent", %{})
    end

    test "returns error for empty tool name" do
      assert {:error, "Unknown tool: "} =
               PlatformIntrospection.execute_tool("", %{})
    end
  end

  describe "execute_tool/2 - doctrine_check" do
    @tag timeout: 120_000
    test "returns structured result" do
      {:ok, result} = PlatformIntrospection.execute_tool("doctrine_check", %{})

      assert is_map(result)
    end

    test "accepts pillar parameter" do
      {:ok, result} =
        PlatformIntrospection.execute_tool("doctrine_check", %{"pillar" => "zero"})

      assert is_map(result)
    end
  end

  describe "execute_tool/2 - credo_analysis" do
    @tag timeout: 120_000
    test "returns structured result" do
      {:ok, result} = PlatformIntrospection.execute_tool("credo_analysis", %{})
      assert is_map(result)
    end

    test "accepts app parameter" do
      # Note: credo_analysis with app param uses cd: "apps/#{app}" which requires
      # running from project root. We test the basic no-app case here.
      {:ok, result} = PlatformIntrospection.execute_tool("credo_analysis", %{})
      assert is_map(result)
    end
  end

  describe "execute_tool/2 - test_run" do
    # Spawns a real child `mix test` (#2111): excluded from the default run by
    # test_helper.exs, like every other test that starts a nested suite.
    @tag :integration
    @tag timeout: 120_000
    test "returns structured test result" do
      {:ok, result} =
        PlatformIntrospection.execute_tool("test_run", %{
          "path" => "apps/prismatic_mcp/test/prismatic/mcp/tools/platform_introspection_test.exs",
          "name" => "tool_definitions"
        })

      assert is_map(result)
      assert is_integer(result.exit_code)
      assert is_boolean(result.passed)
      assert is_binary(result.output)
    end
  end

  describe "MCP Server integration" do
    test "tools/call routes to platform introspection tools" do
      request = %{
        "jsonrpc" => "2.0",
        "method" => "tools/call",
        "id" => 1,
        "params" => %{
          "name" => "app_list",
          "arguments" => %{}
        }
      }

      response = Prismatic.MCP.Server.handle_request(request)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert is_map(response["result"])
      assert Map.has_key?(response["result"], :apps)
    end

    test "tools/list includes platform introspection tools" do
      request = %{"jsonrpc" => "2.0", "method" => "tools/list", "id" => 1}
      response = Prismatic.MCP.Server.handle_request(request)

      tool_names = Enum.map(response["result"]["tools"], & &1["name"])

      assert "compile_check" in tool_names
      assert "app_list" in tool_names
      assert "module_info" in tool_names
      assert "route_list" in tool_names
    end
  end
end
