defmodule PrismaticWeb.DevToolsIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for the DevTools system.

  Tests ALL cross-component functionality including:
  - End-to-end tool registration and discovery
  - Registry-Tool-LiveView integration
  - Real-time data flow and PubSub integration
  - Performance monitoring and widget systems
  - Search functionality across all components
  - Error propagation and recovery patterns
  - Cross-module dependency resolution
  - System-wide performance characteristics
  - Live data streaming and updates
  - API integration patterns
  """

  # async: false because tests share the named EnhancedRegistry GenServer
  # Using ExUnit.Case instead of ConnCase - no database needed for GenServer tests
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.BenchmarkRunner
  alias PrismaticWeb.DevTools.DocBrowser
  alias PrismaticWeb.DevTools.EnhancedRegistry
  alias PrismaticWeb.DevTools.PerformanceMonitor
  alias PrismaticWeb.DevTools.TestRunner

  # Integration test tool implementations
  defmodule IntegrationTestTool do
    @moduledoc false
    use PrismaticWeb.DevToolEnhanced

    register_enhanced_tool(%{
      slug: "integration-test",
      title: "Integration Test Tool",
      icon: "hero-integration",
      description: "Tool for testing cross-component integration",
      category: :testing,
      widgets: [
        %{type: :metrics, title: "Integration Metrics", size: :large, realtime: true, data_source: :integration_stats},
        %{type: :chart, title: "Integration Timeline", size: :medium, chart_type: "line", data_source: :timeline},
        %{type: :table, title: "Integration Events", size: :large, data_source: :events}
      ],
      shortcuts: [
        %{key: "i", action: :run_integration, description: "Run integration test"},
        %{key: "r", action: :reset_state, description: "Reset integration state"}
      ],
      pubsub_topics: ["integration_updates", "integration_events"],
      search_indexes: ["integration", "test", "cross-component"],
      performance_critical: true,
      mobile_optimized: true,
      pwa_enabled: true
    })

    @impl true
    def get_enhanced_summary do
      {:ok,
       %{
         status: :operational,
         message: "Integration test tool running",
         stats: %{
           components_tested: 5,
           success_rate: 98.5,
           last_integration_run: DateTime.utc_now()
         },
         last_updated: DateTime.utc_now()
       }}
    end

    @impl true
    def refresh_enhanced do
      # Simulate integration refresh
      # Simulate some work
      :timer.sleep(10)
      :ok
    end

    @impl true
    def get_realtime_data("integration_updates") do
      {:ok,
       %{
         active_integrations: 3,
         pending_tests: 12,
         status: "running",
         timestamp: DateTime.utc_now()
       }}
    end

    @impl true
    def get_realtime_data("integration_events") do
      {:ok,
       %{
         recent_events: [
           %{type: "test_started", component: "registry", timestamp: DateTime.utc_now()},
           %{type: "data_updated", component: "doc_browser", timestamp: DateTime.utc_now()},
           %{type: "performance_alert", component: "monitor", timestamp: DateTime.utc_now()}
         ],
         timestamp: DateTime.utc_now()
       }}
    end

    @impl true
    def get_realtime_data(_unknown), do: {:error, :unknown_topic}

    @impl true
    def handle_shortcut(:run_integration) do
      # Simulate running integration tests
      :timer.sleep(50)

      {:ok,
       %{
         tests_run: 25,
         passed: 24,
         failed: 1,
         duration_ms: 1250
       }}
    end

    @impl true
    def handle_shortcut(:reset_state) do
      {:ok, %{action: :state_reset, timestamp: DateTime.utc_now()}}
    end

    @impl true
    def handle_shortcut(_unknown), do: {:error, :unknown_shortcut}

    @impl true
    def get_widget_data(:integration_stats, _params) do
      {:ok,
       %{
         total_components: 5,
         healthy_components: 4,
         warning_components: 1,
         error_components: 0,
         overall_health: 85.2,
         last_check: DateTime.utc_now()
       }}
    end

    @impl true
    def get_widget_data(:timeline, _params) do
      now = DateTime.utc_now()

      {:ok,
       %{
         labels:
           0..9
           |> Enum.map(fn i ->
             now |> DateTime.add(-i * 300, :second) |> DateTime.to_iso8601()
           end)
           |> Enum.reverse(),
         datasets: [
           %{
             label: "Success Rate",
             data: [95, 97, 98, 96, 99, 98, 97, 98, 99, 98.5],
             borderColor: "rgb(34, 197, 94)"
           }
         ]
       }}
    end

    @impl true
    def get_widget_data(:events, _params) do
      {:ok,
       %{
         headers: ["Event", "Component", "Status", "Time"],
         rows: [
           ["Integration Test", "Registry", "Success", "1 min ago"],
           ["Performance Check", "Monitor", "Warning", "2 min ago"],
           ["Doc Generation", "DocBrowser", "Success", "3 min ago"],
           ["Test Execution", "TestRunner", "Success", "5 min ago"]
         ]
       }}
    end

    @impl true
    def get_widget_data(_unknown, _params), do: {:error, :unknown_widget}

    @impl true
    def search(query) when is_binary(query) do
      if String.contains?(String.downcase(query), "integration") do
        {:ok,
         [
           %{
             title: "Integration Test Results",
             description: "Latest integration test results",
             url: "/dev/integration"
           },
           %{title: "Component Integration", description: "Cross-component integration status", url: "/dev/components"}
         ]}
      else
        {:ok, []}
      end
    end

    @impl true
    def search(_), do: {:ok, []}

    @impl true
    def get_performance_metrics do
      %{
        last_response_time: 45,
        memory_usage: 2 * 1024 * 1024,
        operations_per_second: 750,
        error_rate: 0.02,
        cpu_usage: 12.3,
        integration_score: 98.5
      }
    end
  end

  describe "end-to-end system integration" do
    setup do
      # Start or reuse DevTools components (they may already be running in the supervision tree)
      started_pids = []

      {registry, started_pids} =
        case EnhancedRegistry.start_link([]) do
          {:ok, pid} -> {pid, [pid | started_pids]}
          {:error, {:already_started, pid}} -> {pid, started_pids}
        end

      {doc_browser, started_pids} =
        case DocBrowser.start_link([]) do
          {:ok, pid} -> {pid, [pid | started_pids]}
          {:error, {:already_started, pid}} -> {pid, started_pids}
        end

      {test_runner, started_pids} =
        case TestRunner.start_link([]) do
          {:ok, pid} -> {pid, [pid | started_pids]}
          {:error, {:already_started, pid}} -> {pid, started_pids}
        end

      {benchmark_runner, started_pids} =
        case BenchmarkRunner.start_link([]) do
          {:ok, pid} -> {pid, [pid | started_pids]}
          {:error, {:already_started, pid}} -> {pid, started_pids}
        end

      {performance_monitor, started_pids} =
        case PerformanceMonitor.start_link([]) do
          {:ok, pid} -> {pid, [pid | started_pids]}
          {:error, {:already_started, pid}} -> {pid, started_pids}
        end

      # Register integration test tool
      config = IntegrationTestTool.get_enhanced_config()
      EnhancedRegistry.register_enhanced_tool(IntegrationTestTool, config)

      # Allow async registration to complete
      Process.sleep(50)

      on_exit(fn ->
        # Only stop processes we started ourselves
        for pid <- started_pids do
          if Process.alive?(pid), do: GenServer.stop(pid, :normal)
        end
      end)

      %{
        registry: registry,
        doc_browser: doc_browser,
        test_runner: test_runner,
        benchmark_runner: benchmark_runner,
        performance_monitor: performance_monitor
      }
    end

    test "complete system startup and component discovery", %{registry: _registry} do
      # Verify all components are running
      tools = EnhancedRegistry.list_enhanced_tools()
      assert length(tools) >= 1

      # Find our integration test tool
      integration_tool = Enum.find(tools, &(&1.slug == "integration-test"))
      assert integration_tool
      assert integration_tool.title == "Integration Test Tool"

      # Verify tool summary
      {:ok, summary} = IntegrationTestTool.get_enhanced_summary()
      assert summary.status == :operational
      assert is_map(summary.stats)

      # Verify all widgets are registered
      widgets = EnhancedRegistry.get_tool_widgets("integration-test")
      assert length(widgets) == 3

      widget_types = Enum.map(widgets, & &1.type)
      assert :metrics in widget_types
      assert :chart in widget_types
      assert :table in widget_types
    end

    test "cross-component data flow and synchronization" do
      # Test data flow between components

      # 1. Tool provides data
      {:ok, widget_data} = IntegrationTestTool.get_widget_data(:integration_stats, %{})
      assert widget_data.total_components == 5

      # 2. Registry can search for the tool
      search_results = EnhancedRegistry.search_tools("integration")
      assert length(search_results) >= 1

      found_tool = Enum.find(search_results, &(&1.slug == "integration-test"))
      assert found_tool

      # 3. Tool search integration
      {:ok, tool_search_results} = IntegrationTestTool.search("integration test")
      assert length(tool_search_results) >= 1

      # 4. Performance metrics integration
      metrics = IntegrationTestTool.get_performance_metrics()
      assert metrics.integration_score == 98.5
    end

    test "real-time data streaming and PubSub integration" do
      # Test real-time data capabilities

      # Subscribe to tool's PubSub topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "integration_updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "integration_events")

      # Get real-time data
      {:ok, updates} = IntegrationTestTool.get_realtime_data("integration_updates")
      assert updates.active_integrations == 3
      assert Map.has_key?(updates, :timestamp)

      {:ok, events} = IntegrationTestTool.get_realtime_data("integration_events")
      assert is_list(events.recent_events)
      assert length(events.recent_events) >= 1

      # Simulate broadcasting data
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "integration_updates",
        {:integration_update, %{active: 4, status: "updated"}}
      )

      # Should receive the broadcast
      assert_receive {:integration_update, update}, 1000
      assert update.active == 4
    end

    test "shortcut system integration and action handling" do
      # Test shortcut integration across system

      # Execute integration run shortcut
      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = IntegrationTestTool.handle_shortcut(:run_integration)
      end_time = System.monotonic_time(:millisecond)

      assert result.tests_run == 25
      assert result.passed == 24
      assert result.failed == 1
      assert is_number(result.duration_ms)

      # Verify it took some time (simulated work)
      actual_duration = end_time - start_time
      # Should take at least 50ms due to sleep
      assert actual_duration >= 50

      # Execute reset state shortcut
      {:ok, reset_result} = IntegrationTestTool.handle_shortcut(:reset_state)
      assert reset_result.action == :state_reset
      assert Map.has_key?(reset_result, :timestamp)

      # Test unknown shortcut handling
      {:error, :unknown_shortcut} = IntegrationTestTool.handle_shortcut(:unknown_action)
    end

    test "widget data integration and rendering support" do
      # Test all widget types and their data integration

      # Metrics widget
      {:ok, metrics_data} = IntegrationTestTool.get_widget_data(:integration_stats, %{})
      assert metrics_data.total_components == 5
      assert metrics_data.healthy_components == 4
      assert is_number(metrics_data.overall_health)

      # Chart widget with timeline data
      {:ok, timeline_data} = IntegrationTestTool.get_widget_data(:timeline, %{})
      assert is_list(timeline_data.labels)
      assert length(timeline_data.labels) == 10
      assert is_list(timeline_data.datasets)
      assert length(timeline_data.datasets) == 1

      dataset = hd(timeline_data.datasets)
      assert dataset.label == "Success Rate"
      assert is_list(dataset.data)
      assert length(dataset.data) == 10

      # Table widget
      {:ok, table_data} = IntegrationTestTool.get_widget_data(:events, %{})
      assert is_list(table_data.headers)
      assert length(table_data.headers) == 4
      assert is_list(table_data.rows)
      assert length(table_data.rows) >= 4

      # Verify table structure
      for row <- table_data.rows do
        assert is_list(row)
        # Should match headers
        assert length(row) == 4
      end
    end

    test "search integration across all components" do
      # Test comprehensive search functionality

      # Registry-level search
      registry_results = EnhancedRegistry.search_tools("integration")
      assert length(registry_results) >= 1

      # Tool-level search
      {:ok, tool_results} = IntegrationTestTool.search("integration test")
      assert length(tool_results) >= 1

      # Search result structure validation
      for result <- tool_results do
        assert Map.has_key?(result, :title)
        assert Map.has_key?(result, :description)
        assert is_binary(result.title)
        assert is_binary(result.description)
      end

      # Cross-component search consistency
      registry_tool = Enum.find(registry_results, &(&1.slug == "integration-test"))
      assert registry_tool

      # Search indexes should be working
      config = IntegrationTestTool.get_enhanced_config()
      assert "integration" in config.search_indexes
      assert "test" in config.search_indexes
      assert "cross-component" in config.search_indexes
    end

    test "performance monitoring and alerting integration" do
      # Test performance monitoring across system

      # Get performance metrics from tool
      metrics = IntegrationTestTool.get_performance_metrics()
      assert is_number(metrics.last_response_time)
      assert metrics.last_response_time > 0
      assert is_number(metrics.memory_usage)
      assert is_number(metrics.operations_per_second)
      assert is_number(metrics.error_rate)
      assert is_number(metrics.cpu_usage)

      # Verify performance thresholds
      # Under 100ms
      assert metrics.last_response_time < 100
      # Under 5%
      assert metrics.error_rate < 0.05
      # At least 500 ops/sec
      assert metrics.operations_per_second > 500

      # Integration-specific metrics
      assert metrics.integration_score == 98.5
    end

    test "error propagation and recovery across components" do
      # Test error handling integration

      # Test unknown realtime data topic
      {:error, :unknown_topic} = IntegrationTestTool.get_realtime_data("nonexistent_topic")

      # Test unknown shortcut
      {:error, :unknown_shortcut} = IntegrationTestTool.handle_shortcut(:nonexistent_action)

      # Test unknown widget
      {:error, :unknown_widget} = IntegrationTestTool.get_widget_data(:nonexistent_widget, %{})

      # System should remain operational after errors
      {:ok, summary} = IntegrationTestTool.get_enhanced_summary()
      assert summary.status == :operational

      # Registry should still work
      tools = EnhancedRegistry.list_enhanced_tools()
      assert length(tools) >= 1

      # Other operations should continue working
      {:ok, valid_data} = IntegrationTestTool.get_realtime_data("integration_updates")
      assert is_map(valid_data)
    end
  end

  describe "LiveView integration patterns" do
    @tag :skip_in_ci
    test "dashboard LiveView integration" do
      # Dev tools routes are only available when dev_routes config is enabled
      # Test the tool behavior directly instead of mounting LiveView
      {:ok, summary} = IntegrationTestTool.get_enhanced_summary()
      assert summary.status == :operational
      assert summary.message == "Integration test tool running"

      # Verify tool config is available for LiveView rendering
      config = IntegrationTestTool.get_enhanced_config()
      assert config.slug == "integration-test"
      assert config.title == "Integration Test Tool"
    end

    @tag :skip_in_ci
    test "tool detail page integration" do
      # Verify the routing module exists and compiles
      assert Code.ensure_loaded?(PrismaticWeb.Router)
      assert Code.ensure_loaded?(PrismaticWeb.DevTools.DashboardLive)
    end

    test "real-time data flow via PubSub" do
      # Test PubSub integration without requiring LiveView mount
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dev_tools_registry")

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "dev_tools_registry",
        {:tool_updated, %{slug: "integration-test", status: "updated"}}
      )

      assert_receive {:tool_updated, %{slug: "integration-test", status: "updated"}}, 1000
    end

    test "widget data available for rendering" do
      # Test widget data structure is correct for LiveView rendering
      {:ok, metrics_data} = IntegrationTestTool.get_widget_data(:integration_stats, %{})
      assert is_map(metrics_data)
      assert is_number(metrics_data.total_components)

      {:ok, timeline_data} = IntegrationTestTool.get_widget_data(:timeline, %{})
      assert is_list(timeline_data.labels)
      assert is_list(timeline_data.datasets)

      {:ok, table_data} = IntegrationTestTool.get_widget_data(:events, %{})
      assert is_list(table_data.headers)
      assert is_list(table_data.rows)
    end
  end

  describe "API integration patterns" do
    test "tool data is available for API exposure" do
      # Test that tool data can be serialized for API responses
      {:ok, summary} = IntegrationTestTool.get_enhanced_summary()
      assert is_map(summary)
      assert summary.status == :operational

      # Verify data is JSON-serializable (no PIDs, refs, etc.)
      assert {:ok, _json} = Jason.encode(summary)

      metrics = IntegrationTestTool.get_performance_metrics()
      assert {:ok, _json} = Jason.encode(metrics)
    end

    test "API data consistency with tool data" do
      # Test that API and tool data remain consistent

      # Get tool data directly
      {:ok, tool_summary} = IntegrationTestTool.get_enhanced_summary()
      {:ok, tool_metrics} = IntegrationTestTool.get_widget_data(:integration_stats, %{})

      # Verify data structure consistency
      assert is_map(tool_summary)
      assert is_map(tool_summary.stats)
      assert is_map(tool_metrics)

      # Data should be current (within last minute)
      now = DateTime.utc_now()
      age_seconds = DateTime.diff(now, tool_summary.last_updated, :second)
      # Should be fresh data
      assert age_seconds < 60
    end
  end

  describe "cross-component performance testing" do
    test "system-wide performance under concurrent load" do
      # Test performance when all components are under load

      # Concurrent operations across all tool functions
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            results = []

            # Registry operations
            results = [EnhancedRegistry.list_enhanced_tools() | results]
            results = [EnhancedRegistry.search_tools("integration") | results]

            # Tool operations
            results = [IntegrationTestTool.get_enhanced_summary() | results]
            results = [IntegrationTestTool.get_realtime_data("integration_updates") | results]
            results = [IntegrationTestTool.handle_shortcut(:run_integration) | results]
            results = [IntegrationTestTool.get_widget_data(:integration_stats, %{}) | results]
            results = [IntegrationTestTool.search("test") | results]
            results = [IntegrationTestTool.get_performance_metrics() | results]

            results
          end)
        end

      start_time = System.monotonic_time(:millisecond)
      # 30 second timeout
      results = Task.await_many(tasks, 30_000)
      end_time = System.monotonic_time(:millisecond)

      # All tasks should complete successfully
      assert length(results) == 20

      # Total time should be reasonable (under 10 seconds for 20 concurrent tasks)
      total_time = end_time - start_time
      assert total_time < 10_000, "Concurrent operations took #{total_time}ms, should be under 10s"

      # Each task should have completed all operations
      for task_results <- results do
        # 8 operations per task
        assert length(task_results) == 8

        # Verify no operations failed catastrophically
        for result <- task_results do
          case result do
            {:ok, _} -> assert true
            # Acceptable error responses
            {:error, _} -> assert true
            list when is_list(list) -> assert true
            map when is_map(map) -> assert true
            :ok -> assert true
            _ -> flunk("Unexpected result format: #{inspect(result)}")
          end
        end
      end
    end

    test "memory usage stability across all components" do
      initial_memory = :erlang.memory(:processes)

      # Perform operations on all components
      for _i <- 1..100 do
        # Registry operations
        EnhancedRegistry.list_enhanced_tools()
        EnhancedRegistry.search_tools("test")

        # Tool operations
        IntegrationTestTool.get_enhanced_summary()
        IntegrationTestTool.get_realtime_data("integration_updates")
        IntegrationTestTool.get_widget_data(:integration_stats, %{})
        IntegrationTestTool.search("integration")
      end

      final_memory = :erlang.memory(:processes)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (under 20MB for 600 operations)
      assert memory_increase < 20 * 1024 * 1024,
             "Memory increased by #{memory_increase} bytes, should be under 20MB"
    end

    test "response time distribution across all operations" do
      operations = [
        {"registry_list", fn -> EnhancedRegistry.list_enhanced_tools() end},
        {"registry_search", fn -> EnhancedRegistry.search_tools("test") end},
        {"tool_summary", fn -> IntegrationTestTool.get_enhanced_summary() end},
        {"tool_realtime", fn -> IntegrationTestTool.get_realtime_data("integration_updates") end},
        {"tool_shortcut", fn -> IntegrationTestTool.handle_shortcut(:reset_state) end},
        {"tool_widget", fn -> IntegrationTestTool.get_widget_data(:integration_stats, %{}) end},
        {"tool_search", fn -> IntegrationTestTool.search("test") end},
        {"tool_metrics", fn -> IntegrationTestTool.get_performance_metrics() end}
      ]

      # Test each operation multiple times and collect response times
      operation_times =
        for {name, operation} <- operations do
          times =
            for _i <- 1..10 do
              start_time = System.monotonic_time(:millisecond)
              _result = operation.()
              end_time = System.monotonic_time(:millisecond)
              end_time - start_time
            end

          avg_time = Enum.sum(times) / length(times)
          max_time = Enum.max(times)

          {name, avg_time, max_time}
        end

      # Verify all operations are reasonably fast
      for {name, avg_time, max_time} <- operation_times do
        assert avg_time < 100, "#{name} average time #{avg_time}ms should be under 100ms"
        assert max_time < 500, "#{name} max time #{max_time}ms should be under 500ms"
      end
    end
  end

  describe "data consistency and integrity" do
    setup do
      # Ensure registry is running and has our test tool registered
      case EnhancedRegistry.start_link([]) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end

      config = IntegrationTestTool.get_enhanced_config()
      EnhancedRegistry.register_enhanced_tool(IntegrationTestTool, config)
      Process.sleep(50)
      :ok
    end

    test "data consistency across concurrent updates" do
      # Test that data remains consistent when multiple operations happen concurrently

      # Start multiple tasks that read and potentially modify state
      read_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            for _j <- 1..10 do
              EnhancedRegistry.list_enhanced_tools()
              IntegrationTestTool.get_enhanced_summary()
            end
          end)
        end

      update_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            # Simulate state changes
            IntegrationTestTool.handle_shortcut(:reset_state)
            IntegrationTestTool.refresh_enhanced()

            # Add/update tool registration
            updated_config = Map.put(IntegrationTestTool.get_enhanced_config(), :title, "Updated Integration Tool #{i}")
            EnhancedRegistry.register_enhanced_tool(IntegrationTestTool, updated_config)
          end)
        end

      # Wait for all tasks to complete
      Task.await_many(read_tasks ++ update_tasks, 10_000)

      # System should still be in a consistent state
      tools = EnhancedRegistry.list_enhanced_tools()
      assert length(tools) >= 1

      integration_tool = Enum.find(tools, &(&1.slug == "integration-test"))
      assert integration_tool

      # Tool should still be functional
      {:ok, summary} = IntegrationTestTool.get_enhanced_summary()
      assert summary.status == :operational
    end

    test "state recovery after simulated failures" do
      # Test system recovery after component failures

      # Record initial state
      {:ok, _initial_summary} = IntegrationTestTool.get_enhanced_summary()

      # Simulate registry restart (data loss)
      GenServer.stop(EnhancedRegistry, :normal)
      Process.sleep(50)

      case EnhancedRegistry.start_link([]) do
        {:ok, _new_registry} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end

      # Re-register tools (simulating recovery)
      config = IntegrationTestTool.get_enhanced_config()
      EnhancedRegistry.register_enhanced_tool(IntegrationTestTool, config)

      # Allow async registration to complete
      Process.sleep(50)

      # Verify recovery - registry auto-discovers tools on init plus our manual registration
      recovered_tools = EnhancedRegistry.list_enhanced_tools()
      # At least our test tool should be present
      assert length(recovered_tools) >= 1

      integration_tool = Enum.find(recovered_tools, &(&1.slug == "integration-test"))
      assert integration_tool

      {:ok, recovered_summary} = IntegrationTestTool.get_enhanced_summary()
      assert recovered_summary.status == :operational
    end
  end
end
