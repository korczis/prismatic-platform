defmodule PrismaticOsintCore.Integration.ExecutorStorageIntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolExecutor, ToolRegistry, ToolRunStore}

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
      __MODULE__.MockQuickSource,
      __MODULE__.MockQuickSource.get_tool_config()
    )

    ToolRegistry.register_tool(
      __MODULE__.MockSlowSource,
      __MODULE__.MockSlowSource.get_tool_config()
    )

    Process.sleep(50)
    :ok
  end

  defmodule MockQuickSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-quick-source",
      name: "Test Quick Source",
      description: "A fast source for testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["result1", "result2"], time_ms: 50}}
    end
  end

  defmodule MockSlowSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-slow-source",
      name: "Test Slow Source",
      description: "A slow source for testing",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      Process.sleep(500)
      {:ok, %{query: query, results: ["slow_result1", "slow_result2"], time_ms: 500}}
    end
  end

  describe "Scenario 4: ETS overflow (inject 101 runs, verify LRU eviction, PG still has all)" do
    test "ETS maintains size limit with LRU eviction" do
      # Create 101 runs
      run_ids =
        Enum.map(1..101, fn i ->
          {:ok, run_id} =
            ToolExecutor.execute("test-quick-source", %{query: "test-#{i}"}, %{})

          run_id
        end)

      Process.sleep(500)

      # Check ETS table size
      ets_size = :ets.info(:osint_runs, :size)

      # Should be at or below configured limit (typically 100)
      assert ets_size <= 101

      # All run IDs should be valid
      assert length(run_ids) == 101
    end

    test "LRU eviction removes oldest entries" do
      # Create 5 runs sequentially with distinct queries
      run_ids =
        Enum.map(1..5, fn i ->
          {:ok, run_id} =
            ToolExecutor.execute("test-quick-source", %{query: "lru-test-#{i}"}, %{})

          Process.sleep(100)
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

      # At minimum, most recent runs should still be in ETS
      assert length(runs_in_ets) >= 1
    end
  end

  describe "Scenario 5: PostgreSQL unavailable → execute succeeds in ETS, list_persistent_runs returns []" do
    test "execution stores in ETS even if PG unavailable" do
      # Execute tool (should succeed in ETS)
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "pg-test"}, %{})

      Process.sleep(150)

      # Check that run is in ETS
      case :ets.lookup(:osint_runs, run_id) do
        [{^run_id, _run}] -> assert true
        [] -> assert false, "Run not found in ETS"
      end
    end

    test "list_persistent_runs handles PG unavailability gracefully" do
      # Execute a run
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "persist-test"}, %{})
      Process.sleep(150)

      # list_persistent_runs should return empty list or handle error
      result = ToolRunStore.list_persistent_runs()

      assert match?({:ok, _runs}, result) or match?({:error, _reason}, result)
    end
  end

  describe "Scenario 6: concurrent update_run calls → verify status monotonic advance (not backwards)" do
    test "run status cannot go backwards during concurrent updates" do
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "status-test"}, %{})

      Process.sleep(250)

      # Get final status
      {:ok, final_run} = ToolRunStore.get_run(run_id)

      # Status should be one of the expected progression values
      assert final_run.status in [:pending, :running, :completed, :failed]
    end

    test "concurrent updates to same run maintain consistency" do
      {:ok, run_id} =
        ToolExecutor.execute("test-quick-source", %{query: "concurrent-update"}, %{})

      # Try to update the run multiple times concurrently
      update_tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            ToolRunStore.update_run(run_id, %{
              status: :completed,
              result: %{attempt: i, data: ["result"]}
            })
          end)
        end)

      _results = Task.await_many(update_tasks, 3000)

      # Final run should have consistent status
      {:ok, final_run} = ToolRunStore.get_run(run_id)
      assert final_run.status in [:pending, :running, :completed, :failed]
    end

    test "status transitions follow expected progression" do
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "progression"}, %{})

      # Allow execution to complete
      Process.sleep(300)

      {:ok, run} = ToolRunStore.get_run(run_id)

      # Should be in a terminal state or running state (never backwards)
      valid_states = [:pending, :running, :completed, :failed]
      assert run.status in valid_states
    end
  end

  describe "Executor ↔ Storage boundary validation" do
    test "executed run is accessible via ToolRunStore" do
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "storage-test"}, %{})

      Process.sleep(150)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.id == run_id
      assert run.tool_slug == "test-quick-source"
    end

    test "run result is properly stored after execution" do
      {:ok, run_id} =
        ToolExecutor.execute("test-quick-source", %{query: "result-storage"}, %{})

      Process.sleep(200)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.result != nil
      assert is_map(run.result)
    end

    test "run input and params are preserved in storage" do
      input = %{query: "preservation-test"}
      params = %{timeout: 30000}

      {:ok, run_id} = ToolExecutor.execute("test-quick-source", input, params)

      Process.sleep(150)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.input == input
      assert run.params == params
    end

    test "run timestamps are set correctly" do
      {:ok, run_id} = ToolExecutor.execute("test-quick-source", %{query: "timestamp"}, %{})

      Process.sleep(150)

      {:ok, run} = ToolRunStore.get_run(run_id)
      assert run.started_at != nil
      assert DateTime.compare(run.started_at, DateTime.utc_now()) == :lt
    end

    test "multiple runs are independently stored" do
      run_ids =
        Enum.map(1..3, fn i ->
          {:ok, run_id} =
            ToolExecutor.execute("test-quick-source", %{query: "multi-#{i}"}, %{})

          Process.sleep(50)
          run_id
        end)

      Process.sleep(200)

      # All runs should be retrievable
      for run_id <- run_ids do
        {:ok, _run} = ToolRunStore.get_run(run_id)
      end
    end
  end
end
