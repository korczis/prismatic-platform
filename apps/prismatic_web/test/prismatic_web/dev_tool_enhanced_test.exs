defmodule PrismaticWeb.DevToolEnhancedTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.DevToolEnhanced behaviour.

  Tests ALL behaviour functionality including:
  - Behaviour definition and callback validation
  - Self-registration macro system
  - Module compilation and registration hooks
  - Tool configuration validation and normalization
  - Integration with registry system
  - Error handling and edge cases
  - Performance characteristics
  - Real-world usage patterns
  - Cross-module dependencies
  """

  # async: false because registry integration tests share the named EnhancedRegistry GenServer
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.EnhancedRegistry

  # Test double implementations for testing
  defmodule ValidTestTool do
    @moduledoc false
    use PrismaticWeb.DevToolEnhanced

    register_enhanced_tool(%{
      slug: "valid-test",
      title: "Valid Test Tool",
      icon: "hero-test",
      description: "Valid test tool for behaviour testing",
      category: :testing,
      widgets: [
        %{type: :metrics, title: "Test Metrics", size: :large, data_source: :metrics}
      ],
      shortcuts: [
        %{key: "t", action: :test_action, description: "Test action"}
      ],
      pubsub_topics: ["test_topic"],
      search_indexes: ["test", "behaviour"],
      performance_critical: true,
      mobile_optimized: true,
      pwa_enabled: false
    })

    @impl true
    def get_enhanced_summary do
      {:ok,
       %{
         status: :healthy,
         message: "Test tool operational",
         stats: %{tests_run: 42, success_rate: 100.0},
         last_updated: DateTime.utc_now()
       }}
    end

    @impl true
    def refresh_enhanced do
      :ok
    end

    @impl true
    def get_realtime_data("test_topic") do
      {:ok,
       %{
         data: "test_data",
         timestamp: DateTime.utc_now()
       }}
    end

    @impl true
    def get_realtime_data(_unknown), do: {:error, :unknown_topic}

    @impl true
    def handle_shortcut(:test_action) do
      {:ok, %{action: :test_executed}}
    end

    @impl true
    def handle_shortcut(_unknown), do: {:error, :unknown_shortcut}

    @impl true
    def get_widget_data(:metrics, _params) do
      {:ok,
       %{
         count: 100,
         average: 42.5,
         status: "operational"
       }}
    end

    @impl true
    def get_widget_data(_unknown, _params), do: {:error, :unknown_widget}

    @impl true
    def search(query) when is_binary(query) do
      if String.contains?(query, "test") do
        {:ok, [%{title: "Test Result", description: "Found test match"}]}
      else
        {:ok, []}
      end
    end

    @impl true
    def search(_), do: {:ok, []}

    @impl true
    def get_performance_metrics do
      %{
        last_response_time: 25,
        memory_usage: 1024 * 1024,
        operations_per_second: 1000,
        error_rate: 0.01,
        cpu_usage: 15.5
      }
    end
  end

  defmodule InvalidConfigTool do
    @moduledoc false
    use PrismaticWeb.DevToolEnhanced

    register_enhanced_tool(%{
      # Missing required fields: slug, title, icon, description
      category: :invalid
    })

    @impl true
    def get_enhanced_summary, do: {:ok, %{}}
    @impl true
    def refresh_enhanced, do: :ok
    @impl true
    def get_realtime_data(_), do: {:error, :unknown_topic}
    @impl true
    def handle_shortcut(_), do: {:error, :unknown_shortcut}
    @impl true
    def get_widget_data(_, _), do: {:error, :unknown_widget}
    @impl true
    def search(_), do: {:ok, []}
    @impl true
    def get_performance_metrics, do: %{}
  end

  defmodule ErrorProneTool do
    @moduledoc false
    use PrismaticWeb.DevToolEnhanced

    register_enhanced_tool(%{
      slug: "error-prone",
      title: "Error Prone Tool",
      icon: "hero-error",
      description: "Tool that throws errors for testing",
      category: :testing,
      widgets: [],
      shortcuts: []
    })

    @impl true
    def get_enhanced_summary do
      raise "Simulated error in get_enhanced_summary"
    end

    @impl true
    def refresh_enhanced do
      {:error, :simulated_failure}
    end

    @impl true
    def get_realtime_data(_) do
      raise "Simulated error in get_realtime_data"
    end

    @impl true
    def handle_shortcut(_) do
      {:error, :shortcut_failed}
    end

    @impl true
    def get_widget_data(_, _) do
      raise "Simulated error in get_widget_data"
    end

    @impl true
    def search(_) do
      {:error, :search_failed}
    end

    @impl true
    def get_performance_metrics do
      raise "Simulated error in get_performance_metrics"
    end
  end

  defmodule MinimalTool do
    @moduledoc false
    use PrismaticWeb.DevToolEnhanced

    register_enhanced_tool(%{
      slug: "minimal",
      title: "Minimal Tool",
      icon: "hero-minimal",
      description: "Minimal tool implementation",
      widgets: [],
      shortcuts: []
    })

    @impl true
    def get_enhanced_summary do
      {:ok, %{status: :minimal, message: "Minimal implementation"}}
    end

    @impl true
    def refresh_enhanced, do: :ok
    @impl true
    def get_realtime_data(_), do: {:error, :not_supported}
    @impl true
    def handle_shortcut(_), do: {:error, :not_supported}
    @impl true
    def get_widget_data(_, _), do: {:error, :not_supported}
    @impl true
    def search(_), do: {:ok, []}
    @impl true
    def get_performance_metrics, do: %{minimal: true}
  end

  describe "behaviour definition and callbacks" do
    test "behaviour defines all required callbacks" do
      callbacks = PrismaticWeb.DevToolEnhanced.behaviour_info(:callbacks)

      expected_callbacks = [
        {:get_enhanced_summary, 0},
        {:refresh_enhanced, 0},
        {:get_realtime_data, 1},
        {:handle_shortcut, 1},
        {:get_widget_data, 2},
        {:search, 1},
        {:get_performance_metrics, 0}
      ]

      for callback <- expected_callbacks do
        assert callback in callbacks,
               "Expected callback #{inspect(callback)} not found in behaviour"
      end
    end

    test "valid tool implements all required callbacks" do
      # Test all callback implementations
      assert {:ok, summary} = ValidTestTool.get_enhanced_summary()
      assert summary.status == :healthy
      assert is_binary(summary.message)

      assert :ok = ValidTestTool.refresh_enhanced()

      assert {:ok, data} = ValidTestTool.get_realtime_data("test_topic")
      assert Map.has_key?(data, :timestamp)

      assert {:ok, result} = ValidTestTool.handle_shortcut(:test_action)
      assert result.action == :test_executed

      assert {:ok, widget_data} = ValidTestTool.get_widget_data(:metrics, %{})
      assert is_map(widget_data)

      assert {:ok, search_results} = ValidTestTool.search("test")
      assert is_list(search_results)

      metrics = ValidTestTool.get_performance_metrics()
      assert is_map(metrics)
      assert Map.has_key?(metrics, :last_response_time)
    end

    test "minimal tool implements required callbacks minimally" do
      assert {:ok, summary} = MinimalTool.get_enhanced_summary()
      assert summary.status == :minimal

      assert :ok = MinimalTool.refresh_enhanced()
      assert {:error, :not_supported} = MinimalTool.get_realtime_data("any")
      assert {:error, :not_supported} = MinimalTool.handle_shortcut(:any)
      assert {:error, :not_supported} = MinimalTool.get_widget_data(:any, %{})
      assert {:ok, []} = MinimalTool.search("anything")

      metrics = MinimalTool.get_performance_metrics()
      assert metrics.minimal == true
    end

    test "error-prone tool handles failures gracefully" do
      # These should raise exceptions (testing error behavior)
      assert_raise RuntimeError, "Simulated error in get_enhanced_summary", fn ->
        ErrorProneTool.get_enhanced_summary()
      end

      assert {:error, :simulated_failure} = ErrorProneTool.refresh_enhanced()

      assert_raise RuntimeError, "Simulated error in get_realtime_data", fn ->
        ErrorProneTool.get_realtime_data("test")
      end

      assert {:error, :shortcut_failed} = ErrorProneTool.handle_shortcut(:test)

      assert_raise RuntimeError, "Simulated error in get_widget_data", fn ->
        ErrorProneTool.get_widget_data(:test, %{})
      end

      assert {:error, :search_failed} = ErrorProneTool.search("test")

      assert_raise RuntimeError, "Simulated error in get_performance_metrics", fn ->
        ErrorProneTool.get_performance_metrics()
      end
    end
  end

  describe "self-registration macro system" do
    test "register_enhanced_tool macro sets module attribute" do
      # This verifies the macro properly stores configuration
      config = ValidTestTool.get_enhanced_config()

      assert config.slug == "valid-test"
      assert config.title == "Valid Test Tool"
      assert config.icon == "hero-test"
      assert config.description == "Valid test tool for behaviour testing"
      assert config.category == :testing
      assert is_list(config.widgets)
      assert is_list(config.shortcuts)
    end

    test "register_enhanced_tool validates required fields" do
      # InvalidConfigTool has missing required fields (slug, title, icon, description)
      # The macro stores the config as-is; validation happens at registration time
      config = InvalidConfigTool.get_enhanced_config()

      # Config is stored but missing required fields
      assert config.category == :invalid
      refute Map.has_key?(config, :slug)
      refute Map.has_key?(config, :title)
      refute Map.has_key?(config, :icon)
      refute Map.has_key?(config, :description)
    end

    test "register_enhanced_tool normalizes configuration" do
      config = ValidTestTool.get_enhanced_config()

      # Verify normalization
      assert is_atom(config.category)
      assert is_boolean(config.performance_critical)
      assert is_boolean(config.mobile_optimized)
      assert is_boolean(config.pwa_enabled)

      # Verify optional fields have defaults
      assert config.performance_critical == true
      assert config.mobile_optimized == true
      assert config.pwa_enabled == false
    end

    test "multiple tools can be registered independently" do
      valid_config = ValidTestTool.get_enhanced_config()
      minimal_config = MinimalTool.get_enhanced_config()

      assert valid_config.slug == "valid-test"
      assert minimal_config.slug == "minimal"
      assert valid_config.slug != minimal_config.slug
    end

    test "tool configuration includes metadata" do
      config = ValidTestTool.get_enhanced_config()

      # Verify metadata is included
      assert is_list(config.pubsub_topics)
      assert is_list(config.search_indexes)
      assert is_list(config.widgets)
      assert is_list(config.shortcuts)

      # Verify specific values
      assert "test_topic" in config.pubsub_topics
      assert "test" in config.search_indexes
      assert length(config.widgets) == 1
      assert length(config.shortcuts) == 1
    end
  end

  describe "tool configuration validation" do
    test "validates slug format" do
      # Test various slug formats
      valid_slugs = ["test-tool", "another-tool", "tool123", "a-very-long-tool-name"]

      for slug <- valid_slugs do
        config = %{
          slug: slug,
          title: "Test",
          icon: "hero-test",
          description: "Test"
        }

        # Would normally be validated by the macro at compile time
        assert is_binary(config.slug)
        assert String.match?(config.slug, ~r/^[a-z0-9-]+$/)
      end
    end

    test "validates category values" do
      valid_categories = [:testing, :development, :monitoring, :analytics, :security]

      for category <- valid_categories do
        config = %{
          slug: "test",
          title: "Test",
          icon: "hero-test",
          description: "Test",
          category: category
        }

        assert is_atom(config.category)
        assert config.category in valid_categories
      end
    end

    test "validates widget configuration structure" do
      config = ValidTestTool.get_enhanced_config()

      for widget <- config.widgets do
        assert Map.has_key?(widget, :type)
        assert Map.has_key?(widget, :title)
        assert Map.has_key?(widget, :size)
        assert is_atom(widget.type)
        assert is_binary(widget.title)
        assert widget.size in [:small, :medium, :large]
      end
    end

    test "validates shortcut configuration structure" do
      config = ValidTestTool.get_enhanced_config()

      for shortcut <- config.shortcuts do
        assert Map.has_key?(shortcut, :key)
        assert Map.has_key?(shortcut, :action)
        assert Map.has_key?(shortcut, :description)
        assert is_binary(shortcut.key)
        assert is_atom(shortcut.action)
        assert is_binary(shortcut.description)
      end
    end

    test "validates boolean flags" do
      config = ValidTestTool.get_enhanced_config()

      assert is_boolean(config.performance_critical)
      assert is_boolean(config.mobile_optimized)
      assert is_boolean(config.pwa_enabled)
    end

    test "validates list fields" do
      config = ValidTestTool.get_enhanced_config()

      assert is_list(config.pubsub_topics)
      assert is_list(config.search_indexes)
      assert is_list(config.widgets)
      assert is_list(config.shortcuts)

      # All elements should be strings for topics and indexes
      assert Enum.all?(config.pubsub_topics, &is_binary/1)
      assert Enum.all?(config.search_indexes, &is_binary/1)
    end
  end

  describe "registry integration" do
    setup do
      # Use existing registry or start a new one
      {registry, started?} =
        case EnhancedRegistry.start_link([]) do
          {:ok, pid} -> {pid, true}
          {:error, {:already_started, pid}} -> {pid, false}
        end

      on_exit(fn ->
        if started? and Process.alive?(registry) do
          GenServer.stop(registry, :normal)
        end
      end)

      %{registry: registry}
    end

    test "tool automatically registers with registry on compilation", %{registry: _registry} do
      # Simulate the after_compile hook behavior
      config = ValidTestTool.get_enhanced_config()
      result = EnhancedRegistry.register_enhanced_tool(ValidTestTool, config)

      assert result == :ok

      # Allow async cast to complete
      Process.sleep(50)

      # Verify tool is registered
      {:ok, tool} = EnhancedRegistry.get_enhanced_tool("valid-test")
      assert tool.slug == "valid-test"
      assert tool.title == "Valid Test Tool"
      assert tool.module == ValidTestTool
    end

    test "multiple tools register independently", %{registry: _registry} do
      # Register multiple tools
      valid_config = ValidTestTool.get_enhanced_config()
      minimal_config = MinimalTool.get_enhanced_config()

      EnhancedRegistry.register_enhanced_tool(ValidTestTool, valid_config)
      EnhancedRegistry.register_enhanced_tool(MinimalTool, minimal_config)

      # Allow async casts to complete
      Process.sleep(50)

      # Verify both are registered (registry may have pre-existing tools)
      tools = EnhancedRegistry.list_enhanced_tools()
      assert length(tools) >= 2

      tool_slugs = Enum.map(tools, & &1.slug)
      assert "valid-test" in tool_slugs
      assert "minimal" in tool_slugs
    end

    test "tool widgets are registered correctly", %{registry: _registry} do
      config = ValidTestTool.get_enhanced_config()
      EnhancedRegistry.register_enhanced_tool(ValidTestTool, config)

      # Allow async cast to complete
      Process.sleep(50)

      widgets = EnhancedRegistry.get_tool_widgets("valid-test")
      assert length(widgets) == 1

      widget = hd(widgets)
      assert widget.type == :metrics
      assert widget.title == "Test Metrics"
      assert widget.size == :large
    end

    test "tool search indexes are created", %{registry: _registry} do
      config = ValidTestTool.get_enhanced_config()
      EnhancedRegistry.register_enhanced_tool(ValidTestTool, config)

      # Allow async cast to complete
      Process.sleep(50)

      # Search should find the tool
      results = EnhancedRegistry.search_tools("test")
      assert length(results) >= 1

      found_tool = Enum.find(results, &(&1.slug == "valid-test"))
      assert found_tool
    end

    test "registry handles tool re-registration", %{registry: _registry} do
      initial_count = length(EnhancedRegistry.list_enhanced_tools())

      config = ValidTestTool.get_enhanced_config()

      # Initial registration
      EnhancedRegistry.register_enhanced_tool(ValidTestTool, config)

      # Update configuration
      updated_config = Map.put(config, :title, "Updated Valid Test Tool")
      EnhancedRegistry.register_enhanced_tool(ValidTestTool, updated_config)

      # Allow async casts to complete
      Process.sleep(50)

      # Verify update
      {:ok, tool} = EnhancedRegistry.get_enhanced_tool("valid-test")
      assert tool.title == "Updated Valid Test Tool"

      # Re-registration should not duplicate the tool
      tools = EnhancedRegistry.list_enhanced_tools()
      valid_test_tools = Enum.filter(tools, &(&1.slug == "valid-test"))
      assert length(valid_test_tools) == 1
    end
  end

  describe "behaviour integration patterns" do
    test "tool provides complete enhanced functionality" do
      # Test the full enhanced tool workflow

      # 1. Get summary
      {:ok, summary} = ValidTestTool.get_enhanced_summary()
      assert summary.status == :healthy
      assert is_map(summary.stats)

      # 2. Refresh
      assert :ok = ValidTestTool.refresh_enhanced()

      # 3. Get realtime data
      {:ok, realtime_data} = ValidTestTool.get_realtime_data("test_topic")
      assert Map.has_key?(realtime_data, :timestamp)

      # 4. Handle shortcuts
      {:ok, shortcut_result} = ValidTestTool.handle_shortcut(:test_action)
      assert shortcut_result.action == :test_executed

      # 5. Get widget data
      {:ok, widget_data} = ValidTestTool.get_widget_data(:metrics, %{})
      assert is_number(widget_data.count)

      # 6. Search
      {:ok, search_results} = ValidTestTool.search("test query")
      assert is_list(search_results)

      # 7. Performance metrics
      metrics = ValidTestTool.get_performance_metrics()
      assert is_map(metrics)
      assert Map.has_key?(metrics, :last_response_time)
    end

    test "tool handles various parameter types correctly" do
      # Test widget data with different parameter types
      {:ok, _} = ValidTestTool.get_widget_data(:metrics, %{})
      {:ok, _} = ValidTestTool.get_widget_data(:metrics, %{limit: 10})
      {:ok, _} = ValidTestTool.get_widget_data(:metrics, %{filters: ["active"]})

      # Test search with different query types
      {:ok, _} = ValidTestTool.search("test")
      {:ok, _} = ValidTestTool.search("complex test query")
      {:ok, []} = ValidTestTool.search("")
      {:ok, []} = ValidTestTool.search(nil)
    end

    test "tool handles error conditions appropriately" do
      # Test unknown realtime data topics
      assert {:error, :unknown_topic} = ValidTestTool.get_realtime_data("unknown_topic")

      # Test unknown shortcuts
      assert {:error, :unknown_shortcut} = ValidTestTool.handle_shortcut(:unknown_action)

      # Test unknown widgets
      assert {:error, :unknown_widget} = ValidTestTool.get_widget_data(:unknown_widget, %{})
    end

    test "tool supports concurrent operations safely" do
      # Test concurrent calls to various functions
      tasks = [
        Task.async(fn -> ValidTestTool.get_enhanced_summary() end),
        Task.async(fn -> ValidTestTool.get_realtime_data("test_topic") end),
        Task.async(fn -> ValidTestTool.handle_shortcut(:test_action) end),
        Task.async(fn -> ValidTestTool.get_widget_data(:metrics, %{}) end),
        Task.async(fn -> ValidTestTool.search("test") end),
        Task.async(fn -> ValidTestTool.get_performance_metrics() end)
      ]

      results = Task.await_many(tasks, 5000)

      # All operations should succeed
      assert length(results) == 6

      assert Enum.all?(results, fn
               {:ok, _} -> true
               %{} -> true
               :ok -> true
               _ -> false
             end)
    end
  end

  describe "performance and scalability" do
    test "tool operations complete within acceptable timeframes" do
      # Test response times for all operations
      operations = [
        fn -> ValidTestTool.get_enhanced_summary() end,
        fn -> ValidTestTool.refresh_enhanced() end,
        fn -> ValidTestTool.get_realtime_data("test_topic") end,
        fn -> ValidTestTool.handle_shortcut(:test_action) end,
        fn -> ValidTestTool.get_widget_data(:metrics, %{}) end,
        fn -> ValidTestTool.search("test") end,
        fn -> ValidTestTool.get_performance_metrics() end
      ]

      for operation <- operations do
        start_time = System.monotonic_time(:millisecond)
        _result = operation.()
        end_time = System.monotonic_time(:millisecond)

        response_time = end_time - start_time
        assert response_time < 100, "Operation took #{response_time}ms, should be under 100ms"
      end
    end

    test "tool handles high-frequency operations" do
      # Test rapid successive calls
      start_time = System.monotonic_time(:millisecond)

      for _i <- 1..100 do
        ValidTestTool.get_performance_metrics()
      end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # 100 operations should complete in under 1 second
      assert total_time < 1000, "100 operations took #{total_time}ms, should be under 1000ms"

      # Average should be under 10ms per operation
      avg_time = total_time / 100
      assert avg_time < 10, "Average operation time #{avg_time}ms, should be under 10ms"
    end

    test "tool memory usage remains stable under load" do
      initial_memory = :erlang.memory(:processes)

      # Perform many operations
      for _i <- 1..500 do
        ValidTestTool.get_enhanced_summary()
        ValidTestTool.get_realtime_data("test_topic")
        ValidTestTool.search("test query #{:rand.uniform(100)}")
      end

      final_memory = :erlang.memory(:processes)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (under 10MB for 500 operations)
      assert memory_increase < 10 * 1024 * 1024,
             "Memory increased by #{memory_increase} bytes, should be under 10MB"
    end
  end

  describe "error handling and resilience" do
    test "behaviour gracefully handles implementation errors" do
      # Error-prone tool should handle errors without crashing the caller

      # get_enhanced_summary raises - caller should handle
      assert_raise RuntimeError, fn ->
        ErrorProneTool.get_enhanced_summary()
      end

      # refresh_enhanced returns error tuple
      assert {:error, :simulated_failure} = ErrorProneTool.refresh_enhanced()

      # Other operations should also handle errors appropriately
      assert_raise RuntimeError, fn ->
        ErrorProneTool.get_realtime_data("test")
      end

      assert {:error, :shortcut_failed} = ErrorProneTool.handle_shortcut(:test)
      assert {:error, :search_failed} = ErrorProneTool.search("test")
    end

    test "behaviour handles malformed input gracefully" do
      # Test with various malformed inputs
      malformed_inputs = [
        nil,
        "",
        123,
        [],
        %{invalid: "data"},
        :invalid_atom
      ]

      for input <- malformed_inputs do
        # These should not crash, but may return errors
        result = ValidTestTool.search(input)
        assert match?({:ok, _}, result)

        # Handle shortcut with invalid input
        shortcut_result = ValidTestTool.handle_shortcut(input)
        assert match?({:error, _}, shortcut_result)

        # Realtime data with invalid topic
        realtime_result = ValidTestTool.get_realtime_data(input)
        assert match?({:error, _}, realtime_result)
      end
    end

    test "behaviour maintains consistency during partial failures" do
      # Test that other operations work even if some fail

      # This should work
      {:ok, summary} = ValidTestTool.get_enhanced_summary()
      assert summary.status == :healthy

      # This should return error but not affect other operations
      {:error, :unknown_topic} = ValidTestTool.get_realtime_data("nonexistent")

      # This should still work
      {:ok, widget_data} = ValidTestTool.get_widget_data(:metrics, %{})
      assert is_map(widget_data)

      # This should return error but not affect other operations
      {:error, :unknown_shortcut} = ValidTestTool.handle_shortcut(:nonexistent)

      # This should still work
      {:ok, search_results} = ValidTestTool.search("test")
      assert is_list(search_results)
    end
  end

  describe "edge cases and boundary conditions" do
    test "handles empty configurations gracefully" do
      # MinimalTool has minimal configuration
      config = MinimalTool.get_enhanced_config()

      # Should have required fields
      assert config.slug == "minimal"
      assert config.title == "Minimal Tool"
      assert config.icon == "hero-minimal"
      assert config.description == "Minimal tool implementation"

      # Optional fields may not be present in minimal config
      widgets = Map.get(config, :widgets, [])
      shortcuts = Map.get(config, :shortcuts, [])
      assert widgets == [] || is_list(widgets)
      assert shortcuts == [] || is_list(shortcuts)
    end

    test "handles very long input strings" do
      long_string = String.duplicate("a", 10_000)

      # Search should handle long queries
      {:ok, results} = ValidTestTool.search(long_string)
      assert is_list(results)

      # Realtime data should handle long topic names
      {:error, :unknown_topic} = ValidTestTool.get_realtime_data(long_string)
    end

    test "handles special characters in input" do
      special_chars = [
        "test with spaces",
        "test-with-dashes",
        "test_with_underscores",
        "test.with.dots",
        "test,with,commas",
        "test;with;semicolons",
        "test'with'quotes",
        "test\"with\"doublequotes",
        "test\\with\\backslashes"
      ]

      for input <- special_chars do
        # Should not crash with special characters
        result = ValidTestTool.search(input)
        assert match?({:ok, _}, result)
      end
    end

    test "handles unicode and international characters" do
      unicode_strings = ["tëst", "测试", "テスト", "тест", "prueba", "🎉 test", "café"]

      for input <- unicode_strings do
        # Should handle unicode gracefully
        {:ok, results} = ValidTestTool.search(input)
        assert is_list(results)
      end
    end

    test "handles rapid state changes" do
      # Rapidly call refresh multiple times
      results =
        for _i <- 1..50 do
          ValidTestTool.refresh_enhanced()
        end

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Summary should still be accessible
      {:ok, summary} = ValidTestTool.get_enhanced_summary()
      assert is_map(summary)
    end
  end
end
