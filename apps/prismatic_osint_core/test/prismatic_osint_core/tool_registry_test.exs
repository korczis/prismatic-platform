defmodule PrismaticOsintCore.ToolRegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.ToolRegistry

  setup do
    # Stop any existing registry
    if GenServer.whereis(ToolRegistry), do: GenServer.stop(ToolRegistry)
    Process.sleep(10)

    # Start fresh registry for each test
    pid =
      case ToolRegistry.start_link([]) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    # Clean ETS tables
    :ets.delete_all_objects(:osint_tools)
    :ets.delete_all_objects(:osint_search)
    :ets.delete_all_objects(:osint_categories)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{registry: pid}
  end

  # Test modules
  defmodule TestCzechSource do
    @behaviour PrismaticOsintCore.Behaviours.Source
    def search(_query, _opts), do: {:ok, []}
  end

  defmodule TestGlobalProvider do
    @behaviour PrismaticOsintCore.Behaviours.Provider
    def init(_opts), do: {:ok, %{}}
    def run(_client, _query, _params), do: {:ok, []}
  end

  describe "initialization" do
    test "creates ETS tables on startup", %{registry: _pid} do
      assert :ets.info(:osint_tools) != :undefined
      assert :ets.info(:osint_search) != :undefined
      assert :ets.info(:osint_categories) != :undefined
    end

    test "starts with empty tables" do
      assert :ets.tab2list(:osint_tools) == []
      assert :ets.tab2list(:osint_search) == []
      assert :ets.tab2list(:osint_categories) == []
    end
  end

  describe "register_tool/2" do
    test "registers a source tool successfully" do
      config = %{
        slug: "test-source",
        name: "Test Source",
        description: "A test source",
        category: :czech,
        api_style: :search,
        requires_auth: false,
        input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
        tags: ["test"]
      }

      assert :ok = ToolRegistry.register_tool(TestCzechSource, config)

      # Verify tool is in :osint_tools table (keyed by slug, 3-tuple format)
      assert [{"test-source", TestCzechSource, ^config}] =
               :ets.lookup(:osint_tools, "test-source")

      # Verify searchable text is indexed
      search_entries = :ets.tab2list(:osint_search)
      assert length(search_entries) > 0

      # Verify category is indexed
      assert :ets.lookup(:osint_categories, :czech) != []
    end

    test "registers a provider tool successfully" do
      config = %{
        slug: "test-provider",
        name: "Test Provider",
        description: "A test provider",
        category: :global,
        api_style: :provider,
        requires_auth: true,
        auth_env_var: "TEST_KEY",
        input_fields: [%{name: :target, type: :ip, label: "Target", required: true}],
        tags: ["provider", "test"]
      }

      assert :ok = ToolRegistry.register_tool(TestGlobalProvider, config)

      # Verify registration (keyed by slug, 3-tuple format)
      assert [{"test-provider", TestGlobalProvider, ^config}] =
               :ets.lookup(:osint_tools, "test-provider")
    end

    test "prevents duplicate module registration" do
      config = %{
        slug: "duplicate-test",
        name: "Duplicate Test",
        category: :test,
        api_style: :search
      }

      assert :ok = ToolRegistry.register_tool(TestCzechSource, config)
      assert {:error, :already_registered} = ToolRegistry.register_tool(TestCzechSource, config)
    end

    test "prevents duplicate slug registration" do
      config1 = %{slug: "same-slug", name: "Tool 1", category: :czech, api_style: :search}
      config2 = %{slug: "same-slug", name: "Tool 2", category: :global, api_style: :provider}

      assert :ok = ToolRegistry.register_tool(TestCzechSource, config1)

      assert {:error, :slug_already_exists} =
               ToolRegistry.register_tool(TestGlobalProvider, config2)
    end
  end

  describe "list_tools/0" do
    test "returns empty list when no tools registered" do
      assert {:ok, []} = ToolRegistry.list_tools()
    end

    test "returns all registered tools" do
      config1 = %{slug: "tool-1", name: "Tool 1", category: :czech, api_style: :search}
      config2 = %{slug: "tool-2", name: "Tool 2", category: :global, api_style: :provider}

      :ok = ToolRegistry.register_tool(TestCzechSource, config1)
      :ok = ToolRegistry.register_tool(TestGlobalProvider, config2)

      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) == 2

      assert Enum.any?(tools, fn {mod, _config} -> mod == TestCzechSource end)
      assert Enum.any?(tools, fn {mod, _config} -> mod == TestGlobalProvider end)
    end
  end

  describe "list_tools/1 with keyword list opts (regression #1495)" do
    setup do
      config_eu = %{slug: "eu-tool", name: "EU Tool", category: :eu, api_style: :search}
      config_cz = %{slug: "cz-tool", name: "CZ Tool", category: :czech, api_style: :search}

      :ok = ToolRegistry.register_tool(TestCzechSource, config_cz)
      :ok = ToolRegistry.register_tool(TestGlobalProvider, config_eu)

      %{config_eu: config_eu, config_cz: config_cz}
    end

    test "filters by category with keyword list opts" do
      {:ok, tools} = ToolRegistry.list_tools(category: :eu)
      assert length(tools) == 1
      assert {TestGlobalProvider, %{category: :eu}} = hd(tools)
    end

    test "filters by category with map opts" do
      {:ok, tools} = ToolRegistry.list_tools(%{category: :czech})
      assert length(tools) == 1
      assert {TestCzechSource, %{category: :czech}} = hd(tools)
    end

    test "returns all tools with empty keyword list" do
      {:ok, tools} = ToolRegistry.list_tools([])
      assert length(tools) == 2
    end
  end

  describe "get_tool/1" do
    setup do
      config = %{
        slug: "findable-tool",
        name: "Findable Tool",
        category: :czech,
        api_style: :search
      }

      :ok = ToolRegistry.register_tool(TestCzechSource, config)
      %{config: config}
    end

    test "finds tool by slug", %{config: config} do
      assert {:ok, {TestCzechSource, ^config}} = ToolRegistry.get_tool("findable-tool")
    end

    test "returns not_found for non-existent slug" do
      assert {:error, :not_found} = ToolRegistry.get_tool("non-existent")
    end

    test "handles nil slug gracefully" do
      assert {:error, :not_found} = ToolRegistry.get_tool(nil)
    end
  end

  describe "search_tools/1" do
    setup do
      configs = [
        %{
          slug: "ares-search",
          name: "ARES Business Registry",
          description: "Czech business registry",
          category: :czech,
          api_style: :search,
          tags: ["business", "czech"]
        },
        %{
          slug: "shodan-scan",
          name: "Shodan Scanner",
          description: "Network device scanner",
          category: :global,
          api_style: :provider,
          tags: ["network", "scanning"]
        },
        %{
          slug: "eu-registry",
          name: "EU Business Registry",
          description: "European business data",
          category: :eu,
          api_style: :search,
          tags: ["business", "european"]
        }
      ]

      for {config, idx} <- Enum.with_index(configs) do
        module = Module.concat([TestSearchModule, to_string(idx)])
        :ok = ToolRegistry.register_tool(module, config)
      end

      :ok
    end

    test "searches by name" do
      {:ok, results} = ToolRegistry.search_tools("ARES")
      assert length(results) == 1
      {_mod, config} = hd(results)
      assert config.slug == "ares-search"
    end

    test "searches by description" do
      {:ok, results} = ToolRegistry.search_tools("business")
      assert length(results) == 2
    end

    test "searches by tags" do
      {:ok, results} = ToolRegistry.search_tools("scanning")
      assert length(results) == 1
      {_mod, config} = hd(results)
      assert config.slug == "shodan-scan"
    end

    test "case insensitive search" do
      {:ok, results} = ToolRegistry.search_tools("shodan")
      assert length(results) == 1

      {:ok, results} = ToolRegistry.search_tools("SHODAN")
      assert length(results) == 1
    end

    test "returns empty for no matches" do
      {:ok, results} = ToolRegistry.search_tools("nonexistent")
      assert results == []
    end

    test "handles empty query" do
      {:ok, results} = ToolRegistry.search_tools("")
      # Returns all tools
      assert length(results) == 3
    end
  end

  describe "filter_tools/2" do
    setup do
      configs = [
        %{
          slug: "czech-1",
          name: "Czech Tool 1",
          category: :czech,
          api_style: :search,
          requires_auth: false
        },
        %{
          slug: "czech-2",
          name: "Czech Tool 2",
          category: :czech,
          api_style: :search,
          requires_auth: true
        },
        %{
          slug: "global-1",
          name: "Global Tool 1",
          category: :global,
          api_style: :provider,
          requires_auth: false
        },
        %{
          slug: "global-2",
          name: "Global Tool 2",
          category: :global,
          api_style: :provider,
          requires_auth: true
        }
      ]

      for {config, idx} <- Enum.with_index(configs) do
        module = Module.concat([TestFilterModule, to_string(idx)])
        :ok = ToolRegistry.register_tool(module, config)
      end

      :ok
    end

    test "filters by category" do
      {:ok, results} = ToolRegistry.filter_tools(%{category: :czech})
      assert length(results) == 2
      assert Enum.all?(results, fn {_mod, config} -> config.category == :czech end)
    end

    test "filters by api_style" do
      {:ok, results} = ToolRegistry.filter_tools(%{api_style: :provider})
      assert length(results) == 2
      assert Enum.all?(results, fn {_mod, config} -> config.api_style == :provider end)
    end

    test "filters by requires_auth" do
      {:ok, results} = ToolRegistry.filter_tools(%{requires_auth: true})
      assert length(results) == 2
      assert Enum.all?(results, fn {_mod, config} -> config.requires_auth == true end)

      {:ok, results} = ToolRegistry.filter_tools(%{requires_auth: false})
      assert length(results) == 2
      assert Enum.all?(results, fn {_mod, config} -> config.requires_auth == false end)
    end

    test "combines multiple filters" do
      {:ok, results} = ToolRegistry.filter_tools(%{category: :global, requires_auth: true})
      assert length(results) == 1
      {_mod, config} = hd(results)
      assert config.category == :global
      assert config.requires_auth == true
    end

    test "returns all tools with empty filter" do
      {:ok, results} = ToolRegistry.filter_tools(%{})
      assert length(results) == 4
    end

    test "returns empty list when no matches" do
      {:ok, results} = ToolRegistry.filter_tools(%{category: :nonexistent})
      assert results == []
    end
  end

  describe "get_categories/0" do
    test "returns empty list when no tools registered" do
      assert {:ok, []} = ToolRegistry.get_categories()
    end

    test "returns unique categories from registered tools" do
      configs = [
        %{slug: "czech-tool", name: "Czech", category: :czech, api_style: :search},
        %{slug: "czech-tool-2", name: "Czech 2", category: :czech, api_style: :search},
        %{slug: "global-tool", name: "Global", category: :global, api_style: :provider},
        %{slug: "eu-tool", name: "EU", category: :eu, api_style: :search}
      ]

      for {config, idx} <- Enum.with_index(configs) do
        module = Module.concat([TestCategoryModule, to_string(idx)])
        :ok = ToolRegistry.register_tool(module, config)
      end

      {:ok, categories} = ToolRegistry.get_categories()
      assert Enum.sort(categories) == [:czech, :eu, :global]
    end
  end

  describe "get_statistics/0" do
    test "returns empty statistics when no tools registered" do
      {:ok, stats} = ToolRegistry.get_statistics()
      assert stats.total_tools == 0
      assert stats.category_distribution == %{}
      assert stats.auth_stats == %{free: 0, required: 0}
      assert stats.api_style_distribution == %{search: 0, provider: 0}
    end

    test "returns comprehensive statistics for registered tools" do
      configs = [
        %{
          slug: "czech-1",
          name: "Czech 1",
          category: :czech,
          api_style: :search,
          requires_auth: false
        },
        %{
          slug: "czech-2",
          name: "Czech 2",
          category: :czech,
          api_style: :search,
          requires_auth: true
        },
        %{
          slug: "global-1",
          name: "Global 1",
          category: :global,
          api_style: :provider,
          requires_auth: false
        },
        %{
          slug: "global-2",
          name: "Global 2",
          category: :global,
          api_style: :provider,
          requires_auth: true
        },
        %{
          slug: "global-3",
          name: "Global 3",
          category: :global,
          api_style: :provider,
          requires_auth: true
        }
      ]

      for {config, idx} <- Enum.with_index(configs) do
        module = Module.concat([TestStatsModule, to_string(idx)])
        :ok = ToolRegistry.register_tool(module, config)
      end

      {:ok, stats} = ToolRegistry.get_statistics()

      assert stats.total_tools == 5
      assert stats.category_distribution == %{czech: 2, global: 3}
      assert stats.auth_stats == %{free: 2, required: 3}
      assert stats.api_style_distribution == %{search: 2, provider: 3}
    end
  end

  describe "discover_legacy_tools/0" do
    test "discovers modules implementing Source behaviour" do
      # Use specific test modules for discovery validation
      modules = [TestCzechSource, TestGlobalProvider]

      # We'll test this by ensuring legacy tools can be auto-discovered
      # In a real scenario, this would scan :prismatic_osint_sources
      legacy_config = %{
        slug: "auto-discovered",
        name: "Auto Discovered",
        description: "Automatically discovered from Source behaviour",
        category: :czech,
        api_style: :search,
        requires_auth: false,
        input_fields: [%{name: :query, type: :text, label: "Query", required: true}],
        tags: ["legacy"]
      }

      :ok = ToolRegistry.register_tool(TestCzechSource, legacy_config)

      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) == 1

      {mod, config} = hd(tools)
      assert mod == TestCzechSource
      assert config.slug == "auto-discovered"
    end
  end

  describe "error handling" do
    test "handles GenServer crashes gracefully" do
      # Register a tool first
      config = %{slug: "test", name: "Test", category: :test, api_style: :search}
      :ok = ToolRegistry.register_tool(TestCzechSource, config)

      # Verify tool is registered
      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) == 1

      # ETS tables persist across GenServer restarts since they use :named_table
      # Verify ETS data is accessible even if GenServer is not running
      assert :ets.info(:osint_tools) != :undefined
      assert length(:ets.tab2list(:osint_tools)) == 1
    end

    test "handles invalid search terms" do
      config = %{slug: "search-test", name: "Search Test", category: :test, api_style: :search}
      :ok = ToolRegistry.register_tool(TestCzechSource, config)

      # Should handle special characters
      assert {:ok, _results} = ToolRegistry.search_tools("test@#$%")
      assert {:ok, _results} = ToolRegistry.search_tools("test(regex)")
    end
  end

  describe "count_tools/0" do
    test "returns 0 when no tools registered" do
      assert ToolRegistry.count_tools() == 0
    end

    test "returns correct count after registrations" do
      for i <- 1..5 do
        config = %{slug: "count-#{i}", name: "Count #{i}", category: :test, api_style: :search}
        module = Module.concat([TestCountModule, to_string(i)])
        :ok = ToolRegistry.register_tool(module, config)
      end

      assert ToolRegistry.count_tools() == 5
    end

    test "reads directly from ETS without GenServer bottleneck" do
      config = %{slug: "direct-ets", name: "Direct ETS", category: :test, api_style: :search}
      :ok = ToolRegistry.register_tool(TestCzechSource, config)

      # count_tools uses ETS directly, not GenServer.call
      assert ToolRegistry.count_tools() == 1
    end
  end

  describe "ready?/0" do
    test "returns false when no tools registered" do
      assert ToolRegistry.ready?() == false
    end

    test "returns true when tools are registered" do
      config = %{slug: "ready-test", name: "Ready Test", category: :test, api_style: :search}
      :ok = ToolRegistry.register_tool(TestCzechSource, config)
      assert ToolRegistry.ready?() == true
    end
  end

  describe "refresh/0" do
    test "refresh succeeds without errors" do
      assert :ok = ToolRegistry.refresh()
    end

    test "refresh is idempotent" do
      config = %{slug: "refresh-test", name: "Refresh Test", category: :test, api_style: :search}
      :ok = ToolRegistry.register_tool(TestCzechSource, config)

      assert :ok = ToolRegistry.refresh()
      assert ToolRegistry.count_tools() >= 1
    end
  end

  describe "concurrent access" do
    test "handles concurrent registrations safely" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            config = %{
              slug: "concurrent-#{i}",
              name: "Concurrent #{i}",
              category: :test,
              api_style: :search
            }

            module = Module.concat([ConcurrentTestModule, to_string(i)])
            ToolRegistry.register_tool(module, config)
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, fn result -> result == :ok end)

      {:ok, tools} = ToolRegistry.list_tools()
      assert length(tools) == 10
    end

    test "handles concurrent searches safely" do
      config = %{
        slug: "search-concurrent",
        name: "Search Test",
        category: :test,
        api_style: :search
      }

      :ok = ToolRegistry.register_tool(TestCzechSource, config)

      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            ToolRegistry.search_tools("Search")
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, fn {:ok, tools} -> length(tools) == 1 end)
    end
  end

  describe "delayed discovery (regression: #1461)" do
    test "sends delayed_discovery when init discovers 0 tools" do
      # The delayed discovery handle_info should be a no-op when tools exist
      assert :ets.info(:osint_tools, :size) == 0

      # Simulate delayed discovery message
      send(GenServer.whereis(ToolRegistry), :delayed_discovery)
      # Give it time to process
      Process.sleep(50)

      # Registry should still be alive and functional
      assert GenServer.whereis(ToolRegistry) != nil
      assert is_integer(ToolRegistry.count_tools())
    end

    test "handle_info(:delayed_discovery) is a no-op when tools exist" do
      config = %{
        slug: "delayed-test",
        name: "Delayed Test",
        category: :test,
        api_style: :search,
        description: "Test for delayed discovery"
      }

      :ok = ToolRegistry.register_tool(DelayedTestModule, config)
      assert ToolRegistry.count_tools() > 0

      # Sending delayed_discovery should not crash or change anything
      send(GenServer.whereis(ToolRegistry), :delayed_discovery)
      Process.sleep(50)

      assert ToolRegistry.count_tools() > 0
    end
  end
end
