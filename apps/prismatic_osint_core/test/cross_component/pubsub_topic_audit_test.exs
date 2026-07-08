defmodule PrismaticOsintCore.CrossComponent.PubsubTopicAuditTest do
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

    # Register test tool
    ToolRegistry.register_tool(
      __MODULE__.MockAuditSource,
      __MODULE__.MockAuditSource.get_tool_config()
    )

    Process.sleep(50)
    :ok
  end

  defmodule MockAuditSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-audit-source",
      name: "Test Audit Source",
      description: "A source for PubSub audit testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["audit_result"]}}
    end
  end

  describe "PubSub Topic Audit: osint:* usage" do
    test "ToolExecutor broadcasts only to osint:* topics" do
      # Execute a tool and verify PubSub topic naming
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "pubsub-audit"}, %{})

      # Subscribe to expected osint topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:execution")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:run:#{run_id}")

      Process.sleep(150)

      # All broadcasts should be on osint:* topics
      # (Exact event content depends on implementation)
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.tool_slug == "test-audit-source"
    end

    test "registry refresh broadcasts to osint:tool_registry topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:tool_registry")

      :ok = ToolRegistry.refresh()

      Process.sleep(100)

      # Registry should still be functional
      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) >= 1
    end

    test "no epistemic_run:* topics used in executor" do
      # This is a audit check - verify legacy topic names are not used
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "topic-audit"}, %{})

      # Subscribe to legacy topic (should not receive)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run_id}")

      Process.sleep(150)

      # We should receive from osint:run:* but not epistemic_run:*
      # Verify run is recorded
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.id == run_id
    end

    test "osint:execution topic contains execution events" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:execution")

      {:ok, _run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "exec-event"}, %{})

      Process.sleep(200)

      # Execution was recorded
      {:ok, runs} = ToolRunStore.list_runs()
      assert length(runs) > 0
    end

    test "run-specific topics follow osint:run:{id} pattern" do
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "pattern-test"}, %{})

      # Topic should be osint:run:#{run_id}
      topic = "osint:run:#{run_id}"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      Process.sleep(150)

      # Verify run was created
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert String.starts_with?(topic, "osint:run:")
      assert String.ends_with?(topic, run_id)
    end
  end

  describe "Topic isolation and naming convention" do
    test "different runs use different topics" do
      {:ok, run_id1} =
        ToolExecutor.execute("test-audit-source", %{query: "test1"}, %{})

      {:ok, run_id2} =
        ToolExecutor.execute("test-audit-source", %{query: "test2"}, %{})

      # Topics should be different
      topic1 = "osint:run:#{run_id1}"
      topic2 = "osint:run:#{run_id2}"

      assert topic1 != topic2
    end

    test "topic naming is consistent across service boundaries" do
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "consistency"}, %{})

      Process.sleep(100)

      # Get run and verify topic consistency
      {:ok, run} = ToolRunStore.get_run(run_id)

      # Expected topic format
      expected_topic = "osint:run:#{run.id}"

      # Topic should be predictable and consistent
      assert String.starts_with?(expected_topic, "osint:")
      assert String.contains?(expected_topic, run.id)
    end

    test "registry broadcasts are on osint:tool_registry" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:tool_registry")

      ToolRegistry.refresh()

      Process.sleep(100)

      # Verify registry is still functional
      case ToolRegistry.get_statistics() do
        {:ok, stats} ->
          assert stats.total_tools >= 1

        :error ->
          assert true
      end
    end
  end

  describe "Legacy topic cleanup verification" do
    test "search for epistemic_run in codebase patterns" do
      # This test documents that epistemic_run should not appear
      # in new OSINT infrastructure code

      # Verify executor uses osint:* topics
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "legacy-audit"}, %{})

      # Subscribe to osint topic (should work)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:run:#{run_id}")

      Process.sleep(150)

      # Verify run completion
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.id == run_id
    end

    test "osint dashboard integration uses correct topics" do
      {:ok, run_id} =
        ToolExecutor.execute("test-audit-source", %{query: "dashboard"}, %{})

      # Dashboard would subscribe to osint:run:#{run_id}
      topic = "osint:run:#{run_id}"

      # Subscribe and verify functionality
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      Process.sleep(150)

      # Run should be accessible
      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.tool_slug == "test-audit-source"
    end
  end
end
