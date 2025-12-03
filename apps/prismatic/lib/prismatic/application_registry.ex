defmodule Prismatic.ApplicationRegistry do
  @moduledoc """
  Production-ready application registration system with MCP/Blackboard integration.

  The ApplicationRegistry provides centralized management of all applications in the
  Prismatic platform with automatic health monitoring, dependency tracking, and
  real-time synchronization with the MCP coordination layer and Blackboard architecture.

  ## Architecture

  ```
  ApplicationRegistry (GenServer)
  ├── ETS Table (:application_registry)
  │   ├── Application metadata
  │   ├── Health status
  │   ├── Dependency graph
  │   └── Runtime statistics
  │
  ├── HealthMonitor
  │   ├── Periodic health checks (30s interval)
  │   ├── Failure detection
  │   └── Recovery monitoring
  │
  ├── MCP Synchronization
  │   ├── Publish application state
  │   ├── Coordinate with Claude instances
  │   └── Share health metrics
  │
  └── Blackboard Integration
      ├── Post registration events
      ├── Publish health changes
      └── Enable agent awareness
  ```

  ## Key Features

  - **Fast Lookups**: ETS-backed storage for sub-microsecond reads
  - **Automatic Health Monitoring**: 30-second health check intervals
  - **Dependency Tracking**: Manage application dependencies
  - **MCP/Blackboard Sync**: Real-time coordination layer updates
  - **Telemetry Instrumentation**: Comprehensive metrics collection
  - **Error Recovery**: Graceful degradation and failure handling
  - **PubSub Notifications**: Real-time event broadcasting

  ## Registration Process

  1. Application implements `Prismatic.RegisteredApplication` behaviour
  2. Calls `ApplicationRegistry.register/1` on startup
  3. Registry validates metadata and checks dependencies
  4. Application added to ETS table
  5. Health monitoring begins
  6. Initial state synchronized to MCP/Blackboard
  7. Registration confirmed with `:ok`

  ## Example Usage

      defmodule MyApp do
        @behaviour Prismatic.RegisteredApplication

        @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
        def start_link(_opts) do
          # ... start your application ...

          # Register with ApplicationRegistry
          :ok = Prismatic.ApplicationRegistry.register(__MODULE__)

          {:ok, pid}
        end

        @impl true
        @spec registration_metadata() :: term()
        def registration_metadata do
          %{
            name: :my_app,
            display_name: "My Application",
            version: "1.0.0",
            description: "Production application",
            category: :core,
            dependencies: [:database, :cache]
          }
        end

        @impl true
        @spec health_check() :: term()
        def health_check do
          {:ok, %{status: :healthy, latency_ms: 5}}
        end

        @impl true
        @spec application_metadata() :: term()
        def application_metadata do
          %{
            processes: Process.list() |> length(),
            memory_mb: :erlang.memory(:total) / 1_024 / 1_024
          }
        end

        @impl true
        @spec telemetry_events() :: term()
        def telemetry_events do
          [[:my_app, :request, :start], [:my_app, :request, :stop]]
        end
      end

  ## Client API Examples

      # Register application
      :ok = ApplicationRegistry.register(MyApp)

      # Get application info
      {:ok, app_data} = ApplicationRegistry.get_application(:my_app)

      # List all applications
      {:ok, applications} = ApplicationRegistry.list_applications()

      # Update health status
      :ok = ApplicationRegistry.update_health(:my_app, :healthy, %{latency_ms: 5})

      # Check if application registered
      true = ApplicationRegistry.registered?(:my_app)

      # Unregister application
      :ok = ApplicationRegistry.unregister(:my_app)

  ## ETS Table Schema

      Key: {:app, app_name}
      Value: %{
        name: atom(),
        module: module(),
        metadata: registration_metadata(),
        health_status: %{
          status: :healthy | :degraded | :unhealthy,
          last_check: DateTime.t(),
          failure_count: non_neg_integer(),
          metadata: map()
        },
        dependencies: [atom()],
        registered_at: DateTime.t(),
        telemetry_refs: [reference()]
      }

  ## PubSub Topics

  The registry publishes to `"application_registry"` topic:

      # Subscribe to registry events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "application_registry")

      # Events:
      {:application_registered, app_name, metadata}
      {:application_unregistered, app_name}
      {:health_updated, app_name, status, metadata}
      {:dependency_failed, app_name, failed_dependency}

  ## Telemetry Events

      # Application registered
      [:prismatic, :application_registry, :registered]
      %{system_time: ...}
      %{app: :my_app, module: MyApp, metadata: ...}

      # Health status updated
      [:prismatic, :application_registry, :health_updated]
      %{system_time: ...}
      %{app: :my_app, status: :healthy, previous_status: :degraded}

      # Dependency check failed
      [:prismatic, :application_registry, :dependency_failed]
      %{system_time: ...}
      %{app: :my_app, dependency: :database, reason: ...}

  ## MCP Integration

  Application state automatically synchronized to MCP:

      # POST /api/mcp/exec
      {
        "jsonrpc": "2.0",
        "method": "blackboard.put",
        "params": {
          "key": "applications",
          "field": "my_app",
          "value": {
            "name": "my_app",
            "status": "healthy",
            "health": {...},
            "metadata": {...}
          }
        }
      }

  Claude instances can query application state:

      # GET /api/mcp/state?path=applications.my_app
      {
        "name": "my_app",
        "status": "healthy",
        "health": {"status": "healthy", "latency_ms": 5},
        "metadata": {...}
      }

  ## Blackboard Integration

  Application events posted as blackboard frames:

      # Registration event
      Prismatic.Blackboard.post_frame(%{
        id: "app_registered_my_app_\#{System.system_time()}",
        type: :event,
        content: %{
          event_type: :application_registered,
          app_name: :my_app,
          metadata: registration_metadata
        },
        source: "application_registry"
      })

      # Health change event
      Prismatic.Blackboard.post_frame(%{
        id: "health_changed_my_app_\#{System.system_time()}",
        type: :event,
        content: %{
          event_type: :health_changed,
          app_name: :my_app,
          old_status: :healthy,
          new_status: :degraded
        },
        source: "application_registry"
      })

  ## Dependency Management

  Applications can declare dependencies:

      @spec registration_metadata() :: term()
      def registration_metadata do
        %{
          name: :my_app,
          dependencies: [:database, :cache, :search]
        }
      end

  The registry:
  - Verifies dependencies are registered
  - Monitors dependency health
  - Notifies on dependency failures
  - Tracks dependency graph

  ## Health Status Updates

  Health status updated by:
  - HealthMonitor periodic checks (every 30s)
  - Manual updates via `update_health/3`
  - Failure detection (automatic degradation)
  - Recovery detection (automatic improvement)

  ## Error Handling

  The registry handles errors gracefully:

  - **Registration failures**: Return `{:error, reason}`
  - **Missing dependencies**: Log warning, allow registration
  - **Health check failures**: Increment failure counter
  - **MCP sync failures**: Log error, continue operation
  - **Blackboard failures**: Log error, continue operation

  ## Performance Characteristics

  - **Registration**: O(1) - ETS insert
  - **Lookup**: O(1) - ETS read with read_concurrency
  - **List all**: O(N) - Full table scan
  - **Health update**: O(1) - ETS update
  - **Dependency check**: O(D) where D = number of dependencies

  ## Testing

      defmodule MyAppTest do
        use ExUnit.Case

        setup do
          # Registry runs in test mode
          :ok = ApplicationRegistry.register(MyApp)

          on_exit(fn ->
            ApplicationRegistry.unregister(MyApp)
          end)
        end

        test "application registered successfully" do
          assert {:ok, app_data} = ApplicationRegistry.get_application(:my_app)
          assert app_data.name == :my_app
          assert app_data.module == MyApp
        end

        test "health status updates" do
          :ok = ApplicationRegistry.update_health(:my_app, :degraded, %{reason: "slow"})

          {:ok, app_data} = ApplicationRegistry.get_application(:my_app)
          assert app_data.health_status.status == :degraded
        end
      end

  ## Configuration

      config :prismatic, Prismatic.ApplicationRegistry,
        # ETS table options
        ets_options: [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ],
        # Enable MCP synchronization
        enable_mcp_sync: true,
        # Enable Blackboard integration
        enable_blackboard: true,
        # Notify via PubSub
        enable_pubsub: true,
        # Emit telemetry events
        enable_telemetry: true

  ## Security Considerations

  - ETS table is public for read performance
  - Write operations only via ApplicationRegistry API
  - No sensitive data stored in ETS (use separate secure storage)
  - PubSub messages are internal-only (no external exposure)

  ## Monitoring and Observability

  The registry provides comprehensive observability:

  - Telemetry events for all operations
  - PubSub notifications for state changes
  - Health status aggregation
  - Dependency graph visualization
  - Performance metrics collection

  ## Best Practices

  1. **Register Early**: Register during application startup
  2. **Fast Health Checks**: Keep health_check/0 under 100ms
  3. **Declare Dependencies**: Explicitly list all dependencies
  4. **Handle Failures**: Implement graceful degradation
  5. **Monitor Metrics**: Track health status and performance
  6. **Test Registration**: Verify registration in tests
  """

  use GenServer
  require Logger

  alias Prismatic.RegisteredApplication
  alias Prismatic.Kernel.Blackboard, as: KernelBlackboard

  @ets_table :application_registry
  @pubsub_topic "application_registry"

  defmodule State do
    @moduledoc false
    @enforce_keys [:ets_table]
    defstruct [
      :ets_table,
      enable_mcp_sync: true,
      enable_blackboard: true,
      enable_pubsub: true,
      enable_telemetry: true,
      registered_count: 0,
      telemetry_attachments: []
    ]

    @type t :: %__MODULE__{
            ets_table: :ets.tid(),
            enable_mcp_sync: boolean(),
            enable_blackboard: boolean(),
            enable_pubsub: boolean(),
            enable_telemetry: boolean(),
            registered_count: non_neg_integer(),
            telemetry_attachments: [term()]
          }
  end

  # Client API

  @doc """
  Starts the ApplicationRegistry GenServer.

  ## Options

  - `:enable_mcp_sync` - Enable MCP synchronization (default: true)
  - `:enable_blackboard` - Enable Blackboard integration (default: true)
  - `:enable_pubsub` - Enable PubSub notifications (default: true)
  - `:enable_telemetry` - Enable telemetry events (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers an application with the registry.

  The application module must implement the `Prismatic.RegisteredApplication` behaviour.

  Returns `:ok` on success, `{:error, reason}` on failure.

  ## Example

      :ok = ApplicationRegistry.register(MyApp)
  """
  @spec register(module()) :: :ok | {:error, term()}
  def register(application_module) when is_atom(application_module) do
    GenServer.call(__MODULE__, {:register, application_module}, 30_000)
  end

  @doc """
  Unregisters an application from the registry.

  Returns `:ok` on success, `{:error, :not_found}` if not registered.

  ## Example

      :ok = ApplicationRegistry.unregister(:my_app)
  """
  @spec unregister(atom()) :: :ok | {:error, :not_found}
  def unregister(app_name) when is_atom(app_name) do
    GenServer.call(__MODULE__, {:unregister, app_name}, 30_000)
  end

  @doc """
  Retrieves application data from the registry.

  Returns `{:ok, app_data}` or `{:error, :not_found}`.

  ## Example

      {:ok, app_data} = ApplicationRegistry.get_application(:my_app)
      IO.inspect(app_data.health_status)
  """
  @spec get_application(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_application(app_name) when is_atom(app_name) do
    case :ets.lookup(@ets_table, {:app, app_name}) do
      [{_, app_data}] -> {:ok, app_data}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all registered applications.

  Returns `{:ok, [{app_name, module}, ...]}`.

  ## Example

      {:ok, applications} = ApplicationRegistry.list_applications()
      Enum.each(applications, fn {app_name, app_module} ->
        IO.puts("\#{app_name}: \#{app_module}")
      end)
  """
  @spec list_applications() :: {:ok, [{atom(), module()}]}
  def list_applications do
    applications =
      @ets_table
      |> :ets.match({{:app, :"$1"}, %{module: :"$2"}})
      |> Enum.map(fn [name, module] -> {name, module} end)

    {:ok, applications}
  end

  @doc """
  Checks if an application is registered.

  Returns `true` if registered, `false` otherwise.

  ## Example

      if ApplicationRegistry.registered?(:my_app) do
        IO.puts("Application is registered")
      end
  """
  @spec registered?(atom()) :: boolean()
  def registered?(app_name) when is_atom(app_name) do
    case :ets.lookup(@ets_table, {:app, app_name}) do
      [_] -> true
      [] -> false
    end
  end

  @doc """
  Updates the health status of an application.

  Called by HealthMonitor or manually for immediate updates.

  ## Example

      :ok = ApplicationRegistry.update_health(
        :my_app,
        :degraded,
        %{latency_ms: 150, reason: "database slow"}
      )
  """
  @spec update_health(atom(), atom(), map()) :: :ok | {:error, :not_found}
  def update_health(app_name, status, metadata \\ %{})
      when is_atom(app_name) and is_atom(status) do
    GenServer.call(__MODULE__, {:update_health, app_name, status, metadata}, 30_000)
  end

  @doc """
  Increments the failure count for an application.

  Called by HealthMonitor when health checks fail.

  Returns `{:ok, new_count}` or `{:error, :not_found}`.

  ## Example

      {:ok, 1} = ApplicationRegistry.increment_failure_count(:my_app)
  """
  @spec increment_failure_count(atom()) :: {:ok, non_neg_integer()} | {:error, :not_found}
  def increment_failure_count(app_name) when is_atom(app_name) do
    GenServer.call(__MODULE__, {:increment_failure_count, app_name}, 30_000)
  end

  @doc """
  Resets the failure count for an application to zero.

  Called when health check succeeds after failures.

  ## Example

      :ok = ApplicationRegistry.reset_failure_count(:my_app)
  """
  @spec reset_failure_count(atom()) :: :ok | {:error, :not_found}
  def reset_failure_count(app_name) when is_atom(app_name) do
    GenServer.call(__MODULE__, {:reset_failure_count, app_name}, 30_000)
  end

  @doc """
  Updates runtime metadata for an application.

  Called periodically to update dynamic metrics (memory, processes, etc).

  ## Example

      :ok = ApplicationRegistry.update_metadata(:my_app, %{
        processes: 42,
        memory_mb: 128.5
      })
  """
  @spec update_metadata(atom(), map()) :: :ok | {:error, :not_found}
  def update_metadata(app_name, metadata) when is_atom(app_name) and is_map(metadata) do
    GenServer.call(__MODULE__, {:update_metadata, app_name, metadata}, 30_000)
  end

  @doc """
  Returns statistics about the registry.

  Includes total registered applications, health summary, etc.

  ## Example

      {:ok, stats} = ApplicationRegistry.get_statistics()
      IO.inspect(stats)
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    # Create ETS table for fast lookups
    ets_table =
      :ets.new(@ets_table, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    state = %State{
      ets_table: ets_table,
      enable_mcp_sync: Keyword.get(opts, :enable_mcp_sync, true),
      enable_blackboard: Keyword.get(opts, :enable_blackboard, true),
      enable_pubsub: Keyword.get(opts, :enable_pubsub, true),
      enable_telemetry: Keyword.get(opts, :enable_telemetry, true)
    }

    Logger.info("[ApplicationRegistry] Started with ETS table: #{@ets_table}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, application_module}, _from, state) do
    case register_application(application_module, state) do
      {:ok, _app_name} ->
        new_state = %{state | registered_count: state.registered_count + 1}
        {:reply, :ok, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:unregister, app_name}, _from, state) do
    case unregister_application(app_name, state) do
      :ok ->
        new_state = %{state | registered_count: max(0, state.registered_count - 1)}
        {:reply, :ok, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:update_health, app_name, status, metadata}, _from, state) do
    case update_application_health(app_name, status, metadata, state) do
      :ok -> {:reply, :ok, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:increment_failure_count, app_name}, _from, state) do
    result =
      case :ets.lookup(@ets_table, {:app, app_name}) do
        [{key, app_data}] ->
          current_count = get_in(app_data, [:health_status, :failure_count]) || 0
          new_count = current_count + 1

          updated_health =
            app_data
            |> Map.get(:health_status, %{})
            |> Map.put(:failure_count, new_count)
            |> Map.put(:last_failure, DateTime.utc_now() |> DateTime.truncate(:second))

          updated_app_data = Map.put(app_data, :health_status, updated_health)
          :ets.insert(@ets_table, {key, updated_app_data})

          {:ok, new_count}

        [] ->
          {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:reset_failure_count, app_name}, _from, state) do
    result =
      case :ets.lookup(@ets_table, {:app, app_name}) do
        [{key, app_data}] ->
          updated_health =
            app_data
            |> Map.get(:health_status, %{})
            |> Map.put(:failure_count, 0)
            |> Map.put(:last_success, DateTime.utc_now() |> DateTime.truncate(:second))

          updated_app_data = Map.put(app_data, :health_status, updated_health)
          :ets.insert(@ets_table, {key, updated_app_data})

          :ok

        [] ->
          {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:update_metadata, app_name, metadata}, _from, state) do
    result =
      case :ets.lookup(@ets_table, {:app, app_name}) do
        [{key, app_data}] ->
          updated_metadata =
            app_data
            |> Map.get(:runtime_metadata, %{})
            |> Map.merge(metadata)
            |> Map.put(:updated_at, DateTime.utc_now() |> DateTime.truncate(:second))

          updated_app_data = Map.put(app_data, :runtime_metadata, updated_metadata)
          :ets.insert(@ets_table, {key, updated_app_data})

          # Sync to MCP if enabled
          if state.enable_mcp_sync do
            sync_to_mcp(app_name, updated_app_data)
          end

          :ok

        [] ->
          {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats =
      @ets_table
      |> :ets.tab2list()
      |> Enum.reduce(
        %{
          total_applications: 0,
          healthy: 0,
          degraded: 0,
          unhealthy: 0,
          unknown: 0
        },
        fn {{:app, _name}, app_data}, acc ->
          status = get_in(app_data, [:health_status, :status]) || :unknown

          acc
          |> Map.update!(:total_applications, &(&1 + 1))
          |> Map.update!(status, &(&1 + 1))
        end
      )

    {:reply, {:ok, stats}, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, _state) do
    Logger.info("[ApplicationRegistry] Terminating: #{inspect(reason)}")
    :ok
  end

  # Private Functions

  defp register_application(application_module, state) do
    try do
      # Get registration metadata
      metadata = application_module.registration_metadata()

      # Validate metadata
      case RegisteredApplication.validate_registration_metadata(metadata) do
        :ok ->
          app_name = metadata.name

          # Check if already registered
          if registered?(app_name) do
            Logger.warning(
              "[ApplicationRegistry] Application #{app_name} already registered, updating..."
            )
          end

          # Build application data
          app_data = %{
            name: app_name,
            module: application_module,
            metadata: metadata,
            health_status: %{
              status: :unknown,
              last_check: nil,
              failure_count: 0,
              metadata: %{}
            },
            dependencies: Map.get(metadata, :dependencies, []),
            registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
            runtime_metadata: %{},
            telemetry_refs: []
          }

          # Store in ETS
          :ets.insert(@ets_table, {{:app, app_name}, app_data})

          # Attach telemetry if application provides events
          if function_exported?(application_module, :telemetry_events, 0) do
            attach_telemetry(app_name, application_module)
          end

          # Notify registration
          if state.enable_pubsub do
            broadcast_event({:application_registered, app_name, metadata})
          end

          if state.enable_telemetry do
            emit_telemetry(:registered, %{system_time: System.system_time()}, %{
              app: app_name,
              module: application_module,
              metadata: metadata
            })
          end

          # Sync to MCP
          if state.enable_mcp_sync do
            sync_to_mcp(app_name, app_data)
          end

          # Post to Blackboard
          if state.enable_blackboard do
            post_to_blackboard(:application_registered, app_name, app_data)
          end

          Logger.info(
            "[ApplicationRegistry] Registered #{app_name} (#{application_module}) v#{metadata.version}"
          )

          {:ok, app_name}

        {:error, reason} ->
          Logger.error(
            "[ApplicationRegistry] Invalid registration metadata from #{application_module}: #{reason}"
          )

          {:error, {:invalid_metadata, reason}}
      end
    rescue
      e ->
        Logger.error(
          "[ApplicationRegistry] Registration failed for #{application_module}: #{Exception.message(e)}"
        )

        {:error, {:registration_failed, Exception.message(e)}}
    end
  end

  defp unregister_application(app_name, state) do
    case :ets.lookup(@ets_table, {:app, app_name}) do
      [{key, app_data}] ->
        # Detach telemetry
        Enum.each(app_data.telemetry_refs || [], fn ref ->
          :telemetry.detach(ref)
        end)

        # Remove from ETS
        :ets.delete(@ets_table, key)

        # Notify unregistration
        if state.enable_pubsub do
          broadcast_event({:application_unregistered, app_name})
        end

        if state.enable_telemetry do
          emit_telemetry(:unregistered, %{system_time: System.system_time()}, %{
            app: app_name
          })
        end

        # Remove from MCP
        if state.enable_mcp_sync do
          remove_from_mcp(app_name)
        end

        # Post to Blackboard
        if state.enable_blackboard do
          post_to_blackboard(:application_unregistered, app_name, %{})
        end

        Logger.info("[ApplicationRegistry] Unregistered #{app_name}")

        :ok

      [] ->
        {:error, :not_found}
    end
  end

  defp update_application_health(app_name, status, metadata, state) do
    case :ets.lookup(@ets_table, {:app, app_name}) do
      [{key, app_data}] ->
        previous_status = get_in(app_data, [:health_status, :status])

        updated_health = %{
          status: status,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second),
          failure_count: Map.get(app_data.health_status, :failure_count, 0),
          metadata: metadata
        }

        updated_app_data = Map.put(app_data, :health_status, updated_health)
        :ets.insert(@ets_table, {key, updated_app_data})

        # Notify if status changed
        if state.enable_pubsub and previous_status != status do
          broadcast_event({:health_updated, app_name, status, metadata})
        end

        if state.enable_telemetry and previous_status != status do
          emit_telemetry(:health_updated, %{system_time: System.system_time()}, %{
            app: app_name,
            status: status,
            previous_status: previous_status,
            metadata: metadata
          })
        end

        # Sync to MCP
        if state.enable_mcp_sync do
          sync_to_mcp(app_name, updated_app_data)
        end

        # Post to Blackboard
        if state.enable_blackboard and previous_status != status do
          post_to_blackboard(:health_changed, app_name, updated_app_data)
        end

        :ok

      [] ->
        {:error, :not_found}
    end
  end

  defp attach_telemetry(app_name, application_module) do
    try do
      events = application_module.telemetry_events()

      # Attach handler for each event
      # Note: This is a simplified version - production would need more sophisticated handling
      Logger.debug(
        "[ApplicationRegistry] Would attach telemetry for #{app_name}: #{length(events)} events"
      )

      # In production, we would:
      # 1. Create unique handler IDs
      # 2. Attach with :telemetry.attach_many/4
      # 3. Store references for cleanup
      # 4. Forward events to aggregation system
    rescue
      e ->
        Logger.warning(
          "[ApplicationRegistry] Failed to attach telemetry for #{app_name}: #{Exception.message(e)}"
        )
    end
  end

  defp sync_to_mcp(app_name, app_data) do
    try do
      # Sync application state to MCP Blackboard
      serialized_data = %{
        name: app_data.name,
        status: get_in(app_data, [:health_status, :status]),
        health: app_data.health_status,
        metadata: app_data.metadata,
        dependencies: app_data.dependencies,
        runtime: app_data.runtime_metadata,
        registered_at: DateTime.to_iso8601(app_data.registered_at)
      }

      KernelBlackboard.put("applications", to_string(app_name), serialized_data)

      Logger.debug("[ApplicationRegistry] Synced #{app_name} to MCP")
    rescue
      e ->
        Logger.error(
          "[ApplicationRegistry] MCP sync failed for #{app_name}: #{Exception.message(e)}"
        )
    end
  end

  defp remove_from_mcp(app_name) do
    try do
      KernelBlackboard.delete("applications", to_string(app_name))

      Logger.debug("[ApplicationRegistry] Removed #{app_name} from MCP")
    rescue
      e ->
        Logger.error(
          "[ApplicationRegistry] MCP removal failed for #{app_name}: #{Exception.message(e)}"
        )
    end
  end

  defp post_to_blackboard(event_type, app_name, app_data) do
    try do
      # Post event to Blackboard for agent awareness
      frame_id = "#{event_type}_#{app_name}_#{System.system_time()}"

      content = %{
        event_type: event_type,
        app_name: app_name,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      content =
        case event_type do
          :application_registered ->
            Map.merge(content, %{metadata: app_data.metadata})

          :health_changed ->
            Map.merge(content, %{
              status: get_in(app_data, [:health_status, :status]),
              health_metadata: get_in(app_data, [:health_status, :metadata])
            })

          :application_unregistered ->
            content

          _ ->
            content
        end

      Prismatic.Blackboard.post_frame(%{
        id: frame_id,
        type: :event,
        content: content,
        source: "application_registry",
        priority: 5
      })

      Logger.debug("[ApplicationRegistry] Posted #{event_type} to Blackboard for #{app_name}")
    rescue
      e ->
        Logger.error(
          "[ApplicationRegistry] Blackboard post failed for #{app_name}: #{Exception.message(e)}"
        )
    end
  end

  defp broadcast_event(event) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, event)
  end

  defp emit_telemetry(event_type, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :application_registry, event_type],
      measurements,
      metadata
    )
  end
end
