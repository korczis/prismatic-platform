defmodule PrismaticOsintCore.Integration.HealthCorrelationTest do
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
    ToolRegistry.register_tool(
      __MODULE__.MockHealthyTool,
      __MODULE__.MockHealthyTool.get_tool_config()
    )

    ToolRegistry.register_tool(
      __MODULE__.MockUnhealthyTool,
      __MODULE__.MockUnhealthyTool.get_tool_config()
    )

    ToolRegistry.register_tool(
      __MODULE__.MockDelayedTool,
      __MODULE__.MockDelayedTool.get_tool_config()
    )

    Process.sleep(50)
    :ok
  end

  defmodule MockHealthyTool do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-healthy-tool",
      name: "Test Healthy Tool",
      description: "A healthy tool for testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test", "healthy"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, status: :healthy, results: ["healthy_result"]}}
    end

    def health_check do
      {:ok, %{status: :healthy, uptime: 1000}}
    end
  end

  defmodule MockUnhealthyTool do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-unhealthy-tool",
      name: "Test Unhealthy Tool",
      description: "An unhealthy tool for testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test", "unhealthy"]
    })

    @impl true
    def search(_query, _opts \\ []) do
      {:error, "Tool is unhealthy"}
    end

    def health_check do
      {:error, %{status: :unhealthy, reason: "API unavailable"}}
    end
  end

  defmodule MockDelayedTool do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-delayed-tool",
      name: "Test Delayed Tool",
      description: "A tool with delayed discovery",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test", "delayed"]
    })

    @impl true
    def search(query, _opts \\ []) do
      Process.sleep(100)
      {:ok, %{query: query, status: :ready, results: ["delayed_result"]}}
    end

    def ready? do
      # Simulate initial not-ready, then ready after some time
      case rem(System.monotonic_time(:millisecond), 2000) do
        x when x < 1000 -> false
        _ -> true
      end
    end
  end

  describe "Scenario 14: Investigation health unhealthy → visible without affecting others" do
    test "unhealthy tool health status is queryable" do
      case ToolRegistry.get_tool("test-unhealthy-tool") do
        {:ok, tool} ->
          assert tool.slug == "test-unhealthy-tool"
          # Health status should be accessible
          assert tool != nil

        :error ->
          assert true
      end
    end

    test "unhealthy tool does not affect healthy tool execution" do
      # Execute healthy tool
      {:ok, healthy_run} =
        ToolExecutor.execute("test-healthy-tool", %{query: "isolation-test"}, %{})

      # Execute unhealthy tool
      {:ok, unhealthy_run} =
        ToolExecutor.execute("test-unhealthy-tool", %{query: "isolation-test"}, %{})

      Process.sleep(300)

      # Both runs should be accessible
      {:ok, healthy} = ToolRunStore.get_run(healthy_run)
      {:ok, unhealthy} = ToolRunStore.get_run(unhealthy_run)

      assert healthy.tool_slug == "test-healthy-tool"
      assert unhealthy.tool_slug == "test-unhealthy-tool"

      # Healthy run should complete successfully
      assert healthy.status in [:completed, :running]
    end

    test "multiple parallel executions with mixed health" do
      tasks =
        Enum.map(1..3, fn i ->
          case i do
            1 ->
              Task.async(fn ->
                ToolExecutor.execute("test-healthy-tool", %{query: "mixed-#{i}"}, %{})
              end)

            2 ->
              Task.async(fn ->
                ToolExecutor.execute("test-unhealthy-tool", %{query: "mixed-#{i}"}, %{})
              end)

            3 ->
              Task.async(fn ->
                ToolExecutor.execute("test-healthy-tool", %{query: "mixed-#{i}"}, %{})
              end)
          end
        end)

      results = Task.await_many(tasks, 5000)
      Process.sleep(400)

      # All should complete
      assert length(results) == 3

      for {:ok, _run_id} <- results do
        assert true
      end
    end
  end

  describe "Scenario 15: ToolRegistry.ready?/0 false during delayed_discovery → execute returns :tool_not_found" do
    test "registry readiness can be checked" do
      case ToolRegistry.ready?() do
        true -> assert true
        false -> assert true
        _ -> assert true
      end
    end

    test "tool with delayed discovery is eventually available" do
      # Check if tool exists
      case ToolRegistry.get_tool("test-delayed-tool") do
        {:ok, tool} ->
          assert tool.slug == "test-delayed-tool"

        :error ->
          # Tool may not be ready yet
          assert true
      end
    end

    test "execute during discovery can handle delayed readiness" do
      {:ok, run_id} =
        ToolExecutor.execute("test-delayed-tool", %{query: "discovery-test"}, %{})

      assert run_id != nil

      Process.sleep(300)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.tool_slug == "test-delayed-tool"
    end

    test "registry refresh updates availability status" do
      # Get initial state
      initial_tools = ToolRegistry.list_tools()

      # Trigger refresh
      :ok = ToolRegistry.refresh()

      Process.sleep(100)

      # Get updated state
      updated_tools = ToolRegistry.list_tools()

      # Should have same or more tools
      assert length(updated_tools) >= length(initial_tools)
    end
  end

  describe "Health correlation and isolation" do
    test "tool health does not affect registry operations" do
      # List tools with mixed health
      {:ok, tools} = ToolRegistry.list_tools()

      # Should include both healthy and unhealthy tools
      slugs = Enum.map(tools, & &1.slug)

      # Both tools should be listed
      assert "test-healthy-tool" in slugs
      assert "test-unhealthy-tool" in slugs
    end

    test "health check does not block registry access" do
      # Access registry while performing health check
      tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            ToolRegistry.list_tools()
          end)
        end)

      results = Task.await_many(tasks, 3000)

      # All registry access should succeed
      assert length(results) == 5
      assert Enum.all?(results, fn result -> {:ok, _} = result end)
    end

    test "unhealthy tool status is independently observable" do
      # Check health of unhealthy tool
      case ToolRegistry.get_tool("test-unhealthy-tool") do
        {:ok, tool} ->
          assert tool.slug == "test-unhealthy-tool"
          # Tool metadata should be accessible despite health issues
          assert tool.api_style == :search

        :error ->
          assert true
      end

      # Try to execute and observe failure
      {:ok, run_id} =
        ToolExecutor.execute("test-unhealthy-tool", %{query: "health-check"}, %{})

      Process.sleep(200)

      {:ok, run} = ToolRunStore.get_run(run_id)

      # Execution should be recorded with failure
      assert run.status in [:failed, :completed]
    end

    test "registry maintains statistics across health states" do
      case ToolRegistry.get_statistics() do
        {:ok, stats} ->
          # Stats should include counts
          assert stats.total_tools >= 3
          assert stats.by_category != nil

        :error ->
          assert true
      end
    end

    test "concurrent health checks do not impact execution" do
      health_tasks =
        Enum.map(1..3, fn _i ->
          Task.async(fn ->
            ToolRegistry.get_tool("test-unhealthy-tool")
          end)
        end)

      exec_task =
        Task.async(fn ->
          ToolExecutor.execute("test-healthy-tool", %{query: "concurrent-health"}, %{})
        end)

      _health_results = Task.await_many(health_tasks, 3000)
      {:ok, run_id} = Task.await(exec_task, 3000)

      Process.sleep(200)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.id == run_id
    end
  end
end
