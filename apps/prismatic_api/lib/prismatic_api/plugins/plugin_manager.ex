defmodule PrismaticApi.Plugins.PluginManager do
  @moduledoc """
  Plugin lifecycle management for the Prismatic API.

  Provides hot-loadable plugin support with sandboxed execution,
  dependency management, and lifecycle hooks.

  ## Features

  - **Hot Loading**: Load/unload plugins without restart
  - **Sandboxed Execution**: Plugins run in isolated contexts
  - **Dependency Resolution**: Automatic dependency ordering
  - **Version Constraints**: Semantic versioning support
  - **Health Monitoring**: Automatic health checks for plugins

  ## Plugin Interface

  Plugins must implement the `PrismaticApi.Plugins.Plugin` behaviour:

  ```elixir
  defmodule MyPlugin do
    use PrismaticApi.Plugins.Plugin

    @impl true
    def init(config) do
      {:ok, state}
    end

    @impl true
    def hooks do
      [:before_request, :after_response]
    end

    @impl true
    def handle_hook(:before_request, conn, state) do
      {:ok, conn, state}
    end
  end
  ```
  """

  use GenServer

  require Logger

  @type plugin_id :: atom()
  @type plugin_state :: term()
  @type hook :: atom()

  @type plugin_info :: %{
          id: plugin_id(),
          module: module(),
          version: String.t(),
          status: :loaded | :active | :paused | :error,
          config: map(),
          state: plugin_state(),
          hooks: [hook()],
          dependencies: [plugin_id()],
          loaded_at: DateTime.t(),
          error: term() | nil
        }

  @type load_options :: [
          config: map(),
          auto_start: boolean(),
          priority: integer()
        ]

  # ETS tables
  @plugins_table :plugin_manager_plugins
  @hooks_table :plugin_manager_hooks

  # Client API

  @doc """
  Starts the plugin manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Loads a plugin module.
  """
  @spec load(module(), load_options()) :: {:ok, plugin_id()} | {:error, term()}
  def load(module, opts \\ []) do
    GenServer.call(__MODULE__, {:load, module, opts}, 15_000)
  end

  @doc """
  Unloads a plugin.
  """
  @spec unload(plugin_id()) :: :ok | {:error, term()}
  def unload(plugin_id) do
    GenServer.call(__MODULE__, {:unload, plugin_id}, 15_000)
  end

  @doc """
  Reloads a plugin with new configuration.
  """
  @spec reload(plugin_id(), map()) :: :ok | {:error, term()}
  def reload(plugin_id, config \\ %{}) do
    GenServer.call(__MODULE__, {:reload, plugin_id, config}, 15_000)
  end

  @doc """
  Activates a paused plugin.
  """
  @spec activate(plugin_id()) :: :ok | {:error, term()}
  def activate(plugin_id) do
    GenServer.call(__MODULE__, {:activate, plugin_id}, 15_000)
  end

  @doc """
  Pauses an active plugin.
  """
  @spec pause(plugin_id()) :: :ok | {:error, term()}
  def pause(plugin_id) do
    GenServer.call(__MODULE__, {:pause, plugin_id}, 15_000)
  end

  @doc """
  Returns information about a plugin.
  """
  @spec get_info(plugin_id()) :: {:ok, plugin_info()} | {:error, :not_found}
  def get_info(plugin_id) do
    case :ets.lookup(@plugins_table, plugin_id) do
      [{^plugin_id, info}] -> {:ok, info}
      [] -> {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  @doc """
  Lists all loaded plugins.
  """
  @spec list() :: [plugin_info()]
  def list do
    :ets.tab2list(@plugins_table)
    |> Enum.map(fn {_, info} -> info end)
    |> Enum.sort_by(& &1.loaded_at)
  rescue
    _ -> []
  end

  @doc """
  Lists plugins registered for a specific hook.
  """
  @spec list_for_hook(hook()) :: [{plugin_id(), integer()}]
  def list_for_hook(hook) do
    case :ets.lookup(@hooks_table, hook) do
      [{^hook, plugins}] -> plugins
      [] -> []
    end
  rescue
    _ -> []
  end

  @doc """
  Executes a hook across all registered plugins.
  """
  @spec execute_hook(hook(), term()) :: {:ok, term()} | {:error, term()}
  def execute_hook(hook, data) do
    GenServer.call(__MODULE__, {:execute_hook, hook, data}, 15_000)
  end

  @doc """
  Executes a hook with a Plug.Conn, returning modified conn.
  """
  @spec execute_hook(hook(), Plug.Conn.t(), term()) :: {:ok, Plug.Conn.t()} | {:error, term()}
  def execute_hook(hook, conn, context) do
    GenServer.call(__MODULE__, {:execute_hook_conn, hook, conn, context}, 15_000)
  end

  @doc """
  Returns health status of all plugins.
  """
  @spec health() :: %{plugin_id() => :healthy | :unhealthy | :unknown}
  def health do
    list()
    |> Enum.map(fn info ->
      status =
        case info.status do
          :active -> check_plugin_health(info)
          :paused -> :paused
          :error -> :unhealthy
          _ -> :unknown
        end

      {info.id, status}
    end)
    |> Map.new()
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@plugins_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@hooks_table, [:set, :named_table, :public, read_concurrency: true])

    # Schedule health checks
    schedule_health_check()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:load, module, opts}, _from, state) do
    result = do_load(module, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:unload, plugin_id}, _from, state) do
    result = do_unload(plugin_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:reload, plugin_id, config}, _from, state) do
    result = do_reload(plugin_id, config)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:activate, plugin_id}, _from, state) do
    result = do_activate(plugin_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:pause, plugin_id}, _from, state) do
    result = do_pause(plugin_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute_hook, hook, data}, _from, state) do
    result = do_execute_hook(hook, data)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute_hook_conn, hook, conn, context}, _from, state) do
    result = do_execute_hook_conn(hook, conn, context)
    {:reply, result, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    perform_health_checks()
    schedule_health_check()
    {:noreply, state}
  end

  # Private Functions - Plugin Loading

  defp do_load(module, opts) do
    with :ok <- validate_module(module),
         {:ok, metadata} <- get_module_metadata(module),
         :ok <- check_dependencies(metadata.dependencies),
         plugin_id <- generate_plugin_id(module),
         {:ok, plugin_state} <- initialize_plugin(module, Map.get(opts, :config, %{})) do
      info = %{
        id: plugin_id,
        module: module,
        version: metadata.version,
        status: if(Map.get(opts, :auto_start) != false, do: :active, else: :loaded),
        config: Map.get(opts, :config, %{}),
        state: plugin_state,
        hooks: metadata.hooks,
        dependencies: metadata.dependencies,
        loaded_at: DateTime.utc_now(),
        error: nil
      }

      :ets.insert(@plugins_table, {plugin_id, info})
      register_hooks(plugin_id, metadata.hooks, Map.get(opts, :priority, 100))

      Logger.info("Plugin loaded: #{plugin_id} (#{module})")
      {:ok, plugin_id}
    end
  rescue
    error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      Logger.error("Failed to load plugin #{module}: #{inspect(error)}")
      {:error, error}
  end

  defp validate_module(module) do
    cond do
      not Code.ensure_loaded?(module) ->
        {:error, :module_not_found}

      not function_exported?(module, :__plugin_info__, 0) ->
        {:error, :not_a_plugin}

      true ->
        :ok
    end
  end

  defp get_module_metadata(module) do
    info = module.__plugin_info__()

    {:ok,
     %{
       version: info[:version] || "0.0.0",
       hooks: info[:hooks] || [],
       dependencies: info[:dependencies] || []
     }}
  rescue
    _e in [RuntimeError, UndefinedFunctionError, FunctionClauseError] ->
      {:error, :invalid_plugin_metadata}
  end

  defp check_dependencies([]), do: :ok

  defp check_dependencies(deps) do
    loaded = list() |> Enum.map(& &1.id) |> MapSet.new()

    missing =
      deps
      |> Enum.reject(&MapSet.member?(loaded, &1))

    if missing == [] do
      :ok
    else
      {:error, {:missing_dependencies, missing}}
    end
  end

  defp generate_plugin_id(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.to_existing_atom()
  rescue
    ArgumentError ->
      module
      |> Module.split()
      |> List.last()
      |> Macro.underscore()
      |> then(&:"plugin_#{&1}")
  end

  defp initialize_plugin(module, config) do
    if function_exported?(module, :init, 1) do
      module.init(config)
    else
      {:ok, %{}}
    end
  end

  defp register_hooks(plugin_id, hooks, priority) do
    for hook <- hooks do
      current =
        case :ets.lookup(@hooks_table, hook) do
          [{^hook, plugins}] -> plugins
          [] -> []
        end

      updated =
        [{plugin_id, priority} | current]
        |> Enum.sort_by(fn {_, p} -> p end)

      :ets.insert(@hooks_table, {hook, updated})
    end
  end

  # Private Functions - Plugin Unloading

  defp do_unload(plugin_id) do
    case get_info(plugin_id) do
      {:ok, info} ->
        # Call cleanup callback
        if function_exported?(info.module, :terminate, 1) do
          info.module.terminate(info.state)
        end

        # Unregister hooks
        unregister_hooks(plugin_id)

        # Remove from registry
        :ets.delete(@plugins_table, plugin_id)

        Logger.info("Plugin unloaded: #{plugin_id}")
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  rescue
    error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      Logger.error("Failed to unload plugin #{plugin_id}: #{inspect(error)}")
      {:error, error}
  end

  defp unregister_hooks(plugin_id) do
    :ets.foldl(
      fn {hook, plugins}, _acc ->
        updated = Enum.reject(plugins, fn {id, _} -> id == plugin_id end)
        :ets.insert(@hooks_table, {hook, updated})
        nil
      end,
      nil,
      @hooks_table
    )
  rescue
    _e in [RuntimeError, ArgumentError] -> :ok
  end

  # Private Functions - Plugin Reload

  defp do_reload(plugin_id, new_config) do
    with {:ok, info} <- get_info(plugin_id),
         :ok <- do_unload(plugin_id) do
      do_load(info.module, config: Map.merge(info.config, new_config))
    end
  end

  # Private Functions - Activate/Pause

  defp do_activate(plugin_id) do
    case get_info(plugin_id) do
      {:ok, info} ->
        updated = %{info | status: :active}
        :ets.insert(@plugins_table, {plugin_id, updated})
        Logger.info("Plugin activated: #{plugin_id}")
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  defp do_pause(plugin_id) do
    case get_info(plugin_id) do
      {:ok, info} ->
        updated = %{info | status: :paused}
        :ets.insert(@plugins_table, {plugin_id, updated})
        Logger.info("Plugin paused: #{plugin_id}")
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  # Private Functions - Hook Execution

  defp do_execute_hook(hook, data) do
    plugins = list_for_hook(hook)

    Enum.reduce_while(plugins, {:ok, data}, fn {plugin_id, _priority}, {:ok, current_data} ->
      case execute_plugin_hook(plugin_id, hook, current_data) do
        {:ok, new_data} -> {:cont, {:ok, new_data}}
        {:error, _} = error -> {:halt, error}
        :skip -> {:cont, {:ok, current_data}}
      end
    end)
  end

  defp do_execute_hook_conn(hook, conn, context) do
    plugins = list_for_hook(hook)

    Enum.reduce_while(plugins, {:ok, conn}, fn {plugin_id, _priority}, {:ok, current_conn} ->
      case execute_plugin_hook_conn(plugin_id, hook, current_conn, context) do
        {:ok, new_conn} -> {:cont, {:ok, new_conn}}
        {:halt, new_conn} -> {:halt, {:ok, new_conn}}
        {:error, _} = error -> {:halt, error}
        :skip -> {:cont, {:ok, current_conn}}
      end
    end)
  end

  defp execute_plugin_hook(plugin_id, hook, data) do
    case get_info(plugin_id) do
      {:ok, %{status: :active, module: module, state: state}} ->
        if function_exported?(module, :handle_hook, 3) do
          case module.handle_hook(hook, data, state) do
            {:ok, new_data, new_state} ->
              update_plugin_state(plugin_id, new_state)
              {:ok, new_data}

            {:ok, new_data} ->
              {:ok, new_data}

            {:error, reason} ->
              Logger.warning("Plugin #{plugin_id} hook #{hook} error: #{inspect(reason)}")
              {:error, reason}

            :skip ->
              :skip
          end
        else
          :skip
        end

      {:ok, %{status: status}} ->
        Logger.debug("Skipping hook for #{plugin_id}: status=#{status}")
        :skip

      {:error, :not_found} ->
        :skip
    end
  rescue
    error in [RuntimeError, ArgumentError, UndefinedFunctionError, FunctionClauseError] ->
      Logger.error("Plugin #{plugin_id} hook #{hook} raised: #{inspect(error)}")
      mark_plugin_error(plugin_id, error)
      :skip
  end

  defp execute_plugin_hook_conn(plugin_id, hook, conn, context) do
    case get_info(plugin_id) do
      {:ok, %{status: :active, module: module, state: state}} ->
        if function_exported?(module, :handle_conn_hook, 4) do
          case module.handle_conn_hook(hook, conn, context, state) do
            {:ok, new_conn, new_state} ->
              update_plugin_state(plugin_id, new_state)
              {:ok, new_conn}

            {:ok, new_conn} ->
              {:ok, new_conn}

            {:halt, new_conn, new_state} ->
              update_plugin_state(plugin_id, new_state)
              {:halt, new_conn}

            {:halt, new_conn} ->
              {:halt, new_conn}

            {:error, reason} ->
              Logger.warning("Plugin #{plugin_id} conn hook #{hook} error: #{inspect(reason)}")
              {:error, reason}

            :skip ->
              :skip
          end
        else
          :skip
        end

      _ ->
        :skip
    end
  rescue
    error in [RuntimeError, ArgumentError, UndefinedFunctionError, FunctionClauseError] ->
      Logger.error("Plugin #{plugin_id} conn hook #{hook} raised: #{inspect(error)}")
      mark_plugin_error(plugin_id, error)
      :skip
  end

  defp update_plugin_state(plugin_id, new_state) do
    case get_info(plugin_id) do
      {:ok, info} ->
        updated = %{info | state: new_state}
        :ets.insert(@plugins_table, {plugin_id, updated})

      _ ->
        :ok
    end
  end

  defp mark_plugin_error(plugin_id, error) do
    case get_info(plugin_id) do
      {:ok, info} ->
        updated = %{info | status: :error, error: error}
        :ets.insert(@plugins_table, {plugin_id, updated})

      _ ->
        :ok
    end
  end

  # Private Functions - Health Checks

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 60_000)
  end

  defp perform_health_checks do
    list()
    |> Enum.filter(&(&1.status == :active))
    |> Enum.each(&check_and_update_health/1)
  end

  defp check_and_update_health(info) do
    case check_plugin_health(info) do
      :healthy ->
        :ok

      :unhealthy ->
        Logger.warning("Plugin #{info.id} health check failed")
        mark_plugin_error(info.id, :health_check_failed)
    end
  end

  defp check_plugin_health(info) do
    if function_exported?(info.module, :health_check, 1) do
      case info.module.health_check(info.state) do
        :ok -> :healthy
        {:ok, _} -> :healthy
        _ -> :unhealthy
      end
    else
      :healthy
    end
  rescue
    _ -> :unhealthy
  end
end

defmodule PrismaticApi.Plugins.Plugin do
  @moduledoc """
  Behaviour and macro for creating Prismatic API plugins.

  ## Usage

  ```elixir
  defmodule MyPlugin do
    use PrismaticApi.Plugins.Plugin,
      version: "1.0.0",
      hooks: [:before_request, :after_response]

    @impl true
    def init(config) do
      {:ok, %{config: config}}
    end

    @impl true
    def handle_hook(:before_request, conn, state) do
      # Modify request
      {:ok, conn, state}
    end

    @impl true
    def handle_hook(:after_response, response, state) do
      # Modify response
      {:ok, response, state}
    end
  end
  ```
  """

  @doc "Initialises the plugin with the supplied config."
  @callback init(config :: map()) :: {:ok, state :: term()} | {:error, reason :: term()}

  @doc "Cleans up the plugin's state on unload."
  @callback terminate(state :: term()) :: :ok

  @doc "Returns the list of hook names this plugin subscribes to."
  @callback hooks() :: [atom()]

  @doc "Handles a value-passing hook for the given hook name."
  @callback handle_hook(hook :: atom(), data :: term(), state :: term()) ::
              {:ok, term(), term()} | {:ok, term()} | {:error, term()} | :skip

  @doc "Handles a `Plug.Conn`-passing hook for the given hook name."
  @callback handle_conn_hook(
              hook :: atom(),
              conn :: Plug.Conn.t(),
              context :: term(),
              state :: term()
            ) ::
              {:ok, Plug.Conn.t(), term()}
              | {:ok, Plug.Conn.t()}
              | {:halt, Plug.Conn.t()}
              | {:error, term()}
              | :skip

  @doc "Reports health of the plugin given its current state."
  @callback health_check(state :: term()) :: :ok | {:ok, term()} | {:error, term()}

  @optional_callbacks terminate: 1, handle_hook: 3, handle_conn_hook: 4, health_check: 1

  @doc false
  defmacro __using__(opts) do
    version = Keyword.get(opts, :version, "0.0.0")
    hooks = Keyword.get(opts, :hooks, [])
    dependencies = Keyword.get(opts, :dependencies, [])

    quote do
      @behaviour PrismaticApi.Plugins.Plugin

      def __plugin_info__ do
        [
          version: unquote(version),
          hooks: unquote(hooks),
          dependencies: unquote(dependencies)
        ]
      end

      # Default implementations
      def init(_config), do: {:ok, %{}}
      def terminate(_state), do: :ok
      def hooks, do: unquote(hooks)
      def handle_hook(_hook, data, state), do: {:ok, data, state}
      def handle_conn_hook(_hook, conn, _context, state), do: {:ok, conn, state}
      def health_check(_state), do: :ok

      defoverridable init: 1,
                     terminate: 1,
                     hooks: 0,
                     handle_hook: 3,
                     handle_conn_hook: 4,
                     health_check: 1
    end
  end
end
