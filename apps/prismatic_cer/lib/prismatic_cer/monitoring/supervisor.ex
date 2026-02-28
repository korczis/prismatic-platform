defmodule PrismaticCer.Monitoring.Supervisor do
  @moduledoc """
  Dynamic supervisor for monitoring workers and supporting services.

  Manages the lifecycle of:
  - Individual entity monitoring workers
  - Alert aggregation service
  - Health monitoring service
  - Task supervisor for async operations

  Provides fault tolerance and automatic restart capabilities.
  """

  use DynamicSupervisor

  require Logger

  alias PrismaticCer.Monitoring.Worker

  @doc """
  Starts the monitoring supervisor.
  """
  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    # Start supporting services using Task for proper supervision
    Task.start_link(fn -> start_supporting_services() end)

    DynamicSupervisor.init(strategy: :one_for_one, max_restarts: 100, max_seconds: 60)
  end

  defp start_supporting_services do
    # Give the supervisor time to fully start using receive timeout
    receive do
    after
      100 -> :ok
    end

    # Start Task.Supervisor for async webhook delivery
    case start_task_supervisor() do
      {:ok, _} -> Logger.debug("Task supervisor started for monitoring")
      {:error, {:already_started, _}} -> :ok
      {:error, reason} -> Logger.warning("Failed to start task supervisor: #{inspect(reason)}")
    end

    # Start Alert Aggregator
    case start_alert_aggregator() do
      {:ok, _} -> Logger.debug("Alert aggregator started")
      {:error, {:already_started, _}} -> :ok
      {:error, reason} -> Logger.warning("Failed to start alert aggregator: #{inspect(reason)}")
    end

    # Start Health Monitor
    case start_health_monitor() do
      {:ok, _} -> Logger.debug("Health monitor started")
      {:error, {:already_started, _}} -> :ok
      {:error, reason} -> Logger.warning("Failed to start health monitor: #{inspect(reason)}")
    end
  end

  defp start_task_supervisor do
    child_spec = %{
      id: PrismaticCer.TaskSupervisor,
      start: {Task.Supervisor, :start_link, [[name: PrismaticCer.TaskSupervisor]]},
      restart: :permanent,
      type: :supervisor
    }

    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  defp start_alert_aggregator do
    child_spec = %{
      id: PrismaticCer.Monitoring.AlertAggregator,
      start: {PrismaticCer.Monitoring.AlertAggregator, :start_link, [[]]},
      restart: :permanent,
      type: :worker
    }

    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  defp start_health_monitor do
    child_spec = %{
      id: PrismaticCer.Monitoring.Health,
      start: {PrismaticCer.Monitoring.Health, :start_link, [[]]},
      restart: :permanent,
      type: :worker
    }

    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  @doc """
  Starts a new monitoring worker for an entity.
  """
  @spec start_monitor(String.t(), map()) :: {:ok, pid()} | {:error, term()}
  def start_monitor(monitor_id, config) do
    child_spec = %{
      id: monitor_id,
      start: {Worker, :start_link, [{monitor_id, config}]},
      restart: :transient,
      type: :worker
    }

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        Logger.info("Started monitor worker: #{monitor_id}")

        # Schedule initial Oban job if configured
        schedule_oban_job(monitor_id, config)

        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("Monitor worker already running: #{monitor_id}")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start monitor worker #{monitor_id}: #{inspect(reason)}")
        error
    end
  end

  defp schedule_oban_job(monitor_id, config) do
    # Schedule recurring registry check job via Oban
    entity_id = config.entity_id
    _check_interval = config.check_interval || 60

    job_args = %{
      monitor_id: monitor_id,
      entity_id: entity_id,
      sources: Enum.map(config.sources || [:ares, :isir, :commercial_register], &Atom.to_string/1)
    }

    # Schedule first check in 1 minute, then recurring
    try do
      job_args
      |> PrismaticCer.Monitoring.Jobs.RegistryCheckJob.new(schedule_in: 60)
      |> Oban.insert()

      Logger.debug("Scheduled initial registry check for #{entity_id}")
    rescue
      e ->
        Logger.debug("Oban not available for scheduling: #{inspect(e)}")
    end
  end

  @doc """
  Stops a monitoring worker.
  """
  @spec stop_monitor(String.t()) :: :ok | {:error, term()}
  def stop_monitor(monitor_id) do
    case Registry.lookup(PrismaticCer.MonitorRegistry, monitor_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :worker_not_found}
    end
  end

  @doc """
  Returns count of active monitors.
  """
  @spec count_monitors() :: non_neg_integer()
  def count_monitors do
    # Count only worker processes, not supporting services
    children = DynamicSupervisor.count_children(__MODULE__)
    active = Map.get(children, :active, 0)

    # Subtract supporting services (TaskSupervisor, AlertAggregator, Health)
    max(0, active - 3)
  end

  @doc """
  Lists all active monitor IDs.
  """
  @spec list_monitors() :: [String.t()]
  def list_monitors do
    Registry.select(PrismaticCer.MonitorRegistry, [{{:"$1", :_, :_}, [], [:"$1"]}])
  end

  @doc """
  Gets monitoring system health status.
  """
  @spec health_status() :: map()
  def health_status do
    try do
      PrismaticCer.Monitoring.Health.get_health_report()
    rescue
      _ ->
        %{status: :unknown, error: :health_monitor_unavailable}
    end
  end
end
