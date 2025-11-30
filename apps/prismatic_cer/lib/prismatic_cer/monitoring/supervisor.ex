defmodule PrismaticCer.Monitoring.Supervisor do
  @moduledoc """
  Dynamic supervisor for monitoring workers.

  Manages the lifecycle of individual entity monitoring workers,
  providing fault tolerance and automatic restart capabilities.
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
    DynamicSupervisor.init(strategy: :one_for_one, max_restarts: 100, max_seconds: 60)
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
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("Monitor worker already running: #{monitor_id}")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start monitor worker #{monitor_id}: #{inspect(reason)}")
        error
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
    DynamicSupervisor.count_children(__MODULE__)[:active] || 0
  end
end
