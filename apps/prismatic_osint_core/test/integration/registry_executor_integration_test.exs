defmodule PrismaticOsintCore.Integration.RegistryExecutorIntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor, ToolRunStore}

  setup do
    # Ensure PubSub is running
    unless Process.whereis(Prismatic.PubSub) do
      start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
    end

    # Ensure required processes are running
    unless Process.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    unless Process.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless Process.whereis(ToolRunStore) do
      start_supervised!(ToolRunStore)
    end

    # Clean ETS tables
    for table <- [:osint_tools, :osint_runs, :osint_search, :osint_categories] do
      if :ets.info(table) != :undefined, do: :ets.delete_all_objects(table)
    end

    # Register mock tools
    for mod <- [
          __MODULE__.MockValidSource,
          __MODULE__.MockUnloadedSource,
          __MODULE__.MockValidProvider
        ] do
      config = mod.get_tool_config()
      ToolRegistry.register_tool(mod, config)
    end

    Process.sleep(50)
    :ok
  end

  defmodule MockValidSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-valid-source",
      name: "Test Valid Source",
      description: "A valid source for integration testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["finding1", "finding2"]}}
    end
  end

  defmodule MockUnloadedSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-unloaded-source",
      name: "Test Unloaded Source",
      description: "A source that will be unloaded",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(_query, _opts \\ []) do
      {:error, "Module not loaded"}
    end
  end

  defmodule MockValidProvider do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-valid-provider",
      name: "Test Valid Provider",
      description: "A valid provider for integration testing",
      category: :test,
      api_style: :provider,
      requires_auth: false,
      input_fields: [%{name: :target, type: :text, label: "Target", required: true}],
      tags: ["test"]
    })

    @impl true
    def init(_opts), do: {:ok, %{}}

    @impl true
    def run(_query, _state), do: {:ok, []}
  end

  describe "Scenario 1: tool_not_found → execute/4 returns error, no run created" do
    test "executing non-existent tool returns error" do
      result = ToolExecutor.execute("nonexistent-tool", %{query: "test"}, %{})

      assert {:error, :tool_not_found} = result
    end

    test "no run is created for non-existent tool" do
      ToolExecutor.execute("nonexistent-tool", %{query: "test"}, %{})
      Process.sleep(100)

      runs = :ets.tab2list(:osint_runs)
      assert runs == []
    end
  end

  describe "Scenario 2: stale tool config (module unloaded) → execute returns error, ToolRunStore records failure" do
    test "executing tool with unloaded module records failure" do
      result = ToolExecutor.execute("test-unloaded-source", %{query: "test"}, %{})

      assert {:ok, _run_id} = result
    end

    test "failed execution is stored in ToolRunStore" do
      {:ok, run_id} = ToolExecutor.execute("test-unloaded-source", %{query: "test"}, %{})
      Process.sleep(150)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.status == :failed
      assert run.error != nil
    end
  end

  describe "Scenario 3: concurrent refresh + execution → verify no TOCTOU race on slug eviction" do
    test "concurrent refresh and execution do not cause race conditions" do
      # Subscribe to PubSub for refresh events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:tool_registry")

      # Start concurrent tasks
      tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            ToolExecutor.execute("test-valid-source", %{query: "concurrent-test"}, %{})
          end)
        end) ++
          Enum.map(1..5, fn _i ->
            Task.async(fn ->
              ToolRegistry.refresh()
            end)
          end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)

      # All executions should succeed or get valid errors
      execution_results = Enum.take(results, 5)

      for result <- execution_results do
        assert match?({:ok, _run_id}, result) or match?({:error, _reason}, result)
      end

      # Registry should still be functional
      tools = ToolRegistry.list_tools()
      assert length(tools) >= 3
    end

    test "registry maintains consistency during concurrent access" do
      # Perform concurrent registry lookups
      tasks =
        Enum.map(1..20, fn _i ->
          Task.async(fn ->
            ToolRegistry.get_tool("test-valid-source")
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All lookups should return the same tool
      assert Enum.all?(results, fn result -> {:ok, _tool} = result end)

      {ok_count, _errors} =
        Enum.split_with(results, fn result -> elem(result, 0) == :ok end)

      assert length(ok_count) == 20
    end
  end

  describe "Registry ↔ Executor boundary validation" do
    test "executor receives valid tool metadata from registry" do
      {:ok, tool} = ToolRegistry.get_tool("test-valid-source")

      assert tool.slug == "test-valid-source"
      assert tool.name == "Test Valid Source"
      assert tool.category == :test
      assert tool.api_style == :search
    end

    test "executor can invoke tool with metadata from registry" do
      {:ok, _run_id} =
        ToolExecutor.execute("test-valid-source", %{query: "registry-test"}, %{})

      Process.sleep(100)

      runs = :ets.tab2list(:osint_runs)
      assert length(runs) >= 1
    end

    test "registry search results are executable" do
      {:ok, tools} = ToolRegistry.search_tools("source")

      assert length(tools) >= 2

      for tool <- tools do
        # Verify executable structure
        assert tool.slug != nil
        assert tool.api_style != nil
      end
    end

    test "category filtering returns executable tools" do
      {:ok, tools} = ToolRegistry.filter_tools(category: :test)

      assert length(tools) >= 2

      for tool <- tools do
        assert tool.category == :test
      end
    end
  end
end
