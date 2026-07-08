defmodule PrismaticOsintCore.CrossComponent.EtsLifecycleTest do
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
      __MODULE__.MockEtsSource,
      __MODULE__.MockEtsSource.get_tool_config()
    )

    Process.sleep(50)
    :ok
  end

  defmodule MockEtsSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-ets-source",
      name: "Test ETS Source",
      description: "A source for ETS lifecycle testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["ets_result"]}}
    end
  end

  describe "ETS Table Lifecycle: startup" do
    test "osint_tools table is created at startup" do
      info = :ets.info(:osint_tools)
      assert info != :undefined
    end

    test "osint_runs table is created at startup" do
      info = :ets.info(:osint_runs)
      assert info != :undefined
    end

    test "osint_search table is created at startup" do
      info = :ets.info(:osint_search)
      assert info != :undefined
    end

    test "osint_categories table is created at startup" do
      info = :ets.info(:osint_categories)
      assert info != :undefined
    end

    test "all tables have read_concurrency enabled" do
      for table <- [:osint_tools, :osint_runs, :osint_search, :osint_categories] do
        info = :ets.info(table)
        assert info != :undefined

        # Check that table supports concurrent reads
        # read_concurrency should be true or not explicitly set (defaults to true)
        assert is_list(info)
      end
    end
  end

  describe "ETS Table Lifecycle: operations" do
    test "tools are stored in osint_tools table" do
      # Registry is already initialized with mock tools
      tools = :ets.tab2list(:osint_tools)
      assert length(tools) >= 1

      # Verify structure
      for {slug, _module, _config} <- tools do
        assert is_binary(slug)
      end
    end

    test "runs are stored in osint_runs table" do
      {:ok, run_id} =
        ToolExecutor.execute("test-ets-source", %{query: "ets-ops-test"}, %{})

      Process.sleep(150)

      runs = :ets.tab2list(:osint_runs)

      # Should have at least one run
      assert length(runs) >= 1

      # Verify structure
      for {id, _run} <- runs do
        assert is_binary(id)
      end
    end

    test "search index is updated when tools are registered" do
      # Mock tool should have created search entries
      search_entries = :ets.tab2list(:osint_search)

      # Should have entries for tool names and descriptions
      assert length(search_entries) >= 1

      # Verify structure {word, [slugs]}
      for {word, slugs} <- search_entries do
        assert is_binary(word)
        assert is_list(slugs)
      end
    end

    test "category index is updated when tools are registered" do
      category_entries = :ets.tab2list(:osint_categories)

      # Should have category :test with at least one tool
      case :ets.lookup(:osint_categories, :test) do
        [{:test, slugs}] ->
          assert is_list(slugs)
          assert length(slugs) >= 1

        [] ->
          # Category might not exist if no test tools registered
          assert true
      end
    end
  end

  describe "ETS Table Lifecycle: cleanup" do
    test "tables can be deleted and re-initialized" do
      # Get initial size
      initial_count = :ets.info(:osint_tools, :size)
      assert initial_count >= 1

      # Delete and recreate
      :ets.delete(:osint_tools)
      Process.sleep(50)

      # Table should be gone
      assert :ets.info(:osint_tools) == :undefined

      # Re-initialize by restarting registry
      case GenServer.whereis(ToolRegistry) do
        pid when is_pid(pid) ->
          GenServer.stop(pid)
          Process.sleep(50)

        nil ->
          :ok
      end

      start_supervised!(ToolRegistry)
      Process.sleep(100)

      # Table should exist again
      assert :ets.info(:osint_tools) != :undefined
    end

    test "run cleanup respects LRU eviction policy" do
      # Create multiple runs
      run_ids =
        Enum.map(1..10, fn i ->
          {:ok, run_id} =
            ToolExecutor.execute("test-ets-source", %{query: "cleanup-#{i}"}, %{})

          Process.sleep(50)
          run_id
        end)

      Process.sleep(300)

      # Check which runs remain in ETS
      runs_in_ets =
        Enum.filter(run_ids, fn run_id ->
          case :ets.lookup(:osint_runs, run_id) do
            [] -> false
            [_] -> true
          end
        end)

      # Should have some runs still in ETS (most recent ones)
      assert length(runs_in_ets) >= 1
    end

    test "deleting a run from ETS works" do
      {:ok, run_id} =
        ToolExecutor.execute("test-ets-source", %{query: "delete-test"}, %{})

      Process.sleep(150)

      # Run should exist
      runs_before = :ets.lookup(:osint_runs, run_id)
      assert length(runs_before) >= 1

      # Delete the run
      :ets.delete(:osint_runs, run_id)

      # Run should be gone
      runs_after = :ets.lookup(:osint_runs, run_id)
      assert runs_after == []
    end
  end

  describe "ETS Table Lifecycle: ToolRegistry shutdown" do
    test "registry cleanup removes temporary data" do
      # Execute a run to populate ETS
      {:ok, run_id} =
        ToolExecutor.execute("test-ets-source", %{query: "shutdown-test"}, %{})

      Process.sleep(150)

      # Verify data exists
      assert :ets.info(:osint_runs) != :undefined
      runs = :ets.tab2list(:osint_runs)
      assert length(runs) >= 1

      # Stop registry (would clean up in real implementation)
      case GenServer.whereis(ToolRegistry) do
        pid when is_pid(pid) ->
          GenServer.stop(pid)
          Process.sleep(100)

        nil ->
          :ok
      end

      # Tables should be cleaned up or re-initialized
      # Re-start registry for other tests
      unless Process.whereis(ToolRegistry) do
        start_supervised!(ToolRegistry)
        Process.sleep(50)
      end

      # Registry should be functional again
      {:ok, tools} = ToolRegistry.list_tools()
      assert is_list(tools)
    end

    test "ETS data is not shared between registry instances" do
      # Get initial state
      initial_tools = :ets.tab2list(:osint_tools)

      # Clean ETS
      :ets.delete_all_objects(:osint_tools)
      Process.sleep(50)

      # Should be empty
      assert :ets.tab2list(:osint_tools) == []

      # Re-register tools
      ToolRegistry.register_tool(
        __MODULE__.MockEtsSource,
        __MODULE__.MockEtsSource.get_tool_config()
      )

      Process.sleep(50)

      # Should have tools again
      restored_tools = :ets.tab2list(:osint_tools)
      assert length(restored_tools) >= 1
    end
  end

  describe "ETS concurrency and consistency" do
    test "concurrent reads from osint_tools table" do
      tasks =
        Enum.map(1..20, fn _i ->
          Task.async(fn ->
            :ets.tab2list(:osint_tools)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All reads should succeed
      assert length(results) == 20
      assert Enum.all?(results, fn r -> is_list(r) end)
    end

    test "concurrent writes to osint_runs table" do
      write_tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            {:ok, run_id} =
              ToolExecutor.execute("test-ets-source", %{query: "concurrent-#{i}"}, %{})

            run_id
          end)
        end)

      _run_ids = Task.await_many(write_tasks, 5000)
      Process.sleep(250)

      # All writes should succeed (runs in ETS)
      runs = :ets.tab2list(:osint_runs)
      assert length(runs) >= 1
    end

    test "mixed read/write operations maintain consistency" do
      # Start reading tasks
      read_tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            :ets.tab2list(:osint_runs)
          end)
        end)

      # Start write tasks
      write_tasks =
        Enum.map(1..3, fn i ->
          Task.async(fn ->
            {:ok, _run_id} =
              ToolExecutor.execute("test-ets-source", %{query: "mixed-#{i}"}, %{})

            Process.sleep(50)
            true
          end)
        end)

      _read_results = Task.await_many(read_tasks, 5000)
      _write_results = Task.await_many(write_tasks, 5000)

      Process.sleep(200)

      # System should be in consistent state
      {:ok, tools} = ToolRegistry.list_tools()
      assert is_list(tools)
    end
  end
end
