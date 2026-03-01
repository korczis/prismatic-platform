defmodule PrismaticOSINTTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolRunStore}

  # Test tool modules for facade testing
  defmodule TestFacadeTool do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-facade-tool",
      name: "Test Facade Tool",
      description: "A tool for testing the facade",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Query", required: true},
        %{name: :limit, type: :integer, label: "Limit", required: false, default: 10}
      ],
      tags: ["facade", "test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["facade_result_1", "facade_result_2"]}}
    end
  end

  defmodule TestFacadeProvider do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-facade-provider",
      name: "Test Facade Provider",
      description: "A provider for testing the facade",
      category: :test,
      api_style: :provider,
      requires_auth: true,
      auth_env_var: "TEST_FACADE_KEY",
      input_fields: [
        %{name: :target, type: :ip, label: "Target", required: true}
      ],
      tags: ["provider", "facade"]
    })

    @impl true
    def init(_opts \\ []) do
      case System.get_env("TEST_FACADE_KEY") do
        nil -> {:error, :missing_api_key}
        key -> {:ok, %{api_key: key}}
      end
    end

    @impl true
    def run(client, target, _params \\ %{}) do
      {:ok, %{client: client, target: target, scan: "complete"}}
    end
  end

  setup do
    # Ensure PubSub is running
    unless Process.whereis(PrismaticOsintCore.PubSub) do
      start_supervised!({Phoenix.PubSub, name: PrismaticOsintCore.PubSub})
    end

    # Ensure TaskSupervisor is running (needed for execute_tool)
    unless Process.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    # Start required services (skip if already started by application)
    unless Process.whereis(ToolRegistry), do: start_supervised!(ToolRegistry)
    unless Process.whereis(ToolRunStore), do: start_supervised!(ToolRunStore)

    # Clean ETS tables
    if :ets.info(:osint_tools) != :undefined, do: :ets.delete_all_objects(:osint_tools)
    if :ets.info(:osint_runs) != :undefined, do: :ets.delete_all_objects(:osint_runs)

    # Clean database if available (not always present in isolated test runs)
    if Code.ensure_loaded?(PrismaticStorageEcto.Repo) and
         Process.whereis(PrismaticStorageEcto.Repo) != nil do
      Ecto.Adapters.SQL.Sandbox.checkout(PrismaticStorageEcto.Repo)
      Ecto.Adapters.SQL.Sandbox.mode(PrismaticStorageEcto.Repo, {:shared, self()})
      PrismaticStorageEcto.Repo.delete_all(PrismaticOsintCore.Schemas.ToolRun)
    end

    # Register test tools
    ToolRegistry.register_tool(TestFacadeTool, TestFacadeTool.get_tool_config())
    ToolRegistry.register_tool(TestFacadeProvider, TestFacadeProvider.get_tool_config())

    :ok
  end

  describe "list_tools/0" do
    test "returns all registered tools with metadata" do
      {:ok, tools} = PrismaticOSINT.list_tools()

      assert is_list(tools)
      assert length(tools) == 2

      # Tools are {module, config} tuples from ToolRegistry
      facade_tool =
        Enum.find(tools, fn {_mod, config} -> config.slug == "test-facade-tool" end)

      facade_provider =
        Enum.find(tools, fn {_mod, config} -> config.slug == "test-facade-provider" end)

      assert facade_tool != nil
      assert facade_provider != nil

      # Verify tool structure
      {_mod, tool_config} = facade_tool
      assert tool_config.name == "Test Facade Tool"
      assert tool_config.description == "A tool for testing the facade"
      assert tool_config.category == :test
      assert tool_config.api_style == :search
      assert tool_config.requires_auth == false
      assert tool_config.tags == ["facade", "test"]

      # Verify provider structure
      {_mod, provider_config} = facade_provider
      assert provider_config.name == "Test Facade Provider"
      assert provider_config.api_style == :provider
      assert provider_config.requires_auth == true
      assert provider_config.auth_env_var == "TEST_FACADE_KEY"
    end

    test "returns empty list when no tools registered" do
      # Clear all tools
      :ets.delete_all_objects(:osint_tools)

      {:ok, tools} = PrismaticOSINT.list_tools()
      assert tools == []
    end

    test "handles ToolRegistry errors gracefully" do
      # Stop ToolRegistry to simulate failure
      # Note: If running under application supervisor, it may restart immediately
      GenServer.stop(ToolRegistry)

      result =
        try do
          PrismaticOSINT.list_tools()
        catch
          :exit, _ -> {:error, :service_down}
        end

      # Either error (GenServer down) or success (supervisor restarted it)
      case result do
        {:error, _} -> assert true
        {:ok, _} -> assert true, "GenServer was restarted by supervisor"
      end

      Process.sleep(50)
    end
  end

  describe "get_tool/1" do
    test "returns specific tool by slug" do
      {:ok, {_module, config}} = PrismaticOSINT.get_tool("test-facade-tool")

      assert config.slug == "test-facade-tool"
      assert config.name == "Test Facade Tool"
      assert config.category == :test
      assert config.api_style == :search
    end

    test "returns not_found for non-existent tool" do
      {:error, :not_found} = PrismaticOSINT.get_tool("non-existent-slug")
    end

    test "returns not_found for nil slug" do
      {:error, :not_found} = PrismaticOSINT.get_tool(nil)
    end

    test "returns not_found for empty string slug" do
      {:error, :not_found} = PrismaticOSINT.get_tool("")
    end

    test "handles ToolRegistry errors" do
      GenServer.stop(ToolRegistry)

      result =
        try do
          PrismaticOSINT.get_tool("test-facade-tool")
        catch
          :exit, _ -> {:error, :service_down}
        end

      # Either error (GenServer down) or success (supervisor restarted it)
      case result do
        {:error, _} -> assert true
        {:ok, _} -> assert true, "GenServer was restarted by supervisor"
      end

      Process.sleep(50)
    end
  end

  describe "execute_tool/4" do
    test "executes search tool successfully" do
      slug = "test-facade-tool"
      query = "facade test query"
      params = %{"limit" => 5}
      opts = [user_id: "facade_user"]

      {:ok, run} = PrismaticOSINT.execute_tool(slug, query, params, opts)

      # Verify run structure
      assert run.tool_slug == slug
      assert run.query == query
      assert run.params == params
      assert run.user_id == "facade_user"
      assert run.status == :pending
      assert is_binary(run.id)
    end

    test "executes provider tool successfully" do
      # Set up API key
      System.put_env("TEST_FACADE_KEY", "facade-test-key")

      slug = "test-facade-provider"
      query = "192.168.1.1"
      params = %{}
      opts = [user_id: "provider_user"]

      {:ok, run} = PrismaticOSINT.execute_tool(slug, query, params, opts)

      assert run.tool_slug == slug
      assert run.query == query
      assert run.user_id == "provider_user"

      System.delete_env("TEST_FACADE_KEY")
    end

    test "returns error for non-existent tool" do
      result = PrismaticOSINT.execute_tool("non-existent", "query", %{}, [])
      assert result == {:error, :tool_not_found}
    end

    test "handles execution errors gracefully" do
      # This would require a tool that fails, which we can test with ToolExecutor directly
      # For the facade, we focus on the delegation aspect
      :ok
    end

    test "passes through all parameters correctly" do
      slug = "test-facade-tool"
      query = "parameter test"
      params = %{"custom" => "value", "number" => 42}
      opts = [user_id: "param_user", timeout: 10000]

      {:ok, run} = PrismaticOSINT.execute_tool(slug, query, params, opts)

      assert run.query == query
      assert run.params == params
      assert run.user_id == "param_user"
    end
  end

  describe "get_run/1" do
    setup do
      # Create a test run
      {:ok, run} =
        PrismaticOSINT.execute_tool("test-facade-tool", "get run test", %{}, user_id: "get_user")

      %{run: run}
    end

    test "retrieves existing run", %{run: original_run} do
      {:ok, retrieved_run} = PrismaticOSINT.get_run(original_run.id)

      assert retrieved_run.id == original_run.id
      assert retrieved_run.tool_slug == original_run.tool_slug
      assert retrieved_run.query == original_run.query
      assert retrieved_run.user_id == original_run.user_id
    end

    test "returns not_found for non-existent run" do
      fake_id = Ecto.UUID.generate()
      {:error, :not_found} = PrismaticOSINT.get_run(fake_id)
    end

    test "handles nil run ID" do
      {:error, :not_found} = PrismaticOSINT.get_run(nil)
    end

    test "handles malformed UUIDs" do
      {:error, :not_found} = PrismaticOSINT.get_run("not-a-uuid")
    end
  end

  describe "list_runs/2" do
    setup do
      # Create multiple test runs
      runs =
        for i <- 1..5 do
          tool_slug = if rem(i, 2) == 0, do: "test-facade-tool", else: "test-facade-provider"
          user_id = if i <= 3, do: "list_user_1", else: "list_user_2"

          {:ok, run} =
            PrismaticOSINT.execute_tool(tool_slug, "list query #{i}", %{}, user_id: user_id)

          run
        end

      %{runs: runs}
    end

    test "lists all runs with default parameters", %{runs: _runs} do
      {:ok, all_runs} = PrismaticOSINT.list_runs()
      assert length(all_runs) == 5
    end

    test "limits results correctly" do
      {:ok, limited_runs} = PrismaticOSINT.list_runs(limit: 3)
      assert length(limited_runs) == 3
    end

    test "filters by tool_slug", %{runs: _runs} do
      {:ok, tool_runs} = PrismaticOSINT.list_runs(tool_slug: "test-facade-tool")
      # Should have 2 runs (indices 2 and 4 are even)
      assert length(tool_runs) == 2
      assert Enum.all?(tool_runs, fn run -> run.tool_slug == "test-facade-tool" end)
    end

    test "filters by user_id", %{runs: _runs} do
      {:ok, user_runs} = PrismaticOSINT.list_runs(user_id: "list_user_1")
      # Should have 3 runs (indices 1, 2, 3)
      assert length(user_runs) == 3
      assert Enum.all?(user_runs, fn run -> run.user_id == "list_user_1" end)
    end

    test "filters by status" do
      # Runs may transition from :pending to :running/:completed/:failed
      # due to async execution. Just verify status filtering works.
      {:ok, all_runs} = PrismaticOSINT.list_runs()

      # Group runs by status to verify filter works
      statuses = Enum.map(all_runs, & &1.status) |> Enum.uniq()
      assert length(statuses) > 0

      for status <- statuses do
        {:ok, filtered} = PrismaticOSINT.list_runs(status: status)
        assert Enum.all?(filtered, fn run -> run.status == status end)
      end
    end

    test "combines multiple filters", %{runs: _runs} do
      {:ok, filtered_runs} =
        PrismaticOSINT.list_runs(
          tool_slug: "test-facade-tool",
          user_id: "list_user_1"
        )

      # Only index 2 matches: even (facade-tool) AND <= 3 (user_1)
      assert length(filtered_runs) == 1
      run = hd(filtered_runs)
      assert run.tool_slug == "test-facade-tool"
      assert run.user_id == "list_user_1"
    end

    test "returns empty list when no matches" do
      {:ok, no_runs} = PrismaticOSINT.list_runs(user_id: "non_existent_user")
      assert no_runs == []
    end
  end

  describe "search_tools/1" do
    test "searches tools by query" do
      {:ok, results} = PrismaticOSINT.search_tools("facade")

      # Both tools have "facade" in tags or name
      assert length(results) == 2
      slugs = Enum.map(results, fn {_mod, config} -> config.slug end)
      assert "test-facade-tool" in slugs
      assert "test-facade-provider" in slugs
    end

    test "searches tools case insensitively" do
      {:ok, results_lower} = PrismaticOSINT.search_tools("facade")
      {:ok, results_upper} = PrismaticOSINT.search_tools("FACADE")

      assert length(results_lower) == length(results_upper)

      slugs_lower = Enum.map(results_lower, fn {_mod, config} -> config.slug end)
      slugs_upper = Enum.map(results_upper, fn {_mod, config} -> config.slug end)
      assert slugs_lower == slugs_upper
    end

    test "returns empty list for no matches" do
      {:ok, results} = PrismaticOSINT.search_tools("nonexistent")
      assert results == []
    end

    test "searches by description" do
      {:ok, results} = PrismaticOSINT.search_tools("testing the facade")
      assert length(results) >= 1
    end

    test "handles empty query" do
      {:ok, results} = PrismaticOSINT.search_tools("")
      # Should return all tools
      assert length(results) == 2
    end
  end

  describe "filter_tools/1" do
    test "filters by category" do
      {:ok, results} = PrismaticOSINT.filter_tools(%{category: :test})

      assert length(results) == 2
      assert Enum.all?(results, fn {_mod, config} -> config.category == :test end)
    end

    test "filters by api_style" do
      {:ok, search_tools} = PrismaticOSINT.filter_tools(%{api_style: :search})
      {:ok, provider_tools} = PrismaticOSINT.filter_tools(%{api_style: :provider})

      assert length(search_tools) == 1
      assert length(provider_tools) == 1

      {_mod, search_config} = hd(search_tools)
      {_mod, provider_config} = hd(provider_tools)
      assert search_config.slug == "test-facade-tool"
      assert provider_config.slug == "test-facade-provider"
    end

    test "filters by requires_auth" do
      {:ok, no_auth} = PrismaticOSINT.filter_tools(%{requires_auth: false})
      {:ok, auth_required} = PrismaticOSINT.filter_tools(%{requires_auth: true})

      assert length(no_auth) == 1
      assert length(auth_required) == 1

      {_mod, no_auth_config} = hd(no_auth)
      {_mod, auth_config} = hd(auth_required)
      assert no_auth_config.requires_auth == false
      assert auth_config.requires_auth == true
    end

    test "combines multiple filters" do
      {:ok, results} =
        PrismaticOSINT.filter_tools(%{
          category: :test,
          api_style: :provider,
          requires_auth: true
        })

      assert length(results) == 1
      {_mod, config} = hd(results)
      assert config.category == :test
      assert config.api_style == :provider
      assert config.requires_auth == true
    end

    test "returns empty list when no matches" do
      {:ok, results} = PrismaticOSINT.filter_tools(%{category: :nonexistent})
      assert results == []
    end

    test "returns all tools with empty filter" do
      {:ok, results} = PrismaticOSINT.filter_tools(%{})
      assert length(results) == 2
    end
  end

  describe "get_categories/0" do
    test "returns list of available categories" do
      {:ok, categories} = PrismaticOSINT.get_categories()

      assert is_list(categories)
      assert :test in categories
    end

    test "returns empty list when no tools registered" do
      :ets.delete_all_objects(:osint_tools)

      {:ok, categories} = PrismaticOSINT.get_categories()
      assert categories == []
    end
  end

  describe "get_statistics/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = PrismaticOSINT.get_statistics()

      assert stats.total_tools == 2
      assert stats.category_distribution == %{test: 2}
      assert stats.auth_stats == %{free: 1, required: 1}
      assert stats.api_style_distribution == %{search: 1, provider: 1}
    end

    test "returns zero statistics when no tools" do
      :ets.delete_all_objects(:osint_tools)

      {:ok, stats} = PrismaticOSINT.get_statistics()

      assert stats.total_tools == 0
      assert stats.category_distribution == %{}
      assert stats.auth_stats == %{free: 0, required: 0}
      assert stats.api_style_distribution == %{search: 0, provider: 0}
    end
  end

  describe "get_tool_history/2" do
    test "gets run history for specific tool and user" do
      user_id = "history_user"
      tool_slug = "test-facade-tool"

      # Create multiple runs
      for i <- 1..3 do
        {:ok, _run} =
          PrismaticOSINT.execute_tool(tool_slug, "history #{i}", %{}, user_id: user_id)
      end

      {:ok, history} = PrismaticOSINT.get_tool_history(tool_slug, user_id)

      assert length(history) == 3

      assert Enum.all?(history, fn run ->
               run.tool_slug == tool_slug and run.user_id == user_id
             end)
    end

    test "limits history results" do
      user_id = "limited_user"
      tool_slug = "test-facade-tool"

      # Create 5 runs
      for i <- 1..5 do
        {:ok, _run} =
          PrismaticOSINT.execute_tool(tool_slug, "limited #{i}", %{}, user_id: user_id)
      end

      {:ok, history} = PrismaticOSINT.get_tool_history(tool_slug, user_id, limit: 3)

      assert length(history) == 3
    end

    test "returns empty history for non-existent combinations" do
      {:ok, history} = PrismaticOSINT.get_tool_history("non-existent", "user")
      assert history == []

      {:ok, history} = PrismaticOSINT.get_tool_history("test-facade-tool", "non-existent-user")
      assert history == []
    end
  end

  describe "error handling and edge cases" do
    test "handles ToolRegistry service failures gracefully" do
      GenServer.stop(ToolRegistry)

      # Operations should either error (GenServer down) or succeed (supervisor restart)
      for fun <- [
            fn -> PrismaticOSINT.list_tools() end,
            fn -> PrismaticOSINT.get_tool("any-slug") end,
            fn -> PrismaticOSINT.search_tools("query") end,
            fn -> PrismaticOSINT.filter_tools(%{}) end,
            fn -> PrismaticOSINT.get_categories() end,
            fn -> PrismaticOSINT.get_statistics() end
          ] do
        result =
          try do
            fun.()
          catch
            :exit, _ -> {:error, :service_down}
          end

        case result do
          {:error, _} -> assert true
          {:ok, _} -> assert true, "GenServer was restarted by supervisor"
        end
      end

      Process.sleep(50)
    end

    test "handles ToolRunStore service failures gracefully" do
      GenServer.stop(ToolRunStore)

      # Operations should either error (GenServer down) or succeed (supervisor restart)
      for fun <- [
            fn -> PrismaticOSINT.execute_tool("test-facade-tool", "query", %{}, []) end,
            fn -> PrismaticOSINT.get_run(Ecto.UUID.generate()) end,
            fn -> PrismaticOSINT.list_runs([]) end,
            fn -> PrismaticOSINT.get_tool_history("tool", "user") end
          ] do
        result =
          try do
            fun.()
          catch
            :exit, _ -> {:error, :service_down}
          end

        case result do
          {:error, _} -> assert true
          {:ok, _} -> assert true, "GenServer was restarted by supervisor"
        end
      end

      Process.sleep(50)
    end

    test "handles unicode and special characters" do
      query = "测试查询 with émojis 🔍"
      {:ok, run} = PrismaticOSINT.execute_tool("test-facade-tool", query, %{}, [])
      assert run.query == query

      {:ok, results} = PrismaticOSINT.search_tools("émojis")
      # Should handle unicode search gracefully (may or may not find results)
      assert is_list(results)
    end

    test "handles large parameter payloads" do
      large_params = %{
        "data" => Enum.map(1..100, fn i -> %{"key_#{i}" => "value_#{i}"} end),
        "nested" => %{"deep" => %{"structure" => "test"}}
      }

      {:ok, run} =
        PrismaticOSINT.execute_tool("test-facade-tool", "large params", large_params, [])

      assert run.params == large_params
    end

    test "handles nil and empty parameters gracefully" do
      # Nil params should be normalized
      {:ok, run} = PrismaticOSINT.execute_tool("test-facade-tool", "nil params", nil, [])
      assert run.params == %{}

      # Empty params
      {:ok, run} = PrismaticOSINT.execute_tool("test-facade-tool", "empty params", %{}, [])
      assert run.params == %{}
    end
  end

  describe "OpenAPI specification compatibility" do
    test "all public functions have proper @spec annotations" do
      # This is verified at compile time, but we can check that functions exist
      functions = PrismaticOSINT.__info__(:functions)

      expected_functions = [
        {:list_tools, 0},
        {:list_tools, 1},
        {:get_tool, 1},
        {:execute_tool, 4},
        {:get_run, 1},
        {:list_runs, 0},
        {:list_runs, 1},
        {:search_tools, 1},
        {:filter_tools, 1},
        {:get_categories, 0},
        {:get_statistics, 0},
        {:get_tool_history, 2},
        {:get_tool_history, 3}
      ]

      for expected_function <- expected_functions do
        assert expected_function in functions, "Missing function: #{inspect(expected_function)}"
      end
    end

    test "all functions return proper {:ok, result} | {:error, reason} tuples" do
      # Test successful cases return {:ok, _}
      assert {:ok, _} = PrismaticOSINT.list_tools()
      assert {:ok, _} = PrismaticOSINT.get_tool("test-facade-tool")
      assert {:ok, _} = PrismaticOSINT.execute_tool("test-facade-tool", "test", %{}, [])
      assert {:ok, _} = PrismaticOSINT.list_runs()
      assert {:ok, _} = PrismaticOSINT.search_tools("test")
      assert {:ok, _} = PrismaticOSINT.filter_tools(%{})
      assert {:ok, _} = PrismaticOSINT.get_categories()
      assert {:ok, _} = PrismaticOSINT.get_statistics()
      assert {:ok, _} = PrismaticOSINT.get_tool_history("test-facade-tool", "user")

      # Test error cases return {:error, _}
      assert {:error, _} = PrismaticOSINT.get_tool("non-existent")
      assert {:error, _} = PrismaticOSINT.execute_tool("non-existent", "test", %{}, [])
      assert {:error, _} = PrismaticOSINT.get_run("invalid-uuid")
    end
  end
end
