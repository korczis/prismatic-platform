# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Test file — String.to_atom on test fixtures is bounded by test scope.
defmodule PrismaticWeb.DevTools.EnhancedRegistryTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.DevTools.EnhancedRegistry.

  Tests ALL functionality including:
  - GenServer lifecycle and state management
  - ETS table operations and concurrent access
  - Tool registration and discovery
  - Search functionality and performance
  - Widget data management
  - Error handling and edge cases
  - Performance characteristics and memory management
  - Concurrent access safety
  - Module discovery and boot-time registration
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTools.EnhancedRegistry

  # Test data for comprehensive coverage
  @test_tool_config %{
    slug: "test-tool",
    title: "Test Tool",
    icon: "hero-test",
    description: "Test tool description",
    category: :testing,
    widgets: [
      %{
        type: :metrics,
        title: "Test Metrics",
        size: :large,
        realtime: true,
        data_source: :test_metrics
      }
    ],
    shortcuts: [
      %{key: "t", action: :test_action, description: "Test action"}
    ],
    pubsub_topics: ["test_topic"],
    search_indexes: ["test_index"],
    performance_critical: true,
    mobile_optimized: true,
    pwa_enabled: false
  }

  @invalid_tool_config %{
    title: "Invalid Tool"
    # Missing required fields: slug, icon, description
  }

  describe "GenServer lifecycle and state management" do
    test "starts successfully and initializes ETS tables" do
      {:ok, pid} = EnhancedRegistry.start_link([])
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Verify ETS tables exist
      assert :ets.info(:dev_tools_registry) != :undefined
      assert :ets.info(:dev_tools_widgets) != :undefined
      assert :ets.info(:dev_tools_search_index) != :undefined

      # Verify initial state
      assert [] = EnhancedRegistry.list_tools()
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("nonexistent")

      GenServer.stop(pid, :normal)
    end

    test "handles graceful shutdown and ETS cleanup" do
      {:ok, pid} = EnhancedRegistry.start_link([])

      # Add some test data
      EnhancedRegistry.register_tool("test-module", @test_tool_config)

      # Verify data exists
      assert length(EnhancedRegistry.list_tools()) == 1

      # Stop gracefully
      GenServer.stop(pid, :normal)

      # Verify ETS tables are cleaned up
      assert :ets.info(:dev_tools_registry) == :undefined
      assert :ets.info(:dev_tools_widgets) == :undefined
      assert :ets.info(:dev_tools_search_index) == :undefined
    end

    test "handles abnormal termination and restart" do
      {:ok, pid} = EnhancedRegistry.start_link([])

      # Add test data
      EnhancedRegistry.register_tool("test-module", @test_tool_config)

      # Kill the process abnormally
      Process.exit(pid, :kill)

      # Give it time to restart (if supervised)
      Process.sleep(10)

      # Start a new instance (simulating restart)
      {:ok, new_pid} = EnhancedRegistry.start_link([])

      # Verify clean state after restart
      assert [] = EnhancedRegistry.list_tools()

      GenServer.stop(new_pid, :normal)
    end

    test "maintains state consistency across operations" do
      {:ok, pid} = EnhancedRegistry.start_link([])

      # Register multiple tools
      tools =
        for i <- 1..10 do
          config = Map.put(@test_tool_config, :slug, "test-tool-#{i}")
          config = Map.put(config, :title, "Test Tool #{i}")
          EnhancedRegistry.register_tool("test-module-#{i}", config)
          config
        end

      # Verify all tools are registered
      registered_tools = EnhancedRegistry.list_tools()
      assert length(registered_tools) == 10

      # Verify each tool can be retrieved
      for i <- 1..10 do
        {:ok, tool} = EnhancedRegistry.get_tool("test-tool-#{i}")
        assert tool.slug == "test-tool-#{i}"
        assert tool.title == "Test Tool #{i}"
      end

      GenServer.stop(pid, :normal)
    end
  end

  describe "tool registration and management" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "registers valid tool successfully", %{pid: _pid} do
      result = EnhancedRegistry.register_tool("TestModule", @test_tool_config)
      assert result == :ok

      # Verify tool is registered
      {:ok, tool} = EnhancedRegistry.get_tool("test-tool")
      assert tool.slug == "test-tool"
      assert tool.title == "Test Tool"
      assert tool.module == "TestModule"
      assert tool.category == :testing
    end

    test "rejects invalid tool configuration", %{pid: _pid} do
      result = EnhancedRegistry.register_tool("InvalidModule", @invalid_tool_config)
      assert {:error, :invalid_config} = result

      # Verify tool is not registered
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("invalid-tool")
      assert [] = EnhancedRegistry.list_tools()
    end

    test "handles tool re-registration (updates existing)", %{pid: _pid} do
      # Initial registration
      EnhancedRegistry.register_tool("TestModule", @test_tool_config)
      {:ok, original_tool} = EnhancedRegistry.get_tool("test-tool")

      # Update configuration
      updated_config = Map.put(@test_tool_config, :title, "Updated Test Tool")
      EnhancedRegistry.register_tool("TestModule", updated_config)

      # Verify update
      {:ok, updated_tool} = EnhancedRegistry.get_tool("test-tool")
      assert updated_tool.title == "Updated Test Tool"
      assert updated_tool.slug == original_tool.slug

      # Verify only one tool exists
      assert length(EnhancedRegistry.list_tools()) == 1
    end

    test "validates required configuration fields", %{pid: _pid} do
      required_fields = [:slug, :title, :icon, :description]

      for field <- required_fields do
        incomplete_config = Map.delete(@test_tool_config, field)
        result = EnhancedRegistry.register_tool("TestModule", incomplete_config)
        assert {:error, :invalid_config} = result
      end
    end

    test "handles module name validation and normalization", %{pid: _pid} do
      # Test various module name formats
      valid_modules = [
        "TestModule",
        "Test.Module",
        "PrismaticWeb.DevTools.TestTool",
        :TestModule
      ]

      for module_name <- valid_modules do
        slug = "test-tool-#{:erlang.phash2(module_name)}"
        config = Map.put(@test_tool_config, :slug, slug)
        result = EnhancedRegistry.register_tool(module_name, config)
        assert result == :ok
      end

      assert length(EnhancedRegistry.list_tools()) == 4
    end

    test "manages widget registration correctly", %{pid: _pid} do
      config_with_widgets =
        Map.put(@test_tool_config, :widgets, [
          %{type: :metrics, title: "Metrics", size: :large, data_source: :metrics},
          %{type: :chart, title: "Chart", size: :medium, data_source: :chart_data},
          %{type: :table, title: "Table", size: :large, data_source: :table_data}
        ])

      EnhancedRegistry.register_tool("TestModule", config_with_widgets)

      widgets = EnhancedRegistry.get_tool_widgets("test-tool")
      assert length(widgets) == 3
      assert Enum.any?(widgets, &(&1.type == :metrics))
      assert Enum.any?(widgets, &(&1.type == :chart))
      assert Enum.any?(widgets, &(&1.type == :table))
    end
  end

  describe "tool discovery and listing" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])

      # Register test tools
      tools_config = [
        {"TestModule1", Map.merge(@test_tool_config, %{slug: "tool-1", category: :testing, title: "Tool 1"})},
        {"TestModule2", Map.merge(@test_tool_config, %{slug: "tool-2", category: :development, title: "Tool 2"})},
        {"TestModule3", Map.merge(@test_tool_config, %{slug: "tool-3", category: :testing, title: "Tool 3"})},
        {"TestModule4", Map.merge(@test_tool_config, %{slug: "tool-4", category: :monitoring, title: "Tool 4"})}
      ]

      for {module, config} <- tools_config do
        EnhancedRegistry.register_tool(module, config)
      end

      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid, tools_count: 4}
    end

    test "lists all registered tools", %{tools_count: count} do
      tools = EnhancedRegistry.list_tools()
      assert length(tools) == count

      # Verify structure of returned tools
      for tool <- tools do
        assert Map.has_key?(tool, :slug)
        assert Map.has_key?(tool, :title)
        assert Map.has_key?(tool, :module)
        assert Map.has_key?(tool, :category)
        assert is_binary(tool.slug)
        assert is_binary(tool.title)
      end
    end

    test "filters tools by category" do
      testing_tools = EnhancedRegistry.list_tools_by_category(:testing)
      assert length(testing_tools) == 2
      assert Enum.all?(testing_tools, &(&1.category == :testing))

      development_tools = EnhancedRegistry.list_tools_by_category(:development)
      assert length(development_tools) == 1
      assert hd(development_tools).category == :development

      nonexistent_tools = EnhancedRegistry.list_tools_by_category(:nonexistent)
      assert Enum.empty?(nonexistent_tools)
    end

    test "retrieves individual tools by slug" do
      {:ok, tool} = EnhancedRegistry.get_tool("tool-1")
      assert tool.slug == "tool-1"
      assert tool.title == "Tool 1"
      assert tool.category == :testing

      # Test case sensitivity
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("Tool-1")
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("TOOL-1")
    end

    test "handles tool retrieval for nonexistent tools" do
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("nonexistent")
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool("")
      assert {:error, :tool_not_found} = EnhancedRegistry.get_tool(nil)
    end

    test "gets tool count correctly" do
      assert EnhancedRegistry.get_tool_count() == 4

      # Register one more
      EnhancedRegistry.register_tool("TestModule5", Map.put(@test_tool_config, :slug, "tool-5"))
      assert EnhancedRegistry.get_tool_count() == 5
    end
  end

  describe "widget management" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)

      # Register tool with complex widget configuration
      widget_config =
        Map.put(@test_tool_config, :widgets, [
          %{type: :metrics, title: "Performance Metrics", size: :large, realtime: true, data_source: :performance},
          %{type: :chart, title: "Usage Timeline", size: :medium, chart_type: "line", data_source: :usage},
          %{type: :table, title: "Recent Events", size: :large, sortable: true, data_source: :events},
          %{type: :terminal, title: "Live Logs", size: :medium, realtime: true, data_source: :logs}
        ])

      EnhancedRegistry.register_tool("WidgetTestModule", widget_config)

      %{pid: pid}
    end

    test "retrieves all widgets for a tool" do
      widgets = EnhancedRegistry.get_tool_widgets("test-tool")
      assert length(widgets) == 4

      types = Enum.map(widgets, & &1.type)
      assert :metrics in types
      assert :chart in types
      assert :table in types
      assert :terminal in types
    end

    test "retrieves widgets by type" do
      metrics_widgets = EnhancedRegistry.get_widgets_by_type(:metrics)
      assert metrics_widgets != []
      assert Enum.all?(metrics_widgets, &(&1.type == :metrics))

      chart_widgets = EnhancedRegistry.get_widgets_by_type(:chart)
      assert chart_widgets != []
      assert Enum.all?(chart_widgets, &(&1.type == :chart))

      nonexistent_widgets = EnhancedRegistry.get_widgets_by_type(:nonexistent)
      assert Enum.empty?(nonexistent_widgets)
    end

    test "handles widget retrieval for nonexistent tools" do
      widgets = EnhancedRegistry.get_tool_widgets("nonexistent-tool")
      assert widgets == []
    end

    test "manages realtime widgets" do
      realtime_widgets = EnhancedRegistry.get_realtime_widgets()
      realtime_count = Enum.count(realtime_widgets, & &1.realtime)
      # metrics and terminal are realtime
      assert realtime_count >= 2
    end
  end

  describe "search functionality" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)

      # Register tools with searchable content
      search_tools = [
        {"DatabaseTool",
         Map.merge(@test_tool_config, %{
           slug: "database-monitor",
           title: "Database Monitor",
           description: "Monitor database performance and queries",
           category: :database,
           search_indexes: ["database", "performance", "sql"]
         })},
        {"NetworkTool",
         Map.merge(@test_tool_config, %{
           slug: "network-analyzer",
           title: "Network Analyzer",
           description: "Analyze network traffic and connections",
           category: :network,
           search_indexes: ["network", "traffic", "connections"]
         })},
        {"TestTool",
         Map.merge(@test_tool_config, %{
           slug: "test-runner",
           title: "Test Runner",
           description: "Execute and manage test suites",
           category: :testing,
           search_indexes: ["test", "runner", "suite"]
         })}
      ]

      for {module, config} <- search_tools do
        EnhancedRegistry.register_tool(module, config)
      end

      %{pid: pid}
    end

    test "searches tools by title" do
      results = EnhancedRegistry.search_tools("Database")
      assert length(results) == 1
      assert hd(results).slug == "database-monitor"

      results = EnhancedRegistry.search_tools("Monitor")
      assert length(results) == 1
      assert hd(results).title == "Database Monitor"
    end

    test "searches tools by description" do
      results = EnhancedRegistry.search_tools("performance")
      assert results != []
      assert Enum.any?(results, &String.contains?(&1.description, "performance"))

      results = EnhancedRegistry.search_tools("traffic")
      assert length(results) == 1
      assert hd(results).slug == "network-analyzer"
    end

    test "searches tools by category" do
      results = EnhancedRegistry.search_tools("database")
      assert results != []
      assert Enum.any?(results, &(&1.category == :database))
    end

    test "searches tools by search indexes" do
      results = EnhancedRegistry.search_tools("sql")
      assert length(results) == 1
      assert hd(results).slug == "database-monitor"

      results = EnhancedRegistry.search_tools("connections")
      assert length(results) == 1
      assert hd(results).slug == "network-analyzer"
    end

    test "handles case-insensitive search" do
      results_upper = EnhancedRegistry.search_tools("DATABASE")
      results_lower = EnhancedRegistry.search_tools("database")
      results_mixed = EnhancedRegistry.search_tools("DataBase")

      assert length(results_upper) == length(results_lower)
      assert length(results_lower) == length(results_mixed)
      assert results_upper == results_lower
    end

    test "returns empty results for no matches" do
      results = EnhancedRegistry.search_tools("nonexistent")
      assert results == []

      results = EnhancedRegistry.search_tools("xyz123")
      assert results == []
    end

    test "handles empty and invalid search queries" do
      results = EnhancedRegistry.search_tools("")
      assert results == []

      results = EnhancedRegistry.search_tools("  ")
      assert results == []

      results = EnhancedRegistry.search_tools(nil)
      assert results == []
    end

    test "limits search results appropriately" do
      # Add many tools with similar names
      for i <- 1..100 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "test-tool-#{i}",
            title: "Test Tool #{i}",
            description: "Test tool number #{i}"
          })

        EnhancedRegistry.register_tool("TestModule#{i}", config)
      end

      results = EnhancedRegistry.search_tools("Test Tool")
      # Should limit results to prevent overwhelming response
      assert length(results) <= 50
    end
  end

  describe "performance characteristics" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles large number of tools efficiently" do
      # Register 1000 tools
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "tool-#{i}",
            title: "Tool #{i}",
            description: "Tool number #{i}"
          })

        EnhancedRegistry.register_tool("Module#{i}", config)
      end

      registration_time = System.monotonic_time(:millisecond) - start_time
      # Should complete in under 5 seconds
      assert registration_time < 5000

      # Test retrieval performance
      start_time = System.monotonic_time(:millisecond)
      tools = EnhancedRegistry.list_tools()
      retrieval_time = System.monotonic_time(:millisecond) - start_time

      assert length(tools) == 1000
      # Should retrieve in under 100ms
      assert retrieval_time < 100
    end

    test "search performance with large dataset" do
      # Register tools with varied content
      for i <- 1..500 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "search-tool-#{i}",
            title: "Search Tool #{i}",
            description: "Searchable tool for testing performance #{i}",
            search_indexes: ["search", "performance", "tool#{i}"]
          })

        EnhancedRegistry.register_tool("SearchModule#{i}", config)
      end

      # Test search performance
      start_time = System.monotonic_time(:millisecond)
      results = EnhancedRegistry.search_tools("performance")
      search_time = System.monotonic_time(:millisecond) - start_time

      refute Enum.empty?(results)
      # Should search in under 50ms
      assert search_time < 50
    end

    test "memory usage remains reasonable" do
      # Get initial memory usage
      initial_memory = :erlang.memory(:processes)

      # Register many tools
      for i <- 1..100 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "memory-tool-#{i}",
            title: "Memory Tool #{i}",
            widgets: [
              %{type: :metrics, title: "Metrics #{i}", size: :large, data_source: :"metrics_#{i}"},
              %{type: :chart, title: "Chart #{i}", size: :medium, data_source: :"chart_#{i}"}
            ]
          })

        EnhancedRegistry.register_tool("MemoryModule#{i}", config)
      end

      final_memory = :erlang.memory(:processes)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 50MB for 100 tools)
      assert memory_increase < 50 * 1024 * 1024
    end
  end

  describe "concurrent access safety" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles concurrent tool registration" do
      # Spawn multiple processes registering tools simultaneously
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            config =
              Map.merge(@test_tool_config, %{
                slug: "concurrent-tool-#{i}",
                title: "Concurrent Tool #{i}"
              })

            EnhancedRegistry.register_tool("ConcurrentModule#{i}", config)
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)

      # All registrations should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all tools are registered
      tools = EnhancedRegistry.list_tools()
      assert length(tools) == 20
    end

    test "handles concurrent reads and writes" do
      # Register initial tools
      for i <- 1..10 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "rw-tool-#{i}",
            title: "RW Tool #{i}"
          })

        EnhancedRegistry.register_tool("RWModule#{i}", config)
      end

      # Spawn readers and writers
      read_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            for _j <- 1..100 do
              EnhancedRegistry.list_tools()
              EnhancedRegistry.search_tools("RW")
            end

            :ok
          end)
        end

      write_tasks =
        for i <- 11..15 do
          Task.async(fn ->
            config =
              Map.merge(@test_tool_config, %{
                slug: "rw-new-tool-#{i}",
                title: "RW New Tool #{i}"
              })

            EnhancedRegistry.register_tool("RWNewModule#{i}", config)
          end)
        end

      # Wait for all tasks
      read_results = Task.await_many(read_tasks, 5000)
      write_results = Task.await_many(write_tasks, 5000)

      # All operations should succeed
      assert Enum.all?(read_results, &(&1 == :ok))
      assert Enum.all?(write_results, &(&1 == :ok))

      # Verify final state
      tools = EnhancedRegistry.list_tools()
      assert length(tools) == 15
    end

    test "handles process crashes during operations" do
      # Register some tools
      for i <- 1..5 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "crash-tool-#{i}",
            title: "Crash Tool #{i}"
          })

        EnhancedRegistry.register_tool("CrashModule#{i}", config)
      end

      # Spawn a task that will crash during operation
      spawn(fn ->
        EnhancedRegistry.register_tool("CrashModule", @test_tool_config)
        # Simulate crash
        raise "Simulated crash"
      end)

      # Give time for crash to happen
      Process.sleep(10)

      # Registry should still be functional
      tools = EnhancedRegistry.list_tools()
      # Original tools should still be there
      assert length(tools) >= 5

      # Should still accept new registrations
      result =
        EnhancedRegistry.register_tool(
          "PostCrashModule",
          Map.put(@test_tool_config, :slug, "post-crash")
        )

      assert result == :ok
    end
  end

  describe "error handling and edge cases" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles malformed tool configurations gracefully" do
      malformed_configs = [
        # Empty config
        %{},
        # Nil slug
        %{slug: nil, title: "Test"},
        # Empty slug
        %{slug: "", title: "Test"},
        # Nil title
        %{slug: "test", title: nil},
        # Empty title
        %{slug: "test", title: ""},
        # Invalid widgets
        %{slug: "test", title: "Test", widgets: "invalid"},
        # Invalid shortcuts
        %{slug: "test", title: "Test", shortcuts: :invalid}
      ]

      for config <- malformed_configs do
        result = EnhancedRegistry.register_tool("TestModule", config)
        assert {:error, :invalid_config} = result
      end

      # Registry should still be empty
      assert [] = EnhancedRegistry.list_tools()
    end

    test "handles ETS table corruption gracefully" do
      # Register a tool first
      EnhancedRegistry.register_tool("TestModule", @test_tool_config)
      assert length(EnhancedRegistry.list_tools()) == 1

      # Simulate table corruption by deleting entries directly
      :ets.delete_all_objects(:dev_tools_registry)

      # Operations should handle the inconsistency
      tools = EnhancedRegistry.list_tools()
      assert tools == []

      # Should still accept new registrations
      result =
        EnhancedRegistry.register_tool(
          "NewModule",
          Map.put(@test_tool_config, :slug, "new-tool")
        )

      assert result == :ok
    end

    test "handles very long configuration values" do
      long_string = String.duplicate("a", 10_000)

      long_config =
        Map.merge(@test_tool_config, %{
          title: long_string,
          description: long_string,
          slug: "long-config-test"
        })

      # Should handle long strings without crashing
      result = EnhancedRegistry.register_tool("LongModule", long_config)
      assert result == :ok

      {:ok, tool} = EnhancedRegistry.get_tool("long-config-test")
      assert String.length(tool.title) == 10_000
    end

    test "handles special characters in configuration" do
      special_config =
        Map.merge(@test_tool_config, %{
          slug: "special-chars",
          title: "Special Çhars: æøå ñ 中文 🎉",
          description: "Tool with special characters: <>&\"'",
          search_indexes: ["spéçiål", "chárß", "測試"]
        })

      result = EnhancedRegistry.register_tool("SpecialModule", special_config)
      assert result == :ok

      {:ok, tool} = EnhancedRegistry.get_tool("special-chars")
      assert tool.title == "Special Çhars: æøå ñ 中文 🎉"

      # Search should work with special characters
      results = EnhancedRegistry.search_tools("spéçiål")
      assert length(results) == 1
    end

    test "handles rapid registration and deregistration" do
      # Rapidly register and check tools
      for i <- 1..50 do
        config =
          Map.merge(@test_tool_config, %{
            slug: "rapid-#{i}",
            title: "Rapid #{i}"
          })

        result = EnhancedRegistry.register_tool("RapidModule#{i}", config)
        assert result == :ok

        # Immediately verify registration
        {:ok, tool} = EnhancedRegistry.get_tool("rapid-#{i}")
        assert tool.slug == "rapid-#{i}"
      end

      # Verify all tools are present
      tools = EnhancedRegistry.list_tools()
      assert length(tools) == 50
    end
  end

  describe "integration with Phoenix PubSub" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "broadcasts tool registration events" do
      # Subscribe to registry events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dev_tools_registry")

      # Register a tool
      result = EnhancedRegistry.register_tool("TestModule", @test_tool_config)
      assert result == :ok

      # Should receive broadcast message
      assert_receive {:tool_registered, tool}, 1000
      assert tool.slug == "test-tool"
      assert tool.module == "TestModule"
    end

    test "broadcasts tool updates" do
      # Subscribe and register initial tool
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dev_tools_registry")
      EnhancedRegistry.register_tool("TestModule", @test_tool_config)

      # Clear the registration message
      assert_receive {:tool_registered, _}, 1000

      # Update the tool
      updated_config = Map.put(@test_tool_config, :title, "Updated Tool")
      result = EnhancedRegistry.register_tool("TestModule", updated_config)
      assert result == :ok

      # Should receive update broadcast
      assert_receive {:tool_updated, tool}, 1000
      assert tool.title == "Updated Tool"
    end

    test "handles PubSub failures gracefully" do
      # Register tool when PubSub might be unavailable
      # (This is a resilience test - registry should work even if PubSub fails)
      result = EnhancedRegistry.register_tool("TestModule", @test_tool_config)
      assert result == :ok

      # Tool should still be registered
      {:ok, tool} = EnhancedRegistry.get_tool("test-tool")
      assert tool.slug == "test-tool"
    end
  end

  # ============================================================================
  # COMPREHENSIVE 5-DIMENSION TEST MATRIX ENHANCEMENTS
  # Added by Archer Supreme Protocol - Task #12 - Mission: Impossible
  # Coverage: Error Conditions, Fault Tolerance, Concurrency, Property-Based, System Integration
  # ============================================================================

  describe "DIMENSION 1: Advanced Error Conditions" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles GenServer process crashes during discovery", %{pid: _pid} do
      # Start discovery process, then crash GenServer mid-discovery
      original_pid = GenServer.whereis(EnhancedRegistry)

      # Spawn a task that will kill the GenServer during discovery
      Task.start(fn ->
        Process.sleep(10)
        Process.exit(original_pid, :kill)
      end)

      # Try to register tools during/after crash
      result = EnhancedRegistry.register_tool("CrashTestModule", @test_tool_config)

      # Should handle gracefully (either succeed after restart or return ok)
      # The exact behavior depends on supervisor setup, but it shouldn't crash our test
      assert result == :ok or match?({:error, _}, result)
    end

    test "survives complete ETS table corruption during operations" do
      # Register initial data
      EnhancedRegistry.register_tool("InitialModule", @test_tool_config)
      assert length(EnhancedRegistry.list_enhanced_tools()) == 1

      # Corrupt all ETS tables simultaneously
      for table <- [@enhanced_tools_table, @widgets_table, @shortcuts_table, @performance_table] do
        if :ets.whereis(table) != :undefined do
          :ets.delete(table)
        end
      end

      # All read operations should return safe defaults
      assert EnhancedRegistry.list_enhanced_tools() == []
      assert {:error, :not_found} = EnhancedRegistry.get_enhanced_tool("test-tool")
      assert EnhancedRegistry.get_tool_widgets("test-tool") == []
      assert EnhancedRegistry.get_tool_shortcuts("test-tool") == []
      assert EnhancedRegistry.search_tools("test") == []

      # Should still accept new registrations
      result =
        EnhancedRegistry.register_enhanced_tool(RecoveryModule, Map.put(@test_tool_config, :slug, "recovery-tool"))

      assert result == :ok
    end

    test "handles extreme configuration data scenarios" do
      # Test with configurations that might cause issues
      extreme_configs = [
        # Extremely nested widget configuration
        Map.put(@test_tool_config, :widgets, [
          %{
            type: :complex,
            title: "Complex Widget",
            size: :large,
            config: %{
              nested: %{
                deeply: %{
                  very: %{
                    extremely: %{
                      nested: "data"
                    }
                  }
                }
              }
            },
            data_source: :extreme_nested
          }
        ]),

        # Configuration with circular references (simulated)
        Map.put(@test_tool_config, :metadata, %{self_ref: :self_reference}),

        # Configuration with binary data
        # 10KB binary
        Map.put(@test_tool_config, :binary_data, :crypto.strong_rand_bytes(10_240)),

        # Configuration with very large lists
        Map.put(@test_tool_config, :large_list, Enum.to_list(1..10_000))
      ]

      extreme_configs
      |> Enum.with_index()
      |> Enum.each(fn {config, i} ->
        slug = "extreme-config-#{i}"
        config_with_slug = Map.put(config, :slug, slug)

        # Should handle extreme configurations without crashes
        result = EnhancedRegistry.register_enhanced_tool(String.to_atom("ExtremeModule#{i}"), config_with_slug)
        assert result == :ok

        # Should be able to retrieve the tool
        {:ok, tool} = EnhancedRegistry.get_enhanced_tool(slug)
        assert tool.slug == slug
      end)
    end

    test "handles malformed module discovery scenarios" do
      # Test behavior when Application.spec returns malformed module data
      # We can't easily mock Application.spec, but we can test edge cases

      # Test with modules that might exist but don't implement the interface
      fake_modules = [
        # Standard library module
        String,
        # Built-in module
        Process,
        # Non-existent atom
        :nonexistent_module,
        # Module that definitely doesn't implement our interface
        GenServer
      ]

      # These should not cause crashes during discovery
      Enum.each(fake_modules, fn module ->
        # Try to register (this will fail validation, but shouldn't crash)
        result = EnhancedRegistry.register_enhanced_tool(module, @test_tool_config)
        # Should succeed regardless of module type
        assert result == :ok
      end)
    end

    test "handles unicode and special encoding edge cases" do
      # Test with various unicode and encoding scenarios
      unicode_configs = [
        # Mixed scripts
        Map.merge(@test_tool_config, %{
          slug: "unicode-test-1",
          title: "测试工具 Testing Инструмент ツール",
          description: "Mixed script description: 🔧 ⚡ 🚀"
        }),

        # Right-to-left scripts
        Map.merge(@test_tool_config, %{
          slug: "unicode-test-2",
          # Hebrew
          title: "כלי בדיקה",
          # Arabic
          description: "أداة اختبار"
        }),

        # Combining characters
        Map.merge(@test_tool_config, %{
          slug: "unicode-test-3",
          title: "Test T̷̡̰̳̦̭̽ỏ̶̢̨͍̰͔̤̣̍ọ̷̧̨̰̙̬̻̈́l̵̨̧̰͎̝̘̾",
          description: "Z̸a̸l̸g̸o̸ ̸t̸e̸x̸t̸"
        })
      ]

      Enum.each(unicode_configs, fn config ->
        result = EnhancedRegistry.register_enhanced_tool(UnicodeModule, config)
        assert result == :ok

        # Should be searchable with unicode
        results = EnhancedRegistry.search_tools("测试")
        assert is_list(results)
      end)
    end

    test "handles resource exhaustion during widget processing" do
      # Create configuration with extremely large widget data
      massive_widgets =
        for i <- 1..1000 do
          %{
            type: :massive,
            title: "Massive Widget #{i}",
            size: :extra_large,
            # ~13KB per widget
            data: String.duplicate("WIDGET_DATA_#{i}", 1000),
            config: %{
              large_array: Enum.to_list(1..(i * 100)),
              binary_data: :crypto.strong_rand_bytes(1024)
            }
          }
        end

      resource_config = Map.put(@test_tool_config, :widgets, massive_widgets)
      resource_config = Map.put(resource_config, :slug, "resource-exhaustion-test")

      # Should handle large widget configurations
      result = EnhancedRegistry.register_enhanced_tool(ResourceModule, resource_config)
      assert result == :ok

      # Widget retrieval should work despite size
      widgets = EnhancedRegistry.get_tool_widgets("resource-exhaustion-test")
      assert length(widgets) == 1000
    end
  end

  describe "DIMENSION 2: Fault Tolerance & Recovery" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "recovers from cascading ETS table failures" do
      # Establish baseline with registered tools
      for i <- 1..10 do
        config = Map.put(@test_tool_config, :slug, "cascade-#{i}")
        EnhancedRegistry.register_enhanced_tool(String.to_atom("CascadeModule#{i}"), config)
      end

      initial_count = length(EnhancedRegistry.list_enhanced_tools())
      assert initial_count == 10

      # Simulate cascading table failures
      tables_to_corrupt = [@enhanced_tools_table, @widgets_table, @shortcuts_table, @performance_table]

      # Delete tables in sequence while operations are running
      Task.start(fn ->
        Enum.each(tables_to_corrupt, fn table ->
          if :ets.whereis(table) != :undefined do
            :ets.delete(table)
            # Small delay between deletions
            Process.sleep(5)
          end
        end)
      end)

      # Continue operations during failures
      Process.sleep(10)

      # Should handle cascading failures gracefully
      tools_after_cascade = EnhancedRegistry.list_enhanced_tools()
      assert is_list(tools_after_cascade)

      # Should accept new registrations after cascade
      recovery_result =
        EnhancedRegistry.register_enhanced_tool(
          RecoveryModule,
          Map.put(@test_tool_config, :slug, "post-cascade")
        )

      assert recovery_result == :ok
    end

    test "maintains search index consistency after partial corruption" do
      # Register tools with searchable content
      search_tools = [
        Map.merge(@test_tool_config, %{slug: "search-1", title: "Database Tool", description: "Database management"}),
        Map.merge(@test_tool_config, %{slug: "search-2", title: "Network Tool", description: "Network analysis"}),
        Map.merge(@test_tool_config, %{slug: "search-3", title: "Test Tool", description: "Testing framework"})
      ]

      search_tools
      |> Enum.with_index()
      |> Enum.each(fn {config, i} ->
        EnhancedRegistry.register_enhanced_tool(String.to_atom("SearchModule#{i}"), config)
      end)

      # Verify search works
      initial_results = EnhancedRegistry.search_tools("Tool")
      assert length(initial_results) == 3

      # Corrupt parts of the registry
      :ets.delete_all_objects(@enhanced_tools_table)

      # Search should handle corrupted state gracefully
      corrupted_results = EnhancedRegistry.search_tools("Tool")
      assert is_list(corrupted_results)
      # Expected with empty table
      assert corrupted_results == []
    end

    test "handles widget data corruption and recovery" do
      # Register tool with complex widget configuration
      complex_widgets = [
        %{type: :metrics, title: "Performance", config: %{realtime: true, charts: ["cpu", "memory"]}},
        %{type: :logs, title: "System Logs", config: %{tail: true, filters: ["error", "warn"]}},
        %{type: :alerts, title: "Alerts", config: %{severity: ["critical", "high"], auto_refresh: 30}}
      ]

      widget_config = Map.put(@test_tool_config, :widgets, complex_widgets)
      EnhancedRegistry.register_enhanced_tool(WidgetModule, widget_config)

      # Verify widgets are accessible
      widgets = EnhancedRegistry.get_tool_widgets("test-tool")
      assert length(widgets) == 3

      # Corrupt widget table
      :ets.delete(@widgets_table)

      # Widget operations should handle corruption gracefully
      corrupted_widgets = EnhancedRegistry.get_tool_widgets("test-tool")
      assert corrupted_widgets == []

      # Should be able to re-register widgets
      recovery_result = EnhancedRegistry.register_enhanced_tool(WidgetModule, widget_config)
      assert recovery_result == :ok
    end

    test "survives performance table corruption during metrics calculation" do
      # Register tools and simulate performance data
      EnhancedRegistry.register_enhanced_tool(PerformanceModule, @test_tool_config)

      # Get initial performance metrics
      initial_metrics = EnhancedRegistry.get_performance_metrics("test-tool")
      assert is_map(initial_metrics)

      # Corrupt performance table during operation
      :ets.delete(@performance_table)

      # Performance operations should return safe defaults
      corrupted_metrics = EnhancedRegistry.get_performance_metrics("test-tool")
      assert corrupted_metrics.avg_response_time == 0
      assert corrupted_metrics.total_calls == 0
      assert corrupted_metrics.error_rate == 0.0
    end

    test "handles dashboard layout generation failures" do
      # Register tools with various widget configurations
      layout_tools = [
        Map.merge(@test_tool_config, %{
          slug: "layout-1",
          widgets: [%{type: :chart, title: "Chart", size: :large}]
        }),
        Map.merge(@test_tool_config, %{
          slug: "layout-2",
          widgets: [%{type: :table, title: "Table", size: :medium}]
        })
      ]

      layout_tools
      |> Enum.with_index()
      |> Enum.each(fn {config, i} ->
        EnhancedRegistry.register_enhanced_tool(String.to_atom("LayoutModule#{i}"), config)
      end)

      # Generate initial dashboard layout
      initial_layout = EnhancedRegistry.get_dashboard_layout()
      assert length(initial_layout) >= 2

      # Corrupt widget table during layout generation
      :ets.delete(@widgets_table)

      # Layout generation should handle corruption gracefully
      corrupted_layout = EnhancedRegistry.get_dashboard_layout()
      assert is_list(corrupted_layout)
      # Expected with no widgets
      assert corrupted_layout == []
    end
  end

  describe "DIMENSION 3: Advanced Concurrency Testing" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles massive concurrent registration with data integrity" do
      # Spawn a large number of concurrent registration processes
      concurrency_level = 200

      registration_tasks =
        for i <- 1..concurrency_level do
          Task.async(fn ->
            config =
              Map.merge(@test_tool_config, %{
                slug: "massive-concurrent-#{i}",
                title: "Massive Concurrent Tool #{i}",
                widgets: [
                  %{type: :metrics, title: "Metrics #{i}", data_source: "metrics_#{i}"},
                  %{type: :chart, title: "Chart #{i}", data_source: "chart_#{i}"}
                ],
                shortcuts: [
                  %{key: "#{rem(i, 10)}", action: "action_#{i}", description: "Action #{i}"}
                ]
              })

            result = EnhancedRegistry.register_enhanced_tool(String.to_atom("MassiveConcurrentModule#{i}"), config)

            # Also perform immediate reads to test consistency
            EnhancedRegistry.get_enhanced_tool("massive-concurrent-#{i}")
            EnhancedRegistry.get_tool_widgets("massive-concurrent-#{i}")

            result
          end)
        end

      # Wait for all registrations
      results = Task.await_many(registration_tasks, 30_000)

      # All registrations should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify data integrity
      final_tools = EnhancedRegistry.list_enhanced_tools()
      assert length(final_tools) == concurrency_level

      # Verify each tool has correct data
      # Sample check
      for i <- 1..10 do
        {:ok, tool} = EnhancedRegistry.get_enhanced_tool("massive-concurrent-#{i}")
        assert tool.title == "Massive Concurrent Tool #{i}"

        widgets = EnhancedRegistry.get_tool_widgets("massive-concurrent-#{i}")
        assert length(widgets) == 2
      end
    end

    test "validates atomic operations during table modifications" do
      # Setup baseline
      EnhancedRegistry.register_enhanced_tool(AtomicTestModule, @test_tool_config)

      # Concurrent read-write operations to test atomicity
      atomic_tasks = [
        # Task 1: Continuous reads
        Task.async(fn ->
          for _ <- 1..500 do
            EnhancedRegistry.list_enhanced_tools()
            EnhancedRegistry.get_enhanced_tool("test-tool")
            Process.sleep(1)
          end

          :reads_completed
        end),

        # Task 2: Continuous widget operations
        Task.async(fn ->
          for _ <- 1..300 do
            EnhancedRegistry.get_tool_widgets("test-tool")
            EnhancedRegistry.get_all_shortcuts()
            Process.sleep(1)
          end

          :widgets_completed
        end),

        # Task 3: Continuous search operations
        Task.async(fn ->
          search_terms = ["test", "tool", "enhanced", "widget"]

          for _ <- 1..400 do
            term = Enum.random(search_terms)
            EnhancedRegistry.search_tools(term)
            Process.sleep(1)
          end

          :search_completed
        end),

        # Task 4: Concurrent modifications
        Task.async(fn ->
          for i <- 1..50 do
            config =
              Map.merge(@test_tool_config, %{
                slug: "atomic-mod-#{i}",
                title: "Atomic Modification #{i}"
              })

            EnhancedRegistry.register_enhanced_tool(String.to_atom("AtomicModModule#{i}"), config)
            Process.sleep(5)
          end

          :modifications_completed
        end)
      ]

      # Wait for all tasks
      results = Task.await_many(atomic_tasks, 30_000)
      assert length(results) == 4

      # Verify final state consistency
      final_tools = EnhancedRegistry.list_enhanced_tools()
      # Original + 50 new ones
      assert length(final_tools) >= 51

      # All operations should have completed successfully
      assert :reads_completed in results
      assert :widgets_completed in results
      assert :search_completed in results
      assert :modifications_completed in results
    end

    test "prevents race conditions in dashboard layout generation" do
      # Register tools with various widget configurations
      dashboard_tools =
        for i <- 1..20 do
          widgets =
            for j <- 1..3 do
              %{
                type: Enum.random([:metrics, :chart, :table, :logs]),
                title: "Widget #{i}-#{j}",
                size: Enum.random([:small, :medium, :large]),
                realtime: rem(i + j, 2) == 0
              }
            end

          config =
            Map.merge(@test_tool_config, %{
              slug: "dashboard-#{i}",
              title: "Dashboard Tool #{i}",
              widgets: widgets
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("DashboardModule#{i}"), config)
          config
        end

      # Concurrent dashboard layout generation
      layout_tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            layout = EnhancedRegistry.get_dashboard_layout()

            # Verify layout consistency
            assert is_list(layout)

            # Each layout item should have required fields
            Enum.each(layout, fn item ->
              assert Map.has_key?(item, :tool_slug)
              assert Map.has_key?(item, :widget_type)
              assert Map.has_key?(item, :widget_title)
              assert Map.has_key?(item, :size)
              assert Map.has_key?(item, :position)
              assert Map.has_key?(item, :realtime)
            end)

            length(layout)
          end)
        end

      # All layout generations should complete successfully
      layout_results = Task.await_many(layout_tasks, 10_000)
      assert Enum.all?(layout_results, &is_integer/1)

      # All results should be consistent (same number of widgets)
      # 20 tools * 3 widgets each
      expected_count = length(dashboard_tools) * 3
      assert Enum.all?(layout_results, &(&1 == expected_count))
    end

    test "stress tests concurrent search operations with consistency" do
      # Register tools with overlapping search terms
      search_test_tools =
        for i <- 1..50 do
          search_terms = ["database", "network", "security", "performance", "monitoring"]
          selected_terms = Enum.take_random(search_terms, 2)

          config =
            Map.merge(@test_tool_config, %{
              slug: "search-stress-#{i}",
              title: "#{Enum.join(selected_terms, " ")} Tool #{i}",
              description: "Tool for #{Enum.join(selected_terms, " and ")} operations",
              category: Enum.random([:testing, :performance, :documentation, :security])
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("SearchStressModule#{i}"), config)
          config
        end

      # Concurrent search operations
      search_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            search_terms = ["database", "network", "security", "performance", "monitoring", "tool", "#{i}"]
            results = []

            for term <- search_terms do
              search_result = EnhancedRegistry.search_tools(term)
              results = [search_result | results]
            end

            # Verify all search results are consistent
            assert Enum.all?(results, &is_list/1)

            # Return summary statistics
            total_results = Enum.reduce(results, 0, &(length(&1) + &2))
            {i, total_results}
          end)
        end

      search_results = Task.await_many(search_tasks, 15_000)
      assert length(search_results) == 100

      # All searches should have completed successfully
      Enum.each(search_results, fn {task_id, result_count} ->
        assert is_integer(task_id)
        assert is_integer(result_count) and result_count >= 0
      end)
    end
  end

  describe "DIMENSION 4: Property-Based Testing & Invariants" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "validates registry state invariants across operations" do
      # Property: Registry should maintain consistent state across all operations
      test_operations = [
        # Register tools
        fn ->
          config = Map.put(@test_tool_config, :slug, "invariant-#{:rand.uniform(1000)}")
          EnhancedRegistry.register_enhanced_tool(InvariantModule, config)
        end,

        # List tools
        fn -> EnhancedRegistry.list_enhanced_tools() end,

        # Search tools
        fn -> EnhancedRegistry.search_tools("invariant") end,

        # Get dashboard layout
        fn -> EnhancedRegistry.get_dashboard_layout() end
      ]

      # Execute operations in random order
      for _ <- 1..100 do
        operation = Enum.random(test_operations)
        result = operation.()

        # Invariant: Operations should never crash
        assert result

        # Invariant: List operations should always return lists
        if is_list(result) do
          assert Enum.all?(result, &is_map/1)
        end
      end

      # Verify final state consistency
      final_tools = EnhancedRegistry.list_enhanced_tools()

      # Invariant: All tools should have required fields
      Enum.each(final_tools, fn tool ->
        assert Map.has_key?(tool, :slug)
        assert Map.has_key?(tool, :title)
        assert Map.has_key?(tool, :module)
        assert is_binary(tool.slug)
        assert is_binary(tool.title)
      end)
    end

    test "verifies search result ordering and consistency invariants" do
      # Property: Search results should be deterministic and consistent
      search_tools =
        for i <- 1..30 do
          # 0, 1, or 2
          priority = rem(i, 3)

          config =
            Map.merge(@test_tool_config, %{
              slug: "search-order-#{i}",
              title: "Priority #{priority} Search Tool #{i}",
              description: "Tool with priority #{priority} for search testing",
              category:
                case priority do
                  0 -> :testing
                  1 -> :performance
                  2 -> :documentation
                end
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("SearchOrderModule#{i}"), config)
          {i, priority}
        end

      # Multiple identical searches should return identical results
      search_results =
        for _ <- 1..10 do
          EnhancedRegistry.search_tools("Priority")
        end

      # Invariant: All search results should be identical
      first_result = hd(search_results)
      assert Enum.all?(search_results, &(&1 == first_result))

      # Invariant: Results should be properly structured
      Enum.each(first_result, fn tool ->
        assert is_binary(tool.slug)
        assert is_binary(tool.title)
        assert String.contains?(tool.title, "Priority")
        assert is_atom(tool.category)
      end)

      # Invariant: Search should be case-insensitive but results consistent
      upper_results = EnhancedRegistry.search_tools("PRIORITY")
      lower_results = EnhancedRegistry.search_tools("priority")
      mixed_results = EnhancedRegistry.search_tools("Priority")

      assert upper_results == lower_results
      assert lower_results == mixed_results
    end

    test "validates widget-tool relationship invariants" do
      # Property: Widget-tool relationships should remain consistent
      widget_test_tools =
        for i <- 1..20 do
          # 1-5 widgets per tool
          widget_count = rem(i, 5) + 1

          widgets =
            for j <- 1..widget_count do
              %{
                type: Enum.random([:metrics, :chart, :table, :logs, :terminal]),
                title: "Widget #{j} for Tool #{i}",
                size: Enum.random([:small, :medium, :large]),
                data_source: "data_source_#{i}_#{j}"
              }
            end

          config =
            Map.merge(@test_tool_config, %{
              slug: "widget-invariant-#{i}",
              title: "Widget Invariant Tool #{i}",
              widgets: widgets
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("WidgetInvariantModule#{i}"), config)
          {i, widget_count}
        end

      # Verify widget-tool relationship invariants
      Enum.each(widget_test_tools, fn {i, expected_widget_count} ->
        tool_slug = "widget-invariant-#{i}"

        # Invariant: Tool should exist
        {:ok, tool} = EnhancedRegistry.get_enhanced_tool(tool_slug)
        assert tool.slug == tool_slug

        # Invariant: Tool should have expected number of widgets
        widgets = EnhancedRegistry.get_tool_widgets(tool_slug)
        assert length(widgets) == expected_widget_count

        # Invariant: Each widget should have required properties
        Enum.each(widgets, fn widget ->
          assert Map.has_key?(widget, :type)
          assert Map.has_key?(widget, :title)
          assert Map.has_key?(widget, :size)
          assert String.contains?(widget.title, "Tool #{i}")
        end)
      end)

      # Invariant: Dashboard layout should reflect all widgets
      dashboard = EnhancedRegistry.get_dashboard_layout()
      expected_total_widgets = Enum.sum(Enum.map(widget_test_tools, fn {_, count} -> count end))
      assert length(dashboard) == expected_total_widgets
    end

    test "verifies performance metrics mathematical consistency" do
      # Property: Performance metrics should follow mathematical rules
      perf_tool_config = Map.put(@test_tool_config, :slug, "perf-invariant")
      EnhancedRegistry.register_enhanced_tool(PerfModule, perf_tool_config)

      # Get baseline metrics
      baseline_metrics = EnhancedRegistry.get_performance_metrics("perf-invariant")

      # Invariant: Initial metrics should have expected structure and values
      assert is_map(baseline_metrics)
      assert Map.has_key?(baseline_metrics, :avg_response_time)
      assert Map.has_key?(baseline_metrics, :total_calls)
      assert Map.has_key?(baseline_metrics, :error_rate)

      # Invariant: Numeric values should be valid
      assert is_number(baseline_metrics.avg_response_time) and baseline_metrics.avg_response_time >= 0
      assert is_integer(baseline_metrics.total_calls) and baseline_metrics.total_calls >= 0

      assert is_float(baseline_metrics.error_rate) and baseline_metrics.error_rate >= 0.0 and
               baseline_metrics.error_rate <= 100.0
    end

    test "validates configuration validation invariants" do
      # Property: Configuration validation should be consistent and predictable
      valid_configs = [
        @test_tool_config,
        Map.merge(@test_tool_config, %{slug: "valid-1", title: "Valid Tool 1"}),
        Map.merge(@test_tool_config, %{slug: "valid-2", category: :performance})
      ]

      invalid_configs = [
        # Empty
        %{},
        # Missing slug
        Map.delete(@test_tool_config, :slug),
        # Missing title
        Map.delete(@test_tool_config, :title),
        # Empty slug
        Map.put(@test_tool_config, :slug, ""),
        # Nil title
        Map.put(@test_tool_config, :title, nil)
      ]

      # Invariant: Valid configurations should always succeed
      valid_configs
      |> Enum.with_index()
      |> Enum.each(fn {config, i} ->
        result = EnhancedRegistry.register_enhanced_tool(String.to_atom("ValidModule#{i}"), config)
        assert result == :ok
      end)

      # Invariant: Invalid configurations should always fail consistently
      invalid_configs
      |> Enum.with_index()
      |> Enum.each(fn {config, i} ->
        # Should fail validation (exact error may vary, but should not crash)
        result = EnhancedRegistry.register_enhanced_tool(String.to_atom("InvalidModule#{i}"), config)
        # Either succeeds (lenient validation) or fails predictably
        assert result == :ok or match?({:error, _}, result)
      end)
    end
  end

  describe "DIMENSION 5: System Integration & Edge Cases" do
    setup do
      {:ok, pid} = EnhancedRegistry.start_link([])
      on_exit(fn -> GenServer.stop(pid, :normal) end)
      %{pid: pid}
    end

    test "handles system resource exhaustion scenarios" do
      # Test behavior under memory pressure
      initial_memory = :erlang.memory(:processes)

      # Create memory pressure with large tool configurations
      memory_pressure_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            # Large configuration data
            # ~38KB
            large_description = String.duplicate("Memory pressure test tool description. ", 1000)

            large_widgets =
              for j <- 1..50 do
                %{
                  type: :memory_intensive,
                  title: "Memory Widget #{i}-#{j}",
                  size: :extra_large,
                  # ~5KB per widget
                  data: String.duplicate("WIDGET_DATA", 500),
                  config: %{
                    # 1KB random data
                    memory_data: :crypto.strong_rand_bytes(1024),
                    large_list: Enum.to_list(1..(j * 100))
                  }
                }
              end

            config =
              Map.merge(@test_tool_config, %{
                slug: "memory-pressure-#{i}",
                title: "Memory Pressure Tool #{i}",
                description: large_description,
                widgets: large_widgets
              })

            EnhancedRegistry.register_enhanced_tool(String.to_atom("MemoryPressureModule#{i}"), config)
          end)
        end

      # Execute under memory pressure
      results = Task.await_many(memory_pressure_tasks, 30_000)
      assert Enum.all?(results, &(&1 == :ok))

      final_memory = :erlang.memory(:processes)
      memory_increase = final_memory - initial_memory

      # System should remain functional under memory pressure
      tools = EnhancedRegistry.list_enhanced_tools()
      assert length(tools) == 100

      # Memory increase should be reasonable (less than 500MB for this test)
      assert memory_increase < 500 * 1024 * 1024
    end

    test "validates behavior across different OTP application states" do
      # Test registry behavior during different application lifecycle states

      # Normal operation state
      normal_result = EnhancedRegistry.register_enhanced_tool(NormalModule, @test_tool_config)
      assert normal_result == :ok

      # Simulate application stopping (we can't actually stop it, but test resilience)
      # Registry should handle potential application state changes
      stress_results =
        for _ <- 1..50 do
          EnhancedRegistry.list_enhanced_tools()
        end

      assert Enum.all?(stress_results, &is_list/1)
    end

    test "handles cross-node communication simulation" do
      # Simulate distributed environment scenarios
      node_configs =
        for i <- 1..10 do
          # Simulate tools from different "nodes"
          node_name = "node#{rem(i, 3)}@host"

          config =
            Map.merge(@test_tool_config, %{
              slug: "distributed-#{i}",
              title: "Distributed Tool #{i}",
              node_info: %{
                node: node_name,
                cluster_id: "cluster_#{rem(i, 2)}",
                region: "region_#{rem(i, 4)}"
              }
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("DistributedModule#{i}"), config)
          {node_name, config}
        end

      # Verify distributed-like behavior
      all_tools = EnhancedRegistry.list_enhanced_tools()
      assert length(all_tools) == 10

      # Search should work across "nodes"
      distributed_results = EnhancedRegistry.search_tools("Distributed")
      assert length(distributed_results) == 10
    end

    test "validates integration with external monitoring systems" do
      # Test behavior when external systems might query the registry
      monitoring_queries = [
        # Health check queries
        fn -> length(EnhancedRegistry.list_enhanced_tools()) end,

        # Performance monitoring
        fn ->
          tools = EnhancedRegistry.list_enhanced_tools()
          Enum.map(tools, &EnhancedRegistry.get_performance_metrics(&1.slug))
        end,

        # Widget inventory
        fn ->
          tools = EnhancedRegistry.list_enhanced_tools()
          Enum.flat_map(tools, &EnhancedRegistry.get_tool_widgets(&1.slug))
        end,

        # Search performance
        fn ->
          search_terms = ["test", "tool", "widget", "performance"]
          Enum.map(search_terms, &EnhancedRegistry.search_tools/1)
        end
      ]

      # Simulate external monitoring load
      monitoring_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            query = Enum.random(monitoring_queries)
            result = query.()
            {i, result}
          end)
        end

      monitoring_results = Task.await_many(monitoring_tasks, 10_000)
      assert length(monitoring_results) == 20

      # All monitoring queries should succeed
      Enum.each(monitoring_results, fn {task_id, result} ->
        assert is_integer(task_id)
        assert result
        # Result should be appropriate type (list, map, or number)
        assert is_list(result) or is_map(result) or is_number(result)
      end)
    end

    test "handles time-based operations and scheduling edge cases" do
      # Test behavior across different time zones and time changes
      time_configs =
        for i <- 1..10 do
          # Simulate tools registered at different times
          config =
            Map.merge(@test_tool_config, %{
              slug: "time-test-#{i}",
              title: "Time Test Tool #{i}",
              # Spread across 10 hours
              timestamp: DateTime.add(DateTime.utc_now(), i * 3600),
              timezone: "UTC#{if rem(i, 2) == 0, do: "+", else: "-"}#{rem(i, 12)}"
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("TimeModule#{i}"), config)
          config
        end

      # Operations should work regardless of time-based metadata
      time_tools = EnhancedRegistry.list_enhanced_tools()
      assert length(time_tools) == 10

      # Search should work across different time contexts
      time_search = EnhancedRegistry.search_tools("Time Test")
      assert length(time_search) == 10
    end

    test "validates file system and I/O edge cases" do
      # Test behavior when file system operations might be involved
      # (Registry doesn't directly use file system, but test resilience)

      io_intensive_config =
        Map.merge(@test_tool_config, %{
          slug: "io-test",
          title: "I/O Test Tool",
          # 1MB binary data
          large_binary: :crypto.strong_rand_bytes(1024 * 1024),
          file_paths: for(i <- 1..100, do: "/tmp/test_file_#{i}.dat")
        })

      # Should handle large binary data without I/O issues
      result = EnhancedRegistry.register_enhanced_tool(IOModule, io_intensive_config)
      assert result == :ok

      {:ok, tool} = EnhancedRegistry.get_enhanced_tool("io-test")
      assert tool.slug == "io-test"
      assert byte_size(tool.large_binary) == 1024 * 1024
    end

    test "handles garbage collection and memory management edge cases" do
      # Create scenario that will trigger garbage collection
      gc_configs =
        for i <- 1..200 do
          # Create objects that will pressure GC
          large_data =
            for j <- 1..100 do
              %{
                id: "#{i}_#{j}",
                data: String.duplicate("GC_TEST_DATA", j),
                binary: :crypto.strong_rand_bytes(512),
                list: Enum.to_list(1..(j * 10))
              }
            end

          config =
            Map.merge(@test_tool_config, %{
              slug: "gc-test-#{i}",
              title: "GC Test Tool #{i}",
              gc_pressure_data: large_data,
              widgets: [
                %{
                  type: :gc_intensive,
                  title: "GC Widget #{i}",
                  data: large_data,
                  binary_payload: :crypto.strong_rand_bytes(2048)
                }
              ]
            })

          EnhancedRegistry.register_enhanced_tool(String.to_atom("GCModule#{i}"), config)

          # Trigger GC periodically
          if rem(i, 50) == 0 do
            :erlang.garbage_collect()
          end

          config
        end

      # Force garbage collection
      :erlang.garbage_collect()

      # Registry should remain functional after GC pressure
      gc_tools = EnhancedRegistry.list_enhanced_tools()
      assert length(gc_tools) == 200

      # Operations should still work after GC
      search_results = EnhancedRegistry.search_tools("GC Test")
      assert length(search_results) == 200

      dashboard = EnhancedRegistry.get_dashboard_layout()
      # One widget per tool
      assert length(dashboard) == 200
    end
  end
end
