defmodule Prismatic.GitLab.Supervisor do
  @moduledoc """
  Supervisor for GitLab integration subsystem.

  Integrates the new MCP-native GitLab architecture with the main supervision tree:
  - TokenCoordinator for cached token management with rate limiting
  - BoundedCoordinator for circuit breaker and timeout protection
  - SecureSessionStore for protected session tracking with TTL
  - Orchestrator for 3NL (Strategic-Tactical-Operational) coordination

  This replaces the problematic GitLabEnforcer with a secure, MCP-aware solution.
  """

  use Supervisor
  require Logger

  alias Prismatic.GitLab.{
    BoundedCoordinator,
    MilestoneAutomator,
    Orchestrator,
    SecureSessionStore,
    TimeTracker,
    TokenCoordinator
  }

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Core coordinators (order matters - dependencies)
      {BoundedCoordinator, []},
      {TokenCoordinator, []},
      {SecureSessionStore, []},

      # Main GitLab Orchestrator (depends on coordinators above)
      {Orchestrator, []},

      # Time tracking and milestone automation
      {TimeTracker, []},
      {MilestoneAutomator, []}
    ]

    # :one_for_one - Independent failure isolation
    # If TokenCoordinator fails, others continue working
    # Each process restarts independently
    opts = [
      strategy: :one_for_one,
      name: __MODULE__
    ]

    Logger.info("[GitLab.Supervisor] Starting GitLab subsystem with MCP integration")

    Supervisor.init(children, opts)
  end

  @doc """
  Get health status of all GitLab subsystem components.

  Returns comprehensive health check across all supervised processes.
  """
  def health_check do
    component_checks = [
      {:bounded_coordinator, fn -> BoundedCoordinator.get_circuit_status() end},
      {:token_coordinator, fn -> TokenCoordinator.get_status() end},
      {:session_store, fn -> SecureSessionStore.get_stats() end},
      {:orchestrator, fn -> Orchestrator.get_status() end}
    ]

    results =
      Enum.map(component_checks, fn {component, check_fn} ->
        try do
          case check_fn.() do
            {:ok, status} -> {component, :healthy, status}
            :ok -> {component, :healthy, %{}}
            {:error, reason} -> {component, :unhealthy, reason}
            other -> {component, :unknown, other}
          end
        rescue
          error -> {component, :error, inspect(error)}
        end
      end)

    overall_status =
      case Enum.any?(results, fn {_, status, _} -> status in [:unhealthy, :error] end) do
        true -> :degraded
        false -> :healthy
      end

    %{
      overall_status: overall_status,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      components: Enum.into(results, %{})
    }
  end

  @doc """
  Restart all GitLab subsystem components safely.

  Used for emergency recovery or configuration updates.
  Ensures graceful shutdown before restart.
  """
  def restart_subsystem do
    Logger.warning("[GitLab.Supervisor] Restarting entire GitLab subsystem")

    # Get all child PIDs
    children = Supervisor.which_children(__MODULE__)

    # Stop all children gracefully (in reverse dependency order)
    stop_results =
      Enum.map(
        [:orchestrator, :session_store, :token_coordinator, :bounded_coordinator],
        fn child_name ->
          case Enum.find(children, fn {name, _pid, _type, _modules} -> name == child_name end) do
            {^child_name, pid, _type, _modules} when is_pid(pid) ->
              case Supervisor.terminate_child(__MODULE__, child_name) do
                :ok -> {child_name, :stopped}
                {:error, reason} -> {child_name, {:stop_error, reason}}
              end

            _ ->
              {child_name, :not_found}
          end
        end
      )

    # Restart all children
    restart_results =
      Enum.map(
        [:bounded_coordinator, :token_coordinator, :session_store, :orchestrator],
        fn child_name ->
          case Supervisor.restart_child(__MODULE__, child_name) do
            {:ok, _pid} -> {child_name, :restarted}
            {:error, reason} -> {child_name, {:restart_error, reason}}
          end
        end
      )

    Logger.info("[GitLab.Supervisor] Subsystem restart completed")

    %{
      stop_results: stop_results,
      restart_results: restart_results,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Get supervisor tree status and child information.
  """
  def get_supervisor_status do
    children = Supervisor.which_children(__MODULE__)
    count_by_status = Supervisor.count_children(__MODULE__)

    child_details =
      Enum.map(children, fn {name, pid, type, modules} ->
        %{
          name: name,
          pid: pid,
          type: type,
          modules: modules,
          status: if(is_pid(pid) and Process.alive?(pid), do: :alive, else: :dead)
        }
      end)

    %{
      supervisor_pid: Process.whereis(__MODULE__),
      children_count: count_by_status,
      children: child_details,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Emergency stop of GitLab subsystem.

  Use only in critical situations. All GitLab operations will be unavailable
  until manual restart.
  """
  def emergency_stop(reason \\ "emergency") do
    Logger.error("[GitLab.Supervisor] EMERGENCY STOP requested: #{reason}")

    # Stop supervisor - will stop all children
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :not_running}

      pid ->
        Process.exit(pid, :kill)
        {:ok, :stopped}
    end
  end
end
