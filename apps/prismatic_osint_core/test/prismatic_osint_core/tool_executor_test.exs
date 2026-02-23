defmodule PrismaticOsintCore.ToolExecutorTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolExecutor, ToolRunStore, ToolRegistry}

  setup do
    # Ensure required processes are running (skip if already started by application)
    unless Process.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    unless Process.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless Process.whereis(ToolRunStore) do
      start_supervised!(ToolRunStore)
    end

    # Subscribe to PubSub events for testing
    if Process.whereis(PrismaticOsintCore.PubSub) do
      Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:execution")
    end

    # Clean ETS tables
    if :ets.info(:osint_tools) != :undefined, do: :ets.delete_all_objects(:osint_tools)
    if :ets.info(:osint_runs) != :undefined, do: :ets.delete_all_objects(:osint_runs)

    # Re-register mock tools after clearing ETS
    mock_modules = [
      MockSuccessfulSource,
      MockSlowSource,
      MockFailingSource,
      MockSuccessfulProvider,
      MockCrashingProvider
    ]

    for mod <- mock_modules do
      config = mod.get_tool_config()
      ToolRegistry.register_tool(mod, config)
    end

    # Give async registration time to complete
    Process.sleep(50)

    # Clean test database (if available)
    if Code.ensure_loaded?(PrismaticStorageEcto.Repo) and
         Process.whereis(PrismaticStorageEcto.Repo) do
      Ecto.Adapters.SQL.Sandbox.checkout(PrismaticStorageEcto.Repo)
      Ecto.Adapters.SQL.Sandbox.mode(PrismaticStorageEcto.Repo, {:shared, self()})
      PrismaticStorageEcto.Repo.delete_all(PrismaticOsintCore.Schemas.ToolRun)
    end

    :ok
  end

  # Test adapters for validating executor behaviour
  defmodule MockSuccessfulSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "mock-success-source",
      name: "Mock Successful Source",
      description: "A mock source that always succeeds",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["mock", "test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      # Simulate some processing time
      Process.sleep(50)
      {:ok, %{query: query, results: ["result1", "result2"], timestamp: DateTime.utc_now()}}
    end
  end

  defmodule MockSlowSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "mock-slow-source",
      name: "Mock Slow Source",
      description: "A mock source that takes time to respond",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["mock", "slow"]
    })

    @impl true
    def search(query, _opts \\ []) do
      # Simulate slow processing
      Process.sleep(200)
      {:ok, %{query: query, results: ["slow_result"], processing_time: "200ms"}}
    end
  end

  defmodule MockFailingSource do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "mock-failing-source",
      name: "Mock Failing Source",
      description: "A mock source that always fails",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
      tags: ["mock", "failing"]
    })

    @impl true
    def search(_query, _opts \\ []) do
      Process.sleep(30)
      {:error, "Mock failure for testing"}
    end
  end

  defmodule MockSuccessfulProvider do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "mock-success-provider",
      name: "Mock Successful Provider",
      description: "A mock provider that always succeeds",
      category: :test,
      api_style: :provider,
      requires_auth: false,
      input_fields: [%{name: :target, type: :ip, label: "Target IP", required: true}],
      tags: ["mock", "provider"]
    })

    @impl true
    def init(_opts \\ []) do
      {:ok, %{client_id: "mock_client_123", initialized_at: DateTime.utc_now()}}
    end

    @impl true
    def run(client, query, params \\ %{}) do
      Process.sleep(50)
      depth = Map.get(params, "depth", 1)
      {:ok, %{client: client, target: query, depth: depth, scan_results: ["port_80", "port_443"]}}
    end
  end

  defmodule MockCrashingProvider do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "mock-crashing-provider",
      name: "Mock Crashing Provider",
      description: "A mock provider that crashes",
      category: :test,
      api_style: :provider,
      requires_auth: false,
      input_fields: [%{name: :target, type: :ip, label: "Target", required: true}],
      tags: ["mock", "crash"]
    })

    @impl true
    def init(_opts \\ []) do
      {:ok, %{unstable: true}}
    end

    @impl true
    def run(_client, _query, _params \\ %{}) do
      raise "Intentional crash for testing"
    end
  end

  describe "execute/4 - async execution" do
    test "executes successful source tool asynchronously" do
      query = "test async query"
      params = %{"limit" => 5}
      opts = [user_id: "async_user"]

      {:ok, run} = ToolExecutor.execute("mock-success-source", query, params, opts)

      # Verify run was created
      assert run.tool_slug == "mock-success-source"
      assert run.query == query
      assert run.params == params
      assert run.user_id == "async_user"
      assert run.status == :pending

      # Should receive started event
      assert_receive {:run_status, :started, started_run}, 1000
      assert started_run.id == run.id

      # Should receive completed event
      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.id == run.id
      assert completed_run.status == :completed
      assert completed_run.result != nil
      assert completed_run.result["query"] == query
      assert completed_run.result["results"] == ["result1", "result2"]
    end

    test "executes successful provider tool asynchronously" do
      query = "192.168.1.1"
      params = %{"depth" => 3}
      opts = [user_id: "provider_user"]

      {:ok, run} = ToolExecutor.execute("mock-success-provider", query, params, opts)

      assert run.tool_slug == "mock-success-provider"
      assert run.query == query

      # Wait for execution events
      assert_receive {:run_status, :started, _started_run}, 1000
      assert_receive {:run_status, :completed, completed_run}, 2000

      assert completed_run.status == :completed
      assert completed_run.result["target"] == query
      assert completed_run.result["depth"] == 3
      assert completed_run.result["scan_results"] == ["port_80", "port_443"]
    end

    test "handles tool execution failure asynchronously" do
      query = "failing query"
      opts = [user_id: "failing_user"]

      {:ok, run} = ToolExecutor.execute("mock-failing-source", query, %{}, opts)

      assert_receive {:run_status, :started, _started_run}, 1000
      assert_receive {:run_status, :failed, failed_run}, 2000

      assert failed_run.status == :failed
      assert failed_run.error == "Mock failure for testing"
      assert failed_run.result == nil
    end

    test "handles tool crashes gracefully" do
      query = "crash target"
      opts = [user_id: "crash_user"]

      {:ok, run} = ToolExecutor.execute("mock-crashing-provider", query, %{}, opts)

      assert_receive {:run_status, :started, _started_run}, 1000
      assert_receive {:run_status, :failed, failed_run}, 2000

      assert failed_run.status == :failed
      assert is_binary(failed_run.error)
      assert failed_run.error =~ "Intentional crash for testing"
    end

    test "returns error for non-existent tool" do
      result = ToolExecutor.execute("non-existent-tool", "query", %{}, [])
      assert result == {:error, :tool_not_found}
    end

    test "publishes events to specific run topic" do
      query = "specific topic test"
      {:ok, run} = ToolExecutor.execute("mock-success-source", query, %{}, [])

      # Subscribe to the specific run topic
      Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:run:#{run.id}")

      # Should receive events on the specific topic
      assert_receive {:run_status, :started, _}, 1000
      assert_receive {:run_status, :completed, _}, 2000
    end

    test "handles multiple concurrent executions" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            ToolExecutor.execute("mock-success-source", "concurrent query #{i}", %{},
              user_id: "concurrent_#{i}"
            )
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All executions should start successfully
      assert Enum.all?(results, fn result -> match?({:ok, _run}, result) end)

      runs = Enum.map(results, fn {:ok, run} -> run end)

      # Wait for all to complete
      for run <- runs do
        assert_receive {:run_status, :started, started_run} when started_run.id == run.id, 1000

        assert_receive {:run_status, :completed, completed_run} when completed_run.id == run.id,
                       3000
      end
    end
  end

  describe "execute_sync/4 - synchronous execution" do
    test "executes successful source tool synchronously" do
      query = "sync test query"
      params = %{"format" => "json"}
      opts = [user_id: "sync_user", timeout: 5000]

      result = ToolExecutor.execute_sync("mock-success-source", query, params, opts)

      assert {:ok, completed_run} = result
      assert completed_run.tool_slug == "mock-success-source"
      assert completed_run.query == query
      assert completed_run.status == :completed
      assert completed_run.result["query"] == query
      assert completed_run.result["results"] == ["result1", "result2"]

      # Should still publish events even for sync execution
      assert_received {:run_status, :started, _}
      assert_received {:run_status, :completed, _}
    end

    test "executes provider tool synchronously" do
      query = "10.0.0.1"
      params = %{"depth" => 2}
      opts = [timeout: 5000]

      result = ToolExecutor.execute_sync("mock-success-provider", query, params, opts)

      assert {:ok, completed_run} = result
      assert completed_run.status == :completed
      assert completed_run.result["target"] == query
      assert completed_run.result["depth"] == 2
    end

    test "handles sync execution failure" do
      query = "sync failing query"
      opts = [timeout: 5000]

      result = ToolExecutor.execute_sync("mock-failing-source", query, %{}, opts)

      assert {:ok, failed_run} = result
      assert failed_run.status == :failed
      assert failed_run.error == "Mock failure for testing"
    end

    test "handles sync execution timeout" do
      # Use slow source with short timeout
      query = "timeout test"
      # 100ms timeout, but source takes 200ms
      opts = [timeout: 100]

      result = ToolExecutor.execute_sync("mock-slow-source", query, %{}, opts)

      # Should timeout and return the run in failed state
      assert {:ok, failed_run} = result
      assert failed_run.status == :failed
      assert failed_run.error =~ "timeout" or failed_run.error =~ "Timeout"
    end

    test "handles crashes in sync mode" do
      query = "sync crash test"
      opts = [timeout: 5000]

      result = ToolExecutor.execute_sync("mock-crashing-provider", query, %{}, opts)

      assert {:ok, failed_run} = result
      assert failed_run.status == :failed
      assert is_binary(failed_run.error)
    end

    test "returns error for non-existent tool in sync mode" do
      result = ToolExecutor.execute_sync("non-existent-sync-tool", "query", %{}, [])
      assert result == {:error, :tool_not_found}
    end
  end

  describe "PubSub event system" do
    test "publishes events to global execution topic" do
      # Already subscribed to "osint:execution" in setup
      query = "pubsub test"
      {:ok, run} = ToolExecutor.execute("mock-success-source", query, %{}, [])

      # Should receive events on global topic
      assert_receive {:run_status, :started, started_run}, 1000
      assert started_run.id == run.id

      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.id == run.id
    end

    test "publishes events to tool-specific topic" do
      Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:tool:mock-success-source")

      query = "tool-specific test"
      {:ok, run} = ToolExecutor.execute("mock-success-source", query, %{}, [])

      # Should receive events on tool-specific topic
      assert_receive {:run_status, :started, started_run}, 1000
      assert started_run.id == run.id
    end

    test "event payloads contain complete run information" do
      query = "event payload test"
      params = %{"detail" => "test"}
      opts = [user_id: "event_user"]

      {:ok, run} = ToolExecutor.execute("mock-success-source", query, params, opts)

      assert_receive {:run_status, :started, started_run}, 1000
      assert started_run.id == run.id
      assert started_run.tool_slug == "mock-success-source"
      assert started_run.query == query
      assert started_run.params == params
      assert started_run.user_id == "event_user"
      assert started_run.status == :running

      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.status == :completed
      assert completed_run.result != nil
      assert is_binary(completed_run.id)
      assert %DateTime{} = completed_run.completed_at
    end

    test "failed executions publish correct error information" do
      query = "error info test"
      {:ok, run} = ToolExecutor.execute("mock-failing-source", query, %{}, [])

      assert_receive {:run_status, :started, _}, 1000
      assert_receive {:run_status, :failed, failed_run}, 2000

      assert failed_run.id == run.id
      assert failed_run.status == :failed
      assert failed_run.error == "Mock failure for testing"
      assert failed_run.result == nil
      assert %DateTime{} = failed_run.completed_at
    end
  end

  describe "Task.Supervisor integration" do
    test "tasks run under Task.Supervisor" do
      # Verify supervisor is running
      assert Process.whereis(PrismaticOsintCore.TaskSupervisor) != nil

      query = "supervisor test"
      {:ok, run} = ToolExecutor.execute("mock-success-source", query, %{}, [])

      # Should complete successfully under supervision
      assert_receive {:run_status, :started, _}, 1000
      assert_receive {:run_status, :completed, completed_run}, 2000

      assert completed_run.status == :completed
    end

    test "supervisor isolates task failures" do
      # Crash one task
      {:ok, _crashing_run} = ToolExecutor.execute("mock-crashing-provider", "crash", %{}, [])
      assert_receive {:run_status, :started, _}, 1000
      assert_receive {:run_status, :failed, _}, 2000

      # Supervisor should still be available for new tasks
      {:ok, working_run} = ToolExecutor.execute("mock-success-source", "after crash", %{}, [])
      assert_receive {:run_status, :started, _}, 1000
      assert_receive {:run_status, :completed, completed_run}, 2000

      assert completed_run.id == working_run.id
      assert completed_run.status == :completed
    end
  end

  describe "error handling edge cases" do
    test "handles nil or empty parameters gracefully" do
      {:ok, run} = ToolExecutor.execute("mock-success-source", "test", nil, [])

      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.status == :completed
      # Should be normalized to empty map
      assert completed_run.params == %{}
    end

    test "handles malformed tool slugs" do
      result = ToolExecutor.execute("", "query", %{}, [])
      assert result == {:error, :tool_not_found}

      result = ToolExecutor.execute(nil, "query", %{}, [])
      assert result == {:error, :tool_not_found}
    end

    test "handles unicode queries and parameters" do
      query = "测试查询 🔍"
      params = %{"locale" => "zh-CN", "special" => "émoji: 🎯"}

      {:ok, run} = ToolExecutor.execute("mock-success-source", query, params, [])

      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.query == query
      assert completed_run.params == params
      assert completed_run.result["query"] == query
    end

    test "handles large parameter payloads" do
      large_params = %{
        "data" => Enum.map(1..100, fn i -> %{"item_#{i}" => "value_#{i}"} end),
        "metadata" => %{"size" => "large", "processed" => DateTime.utc_now()}
      }

      {:ok, run} = ToolExecutor.execute("mock-success-source", "large params", large_params, [])

      assert_receive {:run_status, :completed, completed_run}, 2000
      assert completed_run.params == large_params
    end
  end

  describe "integration with ToolRunStore" do
    test "creates and updates runs correctly in store" do
      query = "store integration test"
      {:ok, run} = ToolExecutor.execute("mock-success-source", query, %{}, user_id: "store_user")

      # Verify run exists in store
      {:ok, stored_run} = ToolRunStore.get_run(run.id)
      assert stored_run.id == run.id
      assert stored_run.status == :pending

      # Wait for completion
      assert_receive {:run_status, :completed, _}, 2000

      # Verify store was updated
      {:ok, updated_stored_run} = ToolRunStore.get_run(run.id)
      assert updated_stored_run.status == :completed
      assert updated_stored_run.result != nil
    end

    test "persists run history for user queries" do
      user_id = "history_user"
      tool_slug = "mock-success-source"

      # Execute multiple runs
      for i <- 1..3 do
        {:ok, _run} = ToolExecutor.execute(tool_slug, "query #{i}", %{}, user_id: user_id)
        assert_receive {:run_status, :completed, _}, 2000
      end

      # Verify history is stored
      {:ok, history} = ToolRunStore.get_history(tool_slug, user_id)
      assert length(history) == 3

      # All should be completed
      assert Enum.all?(history, fn run -> run.status == :completed end)
      assert Enum.all?(history, fn run -> run.user_id == user_id end)
      assert Enum.all?(history, fn run -> run.tool_slug == tool_slug end)
    end
  end
end
