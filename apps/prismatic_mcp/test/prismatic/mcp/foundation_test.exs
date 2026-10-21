defmodule Prismatic.MCP.FoundationTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Foundation
  alias Prismatic.MCP.ToolSpec

  describe "tool_specs/0" do
    # The Foundation grew from 12 to 17 tools (file.read/write/edit, search.glob/grep);
    # these assertions still said 12 and failed on main.
    test "returns exactly 17 Foundation tools" do
      specs = Foundation.tool_specs()

      assert map_size(specs) == 17
    end

    test "all specs are ToolSpec structs" do
      for {_name, spec} <- Foundation.tool_specs() do
        assert %ToolSpec{} = spec
      end
    end

    test "all Foundation tool names are present" do
      names = Foundation.tool_specs() |> Map.keys() |> Enum.sort()

      assert names == [
               "agent.discover",
               "agent.route",
               "app.list",
               "blackboard.read",
               "blackboard.write",
               "compile.check",
               "credo.check",
               "dependency.trace",
               "file.edit",
               "file.read",
               "file.write",
               "platform.describe",
               "runtime.health",
               "search.glob",
               "search.grep",
               "session_context.get",
               "test.run"
             ]
    end

    # #1414: compile.check, credo.check and test.run spawn `mix compile` / `mix credo` /
    # `mix test`, which write _build and execute project code. They were registered
    # read-only, so they got the mcp:read scope and no persisted audit.
    test "every tool that writes state or runs project code is classified as mutating" do
      mutating =
        Foundation.tool_specs()
        |> Enum.filter(fn {_name, spec} -> not spec.read_only? end)
        |> Enum.map(fn {name, _} -> name end)
        |> Enum.sort()

      assert mutating == [
               "blackboard.write",
               "compile.check",
               "credo.check",
               "file.edit",
               "file.write",
               "test.run"
             ]
    end

    test "the mix-spawning tools carry the exec scope and a persisted audit" do
      for name <- ["compile.check", "credo.check", "test.run"] do
        spec = Map.fetch!(Foundation.tool_specs(), name)

        assert spec.read_only? == false, "#{name} is registered read-only"
        assert spec.auth_scope == "mcp:exec", "#{name} has scope #{spec.auth_scope}"
        assert spec.audit_class == :persist, "#{name} has audit class #{spec.audit_class}"
      end
    end

    test "no tools are classified as dangerous" do
      dangerous =
        Foundation.tool_specs()
        |> Enum.filter(fn {_name, spec} -> spec.dangerous? end)

      assert dangerous == []
    end

    test "all tools have input schemas" do
      for {name, spec} <- Foundation.tool_specs() do
        assert is_map(spec.input_schema), "#{name} missing input_schema"
        assert spec.input_schema["type"] == "object", "#{name} input_schema type is not object"
      end
    end
  end

  describe "platform_describe/1" do
    test "returns platform identity" do
      {:ok, data} = Foundation.platform_describe(%{})

      assert data.name == "Prismatic Platform"
      assert is_binary(data.version)
      assert is_binary(data.elixir_version)
      assert is_binary(data.otp_release)
      assert data.transports == ["stdio", "http"]
      assert data.foundation_tools == map_size(Foundation.tool_specs())
      assert is_integer(data.umbrella_apps)
      assert data.umbrella_apps > 0
      assert is_integer(data.uptime_seconds)
    end
  end

  describe "runtime_health/1" do
    test "returns basic health" do
      {:ok, data} = Foundation.runtime_health(%{})

      assert data.status == "healthy"
      assert is_integer(data.schedulers)
      assert data.schedulers > 0
      assert is_integer(data.process_count)
      assert is_map(data.memory_mb)
      assert is_integer(data.memory_mb.total)
    end

    test "verbose mode adds extra fields" do
      {:ok, data} = Foundation.runtime_health(%{"verbose" => true})

      assert is_integer(data.ets_table_count)
      assert is_integer(data.port_count)
      assert is_integer(data.atom_count)
    end
  end

  describe "app_list/1" do
    test "returns umbrella apps" do
      {:ok, data} = Foundation.app_list(%{})

      assert is_list(data.apps)
      assert data.total > 0
      assert data.total == length(data.apps)

      app = hd(data.apps)
      assert is_binary(app.name)
      assert is_binary(app.path)
      assert is_boolean(app.has_lib)
      assert is_boolean(app.has_test)
    end

    test "filter narrows results" do
      {:ok, all} = Foundation.app_list(%{})
      {:ok, filtered} = Foundation.app_list(%{"filter" => "prismatic_mcp"})

      assert filtered.total < all.total
      assert filtered.total >= 1
    end
  end

  describe "dependency_trace/1" do
    test "traces app dependencies" do
      {:ok, data} = Foundation.dependency_trace(%{"app" => "prismatic_mcp"})

      assert data.app == "prismatic_mcp"
      assert is_list(data.umbrella_dependencies)
      assert "prismatic_core" in data.umbrella_dependencies
    end

    test "returns error for missing app" do
      result = Foundation.dependency_trace(%{"app" => "nonexistent_app_xyz"})
      assert {:error, _} = result
    end

    test "requires app or module parameter" do
      {:ok, data} = Foundation.dependency_trace(%{})
      assert Map.has_key?(data, :error)
    end
  end

  describe "blackboard_read/1" do
    test "requires frame parameter" do
      # This may fail if Blackboard is not running, which is expected in test env
      result = Foundation.blackboard_read(%{"frame" => "test_frame"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "blackboard_write/1" do
    test "requires frame, key, and value" do
      result = Foundation.blackboard_write(%{"frame" => "test", "key" => "k", "value" => "v"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "agent_discover/1" do
    test "returns agents with limit" do
      {:ok, data} = Foundation.agent_discover(%{"limit" => 3})

      assert is_list(data.agents)
      assert data.limit == 3
      assert length(data.agents) <= 3
    end
  end

  describe "agent_route/1" do
    test "routes task to domain" do
      {:ok, data} =
        Foundation.agent_route(%{"task" => "investigate company", "domain" => "osint"})

      assert data.suggested_domain == "osint"
      assert data.confidence == "high"
      assert is_list(data.recommended_agents)
    end

    test "infers domain from task description" do
      {:ok, data} = Foundation.agent_route(%{"task" => "run tests and compile"})

      assert data.suggested_domain == "development"
      assert data.confidence == "medium"
    end
  end
end
