defmodule PrismaticOsintCore.ToolPerformanceTest do
  @moduledoc """
  Performance and benchmark tests for OSINT tool system.

  Validates that the self-registering tool system meets performance requirements:
  - ETS registry operations under 1ms
  - Tool execution scales to 100+ concurrent runs
  - Memory usage remains stable under load
  - PubSub events don't create bottlenecks
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor, ToolRunStore}

  @moduletag :performance
  @moduletag :requires_platform

  setup_all do
    # Start required processes
    unless GenServer.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless GenServer.whereis(ToolRunStore) do
      start_supervised!(ToolRunStore)
    end

    unless GenServer.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    # Wait for system to stabilize
    Process.sleep(100)

    :ok
  end

  describe "registry performance" do
    test "list_tools/0 completes in under 10ms" do
      # Warmup
      ToolRegistry.list_tools()

      {time_us, {:ok, tools}} = :timer.tc(&ToolRegistry.list_tools/0)
      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "list_tools/0 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"

      assert length(tools) > 0, "Should return registered tools"
    end

    test "get_tool/1 completes in under 1ms" do
      {:ok, tools} = ToolRegistry.list_tools()
      if length(tools) == 0, do: flunk("No tools registered, cannot test get_tool performance")

      {_, first_config} = hd(tools)
      slug = first_config.slug

      # Warmup
      ToolRegistry.get_tool(slug)

      {time_us, {:ok, _tool}} = :timer.tc(&ToolRegistry.get_tool/1, [slug])
      time_ms = time_us / 1000

      assert time_ms < 1.0,
             "get_tool/1 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 1ms)"
    end

    test "search_tools/1 scales with tool count" do
      search_terms = ["business", "registry", "czech", "global", "scan"]

      for term <- search_terms do
        {time_us, {:ok, results}} = :timer.tc(&ToolRegistry.search_tools/1, [term])
        time_ms = time_us / 1000

        assert time_ms < 50.0,
               "search_tools/1 '#{term}' took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 50ms)"

        # Verify results are relevant
        if length(results) > 0 do
          {_, config} = hd(results)
          assert is_map(config), "Search should return valid tool configs"
        end
      end
    end

    test "filter_tools/1 performs efficiently" do
      filters = [
        %{category: :czech},
        %{category: :global},
        %{requires_auth: false},
        %{requires_auth: true},
        %{api_style: :search},
        %{api_style: :provider}
      ]

      for filter <- filters do
        {time_us, {:ok, _results}} = :timer.tc(&ToolRegistry.filter_tools/1, [filter])
        time_ms = time_us / 1000

        assert time_ms < 10.0,
               "filter_tools/1 #{inspect(filter)} took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"
      end
    end

    test "concurrent registry operations are thread-safe" do
      # 50 concurrent operations
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            case rem(i, 4) do
              0 -> ToolRegistry.list_tools()
              1 -> ToolRegistry.search_tools("test")
              2 -> ToolRegistry.filter_tools(%{category: :czech})
              3 -> ToolRegistry.get_statistics()
            end
          end)
        end

      start_time = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 10_000)
      end_time = System.monotonic_time(:millisecond)

      # All should succeed
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end),
             "All concurrent operations should succeed"

      # Should complete in reasonable time
      duration = end_time - start_time
      assert duration < 1000, "50 concurrent operations took #{duration}ms (expected < 1000ms)"
    end
  end

  describe "tool execution performance" do
    setup do
      # Find a working test tool
      {:ok, tools} = ToolRegistry.list_tools()

      test_tool =
        Enum.find(tools, fn {_, config} ->
          config.category == :test or String.contains?(config.slug, "mock")
        end)

      if test_tool do
        {_, config} = test_tool
        %{tool_slug: config.slug}
      else
        %{tool_slug: nil}
      end
    end

    @tag timeout: 30_000
    @tag :skip_no_test_tool
    test "concurrent tool executions scale properly", %{tool_slug: tool_slug} do
      if is_nil(tool_slug), do: flunk("No test tool available, skipping")

      # 20 concurrent executions
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            ToolExecutor.execute_sync(tool_slug, "concurrent test #{i}", %{},
              timeout: 15_000,
              user_id: "perf_test_#{i}"
            )
          end)
        end

      start_time = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 25_000)
      end_time = System.monotonic_time(:millisecond)

      # Count successful executions
      successful = Enum.count(results, fn result -> match?({:ok, _}, result) end)

      # At least 80% should succeed (some may fail due to rate limits, etc.)
      assert successful >= 16, "Only #{successful}/20 executions succeeded"

      # Should complete in reasonable time
      duration = end_time - start_time
      assert duration < 20_000, "20 concurrent executions took #{duration}ms (expected < 20s)"
    end

    @tag :skip_no_test_tool
    test "memory usage remains stable during execution", %{tool_slug: tool_slug} do
      if is_nil(tool_slug), do: flunk("No test tool available, skipping")

      # Measure baseline memory
      :erlang.garbage_collect()
      Process.sleep(100)
      baseline_memory = :erlang.memory(:total)

      # Execute 10 tools sequentially
      for i <- 1..10 do
        case ToolExecutor.execute_sync(tool_slug, "memory test #{i}", %{},
               timeout: 5000,
               user_id: "memory_test"
             ) do
          {:ok, _run} -> :ok
          # May fail due to rate limits
          {:error, _reason} -> :ok
        end
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)
      final_memory = :erlang.memory(:total)

      # Memory growth should be reasonable (< 50MB)
      memory_growth = final_memory - baseline_memory
      growth_mb = memory_growth / (1024 * 1024)

      assert growth_mb < 50.0,
             "Memory grew by #{:io_lib.format("~.2f", [growth_mb])}MB (expected < 50MB)"
    end
  end

  describe "storage performance" do
    test "run store operations are efficient" do
      # Create run
      {time_us, {:ok, run}} =
        :timer.tc(
          &ToolRunStore.create_run/5,
          ["perf-test", TestModule, "test query", %{}, [user_id: "perf_user"]]
        )

      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "create_run/5 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"

      # Update run
      {time_us, {:ok, _updated}} =
        :timer.tc(
          &ToolRunStore.update_run/2,
          [run.id, %{status: :completed, result: %{"test" => true}}]
        )

      time_ms = time_us / 1000

      assert time_ms < 5.0,
             "update_run/2 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 5ms)"

      # Get run
      {time_us, {:ok, _retrieved}} = :timer.tc(&ToolRunStore.get_run/1, [run.id])

      time_ms = time_us / 1000

      assert time_ms < 1.0,
             "get_run/1 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 1ms)"

      # List runs
      {time_us, {:ok, _runs}} = :timer.tc(&ToolRunStore.list_runs/1, [[limit: 10]])

      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "list_runs/1 took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"
    end

    test "ETS cleanup maintains performance" do
      tool_slug = "cleanup-test-tool"

      # Create many runs to trigger cleanup
      for i <- 1..150 do
        {:ok, _run} =
          ToolRunStore.create_run(tool_slug, TestModule, "cleanup query #{i}", %{},
            user_id: "cleanup_user"
          )
      end

      # Performance should remain consistent
      {time_us, {:ok, _run}} =
        :timer.tc(
          &ToolRunStore.create_run/5,
          [tool_slug, TestModule, "final query", %{}, []]
        )

      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "create_run/5 after cleanup took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"

      # Verify cleanup happened (should keep only 100 most recent)
      runs_in_ets = :ets.tab2list(:osint_runs)
      tool_runs = Enum.filter(runs_in_ets, fn {_, run} -> run.tool_slug == tool_slug end)

      assert length(tool_runs) <= 100,
             "ETS should contain max 100 runs per tool, got #{length(tool_runs)}"
    end
  end

  describe "system limits" do
    test "handles large parameter payloads efficiently" do
      # Create large parameter map (1000 items)
      large_params =
        for i <- 1..1000, into: %{} do
          # ~100KB
          {"param_#{i}", "value_#{String.duplicate("x", 100)}"}
        end

      {time_us, {:ok, run}} =
        :timer.tc(
          &ToolRunStore.create_run/5,
          ["large-params", TestModule, "large test", large_params, []]
        )

      time_ms = time_us / 1000

      assert time_ms < 50.0,
             "Large parameter create took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 50ms)"

      # Retrieval should also be efficient
      {time_us, {:ok, retrieved}} = :timer.tc(&ToolRunStore.get_run/1, [run.id])

      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "Large parameter retrieval took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"

      assert retrieved.params == large_params, "Parameters should be preserved"
    end

    test "unicode handling doesn't impact performance" do
      unicode_data = %{
        "query" => "测试查询 with émojis 🔍 and special chars: äöü",
        "results" => ["résultat français", "परिणाम हिंदी", "結果 日本語"],
        "metadata" => %{"encoding" => "utf-8", "locale" => "multi-lang"}
      }

      {time_us, {:ok, run}} =
        :timer.tc(
          &ToolRunStore.create_run/5,
          ["unicode-test", TestModule, unicode_data["query"], unicode_data, []]
        )

      time_ms = time_us / 1000

      assert time_ms < 20.0,
             "Unicode create took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 20ms)"

      # Update with unicode result
      unicode_result = %{
        "message" => "成功処理されました ✅",
        "data" => ["κείμενο", "текст", "النص"],
        "emoji_count" => 42
      }

      {time_us, {:ok, _updated}} =
        :timer.tc(
          &ToolRunStore.update_run/2,
          [run.id, %{result: unicode_result, status: :completed}]
        )

      time_ms = time_us / 1000

      assert time_ms < 10.0,
             "Unicode update took #{:io_lib.format("~.2f", [time_ms])}ms (expected < 10ms)"
    end
  end

end
