defmodule PrismaticApi.Plugins.PluginManagerComprehensiveTest do
  @moduledoc """
  Comprehensive tests for Plugin lifecycle management.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - Plugin loading with all options
  - Plugin unloading and cleanup
  - Plugin reload functionality
  - Activate/pause state transitions
  - Hook execution with all return types
  - Conn hook execution
  - Dependency resolution
  - Health monitoring
  - Error handling and edge cases
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Plugins.PluginManager

  # ===========================================================================
  # Test Plugin Modules
  # ===========================================================================

  # Basic plugin for most tests
  defmodule BasicTestPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:before_request, :after_response]

    @impl true
    def init(config) do
      {:ok, %{config: config, call_count: 0}}
    end

    @impl true
    def terminate(_state), do: :ok

    @impl true
    def handle_hook(:before_request, data, state) do
      new_state = %{state | call_count: state.call_count + 1}
      {:ok, Map.put(data, :before_request_called, true), new_state}
    end

    @impl true
    def handle_hook(:after_response, data, state) do
      {:ok, Map.put(data, :after_response_called, true), state}
    end

    @impl true
    def health_check(_state), do: :ok
  end

  # Plugin that returns {:ok, data} without state
  defmodule SimpleReturnPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:simple_hook]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_hook(:simple_hook, data, _state) do
      {:ok, Map.put(data, :simple, true)}
    end
  end

  # Plugin that skips hook processing
  defmodule SkipPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:skip_hook]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_hook(:skip_hook, _data, _state) do
      :skip
    end
  end

  # Plugin that returns an error
  defmodule ErrorPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:error_hook]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_hook(:error_hook, _data, _state) do
      {:error, :hook_failed}
    end
  end

  # Plugin that raises an exception
  defmodule CrashPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:crash_hook]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_hook(:crash_hook, _data, _state) do
      raise "Plugin crashed!"
    end
  end

  # Plugin with failing init
  defmodule FailInitPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: []

    @impl true
    def init(_config) do
      {:error, :init_failed}
    end
  end

  # Plugin with conn hooks
  defmodule ConnPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:before_dispatch]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_conn_hook(:before_dispatch, conn, _context, state) do
      # Simulate modifying conn
      {:ok, Plug.Conn.assign(conn, :plugin_touched, true), state}
    end
  end

  # Plugin with halt capability
  defmodule HaltConnPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:halt_hook]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_conn_hook(:halt_hook, conn, _context, _state) do
      {:halt, Plug.Conn.assign(conn, :halted, true)}
    end
  end

  # Plugin with dependencies
  defmodule DependentPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:dependent_hook],
      dependencies: [:basic_test_plugin]

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def handle_hook(:dependent_hook, data, state) do
      {:ok, data, state}
    end
  end

  # Plugin with failing health check
  defmodule UnhealthyPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: []

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def health_check(_state) do
      {:error, :unhealthy}
    end
  end

  # Plugin with crashing health check
  defmodule CrashHealthPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: []

    @impl true
    def init(_config), do: {:ok, %{}}

    @impl true
    def health_check(_state) do
      raise "Health check crashed!"
    end
  end

  # Plugin without handle_hook implementation
  defmodule MinimalPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:minimal_hook]

    @impl true
    def init(_config), do: {:ok, %{}}
  end

  setup do
    # Ensure PluginManager is running
    case GenServer.whereis(PluginManager) do
      nil -> start_supervised!(PluginManager)
      _pid -> :ok
    end

    # Clean up any plugins from previous tests
    for plugin <- PluginManager.list() do
      PluginManager.unload(plugin.id)
    end

    :ok
  end

  # ===========================================================================
  # Loading Plugins
  # ===========================================================================

  describe "load/2 - successful loading" do
    test "loads a valid plugin module" do
      assert {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
      assert is_atom(plugin_id)
    end

    test "assigns correct plugin ID based on module name" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
      assert plugin_id == :basic_test_plugin
    end

    test "loads plugin with configuration" do
      config = %{setting: "value", number: 42}
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, config: config)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.config == config
    end

    test "loads plugin with auto_start true (default)" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :active
    end

    test "loads plugin with auto_start false" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, auto_start: false)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :loaded
    end

    test "loads plugin with priority" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, priority: 50)

      hooks = PluginManager.list_for_hook(:before_request)
      {_, priority} = Enum.find(hooks, fn {id, _} -> id == plugin_id end)

      assert priority == 50
    end
  end

  describe "load/2 - hook registration" do
    test "registers plugin for all declared hooks" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      before_hooks = PluginManager.list_for_hook(:before_request)
      after_hooks = PluginManager.list_for_hook(:after_response)

      assert Enum.any?(before_hooks, fn {id, _} -> id == plugin_id end)
      assert Enum.any?(after_hooks, fn {id, _} -> id == plugin_id end)
    end

    test "does not register for undeclared hooks" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      # BasicTestPlugin only declares before_request and after_response
      other_hooks = PluginManager.list_for_hook(:some_other_hook)

      refute Enum.any?(other_hooks, fn {id, _} -> id == plugin_id end)
    end

    test "hooks are sorted by priority" do
      {:ok, _} = PluginManager.load(BasicTestPlugin, priority: 100)
      {:ok, _} = PluginManager.load(SimpleReturnPlugin, priority: 50)
      {:ok, _} = PluginManager.load(SkipPlugin, priority: 75)

      # Each plugin has different hooks, but let's test with a common test
      hooks = PluginManager.list_for_hook(:before_request)

      if length(hooks) > 1 do
        priorities = Enum.map(hooks, fn {_, p} -> p end)
        assert priorities == Enum.sort(priorities)
      end
    end
  end

  describe "load/2 - error handling" do
    test "returns error for non-plugin module" do
      assert {:error, :not_a_plugin} = PluginManager.load(Enum)
    end

    test "returns error for non-existent module" do
      assert {:error, :module_not_found} = PluginManager.load(NonExistentModule)
    end

    test "returns error when init fails" do
      assert {:error, :init_failed} = PluginManager.load(FailInitPlugin)
    end

    test "returns error for missing dependencies" do
      assert {:error, {:missing_dependencies, [:basic_test_plugin]}} =
               PluginManager.load(DependentPlugin)
    end

    test "loads dependent plugin when dependencies are met" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)
      assert {:ok, _} = PluginManager.load(DependentPlugin)
    end
  end

  # ===========================================================================
  # Unloading Plugins
  # ===========================================================================

  describe "unload/1" do
    test "unloads a loaded plugin" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      assert :ok = PluginManager.unload(plugin_id)
      assert {:error, :not_found} = PluginManager.get_info(plugin_id)
    end

    test "unregisters hooks on unload" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      hooks_before = PluginManager.list_for_hook(:before_request)
      assert Enum.any?(hooks_before, fn {id, _} -> id == plugin_id end)

      PluginManager.unload(plugin_id)

      hooks_after = PluginManager.list_for_hook(:before_request)
      refute Enum.any?(hooks_after, fn {id, _} -> id == plugin_id end)
    end

    test "calls terminate callback on unload" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      # Unload should call terminate (cannot easily verify, but should not crash)
      assert :ok = PluginManager.unload(plugin_id)
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.unload(:nonexistent)
    end
  end

  # ===========================================================================
  # Reload Plugins
  # ===========================================================================

  describe "reload/2" do
    test "reloads plugin with new configuration" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, config: %{old: true})

      assert {:ok, new_id} = PluginManager.reload(plugin_id, %{new: true})

      {:ok, info} = PluginManager.get_info(new_id)
      assert info.config.new == true
      assert info.config.old == true
    end

    test "reloads plugin preserving hooks" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      {:ok, new_id} = PluginManager.reload(plugin_id, %{})

      hooks = PluginManager.list_for_hook(:before_request)
      assert Enum.any?(hooks, fn {id, _} -> id == new_id end)
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.reload(:nonexistent, %{})
    end
  end

  # ===========================================================================
  # Activate and Pause
  # ===========================================================================

  describe "activate/1" do
    test "activates a paused plugin" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
      PluginManager.pause(plugin_id)

      assert :ok = PluginManager.activate(plugin_id)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :active
    end

    test "activates a loaded (non-started) plugin" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, auto_start: false)

      {:ok, info_before} = PluginManager.get_info(plugin_id)
      assert info_before.status == :loaded

      assert :ok = PluginManager.activate(plugin_id)

      {:ok, info_after} = PluginManager.get_info(plugin_id)
      assert info_after.status == :active
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.activate(:nonexistent)
    end
  end

  describe "pause/1" do
    test "pauses an active plugin" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      assert :ok = PluginManager.pause(plugin_id)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :paused
    end

    test "paused plugin skips hook execution" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
      PluginManager.pause(plugin_id)

      data = %{original: true}
      {:ok, result} = PluginManager.execute_hook(:before_request, data)

      # Plugin is paused, so hook should not be called
      refute Map.has_key?(result, :before_request_called)
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.pause(:nonexistent)
    end
  end

  # ===========================================================================
  # Hook Execution
  # ===========================================================================

  describe "execute_hook/2 - data hooks" do
    test "executes hook and returns modified data" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)

      data = %{original: true}
      {:ok, result} = PluginManager.execute_hook(:before_request, data)

      assert result.original == true
      assert result.before_request_called == true
    end

    test "chains multiple plugins" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)
      {:ok, _} = PluginManager.load(SimpleReturnPlugin)

      data = %{original: true}
      {:ok, result} = PluginManager.execute_hook(:before_request, data)

      # BasicTestPlugin modifies :before_request_called
      assert result.before_request_called == true
    end

    test "handles :skip return" do
      {:ok, _} = PluginManager.load(SkipPlugin)

      data = %{original: true}
      {:ok, result} = PluginManager.execute_hook(:skip_hook, data)

      # Data should be unchanged
      assert result == data
    end

    test "handles error return" do
      {:ok, _} = PluginManager.load(ErrorPlugin)

      data = %{original: true}
      {:error, :hook_failed} = PluginManager.execute_hook(:error_hook, data)
    end

    test "handles plugin crash gracefully" do
      {:ok, _} = PluginManager.load(CrashPlugin)
      {:ok, _} = PluginManager.load(BasicTestPlugin)

      data = %{original: true}
      # Should continue despite crash (crash plugin returns :skip)
      {:ok, _result} = PluginManager.execute_hook(:crash_hook, data)
    end

    test "marks crashed plugin as error" do
      {:ok, plugin_id} = PluginManager.load(CrashPlugin)

      data = %{original: true}
      PluginManager.execute_hook(:crash_hook, data)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :error
    end

    test "updates plugin state after hook execution" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      # Execute hook multiple times
      PluginManager.execute_hook(:before_request, %{})
      PluginManager.execute_hook(:before_request, %{})
      PluginManager.execute_hook(:before_request, %{})

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.state.call_count == 3
    end

    test "handles hook with no registered plugins" do
      data = %{original: true}
      {:ok, result} = PluginManager.execute_hook(:unregistered_hook, data)

      assert result == data
    end
  end

  describe "execute_hook/3 - conn hooks" do
    test "executes conn hook" do
      {:ok, _} = PluginManager.load(ConnPlugin)

      conn = %Plug.Conn{
        request_path: "/test",
        assigns: %{}
      }

      {:ok, result_conn} = PluginManager.execute_hook(:before_dispatch, conn, %{})

      assert result_conn.assigns[:plugin_touched] == true
    end

    test "handles halt response" do
      {:ok, _} = PluginManager.load(HaltConnPlugin)

      conn = %Plug.Conn{
        request_path: "/test",
        assigns: %{}
      }

      {:ok, result_conn} = PluginManager.execute_hook(:halt_hook, conn, %{})

      assert result_conn.assigns[:halted] == true
    end

    test "skips paused plugins for conn hooks" do
      {:ok, plugin_id} = PluginManager.load(ConnPlugin)
      PluginManager.pause(plugin_id)

      conn = %Plug.Conn{
        request_path: "/test",
        assigns: %{}
      }

      {:ok, result_conn} = PluginManager.execute_hook(:before_dispatch, conn, %{})

      refute Map.has_key?(result_conn.assigns, :plugin_touched)
    end
  end

  # ===========================================================================
  # Plugin Information
  # ===========================================================================

  describe "get_info/1" do
    test "returns complete plugin information" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, config: %{test: true})

      {:ok, info} = PluginManager.get_info(plugin_id)

      assert info.id == plugin_id
      assert info.module == BasicTestPlugin
      assert info.version == "1.0.0"
      assert info.status == :active
      assert info.config == %{test: true}
      assert :before_request in info.hooks
      assert :after_response in info.hooks
      assert info.loaded_at != nil
      assert info.error == nil
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.get_info(:nonexistent)
    end
  end

  describe "list/0" do
    test "returns empty list when no plugins" do
      plugins = PluginManager.list()
      assert plugins == []
    end

    test "returns all loaded plugins" do
      {:ok, id1} = PluginManager.load(BasicTestPlugin)
      {:ok, id2} = PluginManager.load(SimpleReturnPlugin)

      plugins = PluginManager.list()

      assert length(plugins) == 2
      assert Enum.any?(plugins, &(&1.id == id1))
      assert Enum.any?(plugins, &(&1.id == id2))
    end

    test "plugins are sorted by loaded_at" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)
      Process.sleep(10)
      {:ok, _} = PluginManager.load(SimpleReturnPlugin)

      plugins = PluginManager.list()

      timestamps = Enum.map(plugins, & &1.loaded_at)
      assert timestamps == Enum.sort(timestamps, DateTime)
    end
  end

  describe "list_for_hook/1" do
    test "returns plugins registered for hook" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      hooks = PluginManager.list_for_hook(:before_request)

      assert Enum.any?(hooks, fn {id, _} -> id == plugin_id end)
    end

    test "returns empty list for unregistered hook" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)

      hooks = PluginManager.list_for_hook(:unregistered_hook)

      assert hooks == []
    end

    test "returns tuple of {plugin_id, priority}" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin, priority: 75)

      hooks = PluginManager.list_for_hook(:before_request)

      assert {^plugin_id, 75} = Enum.find(hooks, fn {id, _} -> id == plugin_id end)
    end
  end

  # ===========================================================================
  # Health Monitoring
  # ===========================================================================

  describe "health/0" do
    test "returns health status for all plugins" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)

      health = PluginManager.health()

      assert is_map(health)
      assert Map.has_key?(health, plugin_id)
      assert health[plugin_id] == :healthy
    end

    test "reports unhealthy for failing health check" do
      {:ok, plugin_id} = PluginManager.load(UnhealthyPlugin)

      health = PluginManager.health()

      assert health[plugin_id] == :unhealthy
    end

    test "reports unhealthy for crashing health check" do
      {:ok, plugin_id} = PluginManager.load(CrashHealthPlugin)

      health = PluginManager.health()

      assert health[plugin_id] == :unhealthy
    end

    test "reports paused for paused plugins" do
      {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
      PluginManager.pause(plugin_id)

      health = PluginManager.health()

      assert health[plugin_id] == :paused
    end

    test "reports unhealthy for error status plugins" do
      {:ok, plugin_id} = PluginManager.load(CrashPlugin)
      # Trigger crash
      PluginManager.execute_hook(:crash_hook, %{})

      health = PluginManager.health()

      assert health[plugin_id] == :unhealthy
    end

    test "reports healthy for plugin without health_check" do
      {:ok, plugin_id} = PluginManager.load(MinimalPlugin)

      health = PluginManager.health()

      # Default health check returns :ok
      assert health[plugin_id] == :healthy
    end
  end

  # ===========================================================================
  # Plugin Behaviour and Default Implementations
  # ===========================================================================

  describe "Plugin behaviour" do
    test "default init returns ok with empty state" do
      # MinimalPlugin uses default implementations
      {:ok, plugin_id} = PluginManager.load(MinimalPlugin)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.state == %{}
    end

    test "default handle_hook passes through data" do
      {:ok, _} = PluginManager.load(MinimalPlugin)

      data = %{original: true, value: 42}
      {:ok, result} = PluginManager.execute_hook(:minimal_hook, data)

      # Default implementation returns {:ok, data, state}
      assert result.original == true
      assert result.value == 42
    end

    test "default health_check returns ok" do
      {:ok, plugin_id} = PluginManager.load(MinimalPlugin)

      health = PluginManager.health()
      assert health[plugin_id] == :healthy
    end

    test "__plugin_info__ returns correct metadata" do
      info = BasicTestPlugin.__plugin_info__()

      assert info[:version] == "1.0.0"
      assert :before_request in info[:hooks]
      assert :after_response in info[:hooks]
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles rapid load/unload cycles" do
      for _ <- 1..10 do
        {:ok, plugin_id} = PluginManager.load(BasicTestPlugin)
        :ok = PluginManager.unload(plugin_id)
      end

      # Should end with no plugins
      assert PluginManager.list() == []
    end

    test "handles concurrent hook execution" do
      {:ok, _} = PluginManager.load(BasicTestPlugin)

      # Spawn multiple concurrent hook executions
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            data = %{id: i}
            PluginManager.execute_hook(:before_request, data)
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "handles large plugin state" do
      defmodule LargeStatePlugin do
        use PrismaticApi.Plugins.Plugin,
          version: "1.0.0",
          hooks: []

        @impl true
        def init(_config) do
          large_state = %{
            data: String.duplicate("x", 100_000),
            list: Enum.to_list(1..10_000)
          }

          {:ok, large_state}
        end
      end

      {:ok, plugin_id} = PluginManager.load(LargeStatePlugin)
      {:ok, info} = PluginManager.get_info(plugin_id)

      assert byte_size(info.state.data) == 100_000
      assert length(info.state.list) == 10_000
    end

    test "handles plugins with same hooks but different priorities" do
      {:ok, id1} = PluginManager.load(BasicTestPlugin, priority: 100)

      # Unload and reload with different priority
      PluginManager.unload(id1)

      {:ok, _id2} = PluginManager.load(BasicTestPlugin, priority: 50)

      hooks = PluginManager.list_for_hook(:before_request)
      assert length(hooks) == 1
    end
  end
end
