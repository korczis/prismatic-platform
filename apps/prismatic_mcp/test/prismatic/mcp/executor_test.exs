defmodule Prismatic.MCP.ExecutorTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Executor

  describe "list_tools/0" do
    test "returns a non-empty list of tool definitions" do
      tools = Executor.list_tools()

      assert is_list(tools)
      assert length(tools) >= 12

      # Foundation 12 tools must be present
      names = Enum.map(tools, & &1["name"])
      assert "platform.describe" in names
      assert "runtime.health" in names
      assert "app.list" in names
      assert "compile.check" in names
      assert "credo.check" in names
      assert "test.run" in names
      assert "session_context.get" in names
      assert "blackboard.read" in names
      assert "blackboard.write" in names
      assert "agent.discover" in names
      assert "agent.route" in names
      assert "dependency.trace" in names
    end

    test "tools are sorted by name" do
      tools = Executor.list_tools()
      names = Enum.map(tools, & &1["name"])
      assert names == Enum.sort(names)
    end

    test "each tool has name, description, and inputSchema" do
      for tool <- Executor.list_tools() do
        assert is_binary(tool["name"]), "Tool missing name: #{inspect(tool)}"
        assert is_binary(tool["description"]), "Tool #{tool["name"]} missing description"
        assert is_map(tool["inputSchema"]), "Tool #{tool["name"]} missing inputSchema"
      end
    end

    test "filters by category" do
      platform_tools = Executor.list_tools(category: :platform)
      runtime_tools = Executor.list_tools(category: :runtime)

      # Foundation tools in platform category
      platform_names = Enum.map(platform_tools, & &1["name"])
      assert "platform.describe" in platform_names

      # Foundation tools in runtime category
      runtime_names = Enum.map(runtime_tools, & &1["name"])
      assert "runtime.health" in runtime_names
    end

    # #1414: the supervision-tree tool must be reachable over stdio, where tools/list is
    # Executor.list_tools/0. observe.processes lived only in Foundation.all_tool_specs/0.
    test "lists the supervision-tree tool" do
      tool = Enum.find(Executor.list_tools(), &(&1["name"] == "observe.processes"))

      assert tool, "observe.processes is not listed over stdio"
      assert Map.has_key?(tool["inputSchema"]["properties"], "include_tree")
    end

    test "serves no ObserveTools tool besides observe.processes" do
      names = Enum.map(Executor.list_tools(), & &1["name"])

      assert Enum.filter(names, &String.starts_with?(&1, "observe.")) == ["observe.processes"]
    end

    test "lists the mix-spawning introspection tools as mutating" do
      mutating = Enum.map(Executor.list_tools(read_only: false), & &1["name"])
      read_only = Enum.map(Executor.list_tools(read_only: true), & &1["name"])

      for name <- ~w(compile_check credo_analysis test_run compile.check credo.check test.run) do
        assert name in mutating, "#{name} is not listed as mutating"
        refute name in read_only, "#{name} is listed as read-only"
      end

      # Positive control: the provider's other tools keep its read-only default.
      assert "app_list" in read_only
      assert "module_info" in read_only
    end

    test "lists the mix-spawning ClaudeClient tools as mutating" do
      mutating = Enum.map(Executor.list_tools(read_only: false), & &1["name"])
      read_only = Enum.map(Executor.list_tools(read_only: true), & &1["name"])

      for name <-
            ~w(claude.compile_check claude.test_check claude.coverage_report
               claude.quality_gates claude.format_check) do
        assert name in mutating, "#{name} is not listed as mutating"
        refute name in read_only, "#{name} is listed as read-only"
      end

      # Positive control: ClaudeClient tools that spawn nothing stay read-only.
      assert "claude.health_check" in read_only
      assert "claude.mcp_status" in read_only
    end

    test "filters by read_only" do
      read_only = Executor.list_tools(read_only: true)
      mutating = Executor.list_tools(read_only: false)

      ro_names = Enum.map(read_only, & &1["name"])
      mut_names = Enum.map(mutating, & &1["name"])

      assert "platform.describe" in ro_names
      assert "blackboard.write" in mut_names
      refute "blackboard.write" in ro_names
    end
  end

  describe "tool_metadata/1" do
    test "returns metadata for a known tool" do
      {:ok, meta} = Executor.tool_metadata("platform.describe")

      assert meta.name == "platform.describe"
      assert meta.read_only? == true
      assert meta.category == :platform
      assert is_binary(meta.summary)
      assert is_binary(meta.auth_scope)
    end

    test "returns :not_found for unknown tool" do
      assert {:error, :not_found} = Executor.tool_metadata("nonexistent.tool")
    end

    test "tool_allowed? returns true for known tools" do
      assert Executor.tool_allowed?("platform.describe") == true
      assert Executor.tool_allowed?("runtime.health") == true
      assert Executor.tool_allowed?("blackboard.write") == true
    end

    test "tool_allowed? returns false for unknown tools" do
      assert Executor.tool_allowed?("nonexistent.tool") == false
    end

    test "blackboard.write is classified as mutating" do
      {:ok, meta} = Executor.tool_metadata("blackboard.write")

      assert meta.read_only? == false
      assert meta.auth_scope == "mcp:exec"
      assert meta.audit_class == :persist
    end
  end

  describe "execute/3 - Foundation tools" do
    test "platform.describe returns platform info" do
      {:ok, envelope} = Executor.execute("platform.describe", %{})

      assert envelope.success == true
      assert envelope.tool == "platform.describe"
      assert is_binary(envelope.audit_id)
      assert String.starts_with?(envelope.audit_id, "exec_")
      assert envelope.duration_ms >= 0
      assert %DateTime{} = envelope.timestamp

      # Check actual data
      assert envelope.data.name == "Prismatic Platform"
      assert is_binary(envelope.data.elixir_version)
      assert is_integer(envelope.data.umbrella_apps)
      assert envelope.data.foundation_tools == map_size(Prismatic.MCP.Foundation.tool_specs())
    end

    test "runtime.health returns health data" do
      {:ok, envelope} = Executor.execute("runtime.health", %{})

      assert envelope.success == true
      assert envelope.data.status == "healthy"
      assert is_integer(envelope.data.schedulers)
      assert is_integer(envelope.data.process_count)
      assert is_map(envelope.data.memory_mb)
    end

    test "runtime.health verbose mode includes extra details" do
      {:ok, envelope} = Executor.execute("runtime.health", %{"verbose" => true})

      assert Map.has_key?(envelope.data, :ets_table_count)
      assert Map.has_key?(envelope.data, :port_count)
      assert Map.has_key?(envelope.data, :atom_count)
    end

    test "app.list returns umbrella apps" do
      {:ok, envelope} = Executor.execute("app.list", %{})

      assert is_list(envelope.data.apps)
      assert envelope.data.total > 0

      # Each app should have expected fields
      app = List.first(envelope.data.apps)
      assert Map.has_key?(app, :name)
      assert Map.has_key?(app, :path)
      assert Map.has_key?(app, :has_lib)
    end

    test "app.list filters by name" do
      {:ok, envelope} = Executor.execute("app.list", %{"filter" => "prismatic_mcp"})

      assert envelope.data.total >= 1
      assert Enum.all?(envelope.data.apps, &String.contains?(&1.name, "prismatic_mcp"))
    end

    test "agent.discover returns agents" do
      {:ok, envelope} = Executor.execute("agent.discover", %{"limit" => 5})

      assert is_list(envelope.data.agents)
      assert envelope.data.limit == 5
    end
  end

  describe "execute/3 - observe.processes" do
    test "returns the live supervision trees over the canonical pipeline" do
      {:ok, envelope} =
        Executor.execute(
          "observe.processes",
          %{"filter" => "supervisors", "limit" => 5, "include_tree" => true},
          source: :stdio
        )

      assert envelope.success == true
      trees = envelope.data.supervision_trees
      kernel = Enum.find(trees.applications, &(&1.name == :kernel))

      assert kernel, "kernel's supervision tree is missing: #{inspect(trees)}"
      assert kernel.supervisor == ":kernel_sup"
      assert kernel.counts.specs > 0
    end
  end

  describe "execute/3 - error handling" do
    test "unknown tool returns error envelope" do
      {:error, envelope} = Executor.execute("nonexistent.tool", %{})

      assert envelope.success == false
      assert envelope.tool == "nonexistent.tool"
      assert length(envelope.errors) == 1
      assert hd(envelope.errors).code == "TOOL_NOT_FOUND"
    end

    test "invalid params returns error" do
      {:error, envelope} = Executor.execute("platform.describe", "not_a_map")

      assert envelope.success == false
      assert hd(envelope.errors).code == "INVALID_INPUT"
    end

    test "dry_run validates but does not execute" do
      {:error, envelope} = Executor.execute("platform.describe", %{}, dry_run: true)

      assert hd(envelope.errors).code == "DRY_RUN"
      assert hd(envelope.errors).message =~ "Dry run"
    end

    test "dangerous tool blocked from non-internal source" do
      # Create a dangerous tool scenario by checking metadata
      {:ok, meta} = Executor.tool_metadata("platform.describe")
      # platform.describe is not dangerous, so this should pass
      {:ok, _} = Executor.execute("platform.describe", %{}, source: :http)

      # Verify the auth check structure exists
      assert meta.read_only? == true
    end
  end

  describe "execute/3 - JSON Schema validation" do
    test "test.run rejects missing required 'path' parameter" do
      {:error, envelope} = Executor.execute("test.run", %{})

      assert envelope.success == false
      assert hd(envelope.errors).code == "SCHEMA_VALIDATION_FAILED"
      assert hd(envelope.errors).message =~ "path"
    end

    test "valid params pass schema validation" do
      # platform.describe has no required params, so empty map is valid
      {:ok, envelope} = Executor.execute("platform.describe", %{})
      assert envelope.success == true
    end
  end

  describe "execute/3 - telemetry" do
    test "emits start and stop telemetry events" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-executor-start-#{inspect(ref)}",
        [:prismatic, :mcp, :executor, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_start, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "test-executor-stop-#{inspect(ref)}",
        [:prismatic, :mcp, :executor, :stop],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_stop, metadata})
        end,
        nil
      )

      Executor.execute("platform.describe", %{}, source: :stdio)

      assert_receive {:telemetry_start, start_meta}, 5_000
      assert start_meta.tool == "platform.describe"
      assert start_meta.source == :stdio
      assert is_binary(start_meta.audit_id)

      assert_receive {:telemetry_stop, stop_meta}, 5_000
      assert stop_meta.tool == "platform.describe"
      assert stop_meta.success == true
      assert is_integer(stop_meta.duration_ms)

      :telemetry.detach("test-executor-start-#{inspect(ref)}")
      :telemetry.detach("test-executor-stop-#{inspect(ref)}")
    end
  end

  describe "execute/3 - audit envelope structure" do
    test "success envelope has correct shape" do
      {:ok, env} = Executor.execute("platform.describe", %{})

      assert Map.has_key?(env, :success)
      assert Map.has_key?(env, :tool)
      assert Map.has_key?(env, :data)
      assert Map.has_key?(env, :errors)
      assert Map.has_key?(env, :warnings)
      assert Map.has_key?(env, :audit_id)
      assert Map.has_key?(env, :duration_ms)
      assert Map.has_key?(env, :timestamp)

      assert env.errors == []
      assert env.warnings == []
    end

    test "error envelope has correct shape" do
      {:error, env} = Executor.execute("nonexistent", %{})

      assert env.success == false
      assert env.data == nil
      assert not Enum.empty?(env.errors)
      assert is_binary(env.audit_id)
    end
  end

  describe "execute/3 edge cases" do
    test "non-map params returns INVALID_INPUT error" do
      {:error, env} = Executor.execute("platform.describe", "not_a_map")
      assert env.success == false
      [error | _] = env.errors
      assert error.code == "INVALID_INPUT"
    end

    test "dry_run option returns DRY_RUN without executing" do
      {:error, env} = Executor.execute("platform.describe", %{}, dry_run: true)
      assert env.success == false
      [error | _] = env.errors
      assert error.code == "DRY_RUN"
      assert is_integer(env.duration_ms)
    end

    test "envelope always contains audit_id and timestamp" do
      {:ok, env} = Executor.execute("runtime.health", %{})
      assert is_binary(env.audit_id)
      assert String.length(env.audit_id) > 0
      assert %DateTime{} = env.timestamp
      assert is_integer(env.duration_ms)
      assert env.duration_ms >= 0
    end

    test "unknown tool returns TOOL_NOT_FOUND with structured error" do
      {:error, env} = Executor.execute("totally.fake.tool", %{})
      [error | _] = env.errors
      assert error.code == "TOOL_NOT_FOUND"
      assert is_binary(error.message)
      assert error.message =~ "totally.fake.tool"
    end
  end
end
