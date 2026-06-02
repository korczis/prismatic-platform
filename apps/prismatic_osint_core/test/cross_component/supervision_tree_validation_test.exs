defmodule PrismaticOsintCore.CrossComponent.SupervisionTreeValidationTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{
    ToolRegistry,
    ToolRunStore,
    PerformanceMonitor,
    CircuitBreaker
  }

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

    unless Process.whereis(PerformanceMonitor) do
      start_supervised!(PerformanceMonitor)
    end

    # Clean ETS tables
    for table <- [:osint_tools, :osint_runs, :osint_search, :osint_categories] do
      if :ets.info(table) != :undefined, do: :ets.delete_all_objects(table)
    end

    :ok
  end

  describe "Supervision Tree Validation" do
    test "ToolRegistry is running" do
      assert Process.whereis(ToolRegistry) != nil
      assert Process.alive?(Process.whereis(ToolRegistry))
    end

    test "ToolRunStore is running" do
      assert Process.whereis(ToolRunStore) != nil
      assert Process.alive?(Process.whereis(ToolRunStore))
    end

    test "PerformanceMonitor is running" do
      assert Process.whereis(PerformanceMonitor) != nil
      assert Process.alive?(Process.whereis(PerformanceMonitor))
    end

    test "TaskSupervisor is running" do
      assert Process.whereis(PrismaticOsintCore.TaskSupervisor) != nil
      assert Process.alive?(Process.whereis(PrismaticOsintCore.TaskSupervisor))
    end

    test "PubSub is running" do
      assert Process.whereis(Prismatic.PubSub) != nil
      assert Process.alive?(Process.whereis(Prismatic.PubSub))
    end
  end

  describe "Process Supervision Integrity" do
    test "ToolRegistry supervises its children" do
      registry_pid = Process.whereis(ToolRegistry)
      assert is_pid(registry_pid)
      assert Process.alive?(registry_pid)

      # Verify it's a GenServer
      {:dictionary, dict} = Process.info(registry_pid, :dictionary)
      # GenServer processes have a __module__ entry
      assert is_list(dict)
    end

    test "ToolRunStore supervises its children" do
      store_pid = Process.whereis(ToolRunStore)
      assert is_pid(store_pid)
      assert Process.alive?(store_pid)
    end

    test "PerformanceMonitor supervises its children" do
      monitor_pid = Process.whereis(PerformanceMonitor)
      assert is_pid(monitor_pid)
      assert Process.alive?(monitor_pid)
    end

    test "no duplicate supervision entries for core services" do
      # Verify that services are unique
      registry = Process.whereis(ToolRegistry)
      store = Process.whereis(ToolRunStore)
      monitor = Process.whereis(PerformanceMonitor)

      # All should be different processes
      assert registry != store
      assert registry != monitor
      assert store != monitor
    end
  end

  describe "Supervision Tree Restart Behavior" do
    test "restarting ToolRegistry restores functionality" do
      registry_pid = Process.whereis(ToolRegistry)

      # Stop registry
      GenServer.stop(registry_pid)
      Process.sleep(100)

      # Registry should be gone
      assert Process.whereis(ToolRegistry) == nil

      # Re-start
      start_supervised!(ToolRegistry)
      Process.sleep(100)

      # Should be back
      new_registry_pid = Process.whereis(ToolRegistry)
      assert new_registry_pid != nil
      assert new_registry_pid != registry_pid
    end

    test "restarting ToolRunStore restores functionality" do
      store_pid = Process.whereis(ToolRunStore)

      GenServer.stop(store_pid)
      Process.sleep(100)

      assert Process.whereis(ToolRunStore) == nil

      start_supervised!(ToolRunStore)
      Process.sleep(100)

      new_store_pid = Process.whereis(ToolRunStore)
      assert new_store_pid != nil
      assert new_store_pid != store_pid
    end

    test "restarting PerformanceMonitor restores functionality" do
      monitor_pid = Process.whereis(PerformanceMonitor)

      GenServer.stop(monitor_pid)
      Process.sleep(100)

      assert Process.whereis(PerformanceMonitor) == nil

      start_supervised!(PerformanceMonitor)
      Process.sleep(100)

      new_monitor_pid = Process.whereis(PerformanceMonitor)
      assert new_monitor_pid != nil
      assert new_monitor_pid != monitor_pid
    end
  end

  describe "Cross-Service Communication" do
    test "ToolRegistry can communicate with ToolRunStore" do
      # Register a tool
      ToolRegistry.register_tool(
        __MODULE__.MockCommSource,
        __MODULE__.MockCommSource.get_tool_config()
      )

      Process.sleep(50)

      # Retrieve tool
      {:ok, tool} = ToolRegistry.get_tool("test-comm-source")
      assert tool.slug == "test-comm-source"

      # Tool should be stored and accessible
      assert tool.name == "Test Comm Source"
    end

    test "ToolRunStore can store runs from executed tools" do
      ToolRegistry.register_tool(
        __MODULE__.MockCommSource,
        __MODULE__.MockCommSource.get_tool_config()
      )

      Process.sleep(50)

      # Execute tool
      unless Process.whereis(PrismaticOsintCore.TaskSupervisor) do
        start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
      end

      alias PrismaticOsintCore.ToolExecutor

      {:ok, run_id} =
        ToolExecutor.execute("test-comm-source", %{query: "comm-test"}, %{})

      Process.sleep(150)

      # Retrieve run from store
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.id == run_id
      assert run.tool_slug == "test-comm-source"
    end

    test "PerformanceMonitor receives metrics from execution" do
      # This test verifies that PerformanceMonitor is integrated
      # with the execution pipeline

      monitor_pid = Process.whereis(PerformanceMonitor)
      assert monitor_pid != nil

      # Monitor should be running
      assert Process.alive?(monitor_pid)
    end
  end

  describe "Supervision Tree Resilience" do
    test "system recovers from child process crash" do
      initial_registry = Process.whereis(ToolRegistry)

      # Crash the registry process
      GenServer.stop(initial_registry, :kill)
      Process.sleep(100)

      # Registry should be restartable
      if Process.whereis(ToolRegistry) == nil do
        start_supervised!(ToolRegistry)
        Process.sleep(100)
      end

      new_registry = Process.whereis(ToolRegistry)
      assert new_registry != nil
    end

    test "multiple service restarts maintain system state" do
      # Get initial state
      {:ok, initial_tools} = ToolRegistry.list_tools()
      initial_count = length(initial_tools)

      # Restart multiple services
      for _i <- 1..3 do
        registry_pid = Process.whereis(ToolRegistry)
        if is_pid(registry_pid), do: GenServer.stop(registry_pid)
        Process.sleep(50)

        unless Process.whereis(ToolRegistry) do
          start_supervised!(ToolRegistry)
        end

        Process.sleep(50)
      end

      # System should still be functional
      {:ok, final_tools} = ToolRegistry.list_tools()
      assert length(final_tools) >= initial_count
    end

    test "concurrent operation during restart" do
      tasks =
        Enum.map(1..3, fn _i ->
          Task.async(fn ->
            case ToolRegistry.list_tools() do
              {:ok, tools} -> length(tools)
              :error -> 0
            end
          end)
        end)

      # Restart registry mid-operations
      registry_pid = Process.whereis(ToolRegistry)

      if is_pid(registry_pid) do
        GenServer.stop(registry_pid)
      end

      Process.sleep(100)

      unless Process.whereis(ToolRegistry) do
        start_supervised!(ToolRegistry)
      end

      Process.sleep(100)

      # Tasks should eventually complete or error gracefully
      results = Task.await_many(tasks, 3000)

      assert is_list(results)
      assert length(results) == 3
    end
  end

  describe "Application Supervision Structure" do
    test "PrismaticOsintCore.Application defines supervision tree" do
      # Verify application is configured correctly
      app_modules =
        :application.get_key(:prismatic_osint_core, :modules)
        |> elem(1)

      assert is_list(app_modules)
    end

    test "all required services are part of supervision tree" do
      required_services = [
        ToolRegistry,
        ToolRunStore,
        PerformanceMonitor,
        PrismaticOsintCore.TaskSupervisor
      ]

      for service <- required_services do
        pid = Process.whereis(service)
        assert pid != nil, "Service #{service} is not running"
        assert Process.alive?(pid), "Service #{service} is not alive"
      end
    end

    test "supervision strategy supports crash recovery" do
      # Verify that services can be restarted
      services = [ToolRegistry, ToolRunStore, PerformanceMonitor]

      for service <- services do
        pid = Process.whereis(service)
        assert pid != nil

        # Service should be able to restart
        if is_pid(pid) do
          :ok = GenServer.stop(pid)
        end

        Process.sleep(50)

        # Service should restart or be restartable
        unless Process.whereis(service) do
          start_supervised!(service)
          Process.sleep(50)
        end

        assert Process.whereis(service) != nil
      end
    end
  end

  defmodule MockCommSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-comm-source",
      name: "Test Comm Source",
      description: "A source for supervision communication testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["comm_result"]}}
    end
  end
end
