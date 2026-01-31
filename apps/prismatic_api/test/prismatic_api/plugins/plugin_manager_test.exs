defmodule PrismaticApi.Plugins.PluginManagerTest do
  @moduledoc """
  Tests for plugin lifecycle management.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Plugins.PluginManager

  # Test plugin module
  defmodule TestPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:before_request, :after_response]

    @impl true
    def init(config) do
      {:ok, %{config: config, call_count: 0}}
    end

    @impl true
    def handle_hook(:before_request, data, state) do
      new_state = %{state | call_count: state.call_count + 1}
      {:ok, Map.put(data, :modified, true), new_state}
    end

    @impl true
    def handle_hook(:after_response, data, state) do
      {:ok, data, state}
    end

    @impl true
    def health_check(_state) do
      :ok
    end
  end

  defmodule FailingPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:before_request]

    @impl true
    def init(_config) do
      {:ok, %{}}
    end

    @impl true
    def handle_hook(:before_request, _data, _state) do
      raise "Plugin error!"
    end
  end

  setup do
    case GenServer.whereis(PluginManager) do
      nil -> start_supervised!(PluginManager)
      _pid -> :ok
    end

    :ok
  end

  describe "load/2" do
    test "loads a valid plugin" do
      assert {:ok, plugin_id} = PluginManager.load(TestPlugin)
      assert is_atom(plugin_id)
    end

    test "returns error for non-plugin modules" do
      assert {:error, :not_a_plugin} = PluginManager.load(Enum)
    end

    test "passes configuration to plugin" do
      config = %{setting: "value"}
      assert {:ok, plugin_id} = PluginManager.load(TestPlugin, config: config)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.config == config
    end

    test "registers plugin for specified hooks" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)

      before_request_plugins = PluginManager.list_for_hook(:before_request)
      assert Enum.any?(before_request_plugins, fn {id, _} -> id == plugin_id end)
    end
  end

  describe "unload/1" do
    test "unloads a loaded plugin" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)
      assert :ok = PluginManager.unload(plugin_id)

      assert {:error, :not_found} = PluginManager.get_info(plugin_id)
    end

    test "unregisters hooks on unload" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)
      PluginManager.unload(plugin_id)

      before_request_plugins = PluginManager.list_for_hook(:before_request)
      refute Enum.any?(before_request_plugins, fn {id, _} -> id == plugin_id end)
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.unload(:nonexistent_plugin)
    end
  end

  describe "activate/1 and pause/1" do
    test "pauses an active plugin" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)

      assert :ok = PluginManager.pause(plugin_id)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :paused
    end

    test "activates a paused plugin" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin, auto_start: false)
      PluginManager.pause(plugin_id)

      assert :ok = PluginManager.activate(plugin_id)

      {:ok, info} = PluginManager.get_info(plugin_id)
      assert info.status == :active
    end
  end

  describe "execute_hook/2" do
    test "executes hook across all registered plugins" do
      {:ok, _plugin_id} = PluginManager.load(TestPlugin)

      data = %{original: true}
      assert {:ok, result} = PluginManager.execute_hook(:before_request, data)

      assert result.original == true
      assert result.modified == true
    end

    test "skips paused plugins" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)
      PluginManager.pause(plugin_id)

      data = %{original: true}
      assert {:ok, result} = PluginManager.execute_hook(:before_request, data)

      refute Map.has_key?(result, :modified)
    end

    test "continues chain on plugin error" do
      {:ok, _} = PluginManager.load(FailingPlugin)
      {:ok, _} = PluginManager.load(TestPlugin)

      data = %{original: true}
      # Should continue despite FailingPlugin error
      assert {:ok, _result} = PluginManager.execute_hook(:before_request, data)
    end
  end

  describe "list/0" do
    test "lists all loaded plugins" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)

      plugins = PluginManager.list()

      assert is_list(plugins)
      assert Enum.any?(plugins, &(&1.id == plugin_id))
    end
  end

  describe "get_info/1" do
    test "returns plugin information" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin, config: %{test: true})

      assert {:ok, info} = PluginManager.get_info(plugin_id)

      assert info.id == plugin_id
      assert info.module == TestPlugin
      assert info.version == "1.0.0"
      assert info.status == :active
      assert info.config == %{test: true}
      assert :before_request in info.hooks
      assert :after_response in info.hooks
    end

    test "returns error for non-existent plugin" do
      assert {:error, :not_found} = PluginManager.get_info(:nonexistent)
    end
  end

  describe "health/0" do
    test "returns health status for all plugins" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin)

      health = PluginManager.health()

      assert is_map(health)
      assert Map.has_key?(health, plugin_id)
      assert health[plugin_id] == :healthy
    end
  end

  describe "reload/2" do
    test "reloads a plugin with new configuration" do
      {:ok, plugin_id} = PluginManager.load(TestPlugin, config: %{old: true})

      assert {:ok, new_id} = PluginManager.reload(plugin_id, %{new: true})

      {:ok, info} = PluginManager.get_info(new_id)
      assert info.config.new == true
    end
  end
end
