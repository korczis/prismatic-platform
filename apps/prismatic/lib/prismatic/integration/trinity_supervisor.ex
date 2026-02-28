# Trinity Supervisor - Production-Grade Supervision Tree
#
# ARCHER SUPREME EXTRA MILE: Fault-tolerant supervision for 10/10 rigidity
# Classification: COSMIC SUPREME AUTHORITY
# Doctrine: NO MERCY, NO DOUBTS

defmodule Prismatic.Integration.TrinitySupervisor do
  @moduledoc """
  Production-grade supervision tree for the Trinity Integration System.

  This supervisor manages all three supreme coordinators plus the orchestrator,
  ensuring fault-tolerant operation with automatic restart and recovery.

  ## Architecture

  ```
  TrinitySupervisor (Supervisor - :rest_for_one)
  ├── TrinityOrchestrator (GenServer) - Universal command center
  ├── GitLabSupremeCoordinator (GenServer) - GitLab integration
  ├── AIADSupremeCoordinator (GenServer) - AIAD integration
  ├── SelfSupremeCoordinator (GenServer) - Self-Healing + Self-Evolution
  └── TrinityTelemetry (GenServer) - Observability and metrics
  ```

  ## Supervision Strategy

  - `:rest_for_one` - If a coordinator fails, restart it and all started after
  - This ensures proper initialization order and dependency chain
  - Orchestrator starts first, then coordinators in dependency order

  ## Usage

  Add to your application supervision tree:

      children = [
        # ... other children
        Prismatic.Integration.TrinitySupervisor
      ]

  Or start manually:

      {:ok, pid} = Prismatic.Integration.TrinitySupervisor.start_link()

  ## Health Checks

      Prismatic.Integration.TrinitySupervisor.health_check()
      # => {:ok, %{status: :healthy, components: [...]}}

  """

  use Supervisor
  require Logger

  @type health_status :: :healthy | :degraded | :unhealthy | :critical
  @type component_status :: %{
          name: atom(),
          pid: pid() | nil,
          status: :running | :stopped | :restarting,
          restart_count: non_neg_integer()
        }

  # ===========================================================================
  # Client API
  # ===========================================================================

  @doc """
  Starts the Trinity Supervisor.

  ## Options

  - `:name` - Process name (default: `Prismatic.Integration.TrinitySupervisor`)
  - `:start_telemetry` - Whether to start telemetry process (default: `true`)
  - `:start_orchestrator` - Whether to start orchestrator (default: `true`)
  - `:start_coordinators` - Whether to start all coordinators (default: `true`)

  ## Examples

      {:ok, pid} = Prismatic.Integration.TrinitySupervisor.start_link()

      {:ok, pid} = Prismatic.Integration.TrinitySupervisor.start_link(
        start_telemetry: false
      )

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns the child specification for this supervisor.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 10_000
    }
  end

  @doc """
  Performs a comprehensive health check on all Trinity components.

  Returns the overall health status and individual component statuses.

  ## Examples

      {:ok, health} = Prismatic.Integration.TrinitySupervisor.health_check()
      # => {:ok, %{
      #   status: :healthy,
      #   components: [
      #     %{name: :trinity_orchestrator, status: :running, ...},
      #     ...
      #   ],
      #   rigidity_score: 10
      # }}

  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      pid ->
        children = Supervisor.which_children(pid)
        component_statuses = Enum.map(children, &get_component_status/1)

        overall_status = calculate_overall_status(component_statuses)
        rigidity_score = calculate_rigidity_score(component_statuses)

        {:ok,
         %{
           status: overall_status,
           components: component_statuses,
           rigidity_score: rigidity_score,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
    end
  end

  @doc """
  Returns counts of running, stopped, and restarting components.
  """
  @spec component_counts() :: {:ok, map()} | {:error, term()}
  def component_counts do
    case health_check() do
      {:ok, %{components: components}} ->
        counts =
          Enum.reduce(components, %{running: 0, stopped: 0, restarting: 0}, fn comp, acc ->
            Map.update(acc, comp.status, 1, &(&1 + 1))
          end)

        {:ok, counts}

      error ->
        error
    end
  end

  @doc """
  Restarts a specific Trinity component by name.

  ## Examples

      :ok = Prismatic.Integration.TrinitySupervisor.restart_component(:gitlab_coordinator)

  """
  @spec restart_component(atom()) :: :ok | {:error, term()}
  def restart_component(component_name) do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      pid ->
        child_id = component_to_child_id(component_name)

        case Supervisor.terminate_child(pid, child_id) do
          :ok ->
            case Supervisor.restart_child(pid, child_id) do
              {:ok, _} ->
                Logger.info("[TrinitySupervisor] Restarted component: #{component_name}")
                :ok

              {:ok, _, _} ->
                Logger.info("[TrinitySupervisor] Restarted component: #{component_name}")
                :ok

              error ->
                Logger.error(
                  "[TrinitySupervisor] Failed to restart #{component_name}: #{inspect(error)}"
                )

                error
            end

          {:error, :not_found} ->
            {:error, :component_not_found}

          error ->
            error
        end
    end
  end

  @doc """
  Emergency stop of all Trinity components.

  Use only in critical situations. Components will restart automatically
  due to supervisor configuration.
  """
  @spec emergency_stop() :: :ok
  def emergency_stop do
    Logger.warning("[TrinitySupervisor] EMERGENCY STOP initiated")

    case Process.whereis(__MODULE__) do
      nil ->
        :ok

      pid ->
        Supervisor.stop(pid, :emergency_stop)
        :ok
    end
  end

  @doc """
  Returns the list of all supervised children with their specs.
  """
  @spec list_children() :: [
          {atom(), pid() | :undefined | :restarting, :worker | :supervisor, [module()]}
        ]
  def list_children do
    case Process.whereis(__MODULE__) do
      nil -> []
      pid -> Supervisor.which_children(pid)
    end
  end

  # ===========================================================================
  # Supervisor Callbacks
  # ===========================================================================

  @impl true
  def init(opts) do
    Logger.info("[TrinitySupervisor] Initializing Trinity supervision tree...")

    start_telemetry = Keyword.get(opts, :start_telemetry, true)
    start_orchestrator = Keyword.get(opts, :start_orchestrator, true)
    start_coordinators = Keyword.get(opts, :start_coordinators, true)

    children = build_children(start_telemetry, start_orchestrator, start_coordinators)

    # :rest_for_one - If a child terminates, terminate all children started after it
    # This ensures proper dependency chain restart
    Supervisor.init(children, strategy: :rest_for_one, max_restarts: 10, max_seconds: 60)
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp build_children(start_telemetry, start_orchestrator, start_coordinators) do
    children = []

    # 1. Telemetry first (optional, independent)
    children =
      if start_telemetry do
        children ++
          [
            {Prismatic.Integration.TrinityTelemetry, []}
          ]
      else
        children
      end

    # 2. Orchestrator (must start before coordinators)
    children =
      if start_orchestrator do
        children ++
          [
            {Prismatic.Integration.TrinityOrchestrator, []}
          ]
      else
        children
      end

    # 3. Coordinators (order matters for dependencies)
    children =
      if start_coordinators do
        children ++
          [
            {Prismatic.Integration.GitLabSupremeCoordinator, []},
            {Prismatic.Integration.AIADSupremeCoordinator, []},
            {Prismatic.Integration.SelfSupremeCoordinator, []}
          ]
      else
        children
      end

    children
  end

  defp get_component_status({id, pid, _type, _modules}) do
    status =
      case pid do
        :undefined ->
          :stopped

        :restarting ->
          :restarting

        pid when is_pid(pid) ->
          if Process.alive?(pid), do: :running, else: :stopped
      end

    %{
      name: id,
      pid: pid,
      status: status,
      restart_count: get_restart_count(id)
    }
  end

  defp get_restart_count(_id) do
    # In a real implementation, this would track restart counts
    # For now, return 0 as a placeholder
    0
  end

  defp calculate_overall_status(component_statuses) do
    running_count = Enum.count(component_statuses, &(&1.status == :running))
    total_count = length(component_statuses)

    cond do
      running_count == total_count -> :healthy
      running_count >= total_count * 0.75 -> :degraded
      running_count >= total_count * 0.5 -> :unhealthy
      true -> :critical
    end
  end

  defp calculate_rigidity_score(component_statuses) do
    running_count = Enum.count(component_statuses, &(&1.status == :running))
    total_count = max(length(component_statuses), 1)

    round(running_count * 10 / total_count)
  end

  defp component_to_child_id(component_name) do
    case component_name do
      :orchestrator -> Prismatic.Integration.TrinityOrchestrator
      :trinity_orchestrator -> Prismatic.Integration.TrinityOrchestrator
      :gitlab -> Prismatic.Integration.GitLabSupremeCoordinator
      :gitlab_coordinator -> Prismatic.Integration.GitLabSupremeCoordinator
      :aiad -> Prismatic.Integration.AIADSupremeCoordinator
      :aiad_coordinator -> Prismatic.Integration.AIADSupremeCoordinator
      :self -> Prismatic.Integration.SelfSupremeCoordinator
      :self_coordinator -> Prismatic.Integration.SelfSupremeCoordinator
      :telemetry -> Prismatic.Integration.TrinityTelemetry
      other -> other
    end
  end
end
