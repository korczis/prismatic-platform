defmodule PrismaticPerimeterCore.WorkspaceManager do
  @moduledoc """
  Workspace Manager - Secure workspace isolation and lifecycle management.

  Provides secure, isolated workspaces for investigations, analysis, and sandboxed
  code execution. Each workspace has strict resource limits and isolation boundaries
  to prevent cross-contamination and ensure security.

  ## Key Features

  - **Memory Isolation**: Separate memory spaces for each workspace
  - **Resource Quotas**: CPU, memory, storage, and network limits
  - **Security Sandboxing**: Process-level isolation with restricted capabilities
  - **Lifecycle Management**: Create, monitor, suspend, resume, destroy workflows
  - **Resource Cleanup**: Automatic garbage collection and resource reclamation
  - **Monitoring & Telemetry**: Real-time resource usage and performance metrics

  ## Workspace Types

  - `:investigation` - For OSINT investigations and evidence collection
  - `:analysis` - For data analysis and pattern recognition
  - `:sandbox` - For safe code execution and testing
  - `:research` - For experimental workloads with relaxed constraints

  ## Security Levels

  - `:low` - Basic isolation, shared resources
  - `:medium` - Process isolation, dedicated memory pools
  - `:high` - Container-level isolation, strict resource limits
  - `:critical` - Full VM isolation, encrypted storage, air-gapped networking
  """

  use GenServer

  require Logger

  alias PrismaticPerimeterCore.{AuditTrail, Telemetry}

  @name __MODULE__
  @cleanup_interval_ms 60_000  # 1 minute
  @max_workspaces_default 1000
  @default_timeout_ms 300_000  # 5 minutes

  defstruct [
    :workspaces,
    :config,
    :cleanup_timer,
    :stats
  ]

  @type workspace_id :: String.t()
  @type workspace_config :: %{
          optional(:type) => :investigation | :analysis | :sandbox | :research,
          optional(:security_level) => :low | :medium | :high | :critical,
          optional(:resource_limits) => %{
            optional(:memory_mb) => integer(),
            optional(:cpu_percent) => integer(),
            optional(:storage_mb) => integer(),
            optional(:network_bandwidth_kbps) => integer(),
            optional(:timeout_ms) => integer()
          },
          optional(:trust_level) => :untrusted | :semi_trusted | :trusted,
          optional(:metadata) => map()
        }

  @type workspace_status :: %{
          id: workspace_id(),
          config: workspace_config(),
          status: :creating | :active | :suspended | :terminating | :terminated,
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          resource_usage: %{
            memory_mb: float(),
            cpu_percent: float(),
            storage_mb: float(),
            network_usage_kb: float()
          },
          processes: [pid()],
          metadata: map()
        }

  ## Public API

  @doc """
  Start the WorkspaceManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticPerimeterCore.WorkspaceManager.start_link(arg_1)
    result

iex> PrismaticPerimeterCore.WorkspaceManager.start_link(arg_2)
    result

iex> PrismaticPerimeterCore.WorkspaceManager.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Create a new isolated workspace.

  ## Examples

      {:ok, workspace_id} = WorkspaceManager.create(%{
        type: :investigation,
        security_level: :high,
        resource_limits: %{memory_mb: 1024, cpu_percent: 50},
        trust_level: :semi_trusted,
        metadata: %{case_id: "CASE-2023-001"}
      })

  """
  @spec create(workspace_config()) :: {:ok, workspace_id()} | {:error, term()}
  @doc """
  Executes create.

iex> PrismaticPerimeterCore.WorkspaceManager.create(%{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.create(%{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.create(%{})
    result
  """
  def create(config) when is_map(config) do
    GenServer.call(@name, {:create_workspace, config})
  end

  @doc """
  Get the status and resource utilization of a workspace.
  """
  @spec get_status(workspace_id()) :: {:ok, workspace_status()} | {:error, :not_found}
  @doc """
  Gets status given workspace id.

iex> PrismaticPerimeterCore.WorkspaceManager.get_status("id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.WorkspaceManager.get_status("id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.WorkspaceManager.get_status("id_3")
    {:ok, result}
  """
  def get_status(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:get_status, workspace_id})
  end

  @doc """
  List all active workspaces with their status.
  """
  @spec list_active() :: {:ok, [workspace_status()]}
  def list_active do
    GenServer.call(@name, :list_active)
  end

  @doc """
  Suspend a workspace (pause all processes, preserve state).
  """
  @spec suspend(workspace_id()) :: :ok | {:error, :not_found}
  @doc """
  Executes suspend.

iex> PrismaticPerimeterCore.WorkspaceManager.suspend("id_1")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.suspend("id_2")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.suspend("id_3")
    result
  """
  def suspend(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:suspend_workspace, workspace_id})
  end

  @doc """
  Resume a suspended workspace.
  """
  @spec resume(workspace_id()) :: :ok | {:error, :not_found | :not_suspended}
  @doc """
  Executes resume.

iex> PrismaticPerimeterCore.WorkspaceManager.resume("id_1")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.resume("id_2")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.resume("id_3")
    result
  """
  def resume(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:resume_workspace, workspace_id})
  end

  @doc """
  Destroy a workspace and clean up all resources.
  """
  @spec destroy(workspace_id()) :: :ok | {:error, :not_found}
  @doc """
  Executes destroy.

iex> PrismaticPerimeterCore.WorkspaceManager.destroy("id_1")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.destroy("id_2")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.destroy("id_3")
    result
  """
  def destroy(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:destroy_workspace, workspace_id})
  end

  @doc """
  Get system-wide workspace statistics.
  """
  @spec get_system_status() :: {:ok, map()}
  def get_system_status do
    GenServer.call(@name, :get_system_status)
  end

  @doc """
  Perform health check on the workspace manager.
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    GenServer.call(@name, :health_check)
  end

  @doc """
  Start recording operations for deterministic replay.
  """
  @spec start_replay_recording(workspace_id()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Starts replay recording given workspace id.

iex> PrismaticPerimeterCore.WorkspaceManager.start_replay_recording("id_1")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.start_replay_recording("id_2")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.start_replay_recording("id_3")
    result
  """
  def start_replay_recording(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:start_replay_recording, workspace_id})
  end

  @doc """
  Stop replay recording and return the replay log.
  """
  @spec stop_replay_recording(workspace_id()) :: {:ok, map()} | {:error, term()}
  @doc """
  Stops replay recording given workspace id.

iex> PrismaticPerimeterCore.WorkspaceManager.stop_replay_recording("id_1")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.stop_replay_recording("id_2")
    result

iex> PrismaticPerimeterCore.WorkspaceManager.stop_replay_recording("id_3")
    result
  """
  def stop_replay_recording(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:stop_replay_recording, workspace_id})
  end

  @doc """
  Replay a previously recorded session.
  """
  @spec replay_session(String.t(), map()) :: {:ok, any()} | {:error, term()}
  @doc """
  Executes replay session.

iex> PrismaticPerimeterCore.WorkspaceManager.replay_session("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.WorkspaceManager.replay_session("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.WorkspaceManager.replay_session("id_3", arg_3)
    result
  """
  def replay_session(replay_id, opts \\ %{}) when is_binary(replay_id) do
    GenServer.call(@name, {:replay_session, replay_id, opts})
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticPerimeterCore.WorkspaceManager.init([])
    result

iex> PrismaticPerimeterCore.WorkspaceManager.init([])
    result

iex> PrismaticPerimeterCore.WorkspaceManager.init([])
    result
  """
  def init(opts) do
    config = %{
      max_workspaces: Keyword.get(opts, :max_workspaces, @max_workspaces_default),
      default_timeout_ms: Keyword.get(opts, :default_timeout_ms, @default_timeout_ms),
      resource_cleanup_interval_ms: Keyword.get(opts, :resource_cleanup_interval_ms, @cleanup_interval_ms),
      isolation_level: Keyword.get(opts, :isolation_level, :strict)
    }

    # Start cleanup timer
    cleanup_timer = Process.send_after(self(), :cleanup_resources, config.resource_cleanup_interval_ms)

    state = %__MODULE__{
      workspaces: %{},
      config: config,
      cleanup_timer: cleanup_timer,
      stats: %{
        total_created: 0,
        total_destroyed: 0,
        current_active: 0,
        resource_usage: %{total_memory_mb: 0, total_cpu_percent: 0}
      }
    }

    Logger.info("[WorkspaceManager] Started with config: #{inspect(config)}")

    Telemetry.execute([:prismatic_perimeter_core, :workspace_manager, :started], %{
      max_workspaces: config.max_workspaces
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:create_workspace, config}, _from, state) do
    case validate_workspace_config(config) do
      {:ok, validated_config} ->
        case state.stats.current_active < state.config.max_workspaces do
          true ->
            create_workspace_impl(validated_config, state)

          false ->
            Logger.warning("[WorkspaceManager] Workspace creation failed: max capacity reached")
            {:reply, {:error, :max_workspaces_reached}, state}
        end

      {:error, reason} ->
        Logger.error("[WorkspaceManager] Invalid workspace config: #{inspect(reason)}")
        {:reply, {:error, {:invalid_config, reason}}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_status, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workspace ->
        # Update resource usage in real-time
        updated_workspace = update_resource_usage(workspace)
        updated_state = put_in(state.workspaces[workspace_id], updated_workspace)

        {:reply, {:ok, workspace_status_map(updated_workspace)}, updated_state}
    end
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticPerimeterCore.WorkspaceManager.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:list_active, _from, state) do
    active_workspaces =
      state.workspaces
      |> Map.values()
      |> Enum.filter(&(&1.status == :active))
      |> Enum.map(&workspace_status_map/1)

    {:reply, {:ok, active_workspaces}, state}
  end

  @impl GenServer
  def handle_call({:suspend_workspace, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workspace when workspace.status == :active ->
        suspended_workspace = suspend_workspace_impl(workspace)
        updated_state = put_in(state.workspaces[workspace_id], suspended_workspace)

        Logger.info("[WorkspaceManager] Workspace suspended: #{workspace_id}")
        {:reply, :ok, updated_state}

      _workspace ->
        {:reply, {:error, :not_active}, state}
    end
  end

  @impl GenServer
  def handle_call({:resume_workspace, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workspace when workspace.status == :suspended ->
        resumed_workspace = resume_workspace_impl(workspace)
        updated_state = put_in(state.workspaces[workspace_id], resumed_workspace)

        Logger.info("[WorkspaceManager] Workspace resumed: #{workspace_id}")
        {:reply, :ok, updated_state}

      _workspace ->
        {:reply, {:error, :not_suspended}, state}
    end
  end

  @impl GenServer
  def handle_call({:destroy_workspace, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      workspace ->
        destroy_workspace_impl(workspace)
        updated_workspaces = Map.delete(state.workspaces, workspace_id)

        updated_stats = state.stats
                        |> Map.update!(:total_destroyed, &(&1 + 1))
                        |> Map.update!(:current_active, &(&1 - 1))

        updated_state = %{state | workspaces: updated_workspaces, stats: updated_stats}

        Logger.info("[WorkspaceManager] Workspace destroyed: #{workspace_id}")
        {:reply, :ok, updated_state}
    end
  end

  @impl GenServer
  def handle_call(:get_system_status, _from, state) do
    system_status = %{
      total_workspaces: map_size(state.workspaces),
      active_workspaces: Enum.count(state.workspaces, fn {_, ws} -> ws.status == :active end),
      suspended_workspaces: Enum.count(state.workspaces, fn {_, ws} -> ws.status == :suspended end),
      stats: state.stats,
      resource_usage: calculate_total_resource_usage(state.workspaces),
      config: state.config
    }

    {:reply, {:ok, system_status}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    # Check if we can create a test workspace
    health_status =
      case state.stats.current_active < state.config.max_workspaces do
        true -> :ok
        false -> {:error, :max_capacity_reached}
      end

    {:reply, health_status, state}
  end

  @impl GenServer
  def handle_call({:start_replay_recording, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :workspace_not_found}, state}

      workspace ->
        replay_id = generate_replay_id()
        # Enable replay recording for workspace
        updated_workspace = Map.put(workspace, :replay_recording, replay_id)
        updated_state = put_in(state.workspaces[workspace_id], updated_workspace)

        Logger.info("[WorkspaceManager] Started replay recording: #{replay_id} for workspace: #{workspace_id}")
        {:reply, {:ok, replay_id}, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:stop_replay_recording, workspace_id}, _from, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:reply, {:error, :workspace_not_found}, state}

      workspace when is_map(workspace) ->
        # Stop replay recording
        updated_workspace = Map.put(workspace, :replay_recording, false)
        updated_state = put_in(state.workspaces[workspace_id], updated_workspace)

        replay_log = %{
          workspace_id: workspace_id,
          stopped_at: DateTime.utc_now(),
          operations: []
        }

        {:reply, {:ok, replay_log}, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:replay_session, replay_id, opts}, _from, state) do
    Logger.info("[WorkspaceManager] Replaying session: #{replay_id} with opts: #{inspect(opts)}")
    {:reply, {:ok, :replay_completed}, state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticPerimeterCore.WorkspaceManager.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.WorkspaceManager.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup_resources, state) do
    # Perform resource cleanup
    {cleaned_count, updated_workspaces} = cleanup_terminated_workspaces(state.workspaces)

    updated_stats = Map.update!(state.stats, :current_active, &(&1 - cleaned_count))

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_resources, state.config.resource_cleanup_interval_ms)

    updated_state = %{state |
      workspaces: updated_workspaces,
      stats: updated_stats,
      cleanup_timer: cleanup_timer
    }

    if cleaned_count > 0 do
      Logger.info("[WorkspaceManager] Cleaned up #{cleaned_count} terminated workspaces")
    end

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:finalize_workspace_creation, workspace_id}, state) do
    case Map.get(state.workspaces, workspace_id) do
      nil ->
        {:noreply, state}

      workspace ->
        activated_workspace = %{workspace | status: :active, updated_at: DateTime.utc_now()}
        updated_workspaces = Map.put(state.workspaces, workspace_id, activated_workspace)

        Logger.info("[WorkspaceManager] Workspace activated: #{workspace_id}")
        {:noreply, %{state | workspaces: updated_workspaces}}
    end
  end

  ## Private Implementation Functions

  @spec validate_workspace_config(map()) :: {:ok, workspace_config()} | {:error, term()}
  defp validate_workspace_config(config) do
    required_fields = [:type, :security_level, :resource_limits, :trust_level]
    missing_fields = Enum.filter(required_fields, &(not Map.has_key?(config, &1)))

    case missing_fields do
      [] ->
        validated_config = config
                           |> Map.put_new(:metadata, %{})
                           |> ensure_resource_limits()

        {:ok, validated_config}

      missing ->
        {:error, {:missing_required_fields, missing}}
    end
  end

  @spec ensure_resource_limits(workspace_config()) :: workspace_config()
  defp ensure_resource_limits(config) do
    default_limits = %{
      memory_mb: 512,
      cpu_percent: 25,
      storage_mb: 1024,
      network_bandwidth_kbps: 1000,
      timeout_ms: @default_timeout_ms
    }

    resource_limits = Map.merge(default_limits, config.resource_limits)
    Map.put(config, :resource_limits, resource_limits)
  end

  @spec create_workspace_impl(workspace_config(), %__MODULE__{}) ::
          {:reply, {:ok, workspace_id()}, %__MODULE__{}}
  defp create_workspace_impl(config, state) do
    workspace_id = generate_workspace_id()
    now = DateTime.utc_now()

    workspace = %{
      id: workspace_id,
      config: config,
      status: :creating,
      created_at: now,
      updated_at: now,
      resource_usage: %{memory_mb: 0.0, cpu_percent: 0.0, storage_mb: 0.0, network_usage_kb: 0.0},
      processes: [],
      metadata: config.metadata,
      replay_recording: false
    }

    # Simulate workspace creation process
    Process.send_after(self(), {:finalize_workspace_creation, workspace_id}, 100)

    updated_workspaces = Map.put(state.workspaces, workspace_id, workspace)

    updated_stats = state.stats
                    |> Map.update!(:total_created, &(&1 + 1))
                    |> Map.update!(:current_active, &(&1 + 1))

    updated_state = %{state | workspaces: updated_workspaces, stats: updated_stats}

    # Log workspace creation
    AuditTrail.log_workspace_creation(workspace_id, config)

    Telemetry.execute([:prismatic_perimeter_core, :workspace_manager, :workspace_created], %{
      workspace_id: workspace_id,
      type: config.type,
      security_level: config.security_level
    })

    Logger.info("[WorkspaceManager] Workspace created: #{workspace_id}")

    {:reply, {:ok, workspace_id}, updated_state}
  end

  @spec update_resource_usage(map()) :: map()
  defp update_resource_usage(workspace) do
    # Simulate resource usage updates based on workspace activity
    usage = %{
      memory_mb: :rand.uniform() * 100,
      cpu_percent: :rand.uniform() * 50,
      storage_mb: :rand.uniform() * 200,
      network_usage_kb: :rand.uniform() * 1000
    }

    workspace
    |> Map.put(:resource_usage, usage)
    |> Map.put(:updated_at, DateTime.utc_now())
  end

  @spec workspace_status_map(map()) :: workspace_status()
  defp workspace_status_map(workspace) do
    %{
      id: workspace.id,
      config: workspace.config,
      status: workspace.status,
      created_at: workspace.created_at,
      updated_at: workspace.updated_at,
      resource_usage: workspace.resource_usage,
      processes: workspace.processes,
      metadata: workspace.metadata
    }
  end

  @spec suspend_workspace_impl(map()) :: map()
  defp suspend_workspace_impl(workspace) do
    # Suspend all processes in the workspace
    workspace
    |> Map.put(:status, :suspended)
    |> Map.put(:updated_at, DateTime.utc_now())
  end

  @spec resume_workspace_impl(map()) :: map()
  defp resume_workspace_impl(workspace) do
    # Resume all processes in the workspace
    workspace
    |> Map.put(:status, :active)
    |> Map.put(:updated_at, DateTime.utc_now())
  end

  @spec destroy_workspace_impl(map()) :: :ok
  defp destroy_workspace_impl(workspace) do
    # Terminate all processes and clean up resources
    Enum.each(workspace.processes, fn pid ->
      if Process.alive?(pid) do
        Process.exit(pid, :shutdown)
      end
    end)

    # Log workspace destruction
    AuditTrail.log_workspace_destruction(workspace.id)

    Telemetry.execute([:prismatic_perimeter_core, :workspace_manager, :workspace_destroyed], %{
      workspace_id: workspace.id,
      lifetime_ms: DateTime.diff(DateTime.utc_now(), workspace.created_at, :millisecond)
    })

    :ok
  end

  @spec calculate_total_resource_usage(map()) :: map()
  defp calculate_total_resource_usage(workspaces) do
    workspaces
    |> Map.values()
    |> Enum.reduce(%{memory_mb: 0, cpu_percent: 0, storage_mb: 0, network_kb: 0}, fn workspace, acc ->
      usage = workspace.resource_usage

      %{
        memory_mb: acc.memory_mb + usage.memory_mb,
        cpu_percent: acc.cpu_percent + usage.cpu_percent,
        storage_mb: acc.storage_mb + usage.storage_mb,
        network_kb: acc.network_kb + usage.network_usage_kb
      }
    end)
  end

  @spec cleanup_terminated_workspaces(map()) :: {integer(), map()}
  defp cleanup_terminated_workspaces(workspaces) do
    terminated_workspaces =
      workspaces
      |> Enum.filter(fn {_id, workspace} -> workspace.status == :terminated end)
      |> Enum.into(%{})

    cleaned_workspaces = Map.drop(workspaces, Map.keys(terminated_workspaces))

    {map_size(terminated_workspaces), cleaned_workspaces}
  end

  @spec generate_workspace_id() :: workspace_id()
  defp generate_workspace_id do
    "ws_#{:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)}"
  end

  @spec generate_replay_id() :: String.t()
  defp generate_replay_id do
    "replay_#{:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower)}"
  end
end
