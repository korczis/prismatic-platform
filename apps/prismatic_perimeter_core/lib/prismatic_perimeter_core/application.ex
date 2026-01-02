defmodule PrismaticPerimeterCore.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter Core.

  Provides enterprise-grade perimeter security, workspace isolation, evidence
  management, trust boundary enforcement, comprehensive audit trails, and
  real-time telemetry for secure code execution environments.

  ## Architecture

  The application follows a layered supervision architecture:

  ```
  ┌─────────────────────────────────────────────────────┐
  │            Root Supervisor                          │
  │                                                     │
  │  ┌───────────────┐  ┌─────────────────────────────┐ │
  │  │   Telemetry   │  │      Core Services          │ │
  │  │   Supervisor  │  │      Supervisor             │ │
  │  │               │  │                             │ │
  │  │ • Telemetry   │  │ • WorkspaceManager          │ │
  │  └───────────────┘  │ • EvidenceManager           │ │
  │                     │ • TrustBoundary             │ │
  │                     │ • AuditTrail                │ │
  │                     └─────────────────────────────┘ │
  └─────────────────────────────────────────────────────┘
  ```

  ## Supervision Strategy

  - **Root**: `:rest_for_one` - If core services fail, restart telemetry
  - **Core Services**: `:one_for_one` - Independent service restart
  - **Telemetry**: `:one_for_one` - Independent telemetry component restart

  ## Start Order

  1. **Telemetry** - Must start first to capture startup events
  2. **Core Services** - Start in dependency order:
     - AuditTrail (logging for others)
     - WorkspaceManager (foundational)
     - EvidenceManager (depends on workspaces)
     - TrustBoundary (depends on workspaces and evidence)

  ## Configuration

  Configuration can be provided via application environment:

  ```elixir
  config :prismatic_perimeter_core,
    workspace_manager: [
      max_workspaces: 1000,
      cleanup_interval_ms: 60_000,
      default_timeout_ms: 300_000
    ],
    evidence_manager: [
      max_chain_length: 10_000,
      hash_algorithm: :sha3_256
    ],
    trust_boundary: [
      max_sandboxes: 100,
      resource_check_interval_ms: 1_000,
      security_scan_interval_ms: 5_000
    ],
    audit_trail: [
      max_entries: 1_000_000,
      retention_days: 2555,  # 7 years SOX compliance
      batch_size: 1000
    ],
    telemetry: [
      buffer_size: 10_000,
      flush_interval_ms: 5_000,
      enable_prometheus: true
    ]
  ```

  ## Health Monitoring

  The application provides comprehensive health monitoring:

  ```elixir
  # Check overall system health
  {:ok, status} = PrismaticPerimeterCore.health_check()

  # Check individual service health
  :ok = PrismaticPerimeterCore.WorkspaceManager.health_check()
  :ok = PrismaticPerimeterCore.EvidenceManager.health_check()
  :ok = PrismaticPerimeterCore.TrustBoundary.health_check()
  :ok = PrismaticPerimeterCore.AuditTrail.health_check()
  :ok = PrismaticPerimeterCore.Telemetry.health_check()
  ```
  """

  use Application

  require Logger

  alias PrismaticPerimeterCore.{WorkspaceManager, EvidenceManager, TrustBoundary, AuditTrail, Telemetry}

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticPerimeterCore.Application.start(arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.Application.start(arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("[PrismaticPerimeterCore] Starting Prismatic Perimeter Core application")

    # Get configuration from application environment
    config = get_application_config()

    # Define supervision tree with proper startup order
    children = [
      # Telemetry must start first to capture startup events
      {Telemetry, Keyword.get(config, :telemetry, [])},

      # Core services supervisor - manages the main business logic components
      {PrismaticPerimeterCore.CoreServicesSupervisor, config}
    ]

    # Use rest_for_one strategy: if core services crash, restart telemetry too
    # This ensures telemetry is aware of service restarts
    opts = [
      strategy: :rest_for_one,
      name: PrismaticPerimeterCore.Supervisor,
      max_restarts: 3,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticPerimeterCore] Application started successfully")

        # Log startup completion
        Telemetry.emit([:prismatic_perimeter_core, :application, :started], %{
          startup_time: System.monotonic_time(:millisecond)
        }, %{
          config: sanitize_config_for_logging(config)
        })

        {:ok, pid}

      {:error, reason} ->
        Logger.error("[PrismaticPerimeterCore] Application failed to start: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  @spec stop(map() | term()) :: term()
  @doc """
  Executes stop.

iex> PrismaticPerimeterCore.Application.stop(%{})
    result

iex> PrismaticPerimeterCore.Application.stop(%{})
    result

iex> PrismaticPerimeterCore.Application.stop(%{})
    result
  """
  def stop(_state) do
    Logger.info("[PrismaticPerimeterCore] Stopping Prismatic Perimeter Core application")

    # Log shutdown
    Telemetry.emit([:prismatic_perimeter_core, :application, :stopped], %{
      shutdown_time: System.monotonic_time(:millisecond)
    }, %{})

    :ok
  end

  @doc """
  Get the current application configuration.

  ## Examples

      config = PrismaticPerimeterCore.Application.get_config()

  """
  @spec get_config() :: keyword()
  def get_config do
    get_application_config()
  end

  @doc """
  Perform health check on all application components.

  ## Examples

      :ok = PrismaticPerimeterCore.Application.health_check()

  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    Logger.debug("[PrismaticPerimeterCore] Performing application health check")

    errors = []

    # Check each service health
    services = [
      {WorkspaceManager, "workspace_manager"},
      {EvidenceManager, "evidence_manager"},
      {TrustBoundary, "trust_boundary"},
      {AuditTrail, "audit_trail"},
      {Telemetry, "telemetry"}
    ]

    errors =
      Enum.reduce(services, errors, fn {module, name}, acc ->
        case module.health_check() do
          :ok ->
            acc
          {:error, service_errors} when is_list(service_errors) ->
            [{name, service_errors} | acc]
          {:error, error} ->
            [{name, error} | acc]
        end
      end)

    # Check supervisor tree health
    errors =
      case get_supervisor_status() do
        :ok -> errors
        {:error, supervisor_error} -> [{:supervisor, supervisor_error} | errors]
      end

    case errors do
      [] ->
        Logger.debug("[PrismaticPerimeterCore] Health check passed")
        :ok
      errors ->
        Logger.warning("[PrismaticPerimeterCore] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Get comprehensive system status including all service metrics.

  ## Examples

      {:ok, status} = PrismaticPerimeterCore.Application.get_system_status()

  """
  @spec get_system_status() :: {:ok, map()} | {:error, term()}
  def get_system_status do
    Logger.debug("[PrismaticPerimeterCore] Gathering system status")

    try do
      # Gather status from all services
      {:ok, workspace_status} = WorkspaceManager.get_system_status()
      {:ok, evidence_status} = EvidenceManager.get_system_status()
      {:ok, trust_boundary_status} = TrustBoundary.get_system_status()
      {:ok, audit_status} = AuditTrail.get_system_status()
      {:ok, telemetry_stats} = Telemetry.get_stats()

      system_status = %{
        timestamp: DateTime.utc_now(),
        application: %{
          name: :prismatic_perimeter_core,
          version: get_application_version(),
          uptime_ms: get_application_uptime(),
          supervisor_status: get_supervisor_status()
        },
        services: %{
          workspace_manager: workspace_status,
          evidence_manager: evidence_status,
          trust_boundary: trust_boundary_status,
          audit_trail: audit_status,
          telemetry: telemetry_stats
        },
        system: %{
          memory_usage: get_memory_usage(),
          process_count: get_process_count(),
          scheduler_utilization: get_scheduler_utilization()
        }
      }

      {:ok, system_status}
    rescue
      e ->
        Logger.error("[PrismaticPerimeterCore] Failed to gather system status: #{Exception.message(e)}")
        {:error, {:status_collection_failed, Exception.message(e)}}
    end
  end

  @doc """
  Gracefully restart all services while maintaining state where possible.

  ## Examples

      :ok = PrismaticPerimeterCore.Application.restart_services()

  """
  @spec restart_services() :: :ok | {:error, term()}
  def restart_services do
    Logger.warning("[PrismaticPerimeterCore] Initiating graceful service restart")

    try do
      # Stop core services supervisor
      case Supervisor.terminate_child(PrismaticPerimeterCore.Supervisor, PrismaticPerimeterCore.CoreServicesSupervisor) do
        :ok ->
          Logger.info("[PrismaticPerimeterCore] Core services stopped")

          # Restart core services supervisor
          case Supervisor.restart_child(PrismaticPerimeterCore.Supervisor, PrismaticPerimeterCore.CoreServicesSupervisor) do
            {:ok, _} ->
              Logger.info("[PrismaticPerimeterCore] Core services restarted successfully")
              :ok
            {:error, reason} ->
              Logger.error("[PrismaticPerimeterCore] Failed to restart core services: #{inspect(reason)}")
              {:error, {:restart_failed, reason}}
          end

        {:error, reason} ->
          Logger.error("[PrismaticPerimeterCore] Failed to stop core services: #{inspect(reason)}")
          {:error, {:stop_failed, reason}}
      end
    rescue
      e ->
        Logger.error("[PrismaticPerimeterCore] Service restart failed: #{Exception.message(e)}")
        {:error, {:restart_exception, Exception.message(e)}}
    end
  end

  ## Private Functions

  defp get_application_config do
    Application.get_all_env(:prismatic_perimeter_core)
  end

  defp sanitize_config_for_logging(config) do
    # Remove sensitive data from config before logging
    config
    |> Keyword.delete(:secret_key)
    |> Keyword.delete(:encryption_key)
    |> Enum.into(%{})
  end

  defp get_application_version do
    case Application.spec(:prismatic_perimeter_core, :vsn) do
      nil -> "unknown"
      version -> to_string(version)
    end
  end

  defp get_application_uptime do
    case Application.get_env(:prismatic_perimeter_core, :start_time) do
      nil ->
        # Set start time if not already set
        start_time = System.monotonic_time(:millisecond)
        Application.put_env(:prismatic_perimeter_core, :start_time, start_time)
        0
      start_time ->
        System.monotonic_time(:millisecond) - start_time
    end
  end

  defp get_supervisor_status do
    case Process.whereis(PrismaticPerimeterCore.Supervisor) do
      nil -> {:error, :supervisor_not_found}
      pid when is_pid(pid) ->
        case Supervisor.which_children(PrismaticPerimeterCore.Supervisor) do
          children when is_list(children) ->
            # Check if all expected children are running
            running_children = Enum.count(children, fn {_id, pid, _type, _modules} ->
              is_pid(pid) and Process.alive?(pid)
            end)

            if running_children == length(children) do
              :ok
            else
              {:error, {:unhealthy_children, running_children, length(children)}}
            end
          _ ->
            {:error, :children_query_failed}
        end
    end
  end

  defp get_memory_usage do
    memory_info = :erlang.memory()
    %{
      total: Keyword.get(memory_info, :total, 0),
      processes: Keyword.get(memory_info, :processes, 0),
      system: Keyword.get(memory_info, :system, 0),
      atom: Keyword.get(memory_info, :atom, 0),
      binary: Keyword.get(memory_info, :binary, 0),
      ets: Keyword.get(memory_info, :ets, 0)
    }
  end

  defp get_process_count do
    :erlang.system_info(:process_count)
  end

  defp get_scheduler_utilization do
    # Get scheduler utilization - requires scheduler statistics to be enabled
    try do
      case :scheduler.sample_all() do
        :undefined ->
          %{enabled: false}

        sample ->
          %{
            enabled: true,
            sample: sample,
            timestamp: System.monotonic_time(:millisecond)
          }
      end
    rescue
      _ ->
        %{enabled: false, error: :not_available}
    end
  end
end
