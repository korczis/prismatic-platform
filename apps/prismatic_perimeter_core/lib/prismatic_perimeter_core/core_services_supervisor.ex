defmodule PrismaticPerimeterCore.CoreServicesSupervisor do
  @moduledoc """
  Supervisor for core Perimeter Core services.

  Manages the lifecycle of core business logic components with proper
  dependency ordering and restart strategies. This supervisor is responsible
  for the main operational services of the Perimeter Core system.

  ## Supervision Strategy

  Uses `:one_for_one` strategy where each service is independent and failures
  in one service don't affect others. This provides isolation while maintaining
  system availability.

  ## Service Dependencies

  Services are started in dependency order:

  1. **AuditTrail** - Must start first as other services log to it
  2. **WorkspaceManager** - Foundational service for workspace isolation
  3. **EvidenceManager** - Depends on workspace contexts
  4. **TrustBoundary** - Depends on workspace and evidence management

  ## Restart Policies

  - **Max restarts**: 3 per service
  - **Max seconds**: 60 seconds
  - **Individual restart**: Each service has its own restart tolerance

  ## Health Monitoring

  The supervisor provides health monitoring for all managed services
  and can perform coordinated restarts when needed.

  ## Configuration

  Each service receives its configuration from the application environment,
  filtered and passed through from the main Application module.
  """

  use Supervisor

  alias PrismaticPerimeterCore.{AuditTrail, EvidenceManager, TrustBoundary, WorkspaceManager}

  require Logger

  @doc """
  Start the CoreServicesSupervisor.

  ## Parameters

  - `config` - Application configuration passed from main Application module

  ## Examples

      {:ok, pid} = PrismaticPerimeterCore.CoreServicesSupervisor.start_link(config)

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(config) when is_list(config) do
    Logger.info("[CoreServicesSupervisor] Starting core services supervisor")

    Supervisor.start_link(__MODULE__, config, name: __MODULE__)
  end

  @impl true
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  def init(config) do
    Logger.debug("[CoreServicesSupervisor] Initializing with config: #{inspect(sanitize_config(config))}")

    # Define children with dependency order
    children = [
      # 1. AuditTrail - Must start first for logging
      {AuditTrail, config[:audit_trail] || []},

      # 2. WorkspaceManager - Foundational service
      {WorkspaceManager, config[:workspace_manager] || []},

      # 3. EvidenceManager - Depends on workspace contexts
      {EvidenceManager, config[:evidence_manager] || []},

      # 4. TrustBoundary - Depends on workspace and evidence
      {TrustBoundary, config[:trust_boundary] || []}
    ]

    # Use one_for_one strategy for service isolation
    opts = [
      strategy: :one_for_one,
      max_restarts: 3,
      max_seconds: 60
    ]

    Logger.info("[CoreServicesSupervisor] Core services supervisor initialized successfully")

    Supervisor.init(children, opts)
  end

  @doc """
  Get the status of all managed services.

  ## Examples

      {:ok, status} = PrismaticPerimeterCore.CoreServicesSupervisor.get_services_status()

  """
  @spec get_services_status() :: {:ok, map()} | {:error, term()}
  def get_services_status do
    Logger.debug("[CoreServicesSupervisor] Gathering services status")

    try do
      children = Supervisor.which_children(__MODULE__)

      services_status =
        Enum.map(children, fn {id, pid, type, modules} ->
          service_info = %{
            id: id,
            pid: pid,
            type: type,
            modules: modules,
            alive: is_pid(pid) and Process.alive?(pid),
            memory_usage: get_process_memory_usage(pid),
            message_queue_len: get_message_queue_length(pid)
          }

          {id, service_info}
        end)
        |> Map.new()

      status = %{
        supervisor: __MODULE__,
        strategy: :one_for_one,
        services: services_status,
        total_services: length(children),
        running_services: count_running_services(children),
        timestamp: DateTime.utc_now()
      }

      {:ok, status}
    rescue
      # ZERO:BARE_RESCUE_OK - Supervisor.which_children/1 fails via :exit (not
      # rescue-able) on a dead/absent supervisor; kept as a defensive fallback
      # since get_process_memory_usage/1 and get_message_queue_length/1
      # already guard their own Process.info ArgumentError paths.
      e ->
        Logger.error("[CoreServicesSupervisor] Failed to gather services status: #{Exception.message(e)}")
        {:error, {:status_collection_failed, Exception.message(e)}}
    end
  end

  @doc """
  Restart a specific service by ID.

  ## Examples

      :ok = PrismaticPerimeterCore.CoreServicesSupervisor.restart_service(WorkspaceManager)

  """
  @spec restart_service(atom()) :: :ok | {:error, term()}
  def restart_service(service_id) when is_atom(service_id) do
    Logger.warning("[CoreServicesSupervisor] Restarting service: #{service_id}")

    case Supervisor.terminate_child(__MODULE__, service_id) do
      :ok ->
        case Supervisor.restart_child(__MODULE__, service_id) do
          {:ok, _pid} ->
            Logger.info("[CoreServicesSupervisor] Service #{service_id} restarted successfully")
            :ok

          {:error, reason} ->
            Logger.error("[CoreServicesSupervisor] Failed to restart #{service_id}: #{inspect(reason)}")
            {:error, {:restart_failed, reason}}
        end

      {:error, reason} ->
        Logger.error("[CoreServicesSupervisor] Failed to terminate #{service_id}: #{inspect(reason)}")
        {:error, {:terminate_failed, reason}}
    end
  end

  @doc """
  Perform health check on all managed services.

  ## Examples

      :ok = PrismaticPerimeterCore.CoreServicesSupervisor.health_check()

  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    Logger.debug("[CoreServicesSupervisor] Performing health check on all services")

    services = [
      AuditTrail,
      WorkspaceManager,
      EvidenceManager,
      TrustBoundary
    ]

    errors =
      Enum.reduce(services, [], fn service, acc ->
        case service.health_check() do
          :ok ->
            acc

          {:error, service_errors} when is_list(service_errors) ->
            [{service, service_errors} | acc]

          {:error, error} ->
            [{service, error} | acc]
        end
      end)

    # Check supervisor itself
    supervisor_errors = check_supervisor_health()
    all_errors = supervisor_errors ++ errors

    case all_errors do
      [] ->
        Logger.debug("[CoreServicesSupervisor] Health check passed for all services")
        :ok

      errors ->
        Logger.warning("[CoreServicesSupervisor] Health check failed: #{inspect(errors)}")
        {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Get detailed metrics for all services.

  ## Examples

      {:ok, metrics} = PrismaticPerimeterCore.CoreServicesSupervisor.get_metrics()

  """
  @spec get_metrics() :: {:ok, map()} | {:error, term()}
  def get_metrics do
    Logger.debug("[CoreServicesSupervisor] Collecting metrics from all services")

    try do
      metrics = %{
        audit_trail: safe_get_service_status(AuditTrail),
        workspace_manager: safe_get_service_status(WorkspaceManager),
        evidence_manager: safe_get_service_status(EvidenceManager),
        trust_boundary: safe_get_service_status(TrustBoundary)
      }

      supervisor_metrics = %{
        uptime_ms: get_supervisor_uptime(),
        restart_count: get_restart_count(),
        total_memory_usage: calculate_total_memory_usage()
      }

      result = %{
        services: metrics,
        supervisor: supervisor_metrics,
        timestamp: DateTime.utc_now()
      }

      {:ok, result}
    rescue
      # ZERO:BARE_RESCUE_OK - safe_get_service_status/1, get_supervisor_uptime/0
      # and calculate_total_memory_usage/0 already guard their own known raise
      # paths individually; no other concrete raise path identified here.
      e ->
        Logger.error("[CoreServicesSupervisor] Failed to collect metrics: #{Exception.message(e)}")
        {:error, {:metrics_collection_failed, Exception.message(e)}}
    end
  end

  ## Private Functions

  defp sanitize_config(config) do
    # Remove sensitive data from config for logging
    config
    |> Keyword.drop([:secret_key, :encryption_key, :private_key])
  end

  defp get_process_memory_usage(pid) when is_pid(pid) do
    case Process.info(pid, :memory) do
      {:memory, memory} -> memory
      nil -> 0
    end

    # Process.info/2 raises ArgumentError (erlang:process_info/2 badarg) for
    # a non-local pid.
  rescue
    _ in [ArgumentError] -> 0
  end

  defp get_process_memory_usage(_), do: 0

  defp get_message_queue_length(pid) when is_pid(pid) do
    case Process.info(pid, :message_queue_len) do
      {:message_queue_len, len} -> len
      nil -> 0
    end

    # Process.info/2 raises ArgumentError (erlang:process_info/2 badarg) for
    # a non-local pid.
  rescue
    _ in [ArgumentError] -> 0
  end

  defp get_message_queue_length(_), do: 0

  defp count_running_services(children) do
    Enum.count(children, fn {_id, pid, _type, _modules} ->
      is_pid(pid) and Process.alive?(pid)
    end)
  end

  defp check_supervisor_health do
    errors = []

    # Check if supervisor process is alive
    errors =
      case Process.whereis(__MODULE__) do
        nil ->
          [{:supervisor, :not_found} | errors]

        pid when is_pid(pid) ->
          if Process.alive?(pid), do: errors, else: [{:supervisor, :not_alive} | errors]
      end

    # Check children status
    try do
      children = Supervisor.which_children(__MODULE__)

      dead_children =
        Enum.filter(children, fn {_id, pid, _type, _modules} ->
          not (is_pid(pid) and Process.alive?(pid))
        end)

      case dead_children do
        [_ | _] -> [{:dead_children, dead_children} | errors]
        [] -> errors
      end
    rescue
      # ZERO:BARE_RESCUE_OK - Supervisor.which_children/1 fails via :exit (not
      # rescue-able) when the supervisor is dead/absent; defensive fallback.
      e ->
        [{:children_check_failed, Exception.message(e)} | errors]
    end
  end

  defp safe_get_service_status(service_module) do
    case service_module.get_system_status() do
      {:ok, status} -> status
      {:error, reason} -> %{error: reason, service: service_module}
    end
  rescue
    # ZERO:BARE_RESCUE_OK - get_system_status/0 on each service module is a
    # GenServer.call/3; a dead service exits (not rescue-able), so the raise
    # path here is unclear — documented honestly rather than guessing a type.
    e -> %{error: Exception.message(e), service: service_module}
  end

  defp get_supervisor_uptime do
    case Process.info(Process.whereis(__MODULE__), :current_stacktrace) do
      nil ->
        0

      _ ->
        # Simplified uptime calculation
        case :application.get_env(:prismatic_perimeter_core, :supervisor_start_time) do
          {:ok, start_time} ->
            System.monotonic_time(:millisecond) - start_time

          :undefined ->
            start_time = System.monotonic_time(:millisecond)
            :application.set_env(:prismatic_perimeter_core, :supervisor_start_time, start_time)
            0
        end
    end

    # Process.info/2 raises ArgumentError (erlang:process_info/2 badarg) when
    # Process.whereis(__MODULE__) returns nil (supervisor not registered yet)
    # and that nil is passed straight through as the pid argument.
  rescue
    _ in [ArgumentError] -> 0
  end

  defp get_restart_count do
    # This would typically be tracked by the supervisor
    # For now, return a placeholder
    0
  end

  defp calculate_total_memory_usage do
    children = Supervisor.which_children(__MODULE__)

    Enum.reduce(children, 0, fn {_id, pid, _type, _modules}, acc ->
      acc + get_process_memory_usage(pid)
    end)
  rescue
    # ZERO:BARE_RESCUE_OK - Supervisor.which_children/1 fails via :exit (not
    # rescue-able) when the supervisor is dead; get_process_memory_usage/1
    # already guards its own ArgumentError path. Defensive fallback only.
    _ -> 0
  end
end
