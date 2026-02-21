defmodule PrismaticPluginKit.Infrastructure.PluginManager do
  @moduledoc """
  Manages plugin registration, lifecycle, and execution.

  The PluginManager is the central orchestrator for all plugin operations:
  - Plugin discovery and registration
  - Configuration validation
  - Plugin initialization and health monitoring
  - Plugin execution coordination
  - Resource management and cleanup

  ## Architecture

  ```
  PluginManager
  ├── Plugin Registry (ETS)
  ├── Plugin Supervisor (DynamicSupervisor)
  ├── Health Monitor (periodic checks)
  └── Rate Limiter (token bucket per plugin)
  ```

  ## Plugin States

  - `:registered` - Plugin discovered but not initialized
  - `:initializing` - Plugin init/1 in progress
  - `:ready` - Plugin initialized and healthy
  - `:unhealthy` - Plugin failing health checks
  - `:disabled` - Plugin manually disabled
  - `:failed` - Plugin crashed or init failed

  ## Usage

      # Register a plugin
      {:ok, plugin_id} = PluginManager.register_plugin(MyPlugin, config)

      # Execute plugin action
      {:ok, result} = PluginManager.execute_plugin(:my_plugin, :search, %{query: "test"})

      # Check plugin status
      {:ok, status} = PluginManager.plugin_status(:my_plugin)

      # List all plugins
      plugins = PluginManager.list_plugins()

  ## Configuration

      config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.PluginManager,
        health_check_interval: 30_000,  # Health check every 30 seconds
        startup_timeout: 10_000,        # Plugin init timeout
        execution_timeout: 30_000,      # Plugin execution timeout
        max_retries: 3,                 # Max health check failures before marking unhealthy
        enable_auto_discovery: true     # Auto-discover plugins in specified directories
  """

  use GenServer
  require Logger

  alias PrismaticPluginKit.Schemas.PluginResult
  alias PrismaticPluginKit.Infrastructure.{ConfigValidator, RateLimiter}

  @table_name :plugin_registry
  @health_check_interval 30_000
  @startup_timeout 10_000
  @execution_timeout 30_000
  @max_retries 3

  @type plugin_id :: atom()
  @type plugin_module :: module()
  @type config :: map()
  @type plugin_state :: term()
  @type status :: :registered | :initializing | :ready | :unhealthy | :disabled | :failed

  @type plugin_info :: %{
          id: plugin_id(),
          module: plugin_module(),
          config: config(),
          state: plugin_state(),
          status: status(),
          info: map(),
          pid: pid() | nil,
          last_health_check: DateTime.t() | nil,
          health_failures: non_neg_integer(),
          registered_at: DateTime.t(),
          started_at: DateTime.t() | nil
        }

  ## Public API

  @doc """
  Start the PluginManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a plugin with configuration.

  ## Examples

      {:ok, :my_plugin} = PluginManager.register_plugin(MyPlugin, %{api_key: "..."})
      {:error, reason} = PluginManager.register_plugin(InvalidPlugin, %{})
  """
  @spec register_plugin(plugin_module(), config()) ::
          {:ok, plugin_id()} | {:error, term()}
  def register_plugin(module, config) do
    GenServer.call(__MODULE__, {:register_plugin, module, config})
  end

  @doc """
  Unregister and stop a plugin.

  ## Examples

      :ok = PluginManager.unregister_plugin(:my_plugin)
      {:error, :not_found} = PluginManager.unregister_plugin(:nonexistent)
  """
  @spec unregister_plugin(plugin_id()) :: :ok | {:error, :not_found}
  def unregister_plugin(plugin_id) do
    GenServer.call(__MODULE__, {:unregister_plugin, plugin_id})
  end

  @doc """
  Execute a plugin action.

  ## Examples

      {:ok, result} = PluginManager.execute_plugin(:my_plugin, :search, %{query: "test"})
      {:error, :plugin_not_found} = PluginManager.execute_plugin(:missing, :search, %{})
  """
  @spec execute_plugin(plugin_id(), atom(), map()) ::
          {:ok, PluginResult.t()} | {:error, term()}
  def execute_plugin(plugin_id, action, params) do
    GenServer.call(__MODULE__, {:execute_plugin, plugin_id, action, params}, @execution_timeout)
  end

  @doc """
  Get plugin status and information.

  ## Examples

      {:ok, %{status: :ready, info: %{name: :my_plugin}}} = PluginManager.plugin_status(:my_plugin)
      {:error, :not_found} = PluginManager.plugin_status(:missing)
  """
  @spec plugin_status(plugin_id()) :: {:ok, plugin_info()} | {:error, :not_found}
  def plugin_status(plugin_id) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, plugin_info}] -> {:ok, plugin_info}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all registered plugins with their status.

  ## Examples

      plugins = PluginManager.list_plugins()
      #=> [%{id: :plugin1, status: :ready}, %{id: :plugin2, status: :unhealthy}]

      ready_plugins = PluginManager.list_plugins(:ready)
      #=> [%{id: :plugin1, status: :ready}]
  """
  @spec list_plugins(status() | nil) :: [plugin_info()]
  def list_plugins(filter_status \\ nil) do
    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {_id, info} -> info end)
    |> then(fn plugins ->
      if filter_status do
        Enum.filter(plugins, &(&1.status == filter_status))
      else
        plugins
      end
    end)
    |> Enum.sort_by(& &1.registered_at, {:asc, DateTime})
  end

  @doc """
  Enable or disable a plugin.

  ## Examples

      :ok = PluginManager.set_plugin_enabled(:my_plugin, false)
      :ok = PluginManager.set_plugin_enabled(:my_plugin, true)
  """
  @spec set_plugin_enabled(plugin_id(), boolean()) :: :ok | {:error, :not_found}
  def set_plugin_enabled(plugin_id, enabled) do
    GenServer.call(__MODULE__, {:set_plugin_enabled, plugin_id, enabled})
  end

  @doc """
  Force a health check on a specific plugin.

  ## Examples

      :ok = PluginManager.health_check_plugin(:my_plugin)
      {:error, :api_unavailable} = PluginManager.health_check_plugin(:failing_plugin)
  """
  @spec health_check_plugin(plugin_id()) :: :ok | {:error, term()}
  def health_check_plugin(plugin_id) do
    GenServer.call(__MODULE__, {:health_check_plugin, plugin_id})
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Create ETS table for plugin registry
    :ets.new(@table_name, [:named_table, :set, :public, :compressed])

    # Start health check timer
    health_check_interval = Keyword.get(opts, :health_check_interval, @health_check_interval)
    timer_ref = Process.send_after(self(), :health_check, health_check_interval)

    # Initialize rate limiter
    RateLimiter.start_link([])

    state = %{
      health_check_interval: health_check_interval,
      health_check_timer: timer_ref,
      startup_timeout: Keyword.get(opts, :startup_timeout, @startup_timeout),
      execution_timeout: Keyword.get(opts, :execution_timeout, @execution_timeout),
      max_retries: Keyword.get(opts, :max_retries, @max_retries)
    }

    Logger.info("PluginManager started")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_plugin, module, config}, _from, state) do
    case do_register_plugin(module, config, state) do
      {:ok, plugin_id} ->
        Logger.info("Plugin registered: #{plugin_id} (#{module})")
        {:reply, {:ok, plugin_id}, state}

      {:error, reason} = error ->
        Logger.error("Plugin registration failed: #{module} - #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister_plugin, plugin_id}, _from, state) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, plugin_info}] ->
        do_unregister_plugin(plugin_id, plugin_info)
        Logger.info("Plugin unregistered: #{plugin_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:execute_plugin, plugin_id, action, params}, _from, state) do
    case do_execute_plugin(plugin_id, action, params, state) do
      {:ok, result} ->
        emit_telemetry(plugin_id, action, {:ok, result})
        {:reply, {:ok, result}, state}

      {:error, _reason} = error ->
        emit_telemetry(plugin_id, action, error)
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:set_plugin_enabled, plugin_id, enabled}, _from, state) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, plugin_info}] ->
        new_status = if enabled, do: :ready, else: :disabled
        updated_info = %{plugin_info | status: new_status}
        :ets.insert(@table_name, {plugin_id, updated_info})

        Logger.info("Plugin #{if enabled, do: "enabled", else: "disabled"}: #{plugin_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:health_check_plugin, plugin_id}, _from, state) do
    case do_health_check_plugin(plugin_id) do
      :ok -> {:reply, :ok, state}
      {:error, _reason} = error -> {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    perform_health_checks(state.max_retries)

    # Schedule next health check
    timer_ref = Process.send_after(self(), :health_check, state.health_check_interval)
    {:noreply, %{state | health_check_timer: timer_ref}}
  end

  ## Private Functions

  defp do_register_plugin(module, config, state) do
    with {:ok, plugin_info} <- get_plugin_info(module),
         {:ok, validated_config} <- ConfigValidator.validate(config, plugin_info.config_schema),
         {:ok, plugin_state} <- initialize_plugin(module, validated_config, state.startup_timeout),
         plugin_id <- plugin_info.name do
      # Store in registry
      plugin_record = %{
        id: plugin_id,
        module: module,
        config: validated_config,
        state: plugin_state,
        status: :ready,
        info: plugin_info,
        pid: nil,
        last_health_check: nil,
        health_failures: 0,
        registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ets.insert(@table_name, {plugin_id, plugin_record})

      {:ok, plugin_id}
    end
  end

  defp do_unregister_plugin(plugin_id, plugin_info) do
    # Stop plugin if it has a process
    if plugin_info.pid do
      DynamicSupervisor.terminate_child(PrismaticPluginKit.PluginSupervisor, plugin_info.pid)
    end

    # Clean up plugin state
    if plugin_info.module && plugin_info.state do
      try do
        plugin_info.module.terminate(:shutdown, plugin_info.state)
      catch
        kind, reason ->
          Logger.warning(
            "Plugin #{plugin_id} terminate/2 failed: #{kind} #{inspect(reason)}"
          )
      end
    end

    # Remove from registry
    :ets.delete(@table_name, plugin_id)

    :ok
  end

  defp do_execute_plugin(plugin_id, action, params, state) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, plugin_info}] ->
        if plugin_info.status in [:ready, :unhealthy] do
          # Check rate limit
          case RateLimiter.check_rate_limit(plugin_id) do
            :ok ->
              execute_with_timeout(plugin_info, action, params, state.execution_timeout)

            {:error, :rate_limited} = error ->
              error
          end
        else
          {:error, {:plugin_not_ready, plugin_info.status}}
        end

      [] ->
        {:error, :plugin_not_found}
    end
  end

  defp execute_with_timeout(plugin_info, action, params, timeout) do
    task =
      Task.async(fn ->
        plugin_info.module.execute(action, params, plugin_info.state)
      end)

    try do
      case Task.await(task, timeout) do
        {:ok, result} ->
          # Add plugin info to result if not present
          enhanced_result =
            if result.plugin do
              result
            else
              PluginResult.put_plugin(result, %{
                name: plugin_info.info.name,
                version: plugin_info.info.version,
                type: plugin_info.info.type
              })
            end

          {:ok, enhanced_result}

        {:error, _reason} = error ->
          error
      end
    catch
      :exit, {:timeout, _} ->
        Task.shutdown(task, :brutal_kill)
        {:error, :execution_timeout}

      kind, reason ->
        Logger.error(
          "Plugin #{plugin_info.id} execution failed: #{kind} #{inspect(reason)}"
        )

        {:error, {:plugin_crashed, {kind, reason}}}
    end
  end

  defp perform_health_checks(max_retries) do
    @table_name
    |> :ets.tab2list()
    |> Enum.each(fn {plugin_id, plugin_info} ->
      if plugin_info.status in [:ready, :unhealthy] do
        case do_health_check_plugin(plugin_id) do
          :ok ->
            if plugin_info.status == :unhealthy do
              # Plugin recovered
              updated_info = %{
                plugin_info
                | status: :ready,
                  health_failures: 0,
                  last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
              }

              :ets.insert(@table_name, {plugin_id, updated_info})
              Logger.info("Plugin recovered: #{plugin_id}")
            else
              # Update last health check time
              updated_info = %{
                plugin_info
                | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
              }

              :ets.insert(@table_name, {plugin_id, updated_info})
            end

          {:error, reason} ->
            failures = plugin_info.health_failures + 1

            if failures >= max_retries do
              # Mark as unhealthy
              updated_info = %{
                plugin_info
                | status: :unhealthy,
                  health_failures: failures,
                  last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
              }

              :ets.insert(@table_name, {plugin_id, updated_info})
              Logger.warning("Plugin unhealthy: #{plugin_id} - #{inspect(reason)}")
            else
              # Increment failure count
              updated_info = %{
                plugin_info
                | health_failures: failures,
                  last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
              }

              :ets.insert(@table_name, {plugin_id, updated_info})
            end
        end
      end
    end)
  end

  defp do_health_check_plugin(plugin_id) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, plugin_info}] ->
        try do
          plugin_info.module.health_check(plugin_info.state)
        catch
          kind, reason ->
            Logger.error(
              "Plugin #{plugin_id} health check failed: #{kind} #{inspect(reason)}"
            )

            {:error, {:health_check_crashed, {kind, reason}}}
        end

      [] ->
        {:error, :plugin_not_found}
    end
  end

  defp get_plugin_info(module) do
    if function_exported?(module, :plugin_info, 0) do
      try do
        info = module.plugin_info()

        if valid_plugin_info?(info) do
          {:ok, info}
        else
          {:error, {:invalid_plugin_info, info}}
        end
      catch
        kind, reason ->
          {:error, {:plugin_info_failed, {kind, reason}}}
      end
    else
      {:error, {:missing_plugin_info, module}}
    end
  end

  defp initialize_plugin(module, config, timeout) do
    task = Task.async(fn -> module.init(config) end)

    try do
      case Task.await(task, timeout) do
        {:ok, state} -> {:ok, state}
        {:error, reason} -> {:error, reason}
      end
    catch
      :exit, {:timeout, _} ->
        Task.shutdown(task, :brutal_kill)
        {:error, :init_timeout}

      kind, reason ->
        {:error, {:init_crashed, {kind, reason}}}
    end
  end

  defp valid_plugin_info?(%{
         name: name,
         version: version,
         type: type,
         description: desc,
         capabilities: caps,
         config_schema: schema
       })
       when is_atom(name) and is_binary(version) and is_atom(type) and
              is_binary(desc) and is_list(caps) and is_map(schema) do
    Enum.all?(caps, &is_atom/1)
  end

  defp valid_plugin_info?(_), do: false

  defp emit_telemetry(plugin_id, action, result) do
    {status, metadata} =
      case result do
        {:ok, %PluginResult{} = result} ->
          {:success, %{result_count: PluginResult.count(result)}}

        {:error, reason} ->
          {:error, %{error_reason: reason}}
      end

    :telemetry.execute(
      [:prismatic, :plugin_kit, :execute],
      %{duration: 0},
      Map.merge(metadata, %{
        plugin: plugin_id,
        action: action,
        result: status
      })
    )
  end
end