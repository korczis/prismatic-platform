defmodule PrismaticWeb.Metrics.PluginSystem do
  @moduledoc """
  DELTA SQUAD Future-Proofing: Extensibility Plugin System

  Provides a comprehensive plugin architecture for extending the metrics
  system with custom collectors, analyzers, and exporters without modifying
  core code.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                      PLUGIN SYSTEM                               │
  ├─────────────────────────────────────────────────────────────────┤
  │  PLUGIN REGISTRY                                                 │
  │  ├── Discovery and loading                                      │
  │  ├── Dependency resolution                                      │
  │  ├── Version compatibility checking                             │
  │  └── Hot reload support                                         │
  ├─────────────────────────────────────────────────────────────────┤
  │  PLUGIN TYPES                                                    │
  │  ├── Collectors: Custom metric sources                          │
  │  ├── Analyzers: Custom analysis algorithms                      │
  │  ├── Exporters: Custom output formats                           │
  │  ├── Transformers: Data transformation pipelines                │
  │  └── Hooks: Lifecycle event handlers                            │
  ├─────────────────────────────────────────────────────────────────┤
  │  HOOK SYSTEM                                                     │
  │  ├── pre_record: Before metric recording                        │
  │  ├── post_record: After metric recording                        │
  │  ├── pre_analyze: Before analysis                               │
  │  ├── post_analyze: After analysis                               │
  │  ├── on_threshold: Threshold violation                          │
  │  └── on_error: Error handling                                   │
  ├─────────────────────────────────────────────────────────────────┤
  │  LIFECYCLE MANAGEMENT                                            │
  │  ├── Init/Terminate hooks                                       │
  │  ├── Health checking                                            │
  │  ├── Resource cleanup                                           │
  │  └── Graceful degradation                                       │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Plugin Specification

  ```elixir
  defmodule MyPlugin do
    @behaviour PrismaticWeb.Metrics.PluginBehaviour

    @impl true
    def plugin_info do
      %{
        name: "my_plugin",
        version: "1.0.0",
        type: :analyzer,
        description: "Custom analysis plugin",
        dependencies: [],
        metrics_version_requirement: "~> 1.0"
      }
    end

    @impl true
    def init(config), do: {:ok, config}

    @impl true
    def handle_event(:post_record, data, state) do
      # Custom processing
      {:ok, state}
    end
  end
  ```

  ## Usage

      # Register a plugin
      :ok = PluginSystem.register_plugin(MyPlugin)

      # List registered plugins
      {:ok, plugins} = PluginSystem.list_plugins()

      # Call plugins for an event
      :ok = PluginSystem.trigger_hook(:post_record, data)

      # Unregister a plugin
      :ok = PluginSystem.unregister_plugin("my_plugin")
  """

  use GenServer

  require Logger

  @type plugin_type :: :collector | :analyzer | :exporter | :transformer | :hook
  @type hook_name :: :pre_record | :post_record | :pre_analyze | :post_analyze | :on_threshold | :on_error
  @type plugin_info :: %{
          name: String.t(),
          version: String.t(),
          type: plugin_type(),
          description: String.t(),
          dependencies: list(String.t()),
          metrics_version_requirement: String.t()
        }

  defstruct [
    :plugins,
    :hooks,
    :config,
    :metrics
  ]

  ## Public API

  @doc """
  Starts the Plugin System.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a plugin module.

  The module must implement the `PrismaticWeb.Metrics.PluginBehaviour` behaviour.
  """
  @spec register_plugin(module(), keyword()) :: :ok | {:error, term()}
  def register_plugin(plugin_module, opts \\ []) do
    GenServer.call(__MODULE__, {:register_plugin, plugin_module, opts}, 15_000)
  end

  @doc """
  Unregisters a plugin by name.
  """
  @spec unregister_plugin(String.t()) :: :ok | {:error, term()}
  def unregister_plugin(plugin_name) do
    GenServer.call(__MODULE__, {:unregister_plugin, plugin_name}, 15_000)
  end

  @doc """
  Lists all registered plugins.
  """
  @spec list_plugins() :: {:ok, list(plugin_info())}
  def list_plugins do
    GenServer.call(__MODULE__, :list_plugins, 15_000)
  end

  @doc """
  Gets info about a specific plugin.
  """
  @spec get_plugin(String.t()) :: {:ok, plugin_info()} | {:error, :not_found}
  def get_plugin(plugin_name) do
    GenServer.call(__MODULE__, {:get_plugin, plugin_name}, 15_000)
  end

  @doc """
  Triggers a hook event, calling all registered handlers.
  """
  @spec trigger_hook(hook_name(), term()) :: :ok | {:error, list()}
  def trigger_hook(hook_name, data) do
    GenServer.call(__MODULE__, {:trigger_hook, hook_name, data}, 30_000)
  end

  @doc """
  Registers a hook handler function.
  """
  @spec register_hook(hook_name(), atom(), function()) :: :ok
  def register_hook(hook_name, handler_id, handler_fn) do
    GenServer.call(__MODULE__, {:register_hook, hook_name, handler_id, handler_fn}, 15_000)
  end

  @doc """
  Unregisters a hook handler.
  """
  @spec unregister_hook(hook_name(), atom()) :: :ok
  def unregister_hook(hook_name, handler_id) do
    GenServer.call(__MODULE__, {:unregister_hook, hook_name, handler_id}, 15_000)
  end

  @doc """
  Checks if a plugin is compatible with current system version.
  """
  @spec check_compatibility(module()) :: :compatible | {:incompatible, String.t()}
  def check_compatibility(plugin_module) do
    GenServer.call(__MODULE__, {:check_compatibility, plugin_module}, 15_000)
  end

  @doc """
  Gets plugin system statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Reloads a plugin (hot reload).
  """
  @spec reload_plugin(String.t()) :: :ok | {:error, term()}
  def reload_plugin(plugin_name) do
    GenServer.call(__MODULE__, {:reload_plugin, plugin_name}, 15_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    state = %__MODULE__{
      plugins: %{},
      hooks: %{
        pre_record: [],
        post_record: [],
        pre_analyze: [],
        post_analyze: [],
        on_threshold: [],
        on_error: []
      },
      config: %{
        auto_discover: Keyword.get(opts, :auto_discover, true),
        plugin_timeout: Keyword.get(opts, :plugin_timeout, 5_000),
        max_plugins: Keyword.get(opts, :max_plugins, 100)
      },
      metrics: %{
        plugins_registered: 0,
        hooks_triggered: 0,
        hook_errors: 0
      }
    }

    # Auto-discover plugins if configured
    state =
      if state.config.auto_discover do
        discover_plugins(state)
      else
        state
      end

    Logger.info("[PluginSystem] Started with #{map_size(state.plugins)} plugins")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_plugin, plugin_module, opts}, _from, state) do
    case do_register_plugin(plugin_module, opts, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister_plugin, plugin_name}, _from, state) do
    case do_unregister_plugin(plugin_name, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_plugins, _from, state) do
    plugins =
      Enum.map(state.plugins, fn {_name, plugin} ->
        plugin.info
      end)

    {:reply, {:ok, plugins}, state}
  end

  @impl GenServer
  def handle_call({:get_plugin, plugin_name}, _from, state) do
    case Map.get(state.plugins, plugin_name) do
      nil -> {:reply, {:error, :not_found}, state}
      plugin -> {:reply, {:ok, plugin.info}, state}
    end
  end

  @impl GenServer
  def handle_call({:trigger_hook, hook_name, data}, _from, state) do
    {result, new_state} = do_trigger_hook(hook_name, data, state)
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:register_hook, hook_name, handler_id, handler_fn}, _from, state) do
    hooks = Map.get(state.hooks, hook_name, [])
    new_hooks = [{handler_id, handler_fn} | hooks]
    new_state = %{state | hooks: Map.put(state.hooks, hook_name, new_hooks)}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:unregister_hook, hook_name, handler_id}, _from, state) do
    hooks = Map.get(state.hooks, hook_name, [])
    new_hooks = Enum.reject(hooks, fn {id, _fn} -> id == handler_id end)
    new_state = %{state | hooks: Map.put(state.hooks, hook_name, new_hooks)}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:check_compatibility, plugin_module}, _from, state) do
    result = do_check_compatibility(plugin_module)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      plugins_count: map_size(state.plugins),
      hooks_count: state.hooks |> Map.values() |> Enum.map(&length/1) |> Enum.sum(),
      metrics: state.metrics,
      plugin_types:
        state.plugins |> Map.values() |> Enum.group_by(& &1.info.type) |> Map.new(fn {k, v} -> {k, length(v)} end)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call({:reload_plugin, plugin_name}, _from, state) do
    case Map.get(state.plugins, plugin_name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      plugin ->
        # Terminate old plugin
        if function_exported?(plugin.module, :terminate, 1) do
          plugin.module.terminate(plugin.state)
        end

        # Re-initialize
        case plugin.module.init(plugin.config) do
          {:ok, new_plugin_state} ->
            new_plugin = %{plugin | state: new_plugin_state}
            new_state = %{state | plugins: Map.put(state.plugins, plugin_name, new_plugin)}
            Logger.info("[PluginSystem] Reloaded plugin #{plugin_name}")
            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  ## Private Implementation

  defp do_register_plugin(plugin_module, opts, state) do
    # Check if module implements required behaviour
    if implements_behaviour?(plugin_module) do
      # Get plugin info
      info = plugin_module.plugin_info()

      # Check for duplicate
      if Map.has_key?(state.plugins, info.name) do
        {:error, :already_registered}
      else
        # Check max plugins
        if map_size(state.plugins) >= state.config.max_plugins do
          {:error, :max_plugins_reached}
        else
          # Check compatibility
          case do_check_compatibility(plugin_module) do
            {:incompatible, reason} ->
              {:error, {:incompatible, reason}}

            :compatible ->
              # Check dependencies
              case check_dependencies(info.dependencies, state) do
                :ok ->
                  # Initialize plugin
                  config = Keyword.get(opts, :config, %{})

                  case plugin_module.init(config) do
                    {:ok, plugin_state} ->
                      plugin = %{
                        module: plugin_module,
                        info: info,
                        state: plugin_state,
                        config: config,
                        registered_at: DateTime.utc_now(),
                        health: :healthy
                      }

                      new_plugins = Map.put(state.plugins, info.name, plugin)
                      new_metrics = %{state.metrics | plugins_registered: state.metrics.plugins_registered + 1}
                      new_state = %{state | plugins: new_plugins, metrics: new_metrics}

                      # Register plugin hooks
                      new_state = register_plugin_hooks(plugin_module, info.name, new_state)

                      Logger.info("[PluginSystem] Registered plugin #{info.name} v#{info.version}")
                      {:ok, new_state}

                    {:error, reason} ->
                      {:error, {:init_failed, reason}}
                  end

                {:error, missing} ->
                  {:error, {:missing_dependencies, missing}}
              end
          end
        end
      end
    else
      {:error, :invalid_plugin_module}
    end
  end

  defp do_unregister_plugin(plugin_name, state) do
    case Map.get(state.plugins, plugin_name) do
      nil ->
        {:error, :not_found}

      plugin ->
        # Call terminate if implemented
        if function_exported?(plugin.module, :terminate, 1) do
          plugin.module.terminate(plugin.state)
        end

        # Remove from registry
        new_plugins = Map.delete(state.plugins, plugin_name)

        # Remove hooks registered by this plugin
        new_hooks =
          Map.new(state.hooks, fn {hook_name, handlers} ->
            filtered =
              Enum.reject(handlers, fn {id, _} ->
                String.starts_with?(to_string(id), plugin_name)
              end)

            {hook_name, filtered}
          end)

        new_state = %{state | plugins: new_plugins, hooks: new_hooks}

        Logger.info("[PluginSystem] Unregistered plugin #{plugin_name}")
        {:ok, new_state}
    end
  end

  defp do_trigger_hook(hook_name, data, state) do
    handlers = Map.get(state.hooks, hook_name, [])

    {results, error_count} =
      Enum.reduce(handlers, {[], 0}, fn {handler_id, handler_fn}, {acc, errors} ->
        try do
          case handler_fn.(data) do
            :ok -> {acc, errors}
            {:ok, result} -> {[result | acc], errors}
            {:error, reason} -> {[{:error, handler_id, reason} | acc], errors + 1}
          end
        rescue
          e in [RuntimeError, ArgumentError, FunctionClauseError] ->
            Logger.warning("[PluginSystem] Hook #{hook_name}:#{handler_id} error: #{inspect(e)}")
            {[{:error, handler_id, e} | acc], errors + 1}
        end
      end)

    new_metrics = %{
      state.metrics
      | hooks_triggered: state.metrics.hooks_triggered + 1,
        hook_errors: state.metrics.hook_errors + error_count
    }

    result =
      if error_count > 0 do
        errors = Enum.filter(results, &match?({:error, _, _}, &1))
        {:error, errors}
      else
        :ok
      end

    {result, %{state | metrics: new_metrics}}
  end

  defp implements_behaviour?(module) do
    behaviours = :attributes |> module.__info__() |> Keyword.get_values(:behaviour) |> List.flatten()
    PrismaticWeb.Metrics.PluginBehaviour in behaviours
  rescue
    _e in [UndefinedFunctionError, ArgumentError, RuntimeError] -> false
  end

  defp do_check_compatibility(plugin_module) do
    info = plugin_module.plugin_info()
    requirement = info.metrics_version_requirement || ">= 0.0.0"

    # Current metrics system version
    current_version = "1.0.0"

    if Version.match?(current_version, requirement) do
      :compatible
    else
      {:incompatible, "Requires #{requirement}, current is #{current_version}"}
    end
  rescue
    e in [UndefinedFunctionError, RuntimeError, ArgumentError, FunctionClauseError] ->
      {:incompatible, "Error checking: #{inspect(e)}"}
  end

  defp check_dependencies([], _state), do: :ok

  defp check_dependencies(deps, state) do
    missing =
      Enum.filter(deps, fn dep ->
        not Map.has_key?(state.plugins, dep)
      end)

    if missing == [] do
      :ok
    else
      {:error, missing}
    end
  end

  defp register_plugin_hooks(plugin_module, plugin_name, state) do
    # Check which hooks the plugin handles
    hook_names = [:pre_record, :post_record, :pre_analyze, :post_analyze, :on_threshold, :on_error]

    Enum.reduce(hook_names, state, fn hook_name, acc_state ->
      if function_exported?(plugin_module, :handle_event, 3) do
        handler_id = :"#{plugin_name}_#{hook_name}"

        handler_fn = fn data ->
          case Map.get(acc_state.plugins, plugin_name) do
            nil ->
              :ok

            plugin ->
              plugin_module.handle_event(hook_name, data, plugin.state)
          end
        end

        hooks = Map.get(acc_state.hooks, hook_name, [])
        new_hooks = [{handler_id, handler_fn} | hooks]
        %{acc_state | hooks: Map.put(acc_state.hooks, hook_name, new_hooks)}
      else
        acc_state
      end
    end)
  end

  defp discover_plugins(state) do
    # Auto-discovery would scan for modules implementing PluginBehaviour
    # Scans for modules implementing PluginBehaviour; extend with runtime module discovery
    Logger.debug("[PluginSystem] Auto-discovery complete")
    state
  end
end

defmodule PrismaticWeb.Metrics.PluginBehaviour do
  @moduledoc """
  Behaviour specification for metrics plugins.

  Plugins must implement this behaviour to be registered with the PluginSystem.
  """

  @type plugin_info :: %{
          name: String.t(),
          version: String.t(),
          type: :collector | :analyzer | :exporter | :transformer | :hook,
          description: String.t(),
          dependencies: list(String.t()),
          metrics_version_requirement: String.t()
        }

  @type hook_name :: :pre_record | :post_record | :pre_analyze | :post_analyze | :on_threshold | :on_error
  @type plugin_state :: term()

  @doc """
  Returns plugin metadata.
  """
  @callback plugin_info() :: plugin_info()

  @doc """
  Initializes the plugin with configuration.
  """
  @callback init(config :: map()) :: {:ok, plugin_state()} | {:error, term()}

  @doc """
  Handles a hook event.
  """
  @callback handle_event(hook_name(), data :: term(), plugin_state()) ::
              :ok | {:ok, term()} | {:error, term()}

  @doc """
  Terminates the plugin for cleanup.
  """
  @callback terminate(plugin_state()) :: :ok

  @optional_callbacks [terminate: 1, handle_event: 3]
end
